'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');

function getLocalPrefsPath() {
  if (process.env.CADENZA_LOCAL_PREFS_PATH && process.env.CADENZA_LOCAL_PREFS_PATH.trim()) {
    return process.env.CADENZA_LOCAL_PREFS_PATH.trim();
  }
  if (process.platform === 'darwin') {
    return path.join(os.homedir(), 'Library', 'Application Support', 'Cadenza', 'preferences.json');
  }
  return path.join(os.homedir(), '.config', 'cadenza', 'preferences.json');
}

function readLocalPrefs() {
  const prefsPath = getLocalPrefsPath();
  try {
    if (!fs.existsSync(prefsPath)) return {};
    const raw = fs.readFileSync(prefsPath, 'utf8');
    const parsed = JSON.parse(raw);
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed) ? parsed : {};
  } catch (_) {
    return {};
  }
}

function writeLocalPrefs(patch) {
  const prefsPath = getLocalPrefsPath();
  const dir = path.dirname(prefsPath);
  fs.mkdirSync(dir, { recursive: true });
  const existing = readLocalPrefs();
  const merged = Object.assign({}, existing, patch || {});
  const tmpPath = `${prefsPath}.tmp.${process.pid}.${Date.now()}`;
  fs.writeFileSync(tmpPath, `${JSON.stringify(merged, null, 2)}\n`, 'utf8');
  fs.renameSync(tmpPath, prefsPath);
  return merged;
}

function getPreferredAudioOutput() {
  const prefs = readLocalPrefs();
  return {
    name: typeof prefs.arturiaOutputDevice === 'string' ? prefs.arturiaOutputDevice : '',
    uid: typeof prefs.arturiaOutputDeviceUid === 'string' ? prefs.arturiaOutputDeviceUid : '',
  };
}

function setPreferredAudioOutput({ name = '', uid = '' } = {}) {
  const cleanName = String(name || '').trim();
  const cleanUid = String(uid || '').trim();
  writeLocalPrefs({
    arturiaOutputDevice: cleanName,
    arturiaOutputDeviceUid: cleanUid,
  });
  return { name: cleanName, uid: cleanUid };
}

module.exports = {
  getLocalPrefsPath,
  readLocalPrefs,
  writeLocalPrefs,
  getPreferredAudioOutput,
  setPreferredAudioOutput,
};
