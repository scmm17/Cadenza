'use strict';

const fs = require('fs');
const path = require('path');
const { spawn, execFile } = require('child_process');

const REPO_ROOT = path.join(__dirname, '..', '..');
const RECORDER_SRC = path.join(REPO_ROOT, 'tools', 'recorder.swift');
const RECORDER_BIN = path.join(REPO_ROOT, 'tools', 'recorder');
const RECORDINGS_DIR = path.join(REPO_ROOT, 'recordings');

const DEFAULT_AUDIO_DEVICE = 'USB Audio CODEC';
const PRE_ROLL_MS = 3000;
const POST_ROLL_MS = 3000;
const RESET_SETTLE_MS = 250;
const FINALIZE_SIGKILL_MS = 7000;
const FINALIZE_SIGTERM_MS = 5000;

function sanitizeFilenamePart(raw) {
  return String(raw || '')
    .replace(/[\/\\:*?"<>|]/g, '-')
    .replace(/[\x00-\x1f\x7f]/g, '')
    .replace(/\s+/g, ' ')
    .trim()
    .slice(0, 80);
}

function formatTimestamp(date = new Date()) {
  const pad = (n) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
    + `_${pad(date.getHours())}-${pad(date.getMinutes())}-${pad(date.getSeconds())}`;
}

function buildRecordingFilename({ songName, patchSetName, date = new Date() } = {}) {
  const parts = [];
  const song = sanitizeFilenamePart(songName) || 'Cadenza Recording';
  parts.push(song);
  const ps = sanitizeFilenamePart(patchSetName);
  if (ps) parts.push(ps);
  parts.push(formatTimestamp(date));
  return `${parts.join(' - ')}.mp4`;
}

function isSafeRecordingPath(filePath) {
  if (!filePath || typeof filePath !== 'string') return false;
  const resolved = path.resolve(filePath);
  const base = path.resolve(RECORDINGS_DIR) + path.sep;
  return resolved.startsWith(base) && resolved.toLowerCase().endsWith('.mp4');
}

function needsRecorderBuild() {
  if (!fs.existsSync(RECORDER_SRC)) return false;
  if (!fs.existsSync(RECORDER_BIN)) return true;
  try {
    return fs.statSync(RECORDER_SRC).mtimeMs > fs.statSync(RECORDER_BIN).mtimeMs;
  } catch (_) {
    return true;
  }
}

let buildPromise = null;

async function ensureRecorderBuilt() {
  if (process.platform !== 'darwin') return false;
  if (!needsRecorderBuild()) return fs.existsSync(RECORDER_BIN);
  if (buildPromise) return buildPromise;

  buildPromise = new Promise((resolve) => {
    const tmpBin = `${RECORDER_BIN}.tmp.${process.pid}`;
    console.log(`→ Building Recorder (${path.relative(REPO_ROOT, RECORDER_SRC)})...`);
    execFile(
      'swiftc',
      ['-O', RECORDER_SRC, '-o', tmpBin],
      { maxBuffer: 10 * 1024 * 1024 },
      (err, _stdout, stderr) => {
        if (err) {
          try { if (fs.existsSync(tmpBin)) fs.unlinkSync(tmpBin); } catch (_) {}
          console.warn(`→ Failed to compile Recorder: ${err.message}`);
          if (stderr && stderr.trim()) {
            console.warn(stderr.trim().split('\n').slice(0, 8).join('\n'));
          }
          resolve(fs.existsSync(RECORDER_BIN));
          return;
        }
        try {
          fs.renameSync(tmpBin, RECORDER_BIN);
          console.log(`→ Built Recorder binary at ${RECORDER_BIN}`);
          resolve(true);
        } catch (renameErr) {
          try { if (fs.existsSync(tmpBin)) fs.unlinkSync(tmpBin); } catch (_) {}
          console.warn(`→ Failed to install compiled Recorder binary: ${renameErr.message}`);
          resolve(fs.existsSync(RECORDER_BIN));
        }
      }
    );
  });

  try {
    return await buildPromise;
  } finally {
    buildPromise = null;
  }
}

function createRecorderBridge({ broadcast, sendPlay, sendPause, sendRestart }) {
  let phase = 'idle'; // idle | preparing | preroll | recording | postroll | finalizing
  let recorderProc = null;
  let currentOutputPath = '';
  let currentMeta = null;
  let currentError = null;
  let lastRecording = null;
  let settleTimer = null;
  let preRollTimer = null;
  let postRollTimer = null;
  let stopTermTimer = null;
  let stopKillTimer = null;
  let deleteOnFinish = false;
  let cancelledOnFinish = false;
  let sawFinishedEvent = false;
  let stdoutBuf = '';
  let sessionId = 0;

  function clearTimers() {
    if (settleTimer) { clearTimeout(settleTimer); settleTimer = null; }
    if (preRollTimer) { clearTimeout(preRollTimer); preRollTimer = null; }
    if (postRollTimer) { clearTimeout(postRollTimer); postRollTimer = null; }
    if (stopTermTimer) { clearTimeout(stopTermTimer); stopTermTimer = null; }
    if (stopKillTimer) { clearTimeout(stopKillTimer); stopKillTimer = null; }
  }

  function getStatus() {
    return {
      phase,
      outputPath: currentOutputPath || null,
      relativePath: currentOutputPath ? path.relative(REPO_ROOT, currentOutputPath) : null,
      audioDevice: (currentMeta && currentMeta.audioDevice) || DEFAULT_AUDIO_DEVICE,
      width: (currentMeta && currentMeta.width) || null,
      height: (currentMeta && currentMeta.height) || null,
      fps: (currentMeta && currentMeta.fps) || 60,
      lastRecording,
      error: currentError,
    };
  }

  function emitStatus(extra = {}) {
    broadcast({ type: 'recordingStatus', data: { ...getStatus(), ...extra } });
  }

  function safeUnlink(filePath) {
    if (!filePath) return;
    try {
      if (fs.existsSync(filePath)) fs.unlinkSync(filePath);
    } catch (_) {}
  }

  function resetToIdle({ error = null, last = undefined, cancelled = false } = {}) {
    clearTimers();
    const hadProc = Boolean(recorderProc);
    recorderProc = null;
    stdoutBuf = '';
    phase = 'idle';
    currentOutputPath = '';
    currentMeta = null;
    currentError = error;
    if (last !== undefined) {
      lastRecording = last;
    }
    deleteOnFinish = false;
    cancelledOnFinish = false;
    sawFinishedEvent = false;
    if (!hadProc || error || last !== undefined || cancelled) {
      emitStatus(cancelled ? { cancelled: true } : {});
    }
  }

  function finishRecording({ deleteFile = false, cancelled = false, error = null } = {}) {
    if (phase === 'idle') return;
    clearTimeout(settleTimer); settleTimer = null;
    clearTimeout(preRollTimer); preRollTimer = null;
    clearTimeout(postRollTimer); postRollTimer = null;

    deleteOnFinish = Boolean(deleteFile);
    cancelledOnFinish = Boolean(cancelled);
    if (error) currentError = error;

    const proc = recorderProc;
    if (!proc) {
      if (deleteOnFinish) safeUnlink(currentOutputPath);
      resetToIdle({ error, cancelled });
      return;
    }

    phase = 'finalizing';
    emitStatus();

    try {
      if (proc.stdin && !proc.stdin.destroyed) {
        proc.stdin.write('stop\n');
        proc.stdin.end();
      }
    } catch (_) {}

    const activeSession = sessionId;
    stopTermTimer = setTimeout(() => {
      if (sessionId !== activeSession || recorderProc !== proc) return;
      try { proc.kill('SIGTERM'); } catch (_) {}
    }, FINALIZE_SIGTERM_MS);

    stopKillTimer = setTimeout(() => {
      if (sessionId !== activeSession || recorderProc !== proc) return;
      try { proc.kill('SIGKILL'); } catch (_) {}
    }, FINALIZE_SIGKILL_MS);
  }

  function handleRecorderMessage(msg, activeSession) {
    if (sessionId !== activeSession || !msg || typeof msg !== 'object') return;
    if (msg.event === 'started') {
      currentMeta = {
        windowTitle: msg.windowTitle || '',
        windowApp: msg.windowApp || '',
        audioDevice: msg.audioDevice || DEFAULT_AUDIO_DEVICE,
        width: msg.width || null,
        height: msg.height || null,
        fps: msg.fps || 60,
      };
      if (phase === 'preparing') {
        phase = 'preroll';
        console.log(`→ Recorder started (${currentMeta.width}x${currentMeta.height} @ ${currentMeta.fps}fps, audio="${currentMeta.audioDevice}") — ${PRE_ROLL_MS}ms pre-roll`);
        emitStatus();
        preRollTimer = setTimeout(() => {
          preRollTimer = null;
          if (sessionId !== activeSession || phase !== 'preroll') return;
          phase = 'recording';
          console.log('→ Recorder pre-roll complete; starting playback');
          emitStatus();
          sendPlay();
        }, PRE_ROLL_MS);
      }
    } else if (msg.event === 'finished') {
      sawFinishedEvent = true;
      const outPath = msg.outputPath || currentOutputPath;
      if (deleteOnFinish) {
        safeUnlink(outPath);
        resetToIdle({ cancelled: cancelledOnFinish, error: currentError });
      } else {
        const result = {
          ok: true,
          outputPath: outPath,
          relativePath: path.relative(REPO_ROOT, outPath),
          fileName: path.basename(outPath),
          durationSec: Number.isFinite(Number(msg.durationSec)) ? Number(msg.durationSec) : 0,
          fileSize: Number.isFinite(Number(msg.fileSize)) ? Number(msg.fileSize) : 0,
          width: msg.width || (currentMeta && currentMeta.width) || null,
          height: msg.height || (currentMeta && currentMeta.height) || null,
          audioDevice: msg.audioDevice || (currentMeta && currentMeta.audioDevice) || DEFAULT_AUDIO_DEVICE,
        };
        console.log(`→ Recorder finished: ${result.relativePath} (${result.durationSec.toFixed(1)}s, ${(result.fileSize / (1024 * 1024)).toFixed(1)} MB)`);
        resetToIdle({ last: result, error: null });
      }
    } else if (msg.event === 'error') {
      const errObj = {
        code: String(msg.code || 'recorder_error'),
        message: String(msg.message || 'Unknown recorder error.'),
      };
      console.warn(`→ Recorder error [${errObj.code}]: ${errObj.message}`);
      safeUnlink(currentOutputPath);
      resetToIdle({ error: errObj, last: { ok: false, error: errObj } });
    }
  }

  async function startRecording({ viewport = null, songName = '', patchSetName = '' } = {}) {
    if (phase !== 'idle') {
      emitStatus();
      return false;
    }
    if (process.platform !== 'darwin') {
      const errObj = {
        code: 'unsupported_os',
        message: 'Native MP4 recording is currently supported on macOS only.',
      };
      resetToIdle({ error: errObj, last: { ok: false, error: errObj } });
      return false;
    }

    const activeSession = ++sessionId;
    phase = 'preparing';
    currentError = null;
    currentMeta = null;
    deleteOnFinish = false;
    cancelledOnFinish = false;
    sawFinishedEvent = false;
    emitStatus();

    const built = await ensureRecorderBuilt();
    if (sessionId !== activeSession || phase !== 'preparing') return false;
    if (!built || !fs.existsSync(RECORDER_BIN)) {
      const errObj = {
        code: 'build_failed',
        message: 'Could not compile tools/recorder.swift. Ensure Xcode Command Line Tools are installed (xcode-select --install).',
      };
      resetToIdle({ error: errObj, last: { ok: false, error: errObj } });
      return false;
    }

    try {
      fs.mkdirSync(RECORDINGS_DIR, { recursive: true });
    } catch (err) {
      const errObj = {
        code: 'output_error',
        message: `Could not create recordings directory: ${err.message}`,
      };
      resetToIdle({ error: errObj, last: { ok: false, error: errObj } });
      return false;
    }

    const fileName = buildRecordingFilename({ songName, patchSetName });
    currentOutputPath = path.join(RECORDINGS_DIR, fileName);

    // Reset song cleanly to bar 1 and clear notation/piano roll before capture begins.
    sendRestart();
    broadcast({ type: 'recordReset' });

    settleTimer = setTimeout(() => {
      settleTimer = null;
      if (sessionId !== activeSession || phase !== 'preparing') return;

      const args = [
        '--output', currentOutputPath,
        '--audio-device', DEFAULT_AUDIO_DEVICE,
        '--window-title', 'Cadenza',
        '--fps', '60',
      ];
      if (viewport && typeof viewport === 'object') {
        const pushNum = (flag, val) => {
          const num = Number(val);
          if (Number.isFinite(num)) args.push(flag, String(Math.round(num)));
        };
        const pushFloat = (flag, val) => {
          const num = Number(val);
          if (Number.isFinite(num) && num > 0) args.push(flag, String(num));
        };
        pushNum('--window-x', viewport.windowX);
        pushNum('--window-y', viewport.windowY);
        pushNum('--window-w', viewport.windowW);
        pushNum('--window-h', viewport.windowH);
        pushNum('--inner-w', viewport.innerW);
        pushNum('--inner-h', viewport.innerH);
        pushFloat('--dpr', viewport.dpr);
        pushNum('--crop-x', viewport.cropX);
        pushNum('--crop-y', viewport.cropY);
        pushNum('--crop-w', viewport.cropW);
        pushNum('--crop-h', viewport.cropH);
      }

      stdoutBuf = '';
      const proc = spawn(RECORDER_BIN, args, {
        stdio: ['pipe', 'pipe', 'pipe'],
      });
      recorderProc = proc;

      proc.stdout.on('data', (chunk) => {
        stdoutBuf += chunk.toString('utf8');
        let idx;
        while ((idx = stdoutBuf.indexOf('\n')) >= 0) {
          const line = stdoutBuf.slice(0, idx).trim();
          stdoutBuf = stdoutBuf.slice(idx + 1);
          if (!line) continue;
          try {
            const msg = JSON.parse(line);
            handleRecorderMessage(msg, activeSession);
          } catch (_) {
            console.log(`[Recorder] ${line}`);
          }
        }
      });

      proc.stderr.on('data', (chunk) => {
        const text = chunk.toString('utf8').trim();
        if (text) console.warn(`[Recorder ERR] ${text}`);
      });

      proc.on('error', (err) => {
        if (sessionId !== activeSession) return;
        const errObj = {
          code: 'spawn_failed',
          message: `Failed to start recorder: ${err.message}`,
        };
        safeUnlink(currentOutputPath);
        resetToIdle({ error: errObj, last: { ok: false, error: errObj } });
      });

      proc.on('close', (code) => {
        if (sessionId !== activeSession) return;
        if (!sawFinishedEvent && phase !== 'idle') {
          if (deleteOnFinish) {
            safeUnlink(currentOutputPath);
            resetToIdle({ cancelled: cancelledOnFinish, error: currentError });
          } else {
            const errObj = currentError || {
              code: 'recorder_exited',
              message: `Recorder exited unexpectedly (code ${code}).`,
            };
            safeUnlink(currentOutputPath);
            resetToIdle({ error: errObj, last: { ok: false, error: errObj } });
          }
        }
      });
    }, RESET_SETTLE_MS);

    return true;
  }

  function onSongEnded() {
    if (phase !== 'recording') return;
    const activeSession = sessionId;
    phase = 'postroll';
    console.log(`→ Song ended; recording ${POST_ROLL_MS}ms post-roll`);
    emitStatus();
    postRollTimer = setTimeout(() => {
      postRollTimer = null;
      if (sessionId !== activeSession || phase !== 'postroll') return;
      finishRecording({ deleteFile: false });
    }, POST_ROLL_MS);
  }

  function stopRecording({ abort = false } = {}) {
    if (phase === 'idle' || phase === 'finalizing') return;
    if (phase === 'preparing' || phase === 'preroll' || abort) {
      sendPause();
      finishRecording({ deleteFile: true, cancelled: true });
      return;
    }
    if (phase === 'recording') {
      sendPause();
      finishRecording({ deleteFile: false });
      return;
    }
    if (phase === 'postroll') {
      finishRecording({ deleteFile: false });
    }
  }

  function stopOnExit() {
    clearTimers();
    if (recorderProc) {
      try { recorderProc.kill('SIGTERM'); } catch (_) {}
      recorderProc = null;
    }
  }

  function revealRecording(filePath) {
    if (process.platform !== 'darwin' || !isSafeRecordingPath(filePath)) return false;
    const absPath = path.resolve(filePath);
    if (!fs.existsSync(absPath)) return false;
    execFile('open', ['-R', absPath], () => {});
    return true;
  }

  function openRecording(filePath) {
    if (process.platform !== 'darwin' || !isSafeRecordingPath(filePath)) return false;
    const absPath = path.resolve(filePath);
    if (!fs.existsSync(absPath)) return false;
    execFile('open', [absPath], () => {});
    return true;
  }

  return {
    getStatus,
    startRecording,
    stopRecording,
    onSongEnded,
    stopOnExit,
    revealRecording,
    openRecording,
  };
}

module.exports = {
  RECORDINGS_DIR,
  DEFAULT_AUDIO_DEVICE,
  sanitizeFilenamePart,
  buildRecordingFilename,
  isSafeRecordingPath,
  ensureRecorderBuilt,
  createRecorderBridge,
};
