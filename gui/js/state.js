import { PRESET_CATALOG } from './catalog-data.js';

export const MOOG_CATEGORIES = Array.isArray(PRESET_CATALOG.moogBanks)
  ? PRESET_CATALOG.moogBanks
  : [];

export const REGISTERED_SYNTHS = Array.isArray(PRESET_CATALOG.synths)
  ? PRESET_CATALOG.synths
  : ['V3', 'Hydrasynth', 'SH-4d', 'S-1', 'Moog', 'RD-6'];

export const state = {
  chuckState: null,
  ws: null,
  reconnect: null,
  songs: [],
  selectedSongIdx: -1,
  presetCatalog: Object.assign({ V3: [], Hydrasynth: [], 'SH-4d': [], Moog: [] }, PRESET_CATALOG),
  presetCatalogVersion: 0,
  presetModalState: null,
  universalPresetModalState: null,
  patchSetsState: { songName: '', patchSets: ['Default'], defaultPatchSet: 'Default' },
  activePatchSetName: 'Default',
  pendingDeletePatchSetName: null,
  pendingFocusNewPatchSet: false,
  sequencesState: { songName: '', sequences: [], defaultSequence: 'Random' },
  activeSequenceName: 'Random',
  pendingDeleteSequenceName: null,
  fragmentPicker: null,
  isSongReset: true,
  initialStateReceived: false,
  playFromResetTime: 0,
  currentSongName: null,
  isDragging: false,
  chuckGraph: [],
  lastTransition: null,
  baselineState: null,
  pendingSongLoad: false,
  songLoadingSpawned: false,
  pendingPatchSetLoad: null,
  patchSetLoadTimer: null,
  auUiEdits: {},
  synthReadiness: { ready: true, reason: '', pending: [], settling: [] },
  pendingPlayWhenReady: false,
  pendingRecordWhenReady: false,
  recordingStatus: { phase: 'idle' },
  frozenPostRollFragment: null,
  lastRecordResultPath: null,
  midiKeyboards: [],
  ignoreNotesUntil: 0,
  audioOutputState: {
    loading: false,
    error: null,
    devices: [],
    currentDevice: '',
    currentDeviceUid: '',
    preferredDevice: '',
    preferredDeviceUid: '',
    hasSavedPreference: false,
    selectedIdx: -1,
  },
};

const ui = {
  render: () => {},
  updateGraph: () => {},
  clearNotes: () => {},
  clearDrumCache: () => {},
  onNoteOn: () => {},
  onNoteOff: () => {},
  onAllNotesOff: () => {},
  onBeat: () => {},
  onTempoUpdate: () => {},
  flashTransition: () => {},
  renderSongList: () => {},
  renderPatchSetList: () => {},
  renderSequenceList: () => {},
  onSequenceSaveResult: () => {},
  closeSequenceEditor: () => {},
  renderDiffModal: () => {},
  syncTempoSlider: () => {},
  onSynthUiStatus: () => {},
  closeSynthUi: () => {},
  onAudioOutputDevices: () => {},
  onMidiKeyboards: () => {},
  syncPresetModalControls: () => {},
  syncUniversalPresetControls: () => {},
  openWaitingSynthsModal: () => {},
  updateWaitingSynthsModal: () => {},
  closeWaitingSynthsModal: () => {},
  openRecordLoopWarning: () => {},
  openRecordResult: () => {},
};

export function registerUiCallbacks(cbs) {
  Object.assign(ui, cbs);
}

export function esc(s) {
  if (s == null) return '';
  return String(s)
    .replace(/&/g, '&amp;').replace(/</g, '&lt;')
    .replace(/>/g, '&gt;').replace(/"/g, '&quot;');
}

export function normalizeMoogDevicePatchName(dev) {
  if (!dev || dev.uiName !== 'Moog') return;
  if (dev.bank != null && dev.program != null && dev.bank >= 0 && dev.bank < 16 && dev.program >= 0 && dev.program < 16) {
    dev.patchName = MOOG_CATEGORIES[dev.bank] + ': ' + (dev.program + 1);
  } else if (dev.patchName) {
    dev.patchName = String(dev.patchName).replace(/\s+Program:\s*/g, ': ');
  }
}

export function mergePresetCatalog(incoming) {
  if (!incoming || typeof incoming !== 'object') return;
  for (const [k, v] of Object.entries(incoming)) {
    if (Array.isArray(v)) {
      if (v.length > 0 || !Array.isArray(state.presetCatalog[k]) || state.presetCatalog[k].length === 0) {
        state.presetCatalog[k] = v;
      }
    } else if (v && typeof v === 'object') {
      state.presetCatalog[k] = Object.assign({}, state.presetCatalog[k] || {}, v);
    }
  }
  if (Array.isArray(state.presetCatalog.Moog)) {
    state.presetCatalog.Moog = state.presetCatalog.Moog.map(p => (
      p && p.name
        ? Object.assign({}, p, { name: String(p.name).replace(/\s+Program:\s*/g, ': ') })
        : p
    ));
  }
  state.presetCatalogVersion += 1;
}

export function send(type, value) {
  if (!state.ws || state.ws.readyState !== WebSocket.OPEN) return;
  state.ws.send(JSON.stringify({ type, value }));
}

export function syncSongInfo() {
  const s = state.chuckState;
  const songEl = document.getElementById('songNameDisplay');
  const fragEl = document.getElementById('fragmentNameDisplay');
  if (!s) {
    if (songEl) songEl.textContent = '—';
    if (fragEl) fragEl.textContent = '—';
    return;
  }
  if (songEl) {
    songEl.textContent = s.songName || '—';
    if (state.currentSongName !== s.songName) {
      if (state.currentSongName !== null) ui.clearNotes();
      state.currentSongName = s.songName;
    }
  }
  if (fragEl) {
    const recPhase = state.recordingStatus && state.recordingStatus.phase;
    if ((recPhase === 'postroll' || recPhase === 'finalizing') && state.frozenPostRollFragment) {
      fragEl.textContent = state.frozenPostRollFragment;
    } else {
      fragEl.textContent = state.isSongReset ? '—' : (s.fragmentName || '—');
    }
  }
}

const YAML_DEVICE_FIELDS = [
  { key: 'uiName', label: 'Synth', format: v => String(v) },
  { key: 'channel', label: 'Channel', format: v => String(v) },
  { key: 'patchName', label: 'Patch', format: v => String(v) },
  { key: 'volume', label: 'Volume', format: v => String(v) },
  { key: 'filterCutoff', label: 'Cutoff', format: v => String(v) },
  { key: 'filterResonance', label: 'Resonance', format: v => String(v) },
  { key: 'pan', label: 'Pan', format: v => String(v) },
  { key: 'muted', label: 'Mute', format: v => (v ? 'On' : 'Off') },
];

export function createYamlSnapshot(s) {
  if (!s || !Array.isArray(s.devices)) return null;
  return {
    songName: s.songName || '',
    patchSetName: s.patchSetName || '',
    bpm: s.bpm != null ? Math.round(Number(s.bpm)) : 120,
    devices: s.devices.map(d => {
      const copy = {
        index: d.index,
        uiName: d.uiName || '',
        channel: d.channel != null ? Number(d.channel) : 1,
        patchName: d.patchName != null ? String(d.patchName) : '',
        bank: d.bank,
        program: d.program,
        volume: d.volume != null ? Number(d.volume) : 0,
        filterCutoff: (d.filterCutoff == null || d.filterCutoff === -1) ? 64 : Number(d.filterCutoff),
        filterResonance: (d.filterResonance == null || d.filterResonance === -1) ? 64 : Number(d.filterResonance),
        pan: d.pan != null ? Number(d.pan) : 0,
        muted: d.muted ? 1 : 0,
      };
      normalizeMoogDevicePatchName(copy);
      return {
        index: copy.index,
        uiName: copy.uiName,
        channel: copy.channel,
        patchName: copy.patchName,
        volume: copy.volume,
        filterCutoff: copy.filterCutoff,
        filterResonance: copy.filterResonance,
        pan: copy.pan,
        muted: copy.muted,
      };
    }),
  };
}

export function computeYamlDiffs() {
  if (!state.baselineState || !state.chuckState) return [];
  const base = state.baselineState;
  const curr = createYamlSnapshot(state.chuckState);
  if (!curr) return [];

  const diffs = [];
  if (base.bpm !== curr.bpm) {
    diffs.push({
      devIndex: null,
      synthName: null,
      channel: null,
      field: 'Tempo',
      oldValue: String(base.bpm),
      newValue: String(curr.bpm),
    });
  }

  const baseByIndex = new Map(base.devices.map(d => [d.index, d]));
  for (const dev of curr.devices) {
    const baseDev = baseByIndex.get(dev.index);
    if (!baseDev) continue;
    for (const { key, label, format } of YAML_DEVICE_FIELDS) {
      if (baseDev[key] !== dev[key]) {
        diffs.push({
          devIndex: dev.index,
          synthName: dev.uiName,
          channel: dev.channel,
          field: label,
          oldValue: format(baseDev[key]),
          newValue: format(dev[key]),
        });
      }
    }
    const synthEdits = state.auUiEdits && state.auUiEdits[dev.uiName];
    if (synthEdits && Array.isArray(synthEdits.unsavedParams)) {
      for (const p of synthEdits.unsavedParams) {
        diffs.push({
          devIndex: dev.index,
          synthName: dev.uiName,
          channel: dev.channel,
          field: 'UI: ' + (p.name || p.key),
          oldValue: Number(p.oldValue).toFixed(3),
          newValue: Number(p.newValue).toFixed(3),
        });
      }
    }
  }
  return diffs;
}

export function resetYamlBaseline(s = state.chuckState) {
  state.baselineState = createYamlSnapshot(s);
  state.auUiEdits = {};
  syncPatchSetButton();
}

export function beginPatchSetLoad(targetName = null) {
  cancelPendingPlay();
  clearTimeout(state.patchSetLoadTimer);
  state.pendingPatchSetLoad = { targetName: targetName || null };
  state.baselineState = null;
  state.auUiEdits = {};
  state.synthReadiness = { ready: false, reason: 'Loading patch set…', pending: [], settling: [] };
  syncPatchSetButton();
  syncModeButtons();
  state.patchSetLoadTimer = setTimeout(() => {
    state.pendingPatchSetLoad = null;
    if (!state.baselineState && state.chuckState) {
      state.baselineState = createYamlSnapshot(state.chuckState);
      syncPatchSetButton();
    }
    syncModeButtons();
  }, 5000);
}

export function beginSongLoad() {
  cancelPendingPlay();
  clearTimeout(state.patchSetLoadTimer);
  state.pendingPatchSetLoad = null;
  state.pendingSongLoad = true;
  state.songLoadingSpawned = false;
  state.baselineState = null;
  state.auUiEdits = {};
  state.synthReadiness = { ready: false, reason: 'Loading song…', pending: [], settling: [] };
  state.ignoreNotesUntil = performance.now() + 500;
  ui.closeSynthUi();
  ui.closeSequenceEditor();
  ui.clearNotes();
  ui.clearDrumCache();
  syncPatchSetButton();
  syncSequenceButton();
  syncModeButtons();
}

export function clearUiForShutdown() {
  cancelPendingPlay();
  clearTimeout(state.patchSetLoadTimer);
  state.chuckState = null;
  state.chuckGraph = [];
  state.lastTransition = null;
  state.baselineState = null;
  state.auUiEdits = {};
  state.synthReadiness = { ready: true, reason: '', pending: [], settling: [] };
  state.pendingSongLoad = false;
  state.songLoadingSpawned = false;
  state.pendingPatchSetLoad = null;
  state.initialStateReceived = false;
  state.isSongReset = true;
  state.currentSongName = null;
  state.activePatchSetName = 'Default';
  state.patchSetsState = { songName: '', patchSets: ['Default'], defaultPatchSet: 'Default' };
  state.activeSequenceName = 'Random';
  state.sequencesState = { songName: '', sequences: [], defaultSequence: 'Random' };
  state.pendingDeleteSequenceName = null;
  state.fragmentPicker = null;
  state.ignoreNotesUntil = performance.now() + 500;
  ui.closeSynthUi();
  ui.closeSequenceEditor();
  ui.clearNotes();
  ui.clearDrumCache();
  ui.render();
  ui.updateGraph(true);
  syncSequenceButton();
}

export function getInitialFragmentName() {
  const seqName = (state.chuckState && state.chuckState.sequenceName) || state.activeSequenceName || 'Random';
  if (seqName && seqName !== 'Random' && state.sequencesState && Array.isArray(state.sequencesState.sequences)) {
    const seq = state.sequencesState.sequences.find((s) => s && s.name === seqName);
    if (seq && Array.isArray(seq.fragments) && seq.fragments.length > 0) {
      const known = new Set((state.chuckGraph || []).map((f) => f && f.name).filter(Boolean));
      if (known.size === 0) return seq.fragments[0];
      const firstValid = seq.fragments.find((fn) => known.has(fn));
      if (firstValid) return firstValid;
    }
  }
  return (state.chuckGraph && state.chuckGraph.length > 0) ? state.chuckGraph[0].name : '';
}

export function syncSequenceButton() {
  const btn = document.getElementById('btnSequence');
  if (!btn) return;
  const name = (state.chuckState && state.chuckState.sequenceName)
    || state.activeSequenceName
    || (state.sequencesState && state.sequencesState.defaultSequence)
    || 'Random';
  state.activeSequenceName = name;
  btn.textContent = name;
  btn.classList.toggle('is-sequence-active', Boolean(name && name !== 'Random'));
}

export function syncPatchSetButton() {
  const btn = document.getElementById('btnPatchSet');
  if (!btn) return;
  const name = (state.chuckState && state.chuckState.patchSetName)
    || state.activePatchSetName
    || state.patchSetsState.defaultPatchSet
    || 'Default';
  state.activePatchSetName = name;
  btn.textContent = name;

  const diffs = computeYamlDiffs();
  const isDirty = diffs.length > 0;
  btn.classList.toggle('is-dirty', isDirty);

  const diffBtn = document.getElementById('btnDiff');
  if (diffBtn) {
    diffBtn.disabled = !isDirty;
  }

  const diffModal = document.getElementById('diffModal');
  if (diffModal && diffModal.classList.contains('open')) {
    ui.renderDiffModal();
  }
}

export function isPlayBlocked() {
  if (!state.chuckState) return true;
  if (state.pendingSongLoad || state.pendingPatchSetLoad) return true;
  if (state.synthReadiness && !state.synthReadiness.ready) return true;
  return false;
}

function getWaitingSynthsDetail() {
  return String((state.synthReadiness && state.synthReadiness.reason) || '').trim();
}

function startPlaybackNow() {
  if (!state.chuckState) return;
  if (state.isSongReset) {
    state.isSongReset = false;
    state.lastTransition = null;
    state.playFromResetTime = performance.now();
    const initFrag = getInitialFragmentName();
    if (initFrag) {
      state.chuckState.fragmentName = initFrag;
      state.chuckState.repeatIndex = 1;
    }
  }
  send('play');
  state.chuckState.isPaused = 0;
  syncModeButtons();
  ui.updateGraph(false);
  syncSongInfo();
}

export function cancelPendingPlay() {
  state.pendingPlayWhenReady = false;
  state.pendingRecordWhenReady = false;
  ui.closeWaitingSynthsModal();
}

export function getInfiniteLoopWarning() {
  const s = state.chuckState;
  if (s && s.loopFragmentName) {
    return `Fragment "${s.loopFragmentName}" is currently set to loop, so this song will not stop on its own. Record anyway and press Shift+R to stop manually?`;
  }
  const seqName = state.activeSequenceName || 'Random';
  if (seqName === 'Random' && Array.isArray(state.chuckGraph) && state.chuckGraph.length > 0) {
    const byName = new Map();
    for (const node of state.chuckGraph) {
      if (node && node.name) byName.set(node.name, node);
    }
    const start = state.chuckGraph[0];
    if (start && start.name) {
      const visited = new Set([start.name]);
      const queue = [start.name];
      let hasTerminal = false;
      while (queue.length > 0) {
        const curName = queue.shift();
        const node = byName.get(curName);
        if (!node) continue;
        const edges = Array.isArray(node.edges)
          ? node.edges.filter((e) => e && e.to && Number(e.p) > 0)
          : [];
        if (edges.length === 0) {
          hasTerminal = true;
          break;
        }
        for (const e of edges) {
          if (!visited.has(e.to)) {
            visited.add(e.to);
            queue.push(e.to);
          }
        }
      }
      if (!hasTerminal) {
        return 'This song loops continuously in Random mode and will not end on its own. Choose a finite Sequence, or record anyway and press Shift+R to stop manually.';
      }
    }
  }
  return null;
}

function captureViewportMetrics() {
  const winX = typeof window.screenX === 'number' ? window.screenX : (window.screenLeft || 0);
  const winY = typeof window.screenY === 'number' ? window.screenY : (window.screenTop || 0);
  const winW = window.outerWidth || window.innerWidth;
  const winH = window.outerHeight || window.innerHeight;
  const innerW = window.innerWidth;
  const innerH = window.innerHeight;
  const dpr = (typeof window.devicePixelRatio === 'number' && window.devicePixelRatio > 0)
    ? window.devicePixelRatio
    : 1;
  return {
    windowX: winX,
    windowY: winY,
    windowW: winW,
    windowH: winH,
    innerW,
    innerH,
    dpr,
  };
}

export function startRecordingNow() {
  if (!state.chuckState) return;
  const activeEl = document.activeElement;
  if (activeEl && typeof activeEl.blur === 'function') activeEl.blur();
  const viewport = captureViewportMetrics();
  send('startRecording', {
    viewport,
    songName: state.chuckState.songName || '',
    patchSetName: state.chuckState.patchSetName || state.activePatchSetName || '',
  });
}

export function toggleRecord() {
  const recPhase = (state.recordingStatus && state.recordingStatus.phase) || 'idle';
  if (recPhase !== 'idle') {
    send('stopRecording', { abort: recPhase === 'preparing' || recPhase === 'preroll' });
    return;
  }
  if (!state.chuckState && !state.pendingSongLoad) return;
  if (isPlayBlocked()) {
    state.pendingRecordWhenReady = true;
    ui.openWaitingSynthsModal(getWaitingSynthsDetail());
    return;
  }
  const loopMsg = getInfiniteLoopWarning();
  if (loopMsg) {
    ui.openRecordLoopWarning(loopMsg);
    return;
  }
  startRecordingNow();
}

function syncRecordButtonAndTitle() {
  const recPhase = (state.recordingStatus && state.recordingStatus.phase) || 'idle';
  const isActive = recPhase !== 'idle';
  const btnRec = document.getElementById('btnRecord');
  if (btnRec) {
    btnRec.disabled = !state.chuckState && !isActive;
    // Keep button visually unchanged during recording for a 100% clean viewport capture.
    btnRec.setAttribute('aria-label', isActive ? 'Stop recording' : 'Record video');
    btnRec.setAttribute('data-tooltip', isActive ? 'Stop recording (Shift+R)' : 'Record video (Shift+R)');
  }
  if (typeof document !== 'undefined') {
    document.title = isActive
      ? '● REC · Cadenza — Live Dashboard'
      : 'Cadenza — Live Dashboard';
  }
}

function maybeFulfillPendingPlay() {
  if (!state.pendingPlayWhenReady && !state.pendingRecordWhenReady) return;
  if (isPlayBlocked()) {
    ui.updateWaitingSynthsModal(getWaitingSynthsDetail());
    return;
  }
  const wantRecord = state.pendingRecordWhenReady;
  const wantPlay = state.pendingPlayWhenReady;
  state.pendingPlayWhenReady = false;
  state.pendingRecordWhenReady = false;
  ui.closeWaitingSynthsModal();
  if (wantRecord && state.chuckState) {
    const loopMsg = getInfiniteLoopWarning();
    if (loopMsg) {
      ui.openRecordLoopWarning(loopMsg);
    } else {
      startRecordingNow();
    }
  } else if (wantPlay && state.chuckState && state.chuckState.isPaused) {
    startPlaybackNow();
  }
}

const PLAY_ICON_SVG = '<svg viewBox="0 0 16 16" width="14" height="14" fill="currentColor" aria-hidden="true"><path d="M4.5 2.8L13 8l-8.5 5.2V2.8z"/></svg>';
const PAUSE_ICON_SVG = '<svg viewBox="0 0 16 16" width="14" height="14" fill="currentColor" aria-hidden="true"><rect x="3.5" y="3" width="3.2" height="10" rx="0.8"/><rect x="9.3" y="3" width="3.2" height="10" rx="0.8"/></svg>';

export function syncModeButtons() {
  const s = state.chuckState;
  const btn = document.getElementById('btnPlayPause');
  if (!s) {
    if (btn) {
      btn.disabled = !state.pendingSongLoad;
      btn.classList.remove('is-playing');
      btn.innerHTML = PLAY_ICON_SVG;
      btn.setAttribute('aria-label', 'Play');
      btn.setAttribute('data-tooltip', state.pendingSongLoad ? 'Play (Space / p)' : 'Play');
    }
    syncSongInfo();
    syncPatchSetButton();
    syncSequenceButton();
    syncRecordButtonAndTitle();
    maybeFulfillPendingPlay();
    return;
  }
  ui.syncTempoSlider(s.bpm, s.effectiveBpm, s.tempoScale, s.hasTempoMap);
  syncSongInfo();
  syncPatchSetButton();
  syncSequenceButton();

  if (btn) {
    const isPlaying = !s.isPaused;
    btn.disabled = false;
    btn.classList.toggle('is-playing', isPlaying);
    if (isPlaying) {
      btn.innerHTML = PAUSE_ICON_SVG;
      btn.setAttribute('aria-label', 'Pause');
      btn.setAttribute('data-tooltip', 'Pause (Space / p)');
    } else {
      btn.innerHTML = PLAY_ICON_SVG;
      btn.setAttribute('aria-label', 'Play');
      btn.setAttribute('data-tooltip', 'Play (Space / p)');
    }
  }
  syncRecordButtonAndTitle();
  maybeFulfillPendingPlay();
}

export function togglePlayPause() {
  if (!state.chuckState && !state.pendingSongLoad) return;
  if (!state.chuckState || state.chuckState.isPaused) {
    if (isPlayBlocked()) {
      state.pendingPlayWhenReady = true;
      ui.openWaitingSynthsModal(getWaitingSynthsDetail());
      return;
    }
    startPlaybackNow();
  } else {
    send('pause');
    state.chuckState.isPaused = 1;
    syncModeButtons();
  }
}

export function doRestart() {
  cancelPendingPlay();
  state.isSongReset = true;
  state.lastTransition = null;
  state.ignoreNotesUntil = performance.now() + 350;
  if (state.chuckState) {
    state.chuckState.isPaused = 1;
    state.chuckState.nextFragmentName = '';
  }
  send('restart');
  ui.clearNotes();
  syncModeButtons();
  ui.updateGraph(false);
  syncSongInfo();
}

export function doSave() {
  send('save');
  resetYamlBaseline(state.chuckState);
  const btn = document.getElementById('btnSave');
  if (!btn) return;
  btn.classList.remove('btn-flash-save');
  void btn.offsetWidth;
  btn.classList.add('btn-flash-save');
  btn.addEventListener('animationend', () => btn.classList.remove('btn-flash-save'), { once: true });
}

let uiFlushRafId = null;
let uiFlushNeedsRender = false;
let uiFlushNeedsGraph = false;

function scheduleUiFlush({ render = false, graph = false } = {}) {
  if (render) uiFlushNeedsRender = true;
  if (graph) uiFlushNeedsGraph = true;
  if (uiFlushRafId !== null) return;
  uiFlushRafId = requestAnimationFrame(() => {
    uiFlushRafId = null;
    const doRender = uiFlushNeedsRender;
    const doGraph = uiFlushNeedsGraph;
    uiFlushNeedsRender = false;
    uiFlushNeedsGraph = false;
    if (doRender) {
      ui.render();
      const patchSetModal = document.getElementById('patchSetModal');
      if (patchSetModal && patchSetModal.classList.contains('open')) {
        ui.renderPatchSetList();
      }
      const sequenceModal = document.getElementById('sequenceModal');
      if (sequenceModal && sequenceModal.open) {
        ui.renderSequenceList();
      }
      const presetModal = document.getElementById('presetModal');
      if (presetModal && presetModal.classList.contains('open')) {
        ui.syncPresetModalControls();
      }
      const universalPresetModal = document.getElementById('universalPresetModal');
      if (universalPresetModal && universalPresetModal.open) {
        ui.syncUniversalPresetControls();
      }
    }
    if (doGraph) {
      ui.updateGraph(false);
    }
  });
}

export function connect() {
  state.ws = new WebSocket('ws://localhost:3000');

  state.ws.addEventListener('open', () => {
    clearTimeout(state.reconnect);
  });

  state.ws.addEventListener('message', ({ data }) => {
    try {
      const msg = JSON.parse(data);
      if (msg.type === 'shutdown') {
        clearUiForShutdown();
      } else if (msg.type === 'songLoading') {
        if (!state.pendingSongLoad) {
          cancelPendingPlay();
        }
        clearTimeout(state.patchSetLoadTimer);
        state.pendingPatchSetLoad = null;
        state.pendingSongLoad = true;
        state.songLoadingSpawned = true;
        state.baselineState = null;
        state.synthReadiness = { ready: false, reason: 'Loading song…', pending: [], settling: [] };
        state.ignoreNotesUntil = performance.now() + 500;
        ui.closeSynthUi();
        ui.closeSequenceEditor();
        ui.clearNotes();
        ui.clearDrumCache();
        syncPatchSetButton();
        syncSequenceButton();
        syncModeButtons();
      } else if (msg.type === 'state') {
        const prevSongName = state.chuckState ? (state.chuckState.songName || '') : '';
        const nextSongName = msg.data ? (msg.data.songName || '') : '';
        const songChanged = Boolean(prevSongName && nextSongName && prevSongName !== nextSongName);
        const nextPatchSetName = msg.data ? (msg.data.patchSetName || '') : '';
        const baselineSongChanged = Boolean(
          state.baselineState && nextSongName && state.baselineState.songName && state.baselineState.songName !== nextSongName
        );
        const baselinePatchSetChanged = Boolean(
          state.baselineState && nextPatchSetName && state.baselineState.patchSetName && state.baselineState.patchSetName !== nextPatchSetName
        );
        state.chuckState = msg.data;
        if (state.chuckState && Array.isArray(state.chuckState.devices)) {
          state.chuckState.devices.forEach(normalizeMoogDevicePatchName);
        }
        if (state.pendingSongLoad) {
          if (state.songLoadingSpawned || songChanged || !prevSongName) {
            state.pendingSongLoad = false;
            state.songLoadingSpawned = false;
            state.baselineState = createYamlSnapshot(state.chuckState);
          } else {
            // Ignore trailing state messages from the old ChucK process while shutting down
            state.baselineState = null;
          }
        } else if (state.pendingPatchSetLoad) {
          const expected = state.pendingPatchSetLoad.targetName;
          if (!expected || nextPatchSetName === expected) {
            state.pendingPatchSetLoad = null;
            clearTimeout(state.patchSetLoadTimer);
            state.baselineState = createYamlSnapshot(state.chuckState);
          } else {
            // Wait for ChucK's post-load state for the requested patch set
            state.baselineState = null;
          }
        } else if (!state.baselineState || songChanged || baselineSongChanged || baselinePatchSetChanged) {
          state.baselineState = createYamlSnapshot(state.chuckState);
        }
        maybeFulfillPendingPlay();
        if (!state.initialStateReceived) {
          state.initialStateReceived = true;
          if (!state.chuckState.isPaused) {
            state.isSongReset = false;
          }
        } else if (songChanged && state.chuckState.isPaused) {
          state.isSongReset = true;
          state.lastTransition = null;
        } else if (!state.chuckState.isPaused && state.isSongReset) {
          state.isSongReset = false;
        }
        if (!state.isSongReset && performance.now() - state.playFromResetTime < 150) {
          const initFrag = getInitialFragmentName();
          if (initFrag) {
            state.chuckState.fragmentName = initFrag;
          }
        }
        if (state.chuckState.patchSetName) {
          state.activePatchSetName = state.chuckState.patchSetName;
        }
        if (state.chuckState.defaultPatchSetName) {
          state.patchSetsState.defaultPatchSet = state.chuckState.defaultPatchSetName;
        }
        if (state.chuckState.sequenceName) {
          state.activeSequenceName = state.chuckState.sequenceName;
        }
        if (state.chuckState.defaultSequenceName) {
          state.sequencesState.defaultSequence = state.chuckState.defaultSequenceName;
        }
        if (songChanged) {
          ui.closeSynthUi();
          ui.closeSequenceEditor();
          ui.clearNotes();
          send('getPatchSets', { songName: state.chuckState.songName });
          send('getSequences', { songName: state.chuckState.songName });
        }
        ui.clearDrumCache();
        scheduleUiFlush({ render: true, graph: true });
      } else if (msg.type === 'patchSets') {
        if (msg.data) {
          state.patchSetsState = {
            songName: msg.data.songName || '',
            patchSets: Array.isArray(msg.data.patchSets) ? msg.data.patchSets : [],
            defaultPatchSet: msg.data.defaultPatchSet || 'Default',
          };
          if (!state.activePatchSetName || (state.patchSetsState.patchSets.length > 0 && !state.patchSetsState.patchSets.includes(state.activePatchSetName))) {
            state.activePatchSetName = (state.chuckState && state.chuckState.patchSetName && state.patchSetsState.patchSets.includes(state.chuckState.patchSetName))
              ? state.chuckState.patchSetName
              : (state.patchSetsState.defaultPatchSet || state.patchSetsState.patchSets[0] || 'Default');
          }
          syncPatchSetButton();
          const patchSetModal = document.getElementById('patchSetModal');
          if (patchSetModal && patchSetModal.classList.contains('open')) {
            const shouldFocusNew = state.pendingFocusNewPatchSet;
            state.pendingFocusNewPatchSet = false;
            ui.renderPatchSetList(shouldFocusNew);
            if (shouldFocusNew) {
              const input = document.getElementById('patchSetNameInput');
              if (input) {
                input.focus();
                input.select();
              }
            }
          } else {
            state.pendingFocusNewPatchSet = false;
          }
        }
      } else if (msg.type === 'sequences') {
        if (msg.data) {
          state.sequencesState = {
            songName: msg.data.songName || '',
            sequences: Array.isArray(msg.data.sequences) ? msg.data.sequences : [],
            defaultSequence: msg.data.defaultSequence || 'Random',
          };
          const seqNames = new Set(state.sequencesState.sequences.map((s) => s.name));
          if (!state.activeSequenceName || (state.activeSequenceName !== 'Random' && !seqNames.has(state.activeSequenceName))) {
            state.activeSequenceName = (state.chuckState && state.chuckState.sequenceName && (state.chuckState.sequenceName === 'Random' || seqNames.has(state.chuckState.sequenceName)))
              ? state.chuckState.sequenceName
              : (state.sequencesState.defaultSequence || 'Random');
          }
          syncSequenceButton();
          const sequenceModal = document.getElementById('sequenceModal');
          if (sequenceModal && sequenceModal.open) {
            ui.renderSequenceList(true);
          }
        }
      } else if (msg.type === 'sequenceSaveResult') {
        ui.onSequenceSaveResult(msg.data);
      } else if (msg.type === 'graph') {
        state.chuckGraph = msg.fragments || [];
        scheduleUiFlush({ graph: true });
      } else if (msg.type === 'transition') {
        if (!state.isSongReset && !(state.chuckState && state.chuckState.isPaused) && performance.now() - state.playFromResetTime >= 150) {
          ui.flashTransition(msg.from, msg.to);
        }
      } else if (msg.type === 'beat') {
        if (!state.pendingSongLoad && performance.now() >= state.ignoreNotesUntil) {
          ui.onBeat(msg.bar, msg.beatInBar, msg.totalBeat, msg.bpm);
        }
      } else if (msg.type === 'tempoUpdate') {
        if (state.chuckState && Number.isFinite(msg.effectiveBpm)) {
          state.chuckState.effectiveBpm = msg.effectiveBpm;
          if (msg.tempoScale != null && Number.isFinite(msg.tempoScale)) {
            state.chuckState.tempoScale = msg.tempoScale;
          }
          if (!state.isDragging && msg.baseBpm != null && Number.isFinite(msg.baseBpm)) {
            state.chuckState.bpm = msg.baseBpm;
          }
        }
        ui.onTempoUpdate(msg.effectiveBpm, msg.baseBpm, msg.tempoScale);
      } else if (msg.type === 'noteOn') {
        if (!state.pendingSongLoad && performance.now() >= state.ignoreNotesUntil) {
          ui.onNoteOn(msg.dev, msg.note, msg.vel, msg.beat, msg.durBeats);
        }
      } else if (msg.type === 'noteOff') {
        ui.onNoteOff(msg.dev, msg.note, msg.beat);
      } else if (msg.type === 'allNotesOff') {
        ui.onAllNotesOff(msg.dev);
      } else if (msg.type === 'songList') {
        state.songs = msg.songs.sort((a, b) => a.toLowerCase().localeCompare(b.toLowerCase()));
        ui.renderSongList();
      } else if (msg.type === 'presets') {
        if (msg.data) {
          mergePresetCatalog(msg.data);
        }
      } else if (msg.type === 'synthUiStatus') {
        ui.onSynthUiStatus(msg.data);
      } else if (msg.type === 'auUiEdits') {
        state.auUiEdits = msg.data || {};
        syncPatchSetButton();
        ui.onSynthUiStatus({ auUiEdits: state.auUiEdits });
      } else if (msg.type === 'synthReadiness') {
        state.synthReadiness = msg.data || { ready: true, reason: '', pending: [], settling: [] };
        syncModeButtons();
      } else if (msg.type === 'audioOutputDevices') {
        ui.onAudioOutputDevices(msg.data);
      } else if (msg.type === 'midiKeyboards') {
        state.midiKeyboards = Array.isArray(msg.data) ? msg.data : [];
        ui.onMidiKeyboards();
      } else if (msg.type === 'recordReset') {
        state.isSongReset = true;
        state.lastTransition = null;
        state.ignoreNotesUntil = performance.now() + 350;
        if (state.chuckState) {
          state.chuckState.isPaused = 1;
          state.chuckState.nextFragmentName = '';
        }
        const activeEl = document.activeElement;
        if (activeEl && typeof activeEl.blur === 'function') activeEl.blur();
        ui.clearNotes();
        syncModeButtons();
        ui.updateGraph(false);
        syncSongInfo();
      } else if (msg.type === 'recordingStatus') {
        const prevPhase = (state.recordingStatus && state.recordingStatus.phase) || 'idle';
        const nextStatus = msg.data || { phase: 'idle' };
        const nextPhase = nextStatus.phase || 'idle';
        if (prevPhase !== 'recording' && nextPhase === 'recording') {
          state.isSongReset = false;
          state.lastTransition = null;
          state.playFromResetTime = performance.now();
          if (state.chuckState) {
            const initFrag = getInitialFragmentName();
            if (initFrag) {
              state.chuckState.fragmentName = initFrag;
              state.chuckState.repeatIndex = 1;
            }
            state.chuckState.isPaused = 0;
          }
          state.recordingStatus = nextStatus;
          syncModeButtons();
          ui.updateGraph(false);
          syncSongInfo();
        } else {
          if (prevPhase !== 'postroll' && nextPhase === 'postroll') {
            const fragEl = document.getElementById('fragmentNameDisplay');
            state.frozenPostRollFragment = (fragEl && fragEl.textContent && fragEl.textContent !== '—')
              ? fragEl.textContent
              : (state.chuckState && state.chuckState.fragmentName ? state.chuckState.fragmentName : null);
          } else if (nextPhase === 'idle') {
            state.frozenPostRollFragment = null;
          }
          state.recordingStatus = nextStatus;
          syncRecordButtonAndTitle();
          syncSongInfo();
          if (nextPhase === 'idle') {
            ui.updateGraph(false);
          }
        }
        if (prevPhase !== 'idle' && nextPhase === 'idle' && !nextStatus.cancelled) {
          if (nextStatus.error) {
            ui.openRecordResult({ ok: false, error: nextStatus.error });
          } else if (nextStatus.lastRecording && nextStatus.lastRecording.ok) {
            state.lastRecordResultPath = nextStatus.lastRecording.outputPath || null;
            ui.openRecordResult(nextStatus.lastRecording);
          }
        }
      }
    } catch (e) {
      console.error('Parse error:', e);
    }
  });

  state.ws.addEventListener('close', () => {
    cancelPendingPlay();
    ui.onAllNotesOff(0);
    state.reconnect = setTimeout(connect, 2000);
  });
  state.ws.addEventListener('error', () => state.ws.close());
}
