import { state } from './state.js';
import { DEVICE_COLORS, isDrumDevice } from './piano-roll.js';

export const TICKS_PER_BEAT = 12;
export const TICKS_PER_BAR = 48;

// Chromatic spelling: C, C#, D, Eb, E, F, F#, G, Ab, A, Bb, B
const CHROMATIC_TABLE = [
  { letter: 0, acc: null }, // C
  { letter: 0, acc: '#' },  // C#
  { letter: 1, acc: null }, // D
  { letter: 2, acc: 'b' },  // Eb
  { letter: 2, acc: null }, // E
  { letter: 3, acc: null }, // F
  { letter: 3, acc: '#' },  // F#
  { letter: 4, acc: null }, // G
  { letter: 5, acc: 'b' },  // Ab
  { letter: 5, acc: null }, // A
  { letter: 6, acc: 'b' },  // Bb
  { letter: 6, acc: null }, // B
];

const DURATION_TABLE = [
  { ticks: 48, type: 'whole',            hollow: true,  hasStem: false, beams: 0, dots: 0, tuplet: 0 },
  { ticks: 36, type: 'dotted-half',      hollow: true,  hasStem: true,  beams: 0, dots: 1, tuplet: 0 },
  { ticks: 24, type: 'half',             hollow: true,  hasStem: true,  beams: 0, dots: 0, tuplet: 0 },
  { ticks: 18, type: 'dotted-quarter',   hollow: false, hasStem: true,  beams: 0, dots: 1, tuplet: 0 },
  { ticks: 12, type: 'quarter',          hollow: false, hasStem: true,  beams: 0, dots: 0, tuplet: 0 },
  { ticks: 9,  type: 'dotted-eighth',    hollow: false, hasStem: true,  beams: 1, dots: 1, tuplet: 0 },
  { ticks: 6,  type: 'eighth',           hollow: false, hasStem: true,  beams: 1, dots: 0, tuplet: 0 },
  { ticks: 4,  type: 'triplet-eighth',   hollow: false, hasStem: true,  beams: 1, dots: 0, tuplet: 3 },
  { ticks: 3,  type: 'sixteenth',        hollow: false, hasStem: true,  beams: 2, dots: 0, tuplet: 0 },
  { ticks: 2,  type: 'triplet-sixteenth',hollow: false, hasStem: true,  beams: 2, dots: 0, tuplet: 3 },
];

// Percussion staff positions (relative to percussion center step = 0, each 1 = half-space)
// Center line = 0, bottom line = -4, top line = +4
const DRUM_STAFF_MAP = {
  36: { step: -3, head: 'normal', stemDir: -1 }, // Bass Drum (bottom space)
  35: { step: -3, head: 'normal', stemDir: -1 },
  41: { step: -2, head: 'normal', stemDir: 1 },  // Low Floor Tom
  45: { step: -1, head: 'normal', stemDir: 1 },  // Low Tom
  40: { step: 1,  head: 'normal', stemDir: 1 },  // Snare Drum (3rd space)
  38: { step: 1,  head: 'normal', stemDir: 1 },
  39: { step: 1,  head: 'x',      stemDir: 1 },  // Clap
  47: { step: 2,  head: 'normal', stemDir: 1 },  // Mid Tom
  50: { step: 3,  head: 'normal', stemDir: 1 },  // Hi Tom
  42: { step: 5,  head: 'x',      stemDir: 1 },  // Closed Hat (above top line)
  44: { step: 5,  head: 'x',      stemDir: 1 },  // Pedal Hat
  46: { step: 5,  head: 'x-open', stemDir: 1 },  // Open Hat
  49: { step: 6,  head: 'x',      stemDir: 1 },  // Crash Cymbal
  51: { step: 6,  head: 'x',      stemDir: 1 },  // Ride Cymbal
};

const KEYBOARD_CLEF_KEYWORDS = /piano|wurli|epiano|rhodes|organ|b-3|b3|clav|harp|harpsichord|celesta/i;

export function midiToDiatonic(midi) {
  const m = Math.max(0, Math.min(127, Math.round(midi)));
  const pc = ((m % 12) + 12) % 12;
  const octave = Math.floor(m / 12) - 1;
  const entry = CHROMATIC_TABLE[pc];
  const step = octave * 7 + entry.letter;
  return { step, letter: entry.letter, octave, acc: entry.acc };
}

export function quantizeDurationTicks(rawTicks) {
  const t = Math.max(1, Number(rawTicks) || 1);
  let best = DURATION_TABLE[DURATION_TABLE.length - 1];
  let bestDist = Infinity;
  for (const cand of DURATION_TABLE) {
    const dist = Math.abs(t - cand.ticks);
    if (dist < bestDist || (dist === bestDist && cand.tuplet === 0 && best.tuplet !== 0)) {
      bestDist = dist;
      best = cand;
    }
  }
  return { ...best };
}

function quantizeBarCapped(rawTicks, maxRemaining) {
  const cap = Math.max(2, maxRemaining);
  let best = null;
  let bestDist = Infinity;
  for (const cand of DURATION_TABLE) {
    if (cand.ticks <= cap) {
      const dist = Math.abs(rawTicks - cand.ticks);
      if (dist < bestDist || (dist === bestDist && cand.tuplet === 0 && best && best.tuplet !== 0)) {
        bestDist = dist;
        best = cand;
      }
    }
  }
  if (!best) {
    best = DURATION_TABLE[DURATION_TABLE.length - 1];
  }
  return { ...best };
}

export function splitNoteByBars(startTick, endTick) {
  const sTick = Math.max(0, Math.round(startTick));
  const eTick = Math.max(sTick + 2, Math.round(endTick));
  const segments = [];
  let cur = sTick;
  while (cur < eTick) {
    const bar = Math.floor(cur / TICKS_PER_BAR);
    const barEnd = (bar + 1) * TICKS_PER_BAR;
    const segEnd = Math.min(eTick, barEnd);
    const rawTicks = segEnd - cur;
    const maxRemaining = barEnd - cur;
    const quant = quantizeBarCapped(rawTicks, maxRemaining);
    segments.push({
      bar,
      startTick: cur,
      rawTicks,
      quant,
      tiedFromPrev: cur > sTick,
      tiedToNext: segEnd < eTick,
    });
    cur = segEnd;
  }
  return segments;
}

export function classifyDeviceClef(midiNotes, isDrum, uiName = '', patchName = '', prevClef = null) {
  if (isDrum) return 'percussion';
  if (!Array.isArray(midiNotes) || midiNotes.length === 0) {
    return prevClef || 'treble';
  }
  let minMidi = Infinity;
  let maxMidi = -Infinity;
  const sorted = [];
  for (const m of midiNotes) {
    if (!Number.isFinite(m)) continue;
    if (m < minMidi) minMidi = m;
    if (m > maxMidi) maxMidi = m;
    sorted.push(m);
  }
  if (sorted.length === 0) return prevClef || 'treble';
  sorted.sort((a, b) => a - b);
  const medianMidi = sorted[Math.floor(sorted.length / 2)];
  const combinedName = `${uiName || ''} ${patchName || ''}`;
  const isKeyboardLike = KEYBOARD_CLEF_KEYWORDS.test(combinedName);

  if (
    (minMidi <= 55 && maxMidi >= 64) ||
    (minMidi <= 53 && maxMidi >= 60) ||
    (minMidi < 60 && maxMidi >= 67) ||
    (isKeyboardLike && minMidi < 60 && maxMidi >= 60) ||
    (prevClef === 'grand' && minMidi < 60 && maxMidi >= 60)
  ) {
    return 'grand';
  }
  if (maxMidi <= 64 && (minMidi < 57 || medianMidi < 60)) {
    return 'bass';
  }
  return 'treble';
}

function getBeatGroupIndex(startTick, quantTicks) {
  const barTick = ((startTick % TICKS_PER_BAR) + TICKS_PER_BAR) % TICKS_PER_BAR;
  if (quantTicks === 6) {
    return Math.floor(barTick / 24); // half-bar (beats 1-2 vs 3-4)
  }
  return Math.floor(barTick / TICKS_PER_BEAT); // single beat
}

export function groupChordsAndBeams(segments) {
  if (!Array.isArray(segments) || segments.length === 0) {
    return { events: [], beamGroups: [] };
  }

  const byKey = new Map();
  for (const seg of segments) {
    const key = `${seg.startTick}:${seg.quant.ticks}`;
    let ev = byKey.get(key);
    if (!ev) {
      ev = {
        bar: seg.bar,
        startTick: seg.startTick,
        quant: seg.quant,
        notes: [],
        createdMs: seg.createdMs || 0,
        live: Boolean(seg.live),
        beamGroupId: -1,
      };
      byKey.set(key, ev);
    } else {
      if ((seg.createdMs || 0) > ev.createdMs) ev.createdMs = seg.createdMs;
      if (seg.live) ev.live = true;
    }
    ev.notes.push(seg);
  }

  const events = Array.from(byKey.values());
  events.sort((a, b) => (a.startTick - b.startTick) || (a.quant.ticks - b.quant.ticks));

  for (const ev of events) {
    ev.notes.sort((a, b) => a.step - b.step);
    for (let i = 0; i < ev.notes.length; i++) {
      ev.notes[i].secondOffset = false;
    }
    for (let i = 1; i < ev.notes.length; i++) {
      if (Math.abs(ev.notes[i].step - ev.notes[i - 1].step) === 1 && !ev.notes[i - 1].secondOffset) {
        ev.notes[i].secondOffset = true;
      }
    }
  }

  const beamGroups = [];
  let i = 0;
  while (i < events.length) {
    const first = events[i];
    if (first.quant.beams < 1) {
      i++;
      continue;
    }
    const group = [i];
    let j = i + 1;
    while (j < events.length) {
      const prev = events[group[group.length - 1]];
      const next = events[j];
      if (next.bar !== prev.bar) break;
      if (next.quant.beams < 1 || next.quant.ticks !== prev.quant.ticks) break;
      if (getBeatGroupIndex(next.startTick, next.quant.ticks) !== getBeatGroupIndex(prev.startTick, prev.quant.ticks)) {
        break;
      }
      if (next.startTick <= prev.startTick || next.startTick > prev.startTick + prev.quant.ticks + 1) {
        break;
      }
      group.push(j);
      j++;
    }
    if (group.length >= 2) {
      const gid = beamGroups.length;
      for (const idx of group) {
        events[idx].beamGroupId = gid;
      }
      beamGroups.push(group);
      i = j;
    } else {
      i++;
    }
  }

  return { events, beamGroups };
}

// ── Musical Clock & Note Store ─────────────────────────────────────────────

const recordedNotes = [];
const activeNotes = new Map();
const openDrumHitsByDev = new Map();
const deviceClefMemory = new Map();

let currentBeat = 0;
let lastFrameMs = null;
let hasBeatAnchor = false;

function getEffectiveBpm() {
  const raw = state.chuckState && state.chuckState.bpm != null ? Number(state.chuckState.bpm) : 120;
  return Math.max(20, Math.min(300, Number.isFinite(raw) ? raw : 120));
}

function isPlaybackPaused() {
  return Boolean(state.chuckState && state.chuckState.isPaused);
}

export function notationClearNotes() {
  recordedNotes.length = 0;
  activeNotes.clear();
  openDrumHitsByDev.clear();
  deviceClefMemory.clear();
  currentBeat = 0;
  lastFrameMs = null;
  hasBeatAnchor = false;
}

export function notationAdvanceClock(nowMs = performance.now()) {
  if (lastFrameMs === null) {
    lastFrameMs = nowMs;
    return currentBeat;
  }
  const dtMs = Math.max(0, Math.min(250, nowMs - lastFrameMs));
  lastFrameMs = nowMs;
  if (hasBeatAnchor && !isPlaybackPaused()) {
    const bpm = getEffectiveBpm();
    currentBeat += (dtMs / 1000) * (bpm / 60);
  }
  return currentBeat;
}

function finalizeOpenDrumHitsBefore(dev, newStartTick) {
  const list = openDrumHitsByDev.get(dev);
  if (!list || list.length === 0) return;
  const remaining = [];
  for (const hit of list) {
    if (hit.startTick < newStartTick) {
      const endTick = Math.min(newStartTick, hit.startTick + TICKS_PER_BEAT);
      hit.endTick = Math.max(hit.startTick + 2, endTick);
      hit.endBeat = hit.endTick / TICKS_PER_BEAT;
    } else {
      remaining.push(hit);
    }
  }
  if (remaining.length > 0) openDrumHitsByDev.set(dev, remaining);
  else openDrumHitsByDev.delete(dev);
}

export function notationOnNoteOn(dev, note, vel = 100) {
  const nowMs = performance.now();
  notationAdvanceClock(nowMs);

  if (!hasBeatAnchor) {
    currentBeat = 0;
    hasBeatAnchor = true;
    lastFrameMs = nowMs;
  } else {
    const exactTick = currentBeat * TICKS_PER_BEAT;
    const errTicks = Math.round(exactTick) - exactTick;
    if (Math.abs(errTicks) < 0.35) {
      currentBeat += (errTicks * 0.08) / TICKS_PER_BEAT;
    }
  }

  const startTick = Math.max(0, Math.round(currentBeat * TICKS_PER_BEAT));
  const isDrum = isDrumDevice(dev);

  if (isDrum) {
    finalizeOpenDrumHitsBefore(dev, startTick);
    const hit = {
      dev,
      midi: note,
      vel,
      isDrum: true,
      startBeat: currentBeat,
      startTick,
      endBeat: null,
      endTick: null,
      createdMs: nowMs,
    };
    recordedNotes.push(hit);
    let list = openDrumHitsByDev.get(dev);
    if (!list) {
      list = [];
      openDrumHitsByDev.set(dev, list);
    }
    list.push(hit);
  } else {
    const key = `${dev}-${note}`;
    const prev = activeNotes.get(key);
    if (prev) {
      prev.endBeat = Math.max(prev.startBeat + 0.08, currentBeat);
      prev.endTick = Math.max(prev.startTick + 2, Math.round(prev.endBeat * TICKS_PER_BEAT));
      activeNotes.delete(key);
    }
    const entry = {
      dev,
      midi: note,
      vel,
      isDrum: false,
      startBeat: currentBeat,
      startTick,
      endBeat: null,
      endTick: null,
      createdMs: nowMs,
    };
    recordedNotes.push(entry);
    activeNotes.set(key, entry);
  }

  if (recordedNotes.length > 4000) {
    recordedNotes.splice(0, recordedNotes.length - 4000);
  }
}

export function notationOnNoteOff(dev, note) {
  const nowMs = performance.now();
  notationAdvanceClock(nowMs);
  if (isDrumDevice(dev)) return;

  const key = `${dev}-${note}`;
  const entry = activeNotes.get(key);
  if (entry) {
    entry.endBeat = Math.max(entry.startBeat + 0.08, currentBeat);
    entry.endTick = Math.max(entry.startTick + 2, Math.round(entry.endBeat * TICKS_PER_BEAT));
    activeNotes.delete(key);
  }
}

export function notationOnAllNotesOff(dev) {
  const nowMs = performance.now();
  notationAdvanceClock(nowMs);
  for (const [key, entry] of activeNotes.entries()) {
    if (!dev || entry.dev === dev) {
      entry.endBeat = Math.max(entry.startBeat + 0.08, currentBeat);
      entry.endTick = Math.max(entry.startTick + 2, Math.round(entry.endBeat * TICKS_PER_BEAT));
      activeNotes.delete(key);
    }
  }
}

// ── Canvas 2D Vector Engraving Helpers ─────────────────────────────────────

function getDeviceInfo(devIdx) {
  const devices = (state.chuckState && Array.isArray(state.chuckState.devices)) ? state.chuckState.devices : [];
  const dev = devices.find(d => d && d.index === devIdx) || null;
  const color = DEVICE_COLORS[(devIdx - 1) % DEVICE_COLORS.length];
  return { dev, color };
}

function getDeviceLabelLines(devIdx, dev) {
  if (!dev) return { primary: `Device ${devIdx}`, secondary: '' };
  const ui = dev.uiName || `Dev ${devIdx}`;
  const patch = dev.patchName || '';
  if (ui.toLowerCase() === 'v3' && patch) {
    return { primary: patch, secondary: 'V3' };
  }
  return { primary: ui, secondary: patch };
}

function truncateTextToWidth(ctx, text, maxW) {
  if (!text) return '';
  if (ctx.measureText(text).width <= maxW) return text;
  let s = text;
  while (s.length > 1 && ctx.measureText(s + '…').width > maxW) {
    s = s.slice(0, -1);
  }
  return s + '…';
}

function drawTrebleClef(ctx, cx, centerY, s, color) {
  ctx.save();
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  const gLineY = centerY + s; // G4 line (2nd from bottom)
  ctx.lineWidth = Math.max(1.3, s * 0.22);

  // Spiral around G4
  ctx.beginPath();
  ctx.moveTo(cx + s * 0.1, gLineY + s * 0.15);
  ctx.bezierCurveTo(cx + s * 0.55, gLineY - s * 0.5, cx - s * 0.55, gLineY - s * 0.75, cx - s * 0.65, gLineY + s * 0.1);
  ctx.bezierCurveTo(cx - s * 0.75, gLineY + s * 0.95, cx + s * 0.78, gLineY + s * 0.95, cx + s * 0.75, gLineY - s * 0.15);
  ctx.bezierCurveTo(cx + s * 0.72, gLineY - s * 1.45, cx - s * 0.5, gLineY - s * 2.3, cx - s * 0.25, gLineY - s * 3.55);
  ctx.bezierCurveTo(cx - s * 0.1, gLineY - s * 4.2, cx + s * 0.35, gLineY - s * 4.15, cx + s * 0.25, gLineY - s * 3.15);
  ctx.bezierCurveTo(cx + s * 0.18, gLineY - s * 2.35, cx - s * 0.2, gLineY - s * 1.55, cx + s * 0.08, gLineY + s * 1.65);
  ctx.bezierCurveTo(cx + s * 0.12, gLineY + s * 2.35, cx - s * 0.45, gLineY + s * 2.4, cx - s * 0.55, gLineY + s * 1.9);
  ctx.stroke();

  ctx.beginPath();
  ctx.arc(cx - s * 0.55, gLineY + s * 1.9, Math.max(1.5, s * 0.24), 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawBassClef(ctx, cx, centerY, s, color) {
  ctx.save();
  ctx.strokeStyle = color;
  ctx.fillStyle = color;
  ctx.lineCap = 'round';

  const fLineY = centerY - s; // F3 line (2nd from top)
  ctx.beginPath();
  ctx.arc(cx - s * 0.38, fLineY + s * 0.05, Math.max(1.8, s * 0.32), 0, Math.PI * 2);
  ctx.fill();

  ctx.lineWidth = Math.max(1.5, s * 0.26);
  ctx.beginPath();
  ctx.moveTo(cx - s * 0.52, fLineY + s * 0.05);
  ctx.bezierCurveTo(cx - s * 0.55, fLineY - s * 1.05, cx + s * 0.68, fLineY - s * 1.0, cx + s * 0.65, fLineY + s * 0.15);
  ctx.bezierCurveTo(cx + s * 0.62, fLineY + s * 1.25, cx - s * 0.15, fLineY + s * 2.15, cx - s * 0.72, fLineY + s * 2.65);
  ctx.stroke();

  const dotR = Math.max(1.3, s * 0.2);
  ctx.beginPath();
  ctx.arc(cx + s * 1.02, fLineY - s * 0.48, dotR, 0, Math.PI * 2);
  ctx.arc(cx + s * 1.02, fLineY + s * 0.48, dotR, 0, Math.PI * 2);
  ctx.fill();
  ctx.restore();
}

function drawPercussionClef(ctx, cx, centerY, s, color) {
  ctx.save();
  ctx.fillStyle = color;
  const barW = Math.max(2, s * 0.32);
  const barH = s * 2.0;
  ctx.fillRect(cx - barW - s * 0.18, centerY - barH / 2, barW, barH);
  ctx.fillRect(cx + s * 0.18, centerY - barH / 2, barW, barH);
  ctx.restore();
}

function drawGrandBrace(ctx, x, topY, bottomY, color) {
  ctx.save();
  ctx.strokeStyle = color;
  ctx.lineWidth = 2;
  ctx.lineCap = 'round';
  const midY = (topY + bottomY) / 2;
  const span = bottomY - topY;
  const w = Math.min(9, span * 0.11);

  ctx.beginPath();
  ctx.moveTo(x, topY);
  ctx.bezierCurveTo(x - w * 1.2, topY + span * 0.12, x + w * 0.3, midY - span * 0.12, x - w * 0.9, midY);
  ctx.bezierCurveTo(x + w * 0.3, midY + span * 0.12, x - w * 1.2, bottomY - span * 0.12, x, bottomY);
  ctx.stroke();
  ctx.restore();
}

function drawTimeSignature(ctx, cx, centerY, s, color) {
  ctx.save();
  ctx.fillStyle = color;
  ctx.globalAlpha = 0.85;
  const fontSize = Math.max(9, Math.round(s * 2.15));
  ctx.font = `700 ${fontSize}px Georgia, "Times New Roman", serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText('4', cx, centerY - s * 0.98);
  ctx.fillText('4', cx, centerY + s * 1.02);
  ctx.restore();
}

function drawAccidental(ctx, acc, x, y, s, color) {
  ctx.save();
  ctx.strokeStyle = color;
  ctx.lineCap = 'round';
  const h = s * 1.35;
  const w = s * 0.55;
  if (acc === '#') {
    ctx.lineWidth = Math.max(1, s * 0.14);
    ctx.beginPath();
    ctx.moveTo(x - w * 0.35, y - h * 0.52);
    ctx.lineTo(x - w * 0.35, y + h * 0.56);
    ctx.moveTo(x + w * 0.35, y - h * 0.56);
    ctx.lineTo(x + w * 0.35, y + h * 0.52);
    ctx.stroke();

    ctx.lineWidth = Math.max(1.4, s * 0.24);
    ctx.beginPath();
    ctx.moveTo(x - w * 0.72, y - s * 0.18);
    ctx.lineTo(x + w * 0.72, y - s * 0.34);
    ctx.moveTo(x - w * 0.72, y + s * 0.34);
    ctx.lineTo(x + w * 0.72, y + s * 0.18);
    ctx.stroke();
  } else if (acc === 'b') {
    ctx.lineWidth = Math.max(1.1, s * 0.16);
    ctx.beginPath();
    ctx.moveTo(x - w * 0.35, y - h * 0.75);
    ctx.lineTo(x - w * 0.35, y + h * 0.35);
    ctx.bezierCurveTo(x + w * 0.85, y + h * 0.2, x + w * 0.65, y - h * 0.32, x - w * 0.35, y - h * 0.05);
    ctx.stroke();
  } else if (acc === 'n') {
    ctx.lineWidth = Math.max(1, s * 0.14);
    ctx.beginPath();
    ctx.moveTo(x - w * 0.35, y - h * 0.65);
    ctx.lineTo(x - w * 0.35, y + h * 0.3);
    ctx.moveTo(x + w * 0.35, y - h * 0.3);
    ctx.lineTo(x + w * 0.35, y + h * 0.65);
    ctx.stroke();

    ctx.lineWidth = Math.max(1.3, s * 0.22);
    ctx.beginPath();
    ctx.moveTo(x - w * 0.35, y - h * 0.15);
    ctx.lineTo(x + w * 0.35, y - h * 0.28);
    ctx.moveTo(x - w * 0.35, y + h * 0.28);
    ctx.lineTo(x + w * 0.35, y + h * 0.15);
    ctx.stroke();
  }
  ctx.restore();
}

function drawFlag(ctx, x, tipY, stemDir, beams, s, color) {
  ctx.save();
  ctx.fillStyle = color;
  // dir = +1 moves down toward notehead for stem-up; dir = -1 moves up toward notehead for stem-down
  const dir = stemDir > 0 ? 1 : -1;
  const x0 = x - Math.max(0.5, s * 0.04);
  const py = (u) => tipY + dir * u * s;

  if (beams === 1) {
    ctx.beginPath();
    ctx.moveTo(x0, py(0));
    ctx.bezierCurveTo(x0 + 0.12 * s, py(0.45), x0 + 0.96 * s, py(0.80), x0 + 1.12 * s, py(1.52));
    ctx.bezierCurveTo(x0 + 1.22 * s, py(1.98), x0 + 1.04 * s, py(2.42), x0 + 0.74 * s, py(2.72));
    ctx.bezierCurveTo(x0 + 0.94 * s, py(2.36), x0 + 1.00 * s, py(1.94), x0 + 0.88 * s, py(1.52));
    ctx.bezierCurveTo(x0 + 0.72 * s, py(1.02), x0 + 0.30 * s, py(0.88), x0, py(0.84));
    ctx.closePath();
    ctx.fill();
  } else if (beams >= 2) {
    // Outer flag
    ctx.beginPath();
    ctx.moveTo(x0, py(0));
    ctx.bezierCurveTo(x0 + 0.10 * s, py(0.36), x0 + 0.88 * s, py(0.66), x0 + 1.06 * s, py(1.30));
    ctx.bezierCurveTo(x0 + 1.12 * s, py(1.56), x0 + 1.05 * s, py(1.78), x0 + 0.94 * s, py(1.94));
    ctx.bezierCurveTo(x0 + 0.98 * s, py(1.70), x0 + 0.94 * s, py(1.44), x0 + 0.86 * s, py(1.22));
    ctx.bezierCurveTo(x0 + 0.68 * s, py(0.82), x0 + 0.28 * s, py(0.66), x0, py(0.56));
    ctx.closePath();
    ctx.fill();

    // Inner flag
    ctx.beginPath();
    ctx.moveTo(x0, py(0.80));
    ctx.bezierCurveTo(x0 + 0.12 * s, py(1.16), x0 + 0.94 * s, py(1.46), x0 + 1.10 * s, py(2.10));
    ctx.bezierCurveTo(x0 + 1.18 * s, py(2.50), x0 + 1.02 * s, py(2.88), x0 + 0.74 * s, py(3.16));
    ctx.bezierCurveTo(x0 + 0.92 * s, py(2.82), x0 + 0.98 * s, py(2.44), x0 + 0.88 * s, py(2.08));
    ctx.bezierCurveTo(x0 + 0.72 * s, py(1.66), x0 + 0.30 * s, py(1.48), x0, py(1.38));
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

function stepToY(step, centerStep, centerY, s) {
  return centerY - (step - centerStep) * (s / 2);
}

function renderStaffGroup(ctx, params) {
  const {
    devIdx,
    staffRole, // 'treble' | 'bass' | 'percussion'
    centerY,
    s,
    color,
    rawSegments,
    beatToX,
    gutterW,
    playheadX,
    nowMs,
  } = params;

  const centerStep = staffRole === 'treble' ? 34 : (staffRole === 'bass' ? 22 : 0);
  const topLineY = centerY - 2 * s;
  const bottomLineY = centerY + 2 * s;

  // Map raw segments to diatonic/percussion steps + accidental resolution per bar
  const mapped = [];
  if (staffRole === 'percussion') {
    for (const seg of rawSegments) {
      const spec = DRUM_STAFF_MAP[seg.midi] || { step: 0, head: 'normal', stemDir: 1 };
      mapped.push({
        ...seg,
        step: spec.step,
        accToDraw: null,
        drumHead: spec.head,
        drumStemDir: spec.stemDir,
      });
    }
  } else {
    const sorted = rawSegments.slice().sort((a, b) => (a.startTick - b.startTick) || (a.midi - b.midi));
    const barAccState = new Map();
    for (const seg of sorted) {
      const d = midiToDiatonic(seg.midi);
      const key = `${seg.bar}:${d.step}`;
      const prevAcc = barAccState.get(key) ?? null;
      let accToDraw = null;
      if (!seg.tiedFromPrev) {
        if (d.acc !== prevAcc) {
          accToDraw = d.acc === null ? 'n' : d.acc;
          barAccState.set(key, d.acc);
        }
      }
      mapped.push({
        ...seg,
        step: d.step,
        accToDraw,
        drumHead: 'normal',
        drumStemDir: 0,
      });
    }
  }

  const { events, beamGroups } = groupChordsAndBeams(mapped);
  const rx = s * 0.62;
  const ry = s * 0.44;
  const stemLen = Math.max(s * 3.2, 18.5);

  // Compute screen coordinates & stem directions for all events
  const evGeom = events.map((ev) => {
    const x = beatToX(ev.startTick / TICKS_PER_BEAT);
    let minStep = Infinity;
    let maxStep = -Infinity;
    for (const n of ev.notes) {
      if (n.step < minStep) minStep = n.step;
      if (n.step > maxStep) maxStep = n.step;
    }
    const midStep = (minStep + maxStep) / 2;
    let stemDir = midStep >= centerStep ? -1 : 1;
    if (staffRole === 'percussion' && ev.notes.length === 1 && ev.notes[0].drumStemDir) {
      stemDir = ev.notes[0].drumStemDir;
    }
    return {
      ev,
      x,
      minStep,
      maxStep,
      midStep,
      stemDir,
      stemX: x,
      tipY: 0,
    };
  });

  // Align stem direction across each beam group
  for (const grp of beamGroups) {
    let sumOffset = 0;
    for (const idx of grp) {
      sumOffset += evGeom[idx].midStep - centerStep;
    }
    const groupStemDir = sumOffset >= 0 ? -1 : 1;
    for (const idx of grp) {
      evGeom[idx].stemDir = groupStemDir;
    }
  }

  // Finalize stemX and initial tipY
  for (const g of evGeom) {
    if (!g.ev.quant.hasStem) continue;
    g.stemX = g.stemDir > 0 ? (g.x + rx * 0.88) : (g.x - rx * 0.88);
    const outerStep = g.stemDir > 0 ? g.maxStep : g.minStep;
    const outerY = stepToY(outerStep, centerStep, centerY, s);
    let effStemLen = stemLen;
    if (g.ev.beamGroupId === -1) {
      if (g.ev.quant.beams >= 2) {
        effStemLen = Math.max(s * 3.85, 22);
      } else if (g.ev.quant.beams === 1) {
        effStemLen = Math.max(s * 3.45, 20);
      }
    }
    g.tipY = outerY - g.stemDir * effStemLen;
  }

  // Compute beam line geometry for each beam group and adjust stems to meet it
  const beamGeoms = [];
  for (const grp of beamGroups) {
    const firstG = evGeom[grp[0]];
    const lastG = evGeom[grp[grp.length - 1]];
    const stemDir = firstG.stemDir;
    const dx = Math.max(1, lastG.stemX - firstG.stemX);
    let y0 = firstG.tipY;
    let y1 = lastG.tipY;
    const maxSlopePx = Math.min(s * 1.4, dx * 0.25);
    if (Math.abs(y1 - y0) > maxSlopePx) {
      const mid = (y0 + y1) / 2;
      const half = (Math.sign(y1 - y0) * maxSlopePx) / 2;
      y0 = mid - half;
      y1 = mid + half;
    }

    // Ensure every stem in the group clears its noteheads by at least stemLen * 0.82
    let shift = 0;
    const minClear = Math.max(s * 2.5, stemLen * 0.82);
    for (const idx of grp) {
      const g = evGeom[idx];
      const t = (g.stemX - firstG.stemX) / dx;
      const beamYAtNote = y0 + (y1 - y0) * t;
      const outerStep = stemDir > 0 ? g.maxStep : g.minStep;
      const outerY = stepToY(outerStep, centerStep, centerY, s);
      if (stemDir > 0) {
        const needed = outerY - minClear;
        if (beamYAtNote > needed) shift = Math.min(shift, needed - beamYAtNote);
      } else {
        const needed = outerY + minClear;
        if (beamYAtNote < needed) shift = Math.max(shift, needed - beamYAtNote);
      }
    }
    y0 += shift;
    y1 += shift;

    for (const idx of grp) {
      const g = evGeom[idx];
      const t = (g.stemX - firstG.stemX) / dx;
      g.tipY = y0 + (y1 - y0) * t;
    }

    beamGeoms.push({
      grp,
      x0: firstG.stemX,
      y0,
      x1: lastG.stemX,
      y1,
      stemDir,
      beams: firstG.ev.quant.beams,
      tuplet: firstG.ev.quant.tuplet,
    });
  }

  // Track note coordinates for cross-bar ties
  const segDrawCoords = new Map();

  // Draw notes, ledger lines, accidentals, dots, and stems
  for (const g of evGeom) {
    const { ev, x, stemDir, stemX, tipY } = g;
    if (x < gutterW - 30 || x > playheadX + 24) continue;

    const age = nowMs - ev.createdMs;
    const flashAlpha = (age >= 0 && age < 280) ? (1 - age / 280) : 0;

    // Ledger lines for chord outer notes
    if (staffRole !== 'percussion') {
      const topStaffStep = centerStep + 4;
      const botStaffStep = centerStep - 4;
      const lw = rx * 1.65;
      ctx.save();
      ctx.strokeStyle = 'rgba(200, 190, 245, 0.55)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      if (g.maxStep >= topStaffStep + 2) {
        for (let st = topStaffStep + 2; st <= g.maxStep; st += 2) {
          const ly = stepToY(st, centerStep, centerY, s);
          ctx.moveTo(x - lw, ly);
          ctx.lineTo(x + lw, ly);
        }
      }
      if (g.minStep <= botStaffStep - 2) {
        for (let st = botStaffStep - 2; st >= g.minStep; st -= 2) {
          const ly = stepToY(st, centerStep, centerY, s);
          ctx.moveTo(x - lw, ly);
          ctx.lineTo(x + lw, ly);
        }
      }
      ctx.stroke();
      ctx.restore();
    } else {
      // Percussion ledger line for cymbal / hi-hat above top line (step >= 6)
      if (g.maxStep >= 6) {
        const ly = stepToY(6, centerStep, centerY, s);
        ctx.save();
        ctx.strokeStyle = 'rgba(200, 190, 245, 0.55)';
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(x - rx * 1.5, ly);
        ctx.lineTo(x + rx * 1.5, ly);
        ctx.stroke();
        ctx.restore();
      }
    }

    // Stem
    if (ev.quant.hasStem) {
      const anchorStep = stemDir > 0 ? g.minStep : g.maxStep;
      const anchorY = stepToY(anchorStep, centerStep, centerY, s) - stemDir * s * 0.10;
      ctx.save();
      ctx.strokeStyle = color;
      ctx.lineWidth = Math.max(1.2, s * 0.16);
      ctx.beginPath();
      ctx.moveTo(stemX, anchorY);
      ctx.lineTo(stemX, tipY);
      ctx.stroke();
      ctx.restore();

      // Isolated beamable note gets a vector flag
      if (ev.quant.beams > 0 && ev.beamGroupId === -1) {
        drawFlag(ctx, stemX, tipY, stemDir, ev.quant.beams, s, color);
      }
    }

    // Noteheads, accidentals, and rhythm dots
    let accSlot = 0;
    for (const n of ev.notes) {
      const ny = stepToY(n.step, centerStep, centerY, s);
      const headOffsetX = n.secondOffset ? (stemDir > 0 ? rx * 1.75 : -rx * 1.75) : 0;
      const nx = x + headOffsetX;
      segDrawCoords.set(n, { x: nx, y: ny, stemDir });

      if (n.accToDraw && staffRole !== 'percussion') {
        const accX = x - rx * 2.1 - accSlot * s * 0.85;
        drawAccidental(ctx, n.accToDraw, accX, ny, s, color);
        accSlot++;
      }

      ctx.save();
      if (flashAlpha > 0) {
        ctx.shadowColor = '#ffffff';
        ctx.shadowBlur = 8 * flashAlpha;
      }

      if (staffRole === 'percussion' && (n.drumHead === 'x' || n.drumHead === 'x-open')) {
        const xr = rx * 0.85;
        ctx.strokeStyle = color;
        ctx.lineWidth = Math.max(1.4, s * 0.22);
        ctx.beginPath();
        ctx.moveTo(nx - xr, ny - xr * 0.78);
        ctx.lineTo(nx + xr, ny + xr * 0.78);
        ctx.moveTo(nx - xr, ny + xr * 0.78);
        ctx.lineTo(nx + xr, ny - xr * 0.78);
        ctx.stroke();
        if (n.drumHead === 'x-open') {
          ctx.lineWidth = Math.max(1, s * 0.14);
          ctx.beginPath();
          ctx.arc(nx, ny - s * 1.05, Math.max(2, s * 0.34), 0, Math.PI * 2);
          ctx.stroke();
        }
      } else {
        ctx.translate(nx, ny);
        ctx.rotate(-0.34);
        ctx.beginPath();
        ctx.ellipse(0, 0, rx, ry, 0, 0, Math.PI * 2);
        if (ev.quant.hollow) {
          ctx.fillStyle = '#080512';
          ctx.fill();
          ctx.lineWidth = Math.max(1.5, s * 0.22);
          ctx.strokeStyle = color;
          ctx.stroke();
        } else {
          ctx.fillStyle = color;
          ctx.fill();
          if (flashAlpha > 0) {
            ctx.fillStyle = `rgba(255, 255, 255, ${flashAlpha * 0.45})`;
            ctx.fill();
          }
        }
      }
      ctx.restore();

      // Rhythm dot (avoid sitting directly on a staff line)
      if (ev.quant.dots > 0) {
        const isLine = Math.abs(n.step - centerStep) % 2 === 0;
        const dotY = isLine ? (ny - s * 0.5) : ny;
        const dotX = Math.max(nx, x) + rx * 1.55;
        ctx.save();
        ctx.fillStyle = color;
        ctx.beginPath();
        ctx.arc(dotX, dotY, Math.max(1.4, s * 0.19), 0, Math.PI * 2);
        ctx.fill();
        ctx.restore();
      }
    }
  }

  // Draw beams (primary + secondary) and triplet markers
  for (const bg of beamGeoms) {
    if (bg.x1 < gutterW - 30 || bg.x0 > playheadX + 24) continue;
    const beamThickness = Math.max(2.6, s * 0.44);
    const beamGap = Math.max(2, s * 0.56);
    const dirSign = bg.stemDir > 0 ? 1 : -1;

    ctx.save();
    ctx.fillStyle = color;
    // Primary beam
    ctx.beginPath();
    ctx.moveTo(bg.x0, bg.y0);
    ctx.lineTo(bg.x1, bg.y1);
    ctx.lineTo(bg.x1, bg.y1 + dirSign * beamThickness);
    ctx.lineTo(bg.x0, bg.y0 + dirSign * beamThickness);
    ctx.closePath();
    ctx.fill();

    // Secondary beam (16ths / triplet 16ths)
    if (bg.beams >= 2) {
      const off = dirSign * (beamThickness + beamGap * 0.55);
      ctx.beginPath();
      ctx.moveTo(bg.x0, bg.y0 + off);
      ctx.lineTo(bg.x1, bg.y1 + off);
      ctx.lineTo(bg.x1, bg.y1 + off + dirSign * beamThickness * 0.85);
      ctx.lineTo(bg.x0, bg.y0 + off + dirSign * beamThickness * 0.85);
      ctx.closePath();
      ctx.fill();
    }

    // Tuplet '3' numeral if applicable
    if (bg.tuplet === 3) {
      const mx = (bg.x0 + bg.x1) / 2;
      const my = (bg.y0 + bg.y1) / 2 - dirSign * (s * 0.9);
      ctx.font = `700 ${Math.max(9, Math.round(s * 1.15))}px "Inter", sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('3', mx, my);
    }
    ctx.restore();
  }

  // Draw curved ties across barlines between segments of the same source note
  const bySource = new Map();
  for (const seg of mapped) {
    if (!seg.sourceNote) continue;
    let arr = bySource.get(seg.sourceNote);
    if (!arr) {
      arr = [];
      bySource.set(seg.sourceNote, arr);
    }
    arr.push(seg);
  }

  ctx.save();
  ctx.strokeStyle = color;
  ctx.lineWidth = Math.max(1.3, s * 0.18);
  for (const arr of bySource.values()) {
    if (arr.length < 2) continue;
    arr.sort((a, b) => a.startTick - b.startTick);
    for (let k = 0; k < arr.length - 1; k++) {
      const c1 = segDrawCoords.get(arr[k]);
      const c2 = segDrawCoords.get(arr[k + 1]);
      if (!c1 || !c2) continue;
      if (c2.x < gutterW - 20 || c1.x > playheadX + 20) continue;
      const arcDir = c1.stemDir > 0 ? 1 : -1; // curve away from stem
      const x1 = c1.x + rx * 0.7;
      const x2 = c2.x - rx * 0.7;
      if (x2 <= x1 + 4) continue;
      const span = x2 - x1;
      const lift = Math.min(s * 1.5, Math.max(s * 0.8, span * 0.16)) * arcDir;
      const yBase = c1.y + arcDir * ry * 0.9;
      ctx.beginPath();
      ctx.moveTo(x1, yBase);
      ctx.bezierCurveTo(
        x1 + span * 0.25, yBase + lift,
        x2 - span * 0.25, yBase + lift,
        x2, yBase
      );
      ctx.stroke();
    }
  }
  ctx.restore();

  return { topLineY, bottomLineY };
}

export function renderNotationFrame(ctx, w, h, nowMs = performance.now()) {
  ctx.fillStyle = '#080512';
  ctx.fillRect(0, 0, w, h);

  const gutterW = Math.max(124, Math.min(168, Math.round(w * 0.16)));
  const rightPad = 24;
  const playheadX = Math.max(gutterW + 60, w - rightPad);
  const pxPerBeat = 48;
  const beatToX = (beat) => playheadX - (currentBeat - beat) * pxPerBeat;
  const minVisibleBeat = currentBeat - (playheadX - gutterW) / pxPerBeat;

  // Safety timeouts for stale active notes & finalize aged drum hits
  for (const [key, entry] of activeNotes.entries()) {
    if (entry.endBeat === null && (nowMs - entry.createdMs) > 15000) {
      entry.endBeat = Math.max(entry.startBeat + 0.08, currentBeat);
      entry.endTick = Math.max(entry.startTick + 2, Math.round(entry.endBeat * TICKS_PER_BEAT));
      activeNotes.delete(key);
    }
  }
  for (const [dev, list] of openDrumHitsByDev.entries()) {
    const keep = [];
    for (const hit of list) {
      if ((currentBeat - hit.startBeat) >= 1.0) {
        hit.endTick = hit.startTick + 6; // isolated drum hit defaults to eighth note
        hit.endBeat = hit.endTick / TICKS_PER_BEAT;
      } else {
        keep.push(hit);
      }
    }
    if (keep.length > 0) openDrumHitsByDev.set(dev, keep);
    else openDrumHitsByDev.delete(dev);
  }

  // Prune notes far off the left edge (keep 12 extra beats so Full Screen reveals recent bars)
  const pruneBeforeBeat = minVisibleBeat - 12;
  if (recordedNotes.length > 0 && recordedNotes[0].endBeat !== null && recordedNotes[0].endBeat < pruneBeforeBeat) {
    let firstKeep = 0;
    while (
      firstKeep < recordedNotes.length &&
      recordedNotes[firstKeep].endBeat !== null &&
      recordedNotes[firstKeep].endBeat < pruneBeforeBeat
    ) {
      firstKeep++;
    }
    if (firstKeep > 64) {
      recordedNotes.splice(0, firstKeep);
    }
  }

  // Collect notes per active device currently visible on screen
  const visibleByDev = new Map();
  for (const n of recordedNotes) {
    const isVisible = n.endBeat === null || n.endBeat >= minVisibleBeat - 0.5;
    if (!isVisible) continue;
    let list = visibleByDev.get(n.dev);
    if (!list) {
      list = [];
      visibleByDev.set(n.dev, list);
    }
    list.push(n);
  }

  const activeDevs = Array.from(visibleByDev.keys()).sort((a, b) => a - b);
  for (const knownDev of deviceClefMemory.keys()) {
    if (!visibleByDev.has(knownDev)) {
      deviceClefMemory.delete(knownDev);
    }
  }

  if (activeDevs.length === 0) {
    // Clean empty staff preview
    const midY = h / 2;
    const s = Math.max(6, Math.min(10, h / 18));
    ctx.save();
    ctx.strokeStyle = 'rgba(167, 139, 250, 0.18)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let l = -2; l <= 2; l++) {
      const y = midY + l * s;
      ctx.moveTo(gutterW, y);
      ctx.lineTo(playheadX, y);
    }
    ctx.stroke();
    ctx.fillStyle = 'rgba(149, 133, 200, 0.65)';
    ctx.font = '500 12.5px "Inter", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('Waiting for active instruments…', (gutterW + playheadX) / 2, midY - s * 3.6);
    ctx.restore();
    return;
  }

  // Classify active devices and compute proportional staff bands
  const deviceLayouts = [];
  let totalUnits = 0;
  for (const devIdx of activeDevs) {
    const notes = visibleByDev.get(devIdx);
    const { dev, color } = getDeviceInfo(devIdx);
    const isDrum = isDrumDevice(devIdx);
    const midiValues = notes.map(n => n.midi);
    const prevClef = deviceClefMemory.get(devIdx) || null;
    const clefMode = classifyDeviceClef(
      midiValues,
      isDrum,
      dev ? dev.uiName : '',
      dev ? dev.patchName : '',
      prevClef
    );
    deviceClefMemory.set(devIdx, clefMode);
    const units = clefMode === 'grand' ? 2.15 : 1.0;
    totalUnits += units;
    deviceLayouts.push({ devIdx, dev, color, notes, clefMode, units });
  }

  const topHeaderH = 22;
  const bottomPad = 10;
  const availH = Math.max(60, h - topHeaderH - bottomPad);
  const unitH = availH / totalUnits;
  const s = Math.max(4.5, Math.min(11, unitH / 8.8));

  let cursorY = topHeaderH;
  for (const item of deviceLayouts) {
    const bandH = item.units * unitH;
    item.bandTop = cursorY;
    item.bandH = bandH;
    if (item.clefMode === 'grand') {
      const span = Math.min(bandH * 0.44, s * 6.8);
      const mid = cursorY + bandH / 2;
      item.trebleCenterY = mid - span * 0.56;
      item.bassCenterY = mid + span * 0.56;
    } else {
      item.singleCenterY = cursorY + bandH / 2;
    }
    cursorY += bandH;
  }

  // Bar boundaries visible in [gutterW, playheadX]
  const minBar = Math.max(0, Math.floor(minVisibleBeat / 4));
  const maxBar = Math.max(minBar, Math.ceil(currentBeat / 4) + 1);

  // ── Scrolling Notation Area (clipped to [gutterW, playheadX + 18]) ──────────
  ctx.save();
  ctx.beginPath();
  ctx.rect(gutterW, 0, Math.max(0, w - gutterW), h);
  ctx.clip();

  // Alternating subtle bar background shading
  for (let b = minBar; b < maxBar; b++) {
    if (b % 2 === 1) {
      const bx0 = Math.max(gutterW, beatToX(b * 4));
      const bx1 = Math.min(playheadX, beatToX((b + 1) * 4));
      if (bx1 > bx0) {
        ctx.fillStyle = 'rgba(124, 58, 237, 0.03)';
        ctx.fillRect(bx0, topHeaderH, bx1 - bx0, h - topHeaderH);
      }
    }
  }

  // Bar numbers along top header
  ctx.save();
  ctx.fillStyle = 'rgba(149, 133, 200, 0.72)';
  ctx.font = '600 10.5px "JetBrains Mono", monospace';
  ctx.textAlign = 'left';
  ctx.textBaseline = 'middle';
  for (let b = minBar; b <= maxBar; b++) {
    const bx = beatToX(b * 4);
    if (bx >= gutterW - 4 && bx <= playheadX - 8) {
      ctx.fillText(String(b + 1), bx + 5, topHeaderH / 2);
    }
  }
  ctx.restore();

  // Draw staff lines & barlines per active device
  for (const item of deviceLayouts) {
    const centers = item.clefMode === 'grand'
      ? [item.trebleCenterY, item.bassCenterY]
      : [item.singleCenterY];

    // Faint band separator tint
    ctx.fillStyle = `${item.color}0a`;
    ctx.fillRect(gutterW, item.bandTop + 2, playheadX - gutterW, Math.max(0, item.bandH - 4));

    // Horizontal 5-line staves
    ctx.strokeStyle = 'rgba(195, 185, 240, 0.30)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (const cy of centers) {
      for (let l = -2; l <= 2; l++) {
        const y = cy + l * s;
        ctx.moveTo(gutterW, y);
        ctx.lineTo(playheadX, y);
      }
    }
    ctx.stroke();

    // Vertical barlines between bars (spanning grand staff when mode === 'grand')
    const sysTopY = centers[0] - 2 * s;
    const sysBotY = centers[centers.length - 1] + 2 * s;
    ctx.strokeStyle = 'rgba(195, 185, 240, 0.45)';
    ctx.lineWidth = 1.25;
    ctx.beginPath();
    for (let b = minBar; b <= maxBar; b++) {
      const bx = beatToX(b * 4);
      if (bx >= gutterW && bx <= playheadX) {
        ctx.moveTo(bx, sysTopY);
        ctx.lineTo(bx, sysBotY);
      }
    }
    ctx.stroke();

    // Build bar-split segments per staff role
    const staffBuckets = item.clefMode === 'grand'
      ? { treble: [], bass: [] }
      : (item.clefMode === 'bass'
          ? { bass: [] }
          : (item.clefMode === 'percussion' ? { percussion: [] } : { treble: [] }));

    const currentTick = Math.max(0, Math.round(currentBeat * TICKS_PER_BEAT));
    for (const n of item.notes) {
      const live = n.endTick === null;
      const effEndTick = live
        ? Math.max(n.startTick + (n.isDrum ? 6 : 6), currentTick)
        : n.endTick;
      const segs = splitNoteByBars(n.startTick, effEndTick);
      let targetRole = item.clefMode;
      if (item.clefMode === 'grand') {
        targetRole = n.midi >= 60 ? 'treble' : 'bass';
      }
      const bucket = staffBuckets[targetRole];
      if (!bucket) continue;
      for (const seg of segs) {
        bucket.push({
          ...seg,
          midi: n.midi,
          createdMs: n.createdMs,
          live,
          sourceNote: n,
        });
      }
    }

    if (item.clefMode === 'grand') {
      renderStaffGroup(ctx, {
        devIdx: item.devIdx,
        staffRole: 'treble',
        centerY: item.trebleCenterY,
        s,
        color: item.color,
        rawSegments: staffBuckets.treble,
        beatToX,
        gutterW,
        playheadX,
        nowMs,
      });
      renderStaffGroup(ctx, {
        devIdx: item.devIdx,
        staffRole: 'bass',
        centerY: item.bassCenterY,
        s,
        color: item.color,
        rawSegments: staffBuckets.bass,
        beatToX,
        gutterW,
        playheadX,
        nowMs,
      });
    } else {
      const role = item.clefMode;
      renderStaffGroup(ctx, {
        devIdx: item.devIdx,
        staffRole: role,
        centerY: item.singleCenterY,
        s,
        color: item.color,
        rawSegments: staffBuckets[role],
        beatToX,
        gutterW,
        playheadX,
        nowMs,
      });
    }
  }

  // Playhead line at right edge
  ctx.save();
  ctx.strokeStyle = 'rgba(167, 139, 250, 0.72)';
  ctx.lineWidth = 2;
  ctx.shadowColor = '#7c3aed';
  ctx.shadowBlur = 10;
  ctx.beginPath();
  ctx.moveTo(playheadX, topHeaderH);
  ctx.lineTo(playheadX, h - bottomPad);
  ctx.stroke();
  ctx.restore();

  ctx.restore(); // end clip

  // ── Left Fixed Gutter (Device labels + Clefs + Time Signatures) ───────────
  ctx.fillStyle = '#0a0718';
  ctx.fillRect(0, 0, gutterW, h);
  ctx.strokeStyle = 'rgba(110, 70, 240, 0.35)';
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(gutterW, 0);
  ctx.lineTo(gutterW, h);
  ctx.stroke();

  // Header label in gutter
  ctx.fillStyle = 'rgba(149, 133, 200, 0.55)';
  ctx.font = '700 9.5px "Inter", sans-serif';
  ctx.textAlign = 'left';
  ctx.textBaseline = 'middle';
  ctx.fillText('ACTIVE PARTS', 12, topHeaderH / 2);

  for (let idx = 0; idx < deviceLayouts.length; idx++) {
    const item = deviceLayouts[idx];
    const { devIdx, dev, color, clefMode, bandTop, bandH } = item;

    if (idx > 0) {
      ctx.strokeStyle = 'rgba(110, 70, 240, 0.18)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(6, bandTop);
      ctx.lineTo(gutterW - 6, bandTop);
      ctx.stroke();
    }

    // Color stripe on far left
    ctx.fillStyle = color;
    ctx.fillRect(0, bandTop + 4, 4, Math.max(4, bandH - 8));

    // Device badge + name on left side of gutter
    const clefZoneW = Math.max(40, s * 5.2);
    const labelZoneW = Math.max(36, gutterW - clefZoneW - 12);
    const midBandY = bandTop + bandH / 2;

    const badgeSize = Math.min(18, Math.max(14, bandH * 0.3));
    const badgeX = 10;
    const badgeY = midBandY - badgeSize / 2;
    ctx.save();
    ctx.fillStyle = `${color}28`;
    ctx.strokeStyle = `${color}99`;
    ctx.lineWidth = 1;
    if (ctx.roundRect) {
      ctx.beginPath();
      ctx.roundRect(badgeX, badgeY, badgeSize, badgeSize, 4);
      ctx.fill();
      ctx.stroke();
    } else {
      ctx.fillRect(badgeX, badgeY, badgeSize, badgeSize);
    }
    ctx.fillStyle = color;
    ctx.font = `700 ${Math.round(badgeSize * 0.62)}px "Inter", sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText(String(devIdx), badgeX + badgeSize / 2, midBandY + 0.5);
    ctx.restore();

    const { primary, secondary } = getDeviceLabelLines(devIdx, dev);
    const textX = badgeX + badgeSize + 6;
    const maxTextW = Math.max(20, labelZoneW - badgeSize - 8);
    ctx.save();
    ctx.textAlign = 'left';
    ctx.textBaseline = 'middle';
    ctx.fillStyle = '#ede9ff';
    ctx.font = '600 11px "Inter", sans-serif';
    if (secondary && bandH >= 42) {
      ctx.fillText(truncateTextToWidth(ctx, primary, maxTextW), textX, midBandY - 6);
      ctx.fillStyle = 'rgba(149, 133, 200, 0.78)';
      ctx.font = '500 9.5px "JetBrains Mono", monospace';
      ctx.fillText(truncateTextToWidth(ctx, secondary, maxTextW), textX, midBandY + 7);
    } else {
      ctx.fillText(truncateTextToWidth(ctx, primary, maxTextW), textX, midBandY);
    }
    ctx.restore();

    // Staff extension inside right edge of gutter + clef + 4/4
    const clefStart = gutterW - clefZoneW;
    const clefX = clefStart + clefZoneW * 0.42;
    const timeX = gutterW - Math.max(10, s * 1.15);
    const centers = clefMode === 'grand'
      ? [item.trebleCenterY, item.bassCenterY]
      : [item.singleCenterY];

    ctx.save();
    ctx.strokeStyle = 'rgba(195, 185, 240, 0.30)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (const cy of centers) {
      for (let l = -2; l <= 2; l++) {
        const y = cy + l * s;
        ctx.moveTo(clefStart + 2, y);
        ctx.lineTo(gutterW, y);
      }
    }
    ctx.stroke();

    if (clefMode === 'grand') {
      const sysTopY = item.trebleCenterY - 2 * s;
      const sysBotY = item.bassCenterY + 2 * s;
      ctx.strokeStyle = 'rgba(195, 185, 240, 0.65)';
      ctx.lineWidth = 1.4;
      ctx.beginPath();
      ctx.moveTo(clefStart + 2, sysTopY);
      ctx.lineTo(clefStart + 2, sysBotY);
      ctx.stroke();

      drawGrandBrace(ctx, clefStart + 1, sysTopY, sysBotY, color);
      drawTrebleClef(ctx, clefX, item.trebleCenterY, s, '#ddd6fe');
      drawBassClef(ctx, clefX, item.bassCenterY, s, '#ddd6fe');
      drawTimeSignature(ctx, timeX, item.trebleCenterY, s, '#c4b5fd');
      drawTimeSignature(ctx, timeX, item.bassCenterY, s, '#c4b5fd');
    } else if (clefMode === 'bass') {
      drawBassClef(ctx, clefX, item.singleCenterY, s, '#ddd6fe');
      drawTimeSignature(ctx, timeX, item.singleCenterY, s, '#c4b5fd');
    } else if (clefMode === 'percussion') {
      drawPercussionClef(ctx, clefX, item.singleCenterY, s, '#ddd6fe');
      drawTimeSignature(ctx, timeX, item.singleCenterY, s, '#c4b5fd');
    } else {
      drawTrebleClef(ctx, clefX, item.singleCenterY, s, '#ddd6fe');
      drawTimeSignature(ctx, timeX, item.singleCenterY, s, '#c4b5fd');
    }
    ctx.restore();
  }
}
