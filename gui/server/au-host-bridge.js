'use strict';

const fs = require('fs');
const http = require('http');
const path = require('path');
const { spawn, execFile } = require('child_process');

const AU_HOST_PORT = parseInt(process.env.CADENZA_AU_HOST_PORT || '3099', 10);
const AU_HOST_BIN = path.join(__dirname, '..', '..', 'tools', 'au-host');
const AU_HOST_SRC = path.join(__dirname, '..', '..', 'tools', 'au-host.swift');

let auHostProc = null;
let startPromise = null;
let buildPromise = null;

function needsAuHostBuild() {
  if (!fs.existsSync(AU_HOST_SRC)) return false;
  if (!fs.existsSync(AU_HOST_BIN)) return true;
  try {
    return fs.statSync(AU_HOST_SRC).mtimeMs > fs.statSync(AU_HOST_BIN).mtimeMs;
  } catch (_) {
    return true;
  }
}

async function ensureAuHostBuilt() {
  if (process.platform !== 'darwin') return false;
  if (!needsAuHostBuild()) return fs.existsSync(AU_HOST_BIN);
  if (buildPromise) return buildPromise;

  buildPromise = new Promise((resolve) => {
    const tmpBin = `${AU_HOST_BIN}.tmp.${process.pid}`;
    console.log(`→ Building AU Host (${path.relative(process.cwd(), AU_HOST_SRC)})...`);
    execFile(
      'swiftc',
      ['-O', AU_HOST_SRC, '-o', tmpBin],
      { maxBuffer: 10 * 1024 * 1024 },
      (err, _stdout, stderr) => {
        if (err) {
          try { if (fs.existsSync(tmpBin)) fs.unlinkSync(tmpBin); } catch (_) {}
          console.warn(`→ Failed to compile AU Host: ${err.message}`);
          if (stderr && stderr.trim()) {
            console.warn(stderr.trim().split('\n').slice(0, 6).join('\n'));
          }
          console.warn('→ On macOS, install Xcode Command Line Tools with: xcode-select --install');
          resolve(fs.existsSync(AU_HOST_BIN));
          return;
        }
        try {
          fs.renameSync(tmpBin, AU_HOST_BIN);
          console.log(`→ Built AU Host binary at ${AU_HOST_BIN}`);
          resolve(true);
        } catch (renameErr) {
          try { if (fs.existsSync(tmpBin)) fs.unlinkSync(tmpBin); } catch (_) {}
          console.warn(`→ Failed to install compiled AU Host binary: ${renameErr.message}`);
          resolve(fs.existsSync(AU_HOST_BIN));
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

function httpRequest(method, urlPath, bodyObj = null, timeoutMs = 1500) {
  return new Promise((resolve, reject) => {
    const payload = bodyObj ? JSON.stringify(bodyObj) : null;
    const req = http.request(
      {
        hostname: '127.0.0.1',
        port: AU_HOST_PORT,
        path: urlPath,
        method,
        timeout: timeoutMs,
        headers: payload
          ? {
              'Content-Type': 'application/json',
              'Content-Length': Buffer.byteLength(payload),
            }
          : {},
      },
      (res) => {
        const chunks = [];
        res.on('data', (c) => chunks.push(c));
        res.on('end', () => {
          const text = Buffer.concat(chunks).toString('utf8');
          try {
            resolve({ status: res.statusCode, data: JSON.parse(text) });
          } catch (_) {
            resolve({ status: res.statusCode, data: text });
          }
        });
      }
    );
    req.on('timeout', () => {
      req.destroy(new Error('AU host request timed out'));
    });
    req.on('error', reject);
    if (payload) req.write(payload);
    req.end();
  });
}

async function getAuHostHealth() {
  try {
    const res = await httpRequest('GET', '/status', null, 1500);
    if (res.status === 200 && res.data) {
      if (
        typeof res.data.editRevision === 'number'
        && typeof res.data.outputDevice === 'string'
        && Array.isArray(res.data.outputDevices)
      ) {
        const preferred = res.data.preferredOutputDevice || '';
        const preferredUid = res.data.preferredOutputDeviceUid || '';
        const preferredAvailable = Boolean(preferred) && res.data.outputDevices.some((d) => (
          d && ((preferredUid && d.uid === preferredUid)
            || (d.name && d.name.toLowerCase() === preferred.toLowerCase()))
        ));
        if (preferredAvailable && res.data.outputDevice.toLowerCase() !== preferred.toLowerCase()) {
          httpRequest('POST', '/audio-device', {}, 500).catch(() => {});
        }
        return 'ok';
      }
      return 'stale';
    }
    return 'down';
  } catch (err) {
    if (err && typeof err.message === 'string' && err.message.includes('timed out')) {
      return 'busy';
    }
    return 'down';
  }
}

async function isAuHostAlive() {
  const health = await getAuHostHealth();
  return health === 'ok' || health === 'busy';
}

async function ensureAuHostRunning() {
  if (process.platform !== 'darwin') return false;
  const needsBuild = needsAuHostBuild();
  const health = await getAuHostHealth();
  if ((health === 'ok' || health === 'busy') && !needsBuild) return true;
  if (startPromise) return startPromise;

  startPromise = (async () => {
    let rebuilt = false;
    if (needsAuHostBuild()) {
      const ok = await ensureAuHostBuilt();
      rebuilt = ok && !needsAuHostBuild();
    }
    if (health === 'stale' || (rebuilt && health === 'ok')) {
      console.log(`→ Replacing ${rebuilt ? 'outdated' : 'stale'} AU Host process on port ${AU_HOST_PORT}`);
      if (auHostProc) {
        auHostProc.kill('SIGTERM');
        auHostProc = null;
      } else {
        await new Promise((resolve) => execFile('pkill', ['-x', 'au-host'], () => resolve()));
      }
      await new Promise((r) => setTimeout(r, 250));
    }
    if (!fs.existsSync(AU_HOST_BIN)) {
      console.warn(`→ AU Host binary not found at ${AU_HOST_BIN}`);
      return false;
    }
    if (!auHostProc) {
      console.log(`→ Starting AU Host (${AU_HOST_BIN}) on port ${AU_HOST_PORT}`);
      const proc = spawn(AU_HOST_BIN, [], {
        env: { ...process.env, CADENZA_AU_HOST_PORT: String(AU_HOST_PORT) },
        stdio: ['ignore', 'pipe', 'pipe'],
      });
      auHostProc = proc;
      proc.stdout.on('data', (d) => process.stdout.write(`[AU-Host] ${d}`));
      proc.stderr.on('data', (d) => process.stderr.write(`[AU-Host ERR] ${d}`));
      proc.on('close', (code) => {
        console.log(`AU Host exited with code ${code}`);
        if (auHostProc === proc) auHostProc = null;
      });
    }

    for (let i = 0; i < 20; i++) {
      await new Promise((r) => setTimeout(r, 150));
      if (await isAuHostAlive()) return true;
    }
    return false;
  })();

  try {
    return await startPromise;
  } finally {
    startPromise = null;
  }
}

function stopAuHost() {
  if (auHostProc) {
    auHostProc.kill('SIGTERM');
    auHostProc = null;
  }
}

module.exports = {
  AU_HOST_PORT,
  ensureAuHostBuilt,
  ensureAuHostRunning,
  httpRequest,
  stopAuHost,
};
