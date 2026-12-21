'use strict';

const { execFile } = require('child_process');

function parseChuckProbeMidiInputs(output) {
  if (!output) return [];
  const lines = String(output).split(/\r?\n/);
  const inputs = [];
  const seen = new Set();
  let inInputsSection = false;

  for (const rawLine of lines) {
    const line = rawLine.replace(/^\[chuck\]:\s*/, '');
    if (/MIDI inputs/i.test(line) && /------\(/.test(line)) {
      inInputsSection = true;
      continue;
    }
    if (inInputsSection && /^\s*------\(/.test(line)) {
      break;
    }
    if (!inInputsSection) continue;
    const match = line.match(/^\s*\[\d+\]\s*:\s*"(.*)"\s*$/);
    if (match) {
      const name = match[1].trim();
      if (name && !seen.has(name)) {
        seen.add(name);
        inputs.push(name);
      }
    }
  }
  return inputs;
}

function filterMidiKeyboards(rawInputs, catalog) {
  if (!Array.isArray(rawInputs)) return [];
  const synthMeta = (catalog && catalog.synthMeta) || {};
  const knownKeyboards = new Map();
  const excludedDevices = new Set();
  const nonKeyboardBases = [];

  let orderIdx = 0;
  for (const [uiName, meta] of Object.entries(synthMeta)) {
    if (!meta || !meta.deviceName) continue;
    const lowerDev = String(meta.deviceName).trim().toLowerCase();
    if (!lowerDev) continue;
    if (meta.hasKeyboard === true) {
      const label = uiName === 'Moog' ? 'Moog Messenger' : uiName;
      knownKeyboards.set(lowerDev, { label, order: orderIdx++ });
    } else {
      excludedDevices.add(lowerDev);
      if (lowerDev.endsWith(' midi in')) {
        excludedDevices.add(lowerDev.slice(0, -' midi in'.length) + ' midi out');
      }
      if (!lowerDev.startsWith('iac driver')) {
        nonKeyboardBases.push(lowerDev);
      }
    }
  }

  const items = [];
  for (const raw of rawInputs) {
    const rawName = String(raw || '').trim();
    if (!rawName) continue;
    const lower = rawName.toLowerCase();
    if (lower.startsWith('iac driver')) continue;
    if (lower.includes('launch control')) continue;
    if (excludedDevices.has(lower)) continue;
    if (nonKeyboardBases.some((base) => lower === `${base} ctrl`)) continue;

    const known = knownKeyboards.get(lower);
    if (known) {
      items.push({
        id: rawName,
        label: known.label,
        midiName: rawName,
        known: true,
        order: known.order,
      });
    } else {
      items.push({
        id: rawName,
        label: rawName,
        midiName: rawName,
        known: false,
        order: 1000,
      });
    }
  }

  items.sort((a, b) => {
    if (a.known !== b.known) return a.known ? -1 : 1;
    if (a.order !== b.order) return a.order - b.order;
    return a.label.toLowerCase().localeCompare(b.label.toLowerCase());
  });

  return items.map(({ id, label, midiName }) => ({ id, label, midiName }));
}

function listMidiKeyboards(catalog) {
  return new Promise((resolve) => {
    execFile('chuck', ['--probe'], { timeout: 3000, maxBuffer: 2 * 1024 * 1024 }, (err, stdout, stderr) => {
      if (err && !stdout && !stderr) {
        console.warn('MIDI discovery failed (chuck --probe):', err.message);
        resolve([]);
        return;
      }
      const combined = `${stdout || ''}\n${stderr || ''}`;
      const rawInputs = parseChuckProbeMidiInputs(combined);
      resolve(filterMidiKeyboards(rawInputs, catalog));
    });
  });
}

module.exports = {
  parseChuckProbeMidiInputs,
  filterMidiKeyboards,
  listMidiKeyboards,
};
