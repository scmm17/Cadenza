'use strict';

const fs = require('fs');
const path = require('path');
const { normalizeSongName } = require('./patch-sets');

const MUSIC_DIR = path.join(__dirname, '..', '..', 'music');
const RANDOM_NAME = 'Random';

function sanitizeSequenceName(raw) {
  return String(raw == null ? '' : raw).trim().replace(/[\/\\:*?"<>|]/g, '');
}

function isRandomName(name) {
  return String(name || '').trim().toLowerCase() === 'random';
}

function getSequencesDir(rawSongName) {
  const songName = normalizeSongName(rawSongName);
  if (!songName) return '';
  return path.join(MUSIC_DIR, `${songName}.sequences`);
}

function stripOuterQuotes(s) {
  const t = String(s || '').trim();
  if (t.length >= 2 && t.startsWith('"') && t.endsWith('"')) {
    return t.slice(1, -1).replace(/'/g, '"');
  }
  return t;
}

function parseSequenceYaml(filePath) {
  const fallbackName = path.basename(filePath, '.yaml');
  try {
    const lines = fs.readFileSync(filePath, 'utf8').split(/\r?\n/);
    let seqName = fallbackName;
    let inFragments = false;
    let fragmentsIndent = -1;
    const fragments = [];

    for (const rawLine of lines) {
      const line = rawLine.replace(/\s+$/, '');
      const trimmed = line.trim();
      if (!trimmed || trimmed.startsWith('#')) continue;
      const indent = line.search(/\S/);

      if (inFragments) {
        if (trimmed.startsWith('-')) {
          if (fragmentsIndent < 0) fragmentsIndent = indent;
          if (indent >= fragmentsIndent) {
            const afterDash = trimmed.slice(1).trim();
            const val = stripOuterQuotes(afterDash);
            if (val) fragments.push(val);
            continue;
          }
        }
        if (indent <= fragmentsIndent || !trimmed.startsWith('-')) {
          inFragments = false;
          fragmentsIndent = -1;
        }
      }

      if (indent === 2) {
        const colon = trimmed.indexOf(':');
        if (colon >= 0) {
          const key = trimmed.slice(0, colon).trim();
          const rest = trimmed.slice(colon + 1).trim();
          if (key === 'name' && rest) {
            seqName = stripOuterQuotes(rest) || fallbackName;
          } else if (key === 'fragments') {
            inFragments = true;
            fragmentsIndent = -1;
          }
        }
      }
    }

    return { name: seqName, fragments };
  } catch (err) {
    console.warn(`Failed to parse sequence file ${filePath}:`, err.message);
    return { name: fallbackName, fragments: [] };
  }
}

function serializeSequenceYaml(name, fragments) {
  const esc = (s) => '"' + String(s == null ? '' : s).replace(/"/g, "'") + '"';
  const lines = [
    'sequence:',
    `  name: ${esc(name)}`,
  ];
  if (!Array.isArray(fragments) || fragments.length === 0) {
    lines.push('  fragments: []');
  } else {
    lines.push('  fragments:');
    for (const frag of fragments) {
      if (frag != null && String(frag).trim() !== '') {
        lines.push(`    - ${esc(frag)}`);
      }
    }
  }
  return lines.join('\n') + '\n';
}

function getSequencesInfo(rawSongName) {
  const songName = normalizeSongName(rawSongName);
  if (!songName) {
    return { songName: '', sequences: [], defaultSequence: RANDOM_NAME };
  }
  const seqDir = getSequencesDir(songName);
  if (!seqDir || !fs.existsSync(seqDir)) {
    return { songName, sequences: [], defaultSequence: RANDOM_NAME };
  }

  try {
    const entries = fs.readdirSync(seqDir)
      .filter((f) => f.endsWith('.yaml') && !isRandomName(f.slice(0, -5)))
      .sort((a, b) => a.slice(0, -5).toLowerCase().localeCompare(b.slice(0, -5).toLowerCase()));

    const sequences = entries.map((f) => {
      const fileBase = f.slice(0, -5);
      const parsed = parseSequenceYaml(path.join(seqDir, f));
      return {
        name: fileBase,
        fragments: parsed.fragments,
      };
    });

    const names = new Set(sequences.map((s) => s.name));
    const defaultMetaPath = path.join(seqDir, '.default');
    let defaultSequence = RANDOM_NAME;
    if (fs.existsSync(defaultMetaPath)) {
      const candidate = fs.readFileSync(defaultMetaPath, 'utf8').trim();
      if (candidate && (candidate === RANDOM_NAME || names.has(candidate))) {
        defaultSequence = candidate;
      }
    }

    return { songName, sequences, defaultSequence };
  } catch (err) {
    console.error(`Failed to read sequences for ${songName}:`, err.message);
    return { songName, sequences: [], defaultSequence: RANDOM_NAME };
  }
}

function saveSequence(songName, payload, lastState, chuckClient, broadcast) {
  const normSong = normalizeSongName(songName);
  if (!normSong) {
    return { ok: false, error: 'No active song loaded.' };
  }

  const rawName = payload && payload.name;
  const originalName = payload && payload.originalName ? sanitizeSequenceName(payload.originalName) : '';
  const name = sanitizeSequenceName(rawName);
  const rawFrags = payload && Array.isArray(payload.fragments) ? payload.fragments : [];
  const fragments = rawFrags.map((f) => String(f || '').trim()).filter(Boolean);
  const activate = Boolean(payload && payload.activate);

  if (!name) {
    return { ok: false, error: 'Please enter a sequence name.' };
  }
  if (isRandomName(name)) {
    return { ok: false, error: '"Random" is reserved for the default transition mode.' };
  }
  if (fragments.length === 0) {
    return { ok: false, error: 'Add at least one fragment to the sequence.' };
  }

  const info = getSequencesInfo(normSong);
  const collision = info.sequences.find(
    (s) => s.name.toLowerCase() === name.toLowerCase()
      && (!originalName || s.name.toLowerCase() !== originalName.toLowerCase())
  );
  if (collision) {
    return { ok: false, error: `A sequence named "${collision.name}" already exists.` };
  }

  const seqDir = getSequencesDir(normSong);
  const destPath = path.join(seqDir, `${name}.yaml`);
  const oldPath = originalName ? path.join(seqDir, `${originalName}.yaml`) : '';

  try {
    fs.mkdirSync(seqDir, { recursive: true });

    // Handle case-only rename safely on case-insensitive macOS filesystems
    if (oldPath && originalName !== name && fs.existsSync(oldPath)) {
      if (originalName.toLowerCase() === name.toLowerCase()) {
        const caseTmpPath = path.join(seqDir, `.__rename_tmp_${Date.now()}.yaml`);
        fs.renameSync(oldPath, caseTmpPath);
        fs.renameSync(caseTmpPath, destPath);
      }
    }

    const tmpPath = path.join(seqDir, `.__save_tmp_${Date.now()}.yaml`);
    fs.writeFileSync(tmpPath, serializeSequenceYaml(name, fragments), 'utf8');
    fs.renameSync(tmpPath, destPath);

    if (oldPath && originalName.toLowerCase() !== name.toLowerCase() && fs.existsSync(oldPath)) {
      fs.unlinkSync(oldPath);
    }

    let defName = info.defaultSequence || RANDOM_NAME;
    const defaultMetaPath = path.join(seqDir, '.default');
    if (originalName && originalName !== name && defName === originalName) {
      defName = name;
      fs.writeFileSync(defaultMetaPath, defName + '\n', 'utf8');
    }

    const activeName = (lastState && lastState.sequenceName) || RANDOM_NAME;
    const shouldActivate = activate || (originalName && activeName === originalName) || activeName === name;

    if (shouldActivate) {
      console.log(`→ ChucK: /cadenza/loadSequence "${name}"`);
      chuckClient.send('/cadenza/loadSequence', name);
      if (lastState) {
        lastState.sequenceName = name;
        lastState.defaultSequenceName = defName;
        broadcast({ type: 'state', data: lastState });
      }
    } else if (originalName && originalName !== name && defName === name) {
      chuckClient.send('/cadenza/setSequenceName', String(activeName), String(defName));
      if (lastState) {
        lastState.defaultSequenceName = defName;
        broadcast({ type: 'state', data: lastState });
      }
    }

    broadcast({ type: 'sequences', data: getSequencesInfo(normSong) });
    return { ok: true, name };
  } catch (err) {
    console.error('Failed to save sequence:', err.message);
    return { ok: false, error: err.message || 'Failed to save sequence.' };
  }
}

function selectSequence(songName, name, lastState, chuckClient, broadcast) {
  const normSong = normalizeSongName(songName);
  if (!normSong) return;
  const target = (!name || isRandomName(name)) ? RANDOM_NAME : String(name);
  console.log(`→ ChucK: /cadenza/loadSequence "${target}"`);
  chuckClient.send('/cadenza/loadSequence', target);
  if (lastState) {
    lastState.sequenceName = target;
    broadcast({ type: 'state', data: lastState });
  }
  broadcast({ type: 'sequences', data: getSequencesInfo(normSong) });
}

function renameSequence(songName, oldName, rawNewName, lastState, chuckClient, broadcast) {
  const normSong = normalizeSongName(songName);
  const info = getSequencesInfo(normSong);
  const newName = sanitizeSequenceName(rawNewName);

  if (!normSong || !oldName || isRandomName(oldName) || !newName || isRandomName(newName) || newName === oldName) {
    broadcast({ type: 'sequences', data: info });
    return;
  }

  const collision = info.sequences.find(
    (s) => s.name.toLowerCase() === newName.toLowerCase() && s.name !== oldName
  );
  if (collision) {
    console.warn(`Cannot rename sequence to existing name "${newName}"`);
    broadcast({ type: 'sequences', data: info });
    return;
  }

  const seqDir = getSequencesDir(normSong);
  const oldPath = path.join(seqDir, `${oldName}.yaml`);
  const newPath = path.join(seqDir, `${newName}.yaml`);

  try {
    let parsedFragments = [];
    if (fs.existsSync(oldPath)) {
      parsedFragments = parseSequenceYaml(oldPath).fragments;
      if (oldName.toLowerCase() === newName.toLowerCase()) {
        const tmpRename = path.join(seqDir, `.__rename_tmp_${Date.now()}.yaml`);
        fs.renameSync(oldPath, tmpRename);
        fs.renameSync(tmpRename, newPath);
      } else {
        fs.renameSync(oldPath, newPath);
      }
      const tmpWrite = path.join(seqDir, `.__write_tmp_${Date.now()}.yaml`);
      fs.writeFileSync(tmpWrite, serializeSequenceYaml(newName, parsedFragments), 'utf8');
      fs.renameSync(tmpWrite, newPath);
    }

    let defName = info.defaultSequence || RANDOM_NAME;
    if (defName === oldName) {
      defName = newName;
      fs.writeFileSync(path.join(seqDir, '.default'), defName + '\n', 'utf8');
    }

    const curName = (lastState && lastState.sequenceName === oldName)
      ? newName
      : ((lastState && lastState.sequenceName) || RANDOM_NAME);

    chuckClient.send('/cadenza/setSequenceName', String(curName), String(defName));
    if (lastState) {
      lastState.sequenceName = curName;
      lastState.defaultSequenceName = defName;
      broadcast({ type: 'state', data: lastState });
    }
  } catch (err) {
    console.error('Failed to rename sequence:', err.message);
  }
  broadcast({ type: 'sequences', data: getSequencesInfo(normSong) });
}

function setDefaultSequence(songName, name, lastState, chuckClient, broadcast) {
  const normSong = normalizeSongName(songName);
  if (!normSong) return;
  const info = getSequencesInfo(normSong);
  const target = (!name || isRandomName(name)) ? RANDOM_NAME : String(name);
  if (target !== RANDOM_NAME && !info.sequences.some((s) => s.name === target)) {
    broadcast({ type: 'sequences', data: info });
    return;
  }

  const seqDir = getSequencesDir(normSong);
  try {
    if (target !== RANDOM_NAME || fs.existsSync(seqDir)) {
      fs.mkdirSync(seqDir, { recursive: true });
      fs.writeFileSync(path.join(seqDir, '.default'), target + '\n', 'utf8');
    }
    const curName = (lastState && lastState.sequenceName) || RANDOM_NAME;
    chuckClient.send('/cadenza/setSequenceName', String(curName), String(target));
    if (lastState) {
      lastState.defaultSequenceName = target;
      broadcast({ type: 'state', data: lastState });
    }
  } catch (err) {
    console.error('Failed to set default sequence:', err.message);
  }
  broadcast({ type: 'sequences', data: getSequencesInfo(normSong) });
}

function deleteSequence(songName, name, lastState, chuckClient, broadcast) {
  const normSong = normalizeSongName(songName);
  if (!normSong || !name || isRandomName(name)) return;

  const info = getSequencesInfo(normSong);
  const seqDir = getSequencesDir(normSong);
  const targetPath = path.join(seqDir, `${name}.yaml`);

  try {
    if (fs.existsSync(targetPath)) {
      fs.unlinkSync(targetPath);
    }

    let newDefault = info.defaultSequence || RANDOM_NAME;
    if (newDefault === name) {
      newDefault = RANDOM_NAME;
      if (fs.existsSync(seqDir)) {
        fs.writeFileSync(path.join(seqDir, '.default'), RANDOM_NAME + '\n', 'utf8');
      }
    }

    const curName = (lastState && lastState.sequenceName) || RANDOM_NAME;
    if (curName === name) {
      console.log(`→ ChucK: /cadenza/loadSequence "${RANDOM_NAME}"`);
      chuckClient.send('/cadenza/setSequenceName', RANDOM_NAME, String(newDefault));
      chuckClient.send('/cadenza/loadSequence', RANDOM_NAME);
      if (lastState) {
        lastState.sequenceName = RANDOM_NAME;
        lastState.defaultSequenceName = newDefault;
        broadcast({ type: 'state', data: lastState });
      }
    } else {
      chuckClient.send('/cadenza/setSequenceName', String(curName), String(newDefault));
      if (lastState) {
        lastState.defaultSequenceName = newDefault;
        broadcast({ type: 'state', data: lastState });
      }
    }
  } catch (err) {
    console.error('Failed to delete sequence:', err.message);
  }
  broadcast({ type: 'sequences', data: getSequencesInfo(normSong) });
}

module.exports = {
  RANDOM_NAME,
  sanitizeSequenceName,
  isRandomName,
  parseSequenceYaml,
  serializeSequenceYaml,
  getSequencesInfo,
  saveSequence,
  selectSequence,
  renameSequence,
  setDefaultSequence,
  deleteSequence,
};
