'use strict';

const fs = require('fs');
const path = require('path');
const { spawn, exec, execFile } = require('child_process');
const { Client, Server: OscServer } = require('node-osc');
const patchSets = require('./patch-sets');
const sequences = require('./sequences');
const auHost = require('./au-host-bridge');
const localPrefs = require('./local-prefs');
const { listMidiKeyboards } = require('./midi-inputs');
const { createRecorderBridge } = require('./recorder-bridge');

const ARTURIA_APPS_DIR = '/Applications/Arturia';
const ARTURIA_LIB_ROOT = '/Library/Arturia';
const LAUNCH_COOLDOWN_MS = 10000;
const STOP_CHECK_COOLDOWN_MS = 10000;
const COLD_LAUNCH_SYNC_DELAY_MS = 3000;
const COLD_LAUNCH_SETTLE_DELAY_MS = 6500;
const COLD_LAUNCH_FINAL_DELAY_MS = 10000;

const SIMPLE_OSC_COMMANDS = {
  device:        { addr: '/cadenza/device',        type: 'int' },
  golden:        { addr: '/cadenza/golden',        constVal: 1 },
  allMode:       { addr: '/cadenza/allMode',       constVal: 1 },
  play:          { addr: '/cadenza/play',          constVal: 1 },
  pause:         { addr: '/cadenza/pause',         constVal: 1 },
  restart:       { addr: '/cadenza/restart',       constVal: 1 },
  nextFragment:  { addr: '/cadenza/nextFragment',  type: 'str' },
  loopFragment:  { addr: '/cadenza/loopFragment',  type: 'str' },
  muteDevice:    { addr: '/cadenza/muteDevice',    type: 'int' },
  soloDevice:    { addr: '/cadenza/soloDevice',    type: 'int' },
  setTempo:      { addr: '/cadenza/tempo',         type: 'int' },
  setTempoLive:  { addr: '/cadenza/tempoLive',     type: 'float', quiet: true },
  setTempoScale: { addr: '/cadenza/tempoScale',    type: 'float' },
};

const PRESET_STEP_COMMANDS = {
  prevPresetCat: '/cadenza/prevPresetCat',
  prevPreset:    '/cadenza/prevPreset',
  nextPreset:    '/cadenza/nextPreset',
  nextPresetCat: '/cadenza/nextPresetCat',
};

const PARAM_ADDRS = {
  volume:    '/cadenza/volume',
  cutoff:    '/cadenza/cutoff',
  resonance: '/cadenza/resonance',
  pan:       '/cadenza/pan',
};

function createOscBridge({ chuckHost, chuckOscIn, guiOscIn, broadcast, loadPresetCatalog }) {
  const chuckClient = new Client(chuckHost, chuckOscIn);
  const oscServer = new OscServer(guiOscIn, '0.0.0.0', () => {
    console.log(`OSC listening on port ${guiOscIn} (← ChucK)`);
  });

  const shared = {
    lastState: null,
    lastGraph: null,
    graphBuf: [],
    currentChuckProc: null,
    lastLoadedSong: null,
    lastBroadcastSong: null,
    lastPatchSetInfo: null,
    lastSequencesInfo: null,
    lastSyncedSynthSig: '',
    lastAuUiEdits: {},
    lastSynthReadiness: { ready: true, reason: '', pending: [], settling: [] },
    lastMidiKeyboards: [],
  };

  const AUTO_RESYNC_COOLDOWN_MS = 15000;
  const AUTO_RESTART_COOLDOWN_MS = 5000;
  let lastAuEditRevision = -1;
  let lastAuHostPid = 0;
  let lastAutoResyncAt = 0;
  let lastAutoRestartAt = 0;
  let auHostWasDown = false;
  let lastAuLoadedCount = 0;
  let lastAutoResyncMissingSig = '';
  let autoResyncAttempts = 0;
  const clearedAuSynths = new Set();
  const pendingSynthPreset = new Map();
  const latestDevGen = new Map();
  let synthPresetSeq = 0;
  let sawPlayingInRecording = false;
  let songEndedFallbackTimer = null;

  const recorderBridge = createRecorderBridge({
    broadcast,
    sendPlay: () => {
      sawPlayingInRecording = false;
      if (songEndedFallbackTimer) {
        clearTimeout(songEndedFallbackTimer);
        songEndedFallbackTimer = null;
      }
      if (shared.lastSynthReadiness && !shared.lastSynthReadiness.ready) {
        console.log('→ Blocked recorder /cadenza/play (synths not ready)');
        return;
      }
      console.log('→ ChucK: /cadenza/play 1 (recorder)');
      chuckClient.send('/cadenza/play', 1);
    },
    sendPause: () => {
      console.log('→ ChucK: /cadenza/pause 1 (recorder)');
      chuckClient.send('/cadenza/pause', 1);
    },
    sendRestart: () => {
      console.log('→ ChucK: /cadenza/restart 1 (recorder)');
      chuckClient.send('/cadenza/restart', 1);
    },
  });

  function clearPendingSynthPreset(devIdx) {
    const idxNum = parseInt(devIdx, 10);
    latestDevGen.set(idxNum, ++synthPresetSeq);
    const pending = pendingSynthPreset.get(idxNum);
    if (pending) {
      clearTimeout(pending.timer);
      pendingSynthPreset.delete(idxNum);
    }
  }

  function clearAllPendingSynthPresets() {
    for (const pending of pendingSynthPreset.values()) {
      clearTimeout(pending.timer);
    }
    pendingSynthPreset.clear();
  }

  function finishPendingSynthPreset(entry) {
    if (!entry) return;
    clearTimeout(entry.timer);
    const cur = pendingSynthPreset.get(entry.devIdx);
    if (cur && cur.gen === entry.gen) {
      pendingSynthPreset.delete(entry.devIdx);
    }
    if (latestDevGen.get(entry.devIdx) !== entry.gen) return;
    shared.lastSyncedSynthSig = '';
    if (!entry.presetName) {
      if (shared.lastState && Array.isArray(shared.lastState.devices)) {
        syncVirtualSynths(shared.lastState.devices, shared.lastState);
      }
      return;
    }
    const clearPromise = entry.synthName ? clearAuEdits(entry.synthName) : Promise.resolve();
    clearPromise.finally(() => {
      if (latestDevGen.get(entry.devIdx) !== entry.gen) return;
      console.log(`→ ChucK: /cadenza/setPreset dev=${entry.devIdx} preset="${entry.presetName}"`);
      chuckClient.send('/cadenza/setPreset', entry.devIdx, String(entry.presetName));
    });
  }

  function normalizeAuSynthKey(name) {
    return String(name || '')
      .toLowerCase()
      .replace(/arturia:/g, '')
      .replace(/[\s\-_]+/g, '');
  }

  function getExpectedArturiaKeys(devices) {
    if (!Array.isArray(devices) || devices.length === 0) return [];
    const catalog = loadPresetCatalog();
    const synthMeta = (catalog && catalog.synthMeta) || {};
    const keys = [];
    const seen = new Set();
    for (const dev of devices) {
      if (!dev || !dev.uiName) continue;
      const meta = synthMeta[dev.uiName];
      if (!meta || !meta.appName) continue;
      const key = normalizeAuSynthKey(meta.appName || dev.uiName);
      if (key && !seen.has(key)) {
        seen.add(key);
        keys.push(key);
      }
    }
    return keys;
  }

  function broadcastSynthReadiness(next) {
    const normalized = {
      ready: Boolean(next && next.ready),
      reason: String((next && next.reason) || ''),
      pending: Array.isArray(next && next.pending) ? next.pending : [],
      settling: Array.isArray(next && next.settling) ? next.settling : [],
    };
    if (JSON.stringify(normalized) === JSON.stringify(shared.lastSynthReadiness)) {
      return;
    }
    shared.lastSynthReadiness = normalized;
    broadcast({ type: 'synthReadiness', data: normalized });
  }

  function getActivePatchSetName(stateOverride = null) {
    const st = stateOverride || shared.lastState;
    return (st && st.patchSetName)
      || (shared.lastPatchSetInfo && shared.lastPatchSetInfo.defaultPatchSet)
      || 'Default';
  }

  function findAuEntryForDevice(auData, dev) {
    if (!auData || !dev) return null;
    if (clearedAuSynths.has(dev.uiName)) return null;
    const ch0 = Math.max(0, Math.min(15, (parseInt(dev.channel, 10) || 1) - 1));
    const key = `${dev.uiName}-${ch0}`;
    const entry = (auData.byDeviceKey && auData.byDeviceKey[key])
      || (auData.byUiName && auData.byUiName[dev.uiName])
      || null;
    if (!entry) return null;
    if (dev.patchName && entry.patchName && dev.patchName !== entry.patchName) {
      return null;
    }
    return entry;
  }

  function clearAuEdits(uiName = '') {
    const reqPromise = auHost.httpRequest('POST', '/clear-edits', { uiName }, 1000).catch(() => {});
    if (!uiName) {
      clearedAuSynths.clear();
      shared.lastAuUiEdits = {};
    } else {
      clearedAuSynths.add(uiName);
      if (shared.lastAuUiEdits && shared.lastAuUiEdits[uiName]) {
        const next = { ...shared.lastAuUiEdits };
        delete next[uiName];
        shared.lastAuUiEdits = next;
      }
    }
    broadcast({ type: 'auUiEdits', data: shared.lastAuUiEdits });
    return reqPromise;
  }

  async function pollAuHostStatus() {
    if (process.platform === 'darwin') {
      try {
        const res = await auHost.httpRequest('GET', '/status', null, 1500);
        const st = res && res.data;
        if (st && st.ok) {
          const loadedList = Array.isArray(st.loadedSynths) ? st.loadedSynths : [];
          const loadedSet = new Set(loadedList);
          const currentPid = typeof st.pid === 'number' ? st.pid : 0;
          const pidChanged = currentPid > 0 && lastAuHostPid > 0 && currentPid !== lastAuHostPid;
          if (currentPid > 0) {
            lastAuHostPid = currentPid;
          }
          const stateDevices = (shared.lastState && Array.isArray(shared.lastState.devices))
            ? shared.lastState.devices
            : [];
          const expectedKeys = getExpectedArturiaKeys(stateDevices);
          const failedSet = new Set(Array.isArray(st.failedSynths) ? st.failedSynths : []);
          const missingUnfailed = expectedKeys.filter(k => !loadedSet.has(k) && !failedSet.has(k));
          const settlingList = Array.isArray(st.settlingSynths)
            ? st.settlingSynths.filter(k => expectedKeys.includes(k))
            : [];

          if (expectedKeys.length === 0) {
            broadcastSynthReadiness({ ready: true, reason: '', pending: [], settling: [] });
          } else {
            const isReady = !st.isLoading && missingUnfailed.length === 0 && settlingList.length === 0;
            let reason = '';
            if (!isReady) {
              if (st.isLoading || missingUnfailed.length > 0) {
                reason = `Loading synths (${expectedKeys.length - missingUnfailed.length}/${expectedKeys.length})…`;
              } else {
                reason = 'Settling…';
              }
            }
            broadcastSynthReadiness({
              ready: isReady,
              reason,
              pending: missingUnfailed,
              settling: settlingList,
            });
          }

          if (st.isLoading) {
            auHostWasDown = false;
            lastAutoRestartAt = 0;
            lastAuLoadedCount = loadedList.length;
          } else {
            const restartedCold = auHostWasDown || pidChanged || (lastAuLoadedCount > 0 && loadedList.length === 0);
            const missingKeys = expectedKeys.filter(k => !loadedSet.has(k));

            if (missingKeys.length === 0) {
              auHostWasDown = false;
              lastAutoRestartAt = 0;
              autoResyncAttempts = 0;
              lastAutoResyncMissingSig = '';
            } else {
              const missingSig = missingKeys.slice().sort().join(',');
              if (restartedCold || loadedList.length > lastAuLoadedCount || missingSig !== lastAutoResyncMissingSig) {
                autoResyncAttempts = 0;
              }
              lastAutoResyncMissingSig = missingSig;

              const now = Date.now();
              const cooldownElapsed = (now - lastAutoResyncAt) >= AUTO_RESYNC_COOLDOWN_MS;
              if ((restartedCold || cooldownElapsed) && autoResyncAttempts < 2) {
                auHostWasDown = false;
                autoResyncAttempts += 1;
                lastAutoResyncAt = now;
                console.log(`→ AU Host missing ${missingKeys.length} synth(s) (${missingKeys.join(', ')}); auto re-syncing...`);
                syncVirtualSynths(stateDevices, shared.lastState);
              }
            }
            lastAuLoadedCount = loadedList.length;
          }
        }
        if (st && st.ok && typeof st.editRevision === 'number' && st.editRevision !== lastAuEditRevision) {
          lastAuEditRevision = st.editRevision;
          const synths = st.synths || {};
          shared.lastAuUiEdits = synths;

          const devices = (shared.lastState && Array.isArray(shared.lastState.devices))
            ? shared.lastState.devices
            : [];
          for (const [uiName, info] of Object.entries(synths)) {
            if (!info) continue;
            const matching = devices.filter(d => d && d.uiName === uiName);
            let clearControllers = false;
            let clearPresetChanged = false;

            if (info.controllers && Object.keys(info.controllers).length > 0) {
              for (const dev of matching) {
                const idx = parseInt(dev.index, 10);
                if (info.controllers.volume != null) {
                  chuckClient.send('/cadenza/volume', idx, parseInt(info.controllers.volume, 10));
                }
                if (info.controllers.cutoff != null) {
                  chuckClient.send('/cadenza/cutoff', idx, parseInt(info.controllers.cutoff, 10));
                }
                if (info.controllers.resonance != null) {
                  chuckClient.send('/cadenza/resonance', idx, parseInt(info.controllers.resonance, 10));
                }
              }
              clearControllers = true;
            }

            if (info.presetChangedInUi && info.presetName) {
              clearedAuSynths.add(uiName);
              for (const dev of matching) {
                chuckClient.send('/cadenza/setPreset', parseInt(dev.index, 10), String(info.presetName));
              }
              clearPresetChanged = true;
            }

            if (clearControllers || clearPresetChanged) {
              auHost.httpRequest('POST', '/ack-controllers', {
                uiName,
                clearControllers,
                clearPresetChanged,
              }, 800).catch(() => {});
            }
          }

          broadcast({ type: 'auUiEdits', data: synths });
        }
      } catch (err) {
        // Distinguish between slow AU instantiation timeout and unreachable/dead AU Host
        const code = err && err.code;
        const isUnreachable = code === 'ECONNREFUSED' || code === 'ECONNRESET' || code === 'EPIPE';
        const stateDevices = (shared.lastState && Array.isArray(shared.lastState.devices))
          ? shared.lastState.devices
          : [];
        const expectedKeys = getExpectedArturiaKeys(stateDevices);
        if (expectedKeys.length > 0) {
          broadcastSynthReadiness({
            ready: false,
            reason: isUnreachable ? 'Starting AU Host…' : 'Loading synths…',
            pending: expectedKeys,
            settling: [],
          });
        }
        if (isUnreachable) {
          auHostWasDown = true;
          lastAuHostPid = 0;
          lastAuEditRevision = -1;
          lastAuLoadedCount = 0;
          const now = Date.now();
          if (expectedKeys.length > 0 && (now - lastAutoRestartAt) >= AUTO_RESTART_COOLDOWN_MS) {
            lastAutoRestartAt = now;
            console.log(`→ AU Host unreachable with ${expectedKeys.length} active Arturia synth(s); restarting & re-syncing...`);
            syncVirtualSynths(stateDevices, shared.lastState);
          }
        }
      }
    }
    setTimeout(pollAuHostStatus, 400);
  }
  setTimeout(pollAuHostStatus, 1000);

  const lastLaunchAttempt = new Map();
  const lastStopCheck = new Map();
  const knownRunningApps = new Set();
  const desiredRunning = new Map();

  function ensureStandaloneMidiPref(meta) {
    if (!meta || !meta.appName || !meta.deviceName) return;
    const prefPath = path.join(ARTURIA_LIB_ROOT, meta.appName, 'tmp', 'standalone.pref');
    try {
      if (!fs.existsSync(prefPath)) return;
      const xml = fs.readFileSync(prefPath, 'utf8');
      const escapeXmlAttr = (val) => String(val)
        .replace(/&/g, '&amp;')
        .replace(/"/g, '&quot;')
        .replace(/</g, '&lt;')
        .replace(/>/g, '&gt;');
      const setPropValue = (doc, name, val) => {
        const safeVal = escapeXmlAttr(val);
        const re = new RegExp(`(<VALUE\\s+name="${name}"\\s+val=")[^"]*("\\s*/>)`);
        if (re.test(doc)) {
          return doc.replace(re, `$1${safeVal}$2`);
        }
        if (doc.includes('</PROPERTIES>')) {
          return doc.replace('</PROPERTIES>', `  <VALUE name="${name}" val="${safeVal}"/>\n</PROPERTIES>`);
        }
        return doc;
      };
      const preferredOut = localPrefs.getPreferredAudioOutput().name || 'USB Audio CODEC';
      let updated = xml.replace(/^[ \t]*<VALUE\s+name="MidiDevice_\d+"\s+[^>]*\/>\r?\n?/gm, '');
      updated = setPropValue(updated, 'AudioDeviceOutputType', 'CoreAudio');
      updated = setPropValue(updated, 'AudioDeviceOutputName', preferredOut);
      if (!/<VALUE\s+name="AudioDeviceOutputSampleRate"\s+/.test(updated)) {
        updated = setPropValue(updated, 'AudioDeviceOutputSampleRate', '44100');
      }
      if (!/<VALUE\s+name="AudioDeviceOutputBufferSize"\s+/.test(updated)) {
        updated = setPropValue(updated, 'AudioDeviceOutputBufferSize', '512');
      }
      updated = setPropValue(updated, 'MidiDevice_1', meta.deviceName);
      if (updated !== xml) {
        fs.writeFileSync(prefPath, updated, 'utf8');
      }
    } catch (err) {
      console.warn(`→ OS: could not update ${prefPath}:`, err.message);
    }
  }

  function ensureStandalonePluginPref(meta) {
    if (!meta || !meta.appName) return;
    const prefPath = path.join(ARTURIA_LIB_ROOT, meta.appName, 'tmp', 'plugin.pref.xml');
    try {
      if (!fs.existsSync(prefPath)) return;
      const xml = fs.readFileSync(prefPath, 'utf8');
      let updated = xml;
      const multicoreRe = /(<param\s+name="Multi[- ]?Core\d*"\s+value=")([^"]*)("\s*\/>)/gi;
      if (multicoreRe.test(updated)) {
        updated = updated.replace(multicoreRe, '$10.000000$3');
      } else if (meta.appName.startsWith('Augmented ') && updated.includes('</rootnode>')) {
        updated = updated.replace('</rootnode>', '\t<param name="Multicore" value="0.000000"/>\n</rootnode>');
      }
      // Force Fader Mode = Jump (0.000000) instead of Scale (1.000000) / Pick-Up (0.500000)
      // so incoming volume/CC messages from Cadenza jump directly to the exact target value.
      const takeoverRe = /(<param\s+name="MIDITakeOverMode"\s+value=")([^"]*)("\s*\/>)/g;
      if (takeoverRe.test(updated)) {
        updated = updated.replace(takeoverRe, '$10.000000$3');
      } else if (updated.includes('</rootnode>')) {
        updated = updated.replace('</rootnode>', '\t<param name="MIDITakeOverMode" value="0.000000"/>\n</rootnode>');
      }
      if (updated !== xml) {
        fs.writeFileSync(prefPath, updated, 'utf8');
      }
    } catch (err) {
      console.warn(`→ OS: could not update ${prefPath}:`, err.message);
    }
  }

  function ensureVirtualSynthRunning(uiName, { foreground = false } = {}) {
    if (!uiName || process.platform !== 'darwin') return;
    const catalog = loadPresetCatalog();
    const meta = catalog && catalog.synthMeta && catalog.synthMeta[uiName];
    if (!meta || !meta.appName) return;

    const appName = meta.appName;
    const appPath = path.join(ARTURIA_APPS_DIR, `${appName}.app`);
    if (!fs.existsSync(appPath)) return;

    desiredRunning.set(appName, true);
    const now = Date.now();
    if (!foreground && now - (lastLaunchAttempt.get(appName) || 0) < LAUNCH_COOLDOWN_MS) {
      return;
    }
    lastLaunchAttempt.set(appName, now);

    execFile('pgrep', ['-x', appName], (err) => {
      if (!err) {
        knownRunningApps.add(appName);
        if (!foreground) return;
      }
      if (!foreground && desiredRunning.get(appName) !== true) {
        return;
      }
      if (err) {
        ensureStandaloneMidiPref(meta);
        ensureStandalonePluginPref(meta);
      }
      const args = foreground ? ['-a', appPath] : ['-g', '-a', appPath];
      execFile('open', args, (openErr) => {
        if (openErr) {
          console.error(`→ OS: failed to launch ${appPath}:`, openErr.message);
          return;
        }
        knownRunningApps.add(appName);
        lastStopCheck.delete(appName);
        console.log(`→ OS: launched ${appName} (${foreground ? 'foreground' : 'background'})`);
        if (err) {
          const syncLaunchedDevices = ({ allowPresetReload }) => {
            if (desiredRunning.get(appName) !== true) return;
            const devices = shared.lastState && Array.isArray(shared.lastState.devices)
              ? shared.lastState.devices
              : [];
            for (const dev of devices) {
              if (dev && dev.uiName === uiName) {
                if (allowPresetReload && dev.patchName) {
                  // setPreset in ChucK applies the preset, sends volume immediately,
                  // and schedules post-preset delayed volume re-syncs.
                  chuckClient.send('/cadenza/setPreset', parseInt(dev.index, 10), String(dev.patchName));
                } else if (dev.volume != null && dev.volume >= 0) {
                  chuckClient.send('/cadenza/volume', parseInt(dev.index, 10), parseInt(dev.volume, 10));
                }
              }
            }
          };
          setTimeout(() => syncLaunchedDevices({ allowPresetReload: true }), COLD_LAUNCH_SYNC_DELAY_MS);
          setTimeout(() => {
            const isPaused = Boolean(shared.lastState && shared.lastState.isPaused);
            syncLaunchedDevices({ allowPresetReload: isPaused });
          }, COLD_LAUNCH_SETTLE_DELAY_MS);
          setTimeout(() => {
            syncLaunchedDevices({ allowPresetReload: false });
          }, COLD_LAUNCH_FINAL_DELAY_MS);
        }
      });
    });
  }

  function stopVirtualSynthIfRunning(appName) {
    if (!appName || process.platform !== 'darwin') return;
    desiredRunning.set(appName, false);
    lastLaunchAttempt.delete(appName);

    const now = Date.now();
    if (!knownRunningApps.has(appName) && now - (lastStopCheck.get(appName) || 0) < STOP_CHECK_COOLDOWN_MS) {
      return;
    }
    lastStopCheck.set(appName, now);

    execFile('pgrep', ['-x', appName], (err) => {
      if (err) {
        knownRunningApps.delete(appName);
        return;
      }
      if (desiredRunning.get(appName) !== false) {
        return;
      }
      execFile('pkill', ['-x', appName], (killErr) => {
        knownRunningApps.delete(appName);
        if (!killErr) {
          console.log(`→ OS: stopped ${appName} (unused)`);
        }
      });
    });
  }

  function syncVirtualSynths(devices, stateOverride = null) {
    if (process.platform !== 'darwin' || !Array.isArray(devices)) return;
    const catalog = loadPresetCatalog();
    const synthMeta = (catalog && catalog.synthMeta) || {};
    const activeArturiaList = [];
    const seenApps = new Set();
    const st = stateOverride || shared.lastState;
    const songName = patchSets.getActiveSongName(null, st, shared.lastLoadedSong);
    const patchSetName = getActivePatchSetName(st);
    const auData = (songName && patchSetName)
      ? patchSets.readPatchSetAuData(songName, patchSetName)
      : { byDeviceKey: {}, byUiName: {} };

    for (const dev of devices) {
      if (!dev || !dev.uiName) continue;
      const meta = synthMeta[dev.uiName];
      if (meta && meta.appName && !seenApps.has(meta.appName)) {
        seenApps.add(meta.appName);
        const auEntry = findAuEntryForDevice(auData, dev);
        activeArturiaList.push({
          uiName: dev.uiName,
          appName: meta.appName,
          deviceName: meta.deviceName || '',
          patchName: dev.patchName || '',
          bank: dev.bank != null ? dev.bank : -1,
          program: dev.program != null ? dev.program : -1,
          volume: dev.volume != null ? dev.volume : -1,
          volumeCc: meta.volumeCc != null ? meta.volumeCc : 7,
          cutoff: dev.filterCutoff != null ? dev.filterCutoff : -1,
          resonance: dev.filterResonance != null ? dev.filterResonance : -1,
          auParams: (auEntry && auEntry.auParams) || {},
          auState: (auEntry && auEntry.auState) || [],
        });
      }
    }

    // Stop any standalone Arturia .app processes so au-host is the single audio engine
    const handledApps = new Set();
    for (const meta of Object.values(synthMeta)) {
      if (!meta || !meta.appName || handledApps.has(meta.appName)) continue;
      handledApps.add(meta.appName);
      stopVirtualSynthIfRunning(meta.appName);
    }

    const expectedKeys = getExpectedArturiaKeys(devices);
    if (expectedKeys.length === 0) {
      broadcastSynthReadiness({ ready: true, reason: '', pending: [], settling: [] });
    } else {
      broadcastSynthReadiness({ ready: false, reason: 'Loading synths…', pending: expectedKeys, settling: [] });
    }

    lastAutoResyncAt = Date.now();
    auHost.ensureAuHostRunning().then((ok) => {
      if (!ok) return;
      return auHost.httpRequest('POST', '/sync', { devices: activeArturiaList }, 5000);
    }).catch(() => {});
  }

  oscServer.on('message', (msg) => {
    const address = msg[0];
    if (address === '/cadenza/state') {
      const jsonStr = msg[1];
      try {
        const state = JSON.parse(jsonStr);
        shared.lastState = state;
        if (pendingSynthPreset.size > 0 && Array.isArray(state.devices)) {
          for (const [idxNum, entry] of [...pendingSynthPreset.entries()]) {
            const dev = state.devices.find(d => d && parseInt(d.index, 10) === idxNum);
            if (!dev) continue;
            if (entry.step === 'awaitSynth' && dev.uiName === entry.synthName) {
              clearTimeout(entry.timer);
              if (entry.channel != null && parseInt(dev.channel, 10) !== entry.channel) {
                entry.step = 'awaitChannel';
                entry.timer = setTimeout(() => finishPendingSynthPreset(entry), 400);
                console.log(`→ ChucK: /cadenza/setChannel dev=${idxNum} channel=${entry.channel}`);
                chuckClient.send('/cadenza/setChannel', idxNum, entry.channel);
              } else {
                finishPendingSynthPreset(entry);
              }
            } else if (
              entry.step === 'awaitChannel' &&
              dev.uiName === entry.synthName &&
              parseInt(dev.channel, 10) === entry.channel
            ) {
              finishPendingSynthPreset(entry);
            }
          }
        }
        const synthSig = [
          state.songName || '',
          state.patchSetName || '',
          ...(Array.isArray(state.devices)
            ? state.devices.map(d => d ? `${d.uiName || ''}:${d.bank}:${d.program}:${d.patchName || ''}` : '')
            : []),
        ].join('|');
        if (pendingSynthPreset.size === 0 && synthSig !== shared.lastSyncedSynthSig) {
          shared.lastSyncedSynthSig = synthSig;
          autoResyncAttempts = 0;
          lastAutoResyncMissingSig = '';
          syncVirtualSynths(state.devices, state);
        }
        if (state.songName) {
          if (shared.lastBroadcastSong !== state.songName) {
            shared.lastBroadcastSong = state.songName;
            shared.lastPatchSetInfo = patchSets.ensurePatchSetsDir(state.songName);
            broadcast({ type: 'patchSets', data: shared.lastPatchSetInfo });
            shared.lastSequencesInfo = sequences.getSequencesInfo(state.songName);
            broadcast({ type: 'sequences', data: shared.lastSequencesInfo });
          } else {
            if ((!state.patchSetName || !state.defaultPatchSetName) && !shared.lastPatchSetInfo) {
              shared.lastPatchSetInfo = patchSets.ensurePatchSetsDir(state.songName);
            }
            if ((!state.sequenceName || !state.defaultSequenceName) && !shared.lastSequencesInfo) {
              shared.lastSequencesInfo = sequences.getSequencesInfo(state.songName);
            }
          }
          if (shared.lastPatchSetInfo) {
            if (!state.patchSetName) state.patchSetName = shared.lastPatchSetInfo.defaultPatchSet;
            if (!state.defaultPatchSetName) state.defaultPatchSetName = shared.lastPatchSetInfo.defaultPatchSet;
          }
          if (shared.lastSequencesInfo) {
            if (!state.sequenceName) state.sequenceName = shared.lastSequencesInfo.defaultSequence;
            if (!state.defaultSequenceName) state.defaultSequenceName = shared.lastSequencesInfo.defaultSequence;
          }
        }
        broadcast({ type: 'state', data: state });
        const recPhase = recorderBridge.getStatus().phase;
        if (recPhase === 'recording') {
          if (state && !state.isPaused) {
            sawPlayingInRecording = true;
            if (songEndedFallbackTimer) {
              clearTimeout(songEndedFallbackTimer);
              songEndedFallbackTimer = null;
            }
          } else if (sawPlayingInRecording && state && state.isPaused && !songEndedFallbackTimer) {
            // Fallback for older running ChucK processes without /cadenza/songEnded
            songEndedFallbackTimer = setTimeout(() => {
              songEndedFallbackTimer = null;
              if (recorderBridge.getStatus().phase === 'recording') {
                recorderBridge.onSongEnded();
              }
            }, 150);
          }
        } else if (songEndedFallbackTimer) {
          clearTimeout(songEndedFallbackTimer);
          songEndedFallbackTimer = null;
        }
      } catch (e) {
        console.error('OSC: Failed to parse state JSON:', e.message);
        console.error('Raw:', jsonStr);
      }
    } else if (address === '/cadenza/activateSynth') {
      if (msg[1]) auHost.ensureAuHostRunning().catch(() => {});
    } else if (address === '/cadenza/beat') {
      const bar = Number(msg[1]);
      const beatInBar = Number(msg[2]);
      const totalBeat = msg.length >= 4 ? Number(msg[3]) : (bar * 4 + beatInBar);
      const bpm = msg.length >= 5 ? Number(msg[4]) : null;
      broadcast({ type: 'beat', bar, beatInBar, totalBeat, bpm });
    } else if (address === '/cadenza/tempoUpdate') {
      const effectiveBpm = Number(msg[1]);
      const baseBpm = msg.length >= 3 ? Number(msg[2]) : null;
      const tempoScale = msg.length >= 4 ? Number(msg[3]) : null;
      if (shared.lastState && Number.isFinite(effectiveBpm)) {
        shared.lastState.effectiveBpm = effectiveBpm;
        if (Number.isFinite(baseBpm)) shared.lastState.bpm = baseBpm;
        if (Number.isFinite(tempoScale)) shared.lastState.tempoScale = tempoScale;
      }
      broadcast({ type: 'tempoUpdate', effectiveBpm, baseBpm, tempoScale });
    } else if (address === '/cadenza/songEnded') {
      if (songEndedFallbackTimer) {
        clearTimeout(songEndedFallbackTimer);
        songEndedFallbackTimer = null;
      }
      sawPlayingInRecording = false;
      recorderBridge.onSongEnded();
    } else if (address === '/cadenza/noteOn') {
      const rawBeat = msg.length >= 5 ? Number(msg[4]) : null;
      const beat = (rawBeat !== null && Number.isFinite(rawBeat) && rawBeat >= 0) ? rawBeat : null;
      const rawDurBeats = msg.length >= 6 ? Number(msg[5]) : null;
      const durBeats = (rawDurBeats !== null && Number.isFinite(rawDurBeats) && rawDurBeats > 0) ? rawDurBeats : null;
      broadcast({ type: 'noteOn', dev: msg[1], note: msg[2], vel: msg[3], beat, durBeats });
    } else if (address === '/cadenza/noteOff') {
      const rawBeat = msg.length >= 4 ? Number(msg[3]) : null;
      const beat = (rawBeat !== null && Number.isFinite(rawBeat) && rawBeat >= 0) ? rawBeat : null;
      broadcast({ type: 'noteOff', dev: msg[1], note: msg[2], beat });
    } else if (address === '/cadenza/allNotesOff') {
      broadcast({ type: 'allNotesOff', dev: msg[1] });
    } else if (address === '/cadenza/transition') {
      broadcast({ type: 'transition', from: msg[1], to: msg[2] });
    } else if (address === '/cadenza/graphNode') {
      const [, idx, total, json] = msg;
      if (idx === 0) shared.graphBuf = [];
      if (total === 0) {
        shared.lastGraph = [];
        shared.graphBuf = [];
        broadcast({ type: 'graph', fragments: shared.lastGraph });
      } else if (idx >= 0 && idx < total && json) {
        try {
          shared.graphBuf[idx] = JSON.parse(json);
        } catch (e) {
          console.error('OSC: bad graphNode JSON:', e.message);
        }
        if (idx === total - 1) {
          let complete = shared.graphBuf.length === total;
          for (let i = 0; complete && i < total; i++) {
            if (!shared.graphBuf[i]) complete = false;
          }
          if (complete) {
            shared.lastGraph = shared.graphBuf;
            shared.graphBuf = [];
            broadcast({ type: 'graph', fragments: shared.lastGraph });
          } else {
            console.warn('OSC: ignoring incomplete graphNode batch');
            shared.graphBuf = [];
          }
        }
      }
    }
  });

  async function fetchAudioOutputDevices({ startHost = true } = {}) {
    const pref = localPrefs.getPreferredAudioOutput();
    if (process.platform !== 'darwin') {
      return {
        ok: false,
        error: 'Audio output selection is only supported on macOS.',
        devices: [],
        currentDevice: '',
        preferredDevice: pref.name,
        preferredDeviceUid: pref.uid,
        hasSavedPreference: Boolean(pref.name),
      };
    }
    if (startHost) {
      const ok = await auHost.ensureAuHostRunning().catch(() => false);
      if (!ok) {
        return {
          ok: false,
          error: 'AU Host unavailable',
          devices: [],
          currentDevice: '',
          preferredDevice: pref.name,
          preferredDeviceUid: pref.uid,
          hasSavedPreference: Boolean(pref.name),
        };
      }
    }
    try {
      const res = await auHost.httpRequest('GET', '/audio-devices', null, startHost ? 3000 : 600);
      if (res && res.status === 200 && res.data && res.data.ok) {
        return res.data;
      }
    } catch (_) {
      // AU Host not running yet or busy
    }
    return {
      ok: !startHost,
      error: startHost ? 'Failed to query audio output devices' : null,
      devices: [],
      currentDevice: '',
      preferredDevice: pref.name,
      preferredDeviceUid: pref.uid,
      hasSavedPreference: Boolean(pref.name),
    };
  }

  function sendAudioOutputStatus(ws) {
    fetchAudioOutputDevices({ startHost: false }).then((data) => {
      if (!ws || ws.readyState !== 1) return;
      if ((data.devices && data.devices.length > 0) || data.preferredDevice) {
        ws.send(JSON.stringify({ type: 'audioOutputDevices', data }));
      }
    }).catch(() => {});
  }

  function sendMidiKeyboards(ws) {
    listMidiKeyboards(loadPresetCatalog()).then((data) => {
      shared.lastMidiKeyboards = Array.isArray(data) ? data : [];
      if (ws && ws.readyState === 1) {
        ws.send(JSON.stringify({ type: 'midiKeyboards', data: shared.lastMidiKeyboards }));
      }
    }).catch(() => {
      if (ws && ws.readyState === 1) {
        ws.send(JSON.stringify({ type: 'midiKeyboards', data: shared.lastMidiKeyboards || [] }));
      }
    });
  }

  function handleBrowserCommand(cmd, ws) {
    const simple = SIMPLE_OSC_COMMANDS[cmd.type];
    if (simple) {
      if (cmd.type === 'play' && shared.lastSynthReadiness && !shared.lastSynthReadiness.ready) {
        console.log('→ Blocked /cadenza/play (synths not ready)');
        return;
      }
      if (cmd.type === 'restart' && recorderBridge.getStatus().phase !== 'idle') {
        if (songEndedFallbackTimer) { clearTimeout(songEndedFallbackTimer); songEndedFallbackTimer = null; }
        sawPlayingInRecording = false;
        recorderBridge.stopRecording({ abort: true });
      }
      if (cmd.type === 'pause' && recorderBridge.getStatus().phase !== 'idle') {
        if (songEndedFallbackTimer) { clearTimeout(songEndedFallbackTimer); songEndedFallbackTimer = null; }
        sawPlayingInRecording = false;
        recorderBridge.stopRecording({ abort: false });
      }
      let arg = simple.constVal;
      if (simple.type === 'int') arg = parseInt(cmd.value, 10);
      else if (simple.type === 'float') arg = { type: 'float', value: Number(cmd.value) };
      else if (simple.type === 'str') arg = String(cmd.value || '');
      if (!simple.quiet) {
        const logVal = (arg && typeof arg === 'object') ? arg.value : arg;
        console.log(`→ ChucK: ${simple.addr} ${logVal}`);
      }
      chuckClient.send(simple.addr, arg);
      return;
    }

    const presetStepAddr = PRESET_STEP_COMMANDS[cmd.type];
    if (presetStepAddr) {
      const devices = (shared.lastState && Array.isArray(shared.lastState.devices)) ? shared.lastState.devices : [];
      const curDev = devices.find(d => d && d.active === 1) || devices[shared.lastState && shared.lastState.currentDeviceIndex];
      shared.lastSyncedSynthSig = '';
      const clearPromise = (curDev && curDev.uiName)
        ? clearAuEdits(curDev.uiName)
        : Promise.resolve();
      clearPromise.finally(() => {
        console.log(`→ ChucK: ${presetStepAddr} 1`);
        chuckClient.send(presetStepAddr, 1);
      });
      return;
    }

    switch (cmd.type) {
      case 'shutdown': {
        clearAllPendingSynthPresets();
        if (songEndedFallbackTimer) { clearTimeout(songEndedFallbackTimer); songEndedFallbackTimer = null; }
        sawPlayingInRecording = false;
        recorderBridge.stopRecording({ abort: true });
        console.log('→ ChucK: /cadenza/shutdown 1');
        chuckClient.send('/cadenza/shutdown', 1);
        shared.lastState = null;
        shared.lastGraph = null;
        shared.graphBuf = [];
        shared.lastSyncedSynthSig = '';
        shared.lastBroadcastSong = null;
        shared.lastLoadedSong = null;
        shared.lastPatchSetInfo = null;
        shared.lastSequencesInfo = null;
        shared.lastAuUiEdits = {};
        broadcastSynthReadiness({ ready: true, reason: '', pending: [], settling: [] });
        broadcast({ type: 'shutdown' });
        break;
      }
      case 'save': {
        console.log('→ ChucK: /cadenza/save 1');
        chuckClient.send('/cadenza/save', 1);
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        const patchSetName = getActivePatchSetName();
        auHost.httpRequest('POST', '/commit-save', {}, 4000)
          .then((res) => {
            const patchStates = (res && res.data && res.data.patchStates) || {};
            setTimeout(() => {
              if (songName && patchSetName) {
                patchSets.writePatchSetAuData(songName, patchSetName, patchStates);
              }
              clearedAuSynths.clear();
              shared.lastAuUiEdits = {};
              broadcast({ type: 'auUiEdits', data: {} });
            }, 120);
          })
          .catch(() => {
            clearedAuSynths.clear();
            shared.lastAuUiEdits = {};
            broadcast({ type: 'auUiEdits', data: {} });
          });
        break;
      }
      case 'getSongs': {
        const musicDir = path.join(__dirname, '..', '..', 'music');
        const songs = [];
        try {
          const scanDir = (dir) => {
            for (const file of fs.readdirSync(dir)) {
              const fullPath = path.join(dir, file);
              if (fs.statSync(fullPath).isDirectory()) {
                if (file.startsWith('.') || file.endsWith('.patch-sets') || file.endsWith('.sequences') || file === 'midi') {
                  continue;
                }
                scanDir(fullPath);
              } else if (file.endsWith('.ck')) {
                songs.push(path.relative(musicDir, fullPath).split(path.sep).join('/'));
              }
            }
          };
          scanDir(musicDir);
          songs.sort();
          ws.send(JSON.stringify({ type: 'songList', songs }));
        } catch (err) {
          console.error('Failed to scan songs:', err);
          ws.send(JSON.stringify({ type: 'songList', songs: [] }));
        }
        break;
      }
      case 'editSong': {
        if (shared.lastLoadedSong) {
          const songPath = path.join(__dirname, '..', '..', 'music', shared.lastLoadedSong);
          console.log(`→ OS: open ${songPath}`);
          exec(`open "${songPath}"`);
        } else {
          console.log('→ OS: open failed, no song loaded');
        }
        break;
      }
      case 'loadSong': {
        const musicDir = path.resolve(__dirname, '..', '..', 'music');
        const relInput = String(cmd.value || '').trim();
        const resolvedSongPath = path.resolve(musicDir, relInput);
        if (!relInput || !relInput.endsWith('.ck') || !resolvedSongPath.startsWith(musicDir + path.sep)) {
          console.warn(`→ ChucK: rejected invalid song path "${relInput}"`);
          break;
        }
        const relSongPath = path.relative(musicDir, resolvedSongPath);
        const relSongPosix = relSongPath.split(path.sep).join('/');

        clearAllPendingSynthPresets();
        if (songEndedFallbackTimer) { clearTimeout(songEndedFallbackTimer); songEndedFallbackTimer = null; }
        sawPlayingInRecording = false;
        recorderBridge.stopRecording({ abort: true });
        console.log(`→ ChucK: shutdown & load ${relSongPosix}`);
        shared.lastLoadedSong = relSongPosix;
        shared.lastBroadcastSong = null;
        shared.lastPatchSetInfo = null;
        clearAuEdits('');
        const info = patchSets.getPatchSetsInfo(relSongPosix);
        broadcast({ type: 'patchSets', data: info });
        const seqInfo = sequences.getSequencesInfo(relSongPosix);
        shared.lastSequencesInfo = seqInfo;
        broadcast({ type: 'sequences', data: seqInfo });

        const startNewProcess = () => {
          shared.lastState = null;
          shared.lastSyncedSynthSig = '';
          broadcastSynthReadiness({ ready: false, reason: 'Loading song…', pending: [], settling: [] });
          broadcast({ type: 'songLoading', songName: patchSets.normalizeSongName(relSongPosix) });
          const songPath = path.join('music', relSongPath);
          console.log(`Spawning: chuck --dac:6 --in:0 ${songPath}`);
          const proc = spawn('chuck', ['--dac:6', '--in:0', songPath], {
            cwd: path.join(__dirname, '..', '..'),
          });
          shared.currentChuckProc = proc;
          proc.stdout.on('data', data => process.stdout.write(`[ChucK] ${data}`));
          proc.stderr.on('data', data => process.stderr.write(`[ChucK ERR] ${data}`));
          proc.on('close', code => {
            console.log(`ChucK process exited with code ${code}`);
            if (shared.currentChuckProc === proc) shared.currentChuckProc = null;
          });
        };

        if (shared.currentChuckProc) {
          chuckClient.send('/cadenza/shutdown', 1);
          const forceKillTimeout = setTimeout(() => {
            if (shared.currentChuckProc) {
              console.log('ChucK did not exit after shutdown command. Force killing...');
              shared.currentChuckProc.kill('SIGKILL');
            }
          }, 500);
          shared.currentChuckProc.once('close', () => {
            clearTimeout(forceKillTimeout);
            startNewProcess();
          });
        } else {
          chuckClient.send('/cadenza/shutdown', 1);
          setTimeout(() => {
            exec('pkill -f "chuck .*music/"', () => setTimeout(startNewProcess, 200));
          }, 150);
        }
        break;
      }
      case 'getPresets':
        ws.send(JSON.stringify({ type: 'presets', data: loadPresetCatalog() }));
        break;
      case 'setPreset': {
        const { devIdx, presetName } = cmd.value || {};
        if (devIdx != null && presetName) {
          const idxNum = parseInt(devIdx, 10);
          clearPendingSynthPreset(idxNum);
          const devices = (shared.lastState && Array.isArray(shared.lastState.devices)) ? shared.lastState.devices : [];
          const targetDev = devices.find(d => d && parseInt(d.index, 10) === idxNum);
          shared.lastSyncedSynthSig = '';
          const clearPromise = (targetDev && targetDev.uiName)
            ? clearAuEdits(targetDev.uiName)
            : Promise.resolve();
          clearPromise.finally(() => {
            console.log(`→ ChucK: /cadenza/setPreset dev=${devIdx} preset="${presetName}"`);
            chuckClient.send('/cadenza/setPreset', idxNum, String(presetName));
          });
        }
        break;
      }
      case 'setSynth': {
        const { devIdx, synthName } = cmd.value || cmd || {};
        if (devIdx != null && synthName) {
          const targetIdx = parseInt(devIdx, 10);
          clearPendingSynthPreset(targetIdx);
          const nextUiName = String(synthName);
          console.log(`→ ChucK: /cadenza/setSynth dev=${targetIdx} synth="${nextUiName}"`);
          chuckClient.send('/cadenza/setSynth', targetIdx, nextUiName);
          if (shared.lastState && Array.isArray(shared.lastState.devices)) {
            const updatedDevices = shared.lastState.devices.map(d =>
              d && parseInt(d.index, 10) === targetIdx ? { ...d, uiName: nextUiName } : d
            );
            syncVirtualSynths(updatedDevices);
          } else {
            ensureVirtualSynthRunning(nextUiName);
          }
        }
        break;
      }
      case 'setSynthAndPreset': {
        const { devIdx, synthName, channel, presetName } = cmd.value || cmd || {};
        if (devIdx == null || !synthName) break;
        const idxNum = parseInt(devIdx, 10);
        const nextUiName = String(synthName);
        const nextCh = channel != null ? parseInt(channel, 10) : null;
        const nextPreset = presetName ? String(presetName) : '';

        clearPendingSynthPreset(idxNum);
        const gen = latestDevGen.get(idxNum);

        const devices = (shared.lastState && Array.isArray(shared.lastState.devices))
          ? shared.lastState.devices
          : [];
        const currentDev = devices.find(d => d && parseInt(d.index, 10) === idxNum);

        if (currentDev && currentDev.uiName && currentDev.uiName !== nextUiName) {
          clearAuEdits(currentDev.uiName);
        }

        if (!currentDev || currentDev.uiName !== nextUiName) {
          const entry = {
            gen,
            devIdx: idxNum,
            synthName: nextUiName,
            channel: nextCh,
            presetName: nextPreset,
            step: 'awaitSynth',
            timer: null,
          };
          entry.timer = setTimeout(() => {
            const cur = pendingSynthPreset.get(idxNum);
            if (!cur || cur.gen !== gen) return;
            if (cur.step === 'awaitSynth' && cur.channel != null) {
              cur.step = 'awaitChannel';
              console.log(`→ ChucK: /cadenza/setChannel dev=${idxNum} channel=${cur.channel} (fallback)`);
              chuckClient.send('/cadenza/setChannel', idxNum, cur.channel);
              cur.timer = setTimeout(() => finishPendingSynthPreset(cur), 400);
            } else {
              finishPendingSynthPreset(cur);
            }
          }, 600);
          pendingSynthPreset.set(idxNum, entry);
          console.log(`→ ChucK: /cadenza/setSynth dev=${idxNum} synth="${nextUiName}"`);
          chuckClient.send('/cadenza/setSynth', idxNum, nextUiName);
        } else if (nextCh != null && parseInt(currentDev.channel, 10) !== nextCh) {
          const entry = {
            gen,
            devIdx: idxNum,
            synthName: nextUiName,
            channel: nextCh,
            presetName: nextPreset,
            step: 'awaitChannel',
            timer: null,
          };
          entry.timer = setTimeout(() => finishPendingSynthPreset(entry), 400);
          pendingSynthPreset.set(idxNum, entry);
          console.log(`→ ChucK: /cadenza/setChannel dev=${idxNum} channel=${nextCh}`);
          chuckClient.send('/cadenza/setChannel', idxNum, nextCh);
        } else {
          shared.lastSyncedSynthSig = '';
          const clearPromise = nextUiName ? clearAuEdits(nextUiName) : Promise.resolve();
          clearPromise.finally(() => {
            if (latestDevGen.get(idxNum) !== gen) return;
            if (nextPreset) {
              console.log(`→ ChucK: /cadenza/setPreset dev=${idxNum} preset="${nextPreset}"`);
              chuckClient.send('/cadenza/setPreset', idxNum, nextPreset);
            }
          });
        }
        break;
      }
      case 'openSynthApp': {
        const { uiName } = cmd.value || cmd || {};
        if (uiName) {
          ensureVirtualSynthRunning(String(uiName), { foreground: true });
        }
        break;
      }
      case 'setChannel': {
        const { devIdx, channel } = cmd.value || cmd || {};
        if (devIdx != null && channel != null) {
          clearPendingSynthPreset(devIdx);
          console.log(`→ ChucK: /cadenza/setChannel dev=${devIdx} channel=${channel}`);
          chuckClient.send('/cadenza/setChannel', parseInt(devIdx, 10), parseInt(channel, 10));
        }
        break;
      }
      case 'getMidiKeyboards': {
        sendMidiKeyboards(ws);
        break;
      }
      case 'setKeyboard': {
        const { devIdx, keyboardName } = cmd.value || cmd || {};
        if (devIdx != null) {
          const idxNum = parseInt(devIdx, 10);
          const kbName = String(keyboardName || '');
          console.log(`→ ChucK: /cadenza/setKeyboard dev=${idxNum} keyboard="${kbName}"`);
          chuckClient.send('/cadenza/setKeyboard', idxNum, kbName);
        }
        break;
      }
      case 'getPatchSets': {
        const songName = patchSets.getActiveSongName(
          cmd.value && cmd.value.songName,
          shared.lastState,
          shared.lastLoadedSong
        );
        ws.send(JSON.stringify({ type: 'patchSets', data: patchSets.ensurePatchSetsDir(songName) }));
        break;
      }
      case 'selectPatchSet': {
        const { name } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (name && songName) {
          shared.lastSyncedSynthSig = '';
          broadcastSynthReadiness({ ready: false, reason: 'Loading patch set…', pending: [], settling: [] });
          clearAuEdits('').finally(() => {
            console.log(`→ ChucK: /cadenza/loadPatchSet "${name}"`);
            chuckClient.send('/cadenza/loadPatchSet', String(name));
            broadcast({ type: 'patchSets', data: patchSets.ensurePatchSetsDir(songName) });
          });
        }
        break;
      }
      case 'createPatchSet': {
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName) {
          auHost.httpRequest('POST', '/commit-save', {}, 4000)
            .then((res) => {
              const patchStates = (res && res.data && res.data.patchStates) || null;
              patchSets.createPatchSet(songName, shared.lastState, chuckClient, broadcast, patchStates);
              clearedAuSynths.clear();
              shared.lastAuUiEdits = {};
              broadcast({ type: 'auUiEdits', data: {} });
            })
            .catch(() => {
              patchSets.createPatchSet(songName, shared.lastState, chuckClient, broadcast, null);
              clearedAuSynths.clear();
              shared.lastAuUiEdits = {};
              broadcast({ type: 'auUiEdits', data: {} });
            });
        }
        break;
      }
      case 'renamePatchSet': {
        const { oldName, newName } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName && oldName && newName) {
          patchSets.renamePatchSet(songName, oldName, newName, shared.lastState, chuckClient, broadcast);
        }
        break;
      }
      case 'setDefaultPatchSet': {
        const { name } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName && name) {
          patchSets.setDefaultPatchSet(songName, name, shared.lastState, chuckClient, broadcast);
        }
        break;
      }
      case 'deletePatchSet': {
        const { name } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName && name) {
          patchSets.deletePatchSet(songName, name, shared.lastState, chuckClient, broadcast);
        }
        break;
      }
      case 'getSequences': {
        const songName = patchSets.getActiveSongName(
          cmd.value && cmd.value.songName,
          shared.lastState,
          shared.lastLoadedSong
        );
        const info = sequences.getSequencesInfo(songName);
        shared.lastSequencesInfo = info;
        ws.send(JSON.stringify({ type: 'sequences', data: info }));
        break;
      }
      case 'selectSequence': {
        const { name } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName) {
          sequences.selectSequence(songName, name, shared.lastState, chuckClient, broadcast);
          shared.lastSequencesInfo = sequences.getSequencesInfo(songName);
        }
        break;
      }
      case 'saveSequence': {
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        const result = sequences.saveSequence(songName, cmd.value || {}, shared.lastState, chuckClient, broadcast);
        if (result && result.ok) {
          shared.lastSequencesInfo = sequences.getSequencesInfo(songName);
        }
        if (ws && ws.readyState === 1) {
          ws.send(JSON.stringify({ type: 'sequenceSaveResult', data: result }));
        }
        break;
      }
      case 'renameSequence': {
        const { oldName, newName } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName && oldName && newName) {
          sequences.renameSequence(songName, oldName, newName, shared.lastState, chuckClient, broadcast);
          shared.lastSequencesInfo = sequences.getSequencesInfo(songName);
        }
        break;
      }
      case 'setDefaultSequence': {
        const { name } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName && name) {
          sequences.setDefaultSequence(songName, name, shared.lastState, chuckClient, broadcast);
          shared.lastSequencesInfo = sequences.getSequencesInfo(songName);
        }
        break;
      }
      case 'deleteSequence': {
        const { name } = cmd.value || cmd || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        if (songName && name) {
          sequences.deleteSequence(songName, name, shared.lastState, chuckClient, broadcast);
          shared.lastSequencesInfo = sequences.getSequencesInfo(songName);
        }
        break;
      }
      case 'setParam': {
        const { devIdx, param, value } = cmd.value || {};
        const addr = PARAM_ADDRS[param];
        if (addr) {
          console.log(`→ ChucK: ${addr} dev=${devIdx} val=${value}`);
          chuckClient.send(addr, parseInt(devIdx, 10), parseInt(value, 10));
        } else {
          console.warn('setParam: unknown param', param);
        }
        break;
      }
      case 'selectSynthUi': {
        const { uiName, appName, deviceName, patchName, bank, program, volume, volumeCc, cutoff, resonance } = cmd.value || {};
        const songName = patchSets.getActiveSongName(null, shared.lastState, shared.lastLoadedSong);
        const patchSetName = getActivePatchSetName();
        const auData = (songName && patchSetName)
          ? patchSets.readPatchSetAuData(songName, patchSetName)
          : { byDeviceKey: {}, byUiName: {} };
        const matchedDev = (shared.lastState && Array.isArray(shared.lastState.devices))
          ? shared.lastState.devices.find(d => d && d.uiName === uiName)
          : { uiName, channel: 1, patchName: patchName || '' };
        const auEntry = findAuEntryForDevice(auData, matchedDev || { uiName, channel: 1, patchName: patchName || '' });
        auHost.ensureAuHostRunning().then((ok) => {
          if (!ok) {
            ws.send(JSON.stringify({ type: 'synthUiStatus', data: { ok: false, error: 'AU Host unavailable' } }));
            return;
          }
          return auHost.httpRequest('POST', '/select', {
            uiName,
            appName,
            deviceName,
            patchName: patchName || (matchedDev && matchedDev.patchName) || '',
            bank,
            program,
            volume,
            volumeCc,
            cutoff,
            resonance,
            auParams: (auEntry && auEntry.auParams) || {},
            auState: (auEntry && auEntry.auState) || [],
          }, 10000)
            .then((res) => {
              ws.send(JSON.stringify({ type: 'synthUiStatus', data: res.data }));
            });
        }).catch((err) => {
          ws.send(JSON.stringify({ type: 'synthUiStatus', data: { ok: false, error: err.message } }));
        });
        break;
      }
      case 'synthUiMouse': {
        auHost.httpRequest('POST', '/mouse', cmd.value || {}, 500).catch(() => {});
        break;
      }
      case 'synthUiMidi': {
        auHost.httpRequest('POST', '/midi', cmd.value || {}, 1000)
          .then((res) => ws.send(JSON.stringify({ type: 'synthUiStatus', data: res.data })))
          .catch(() => {});
        break;
      }
      case 'synthUiPopout': {
        auHost.httpRequest('POST', '/popout', {}, 1000)
          .then((res) => ws.send(JSON.stringify({ type: 'synthUiStatus', data: res.data })))
          .catch(() => {});
        break;
      }
      case 'getAudioOutputDevices': {
        fetchAudioOutputDevices({ startHost: true }).then((data) => {
          if (ws && ws.readyState === 1) {
            ws.send(JSON.stringify({ type: 'audioOutputDevices', data }));
          }
        }).catch((err) => {
          if (ws && ws.readyState === 1) {
            const pref = localPrefs.getPreferredAudioOutput();
            ws.send(JSON.stringify({
              type: 'audioOutputDevices',
              data: {
                ok: false,
                error: err.message,
                devices: [],
                currentDevice: '',
                preferredDevice: pref.name,
                preferredDeviceUid: pref.uid,
                hasSavedPreference: Boolean(pref.name),
              },
            }));
          }
        });
        break;
      }
      case 'setAudioOutputDevice': {
        const { name, uid } = cmd.value || cmd || {};
        if (!name || typeof name !== 'string' || !name.trim()) break;
        const saved = localPrefs.setPreferredAudioOutput({ name, uid: uid || '' });
        if (process.platform !== 'darwin') {
          broadcast({
            type: 'audioOutputDevices',
            data: {
              ok: false,
              error: 'Audio output selection is only supported on macOS.',
              devices: [],
              currentDevice: '',
              preferredDevice: saved.name,
              preferredDeviceUid: saved.uid,
              hasSavedPreference: true,
            },
          });
          break;
        }
        auHost.ensureAuHostRunning().then((ok) => {
          if (!ok) {
            throw new Error('AU Host unavailable');
          }
          return auHost.httpRequest('POST', '/audio-device', {
            deviceName: saved.name,
            deviceUid: saved.uid,
          }, 4000);
        }).then((res) => {
          if (res && res.data) {
            broadcast({ type: 'audioOutputDevices', data: res.data });
          }
        }).catch((err) => {
          broadcast({
            type: 'audioOutputDevices',
            data: {
              ok: false,
              error: err.message,
              devices: [],
              currentDevice: '',
              preferredDevice: saved.name,
              preferredDeviceUid: saved.uid,
              hasSavedPreference: true,
            },
          });
        });
        break;
      }
      case 'startRecording': {
        const val = cmd.value || {};
        sawPlayingInRecording = false;
        if (songEndedFallbackTimer) { clearTimeout(songEndedFallbackTimer); songEndedFallbackTimer = null; }
        const st = shared.lastState || {};
        const songName = val.songName || st.songName || shared.lastLoadedSong || 'Cadenza Recording';
        const patchSetName = val.patchSetName != null ? val.patchSetName : (st.patchSetName || '');
        recorderBridge.startRecording({
          viewport: val.viewport || null,
          songName,
          patchSetName,
        }).catch((err) => {
          console.warn('→ Recorder start failed:', err.message);
        });
        break;
      }
      case 'stopRecording': {
        const abort = Boolean(cmd.value && cmd.value.abort);
        if (songEndedFallbackTimer) { clearTimeout(songEndedFallbackTimer); songEndedFallbackTimer = null; }
        sawPlayingInRecording = false;
        recorderBridge.stopRecording({ abort });
        break;
      }
      case 'revealRecording': {
        const filePath = (cmd.value && cmd.value.path) || (recorderBridge.getStatus().lastRecording && recorderBridge.getStatus().lastRecording.outputPath);
        recorderBridge.revealRecording(filePath);
        break;
      }
      case 'openRecording': {
        const filePath = (cmd.value && cmd.value.path) || (recorderBridge.getStatus().lastRecording && recorderBridge.getStatus().lastRecording.outputPath);
        recorderBridge.openRecording(filePath);
        break;
      }
      default:
        console.warn('WS: Unknown command type:', cmd.type);
    }
  }

  return {
    shared,
    handleBrowserCommand,
    sendAudioOutputStatus,
    sendMidiKeyboards,
    getRecordingStatus: () => recorderBridge.getStatus(),
    stopRecorderOnExit: () => recorderBridge.stopOnExit(),
  };
}

module.exports = { createOscBridge };
