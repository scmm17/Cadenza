import { state } from './state.js';
import { DEVICE_COLORS, isDrumDevice } from './piano-roll.js';

export const TICKS_PER_BEAT = 24;
export const TICKS_PER_BAR = 96;

export const TIME_SIGNATURES = {
  '4:4': {
    id: '4:4',
    num: 4,
    den: 4,
    ticksPerBar: 96,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 4,
    pulseTicks: 24,
    compound: false,
    barW: 216,
    midBarSplitTick: 48,
    beamGroupTicksEighth: 48,
    beamGroupTicksFine: 24,
    halfRestStarts: [0, 48],
  },
  '3:4': {
    id: '3:4',
    num: 3,
    den: 4,
    ticksPerBar: 72,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 3,
    pulseTicks: 24,
    compound: false,
    barW: 176,
    midBarSplitTick: null,
    beamGroupTicksEighth: 24,
    beamGroupTicksFine: 24,
    halfRestStarts: [0],
  },
  '2:4': {
    id: '2:4',
    num: 2,
    den: 4,
    ticksPerBar: 48,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 2,
    pulseTicks: 24,
    compound: false,
    barW: 132,
    midBarSplitTick: 24,
    beamGroupTicksEighth: 48,
    beamGroupTicksFine: 24,
    halfRestStarts: [],
  },
  '2:2': {
    id: '2:2',
    num: 2,
    den: 2,
    ticksPerBar: 96,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 4,
    pulseTicks: 24,
    compound: false,
    barW: 216,
    midBarSplitTick: 48,
    beamGroupTicksEighth: 48,
    beamGroupTicksFine: 24,
    halfRestStarts: [0, 48],
  },
  '3:8': {
    id: '3:8',
    num: 3,
    den: 8,
    ticksPerBar: 36,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 1.5,
    pulseTicks: 36,
    compound: true,
    barW: 112,
    midBarSplitTick: null,
    beamGroupTicksEighth: 36,
    beamGroupTicksFine: 36,
    halfRestStarts: [],
  },
  '6:8': {
    id: '6:8',
    num: 6,
    den: 8,
    ticksPerBar: 72,
    ticksPerFrameworkBeat: 36,
    frameworkBeatsPerBar: 2,
    pulseTicks: 36,
    compound: true,
    barW: 120,
    midBarSplitTick: 36,
    beamGroupTicksEighth: 36,
    beamGroupTicksFine: 36,
    halfRestStarts: [],
  },
  '9:8': {
    id: '9:8',
    num: 9,
    den: 8,
    ticksPerBar: 108,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 4.5,
    pulseTicks: 36,
    compound: true,
    barW: 252,
    midBarSplitTick: null,
    beamGroupTicksEighth: 36,
    beamGroupTicksFine: 36,
    halfRestStarts: [],
  },
  '12:8': {
    id: '12:8',
    num: 12,
    den: 8,
    ticksPerBar: 144,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 6,
    pulseTicks: 36,
    compound: true,
    barW: 320,
    midBarSplitTick: 72,
    beamGroupTicksEighth: 36,
    beamGroupTicksFine: 36,
    halfRestStarts: [],
  },
  '9:16': {
    id: '9:16',
    num: 9,
    den: 16,
    ticksPerBar: 54,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 2.25,
    pulseTicks: 18,
    compound: true,
    barW: 192,
    midBarSplitTick: null,
    beamGroupTicksEighth: 18,
    beamGroupTicksFine: 18,
    halfRestStarts: [],
  },
  '5:4': {
    id: '5:4',
    num: 5,
    den: 4,
    ticksPerBar: 120,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 5,
    pulseTicks: 24,
    compound: false,
    barW: 264,
    midBarSplitTick: 72,
    beamGroupTicksEighth: 24,
    beamGroupTicksFine: 24,
    halfRestStarts: [0, 72],
  },
  '9:4': {
    id: '9:4',
    num: 9,
    den: 4,
    ticksPerBar: 216,
    ticksPerFrameworkBeat: 24,
    frameworkBeatsPerBar: 9,
    pulseTicks: 24,
    compound: false,
    barW: 456,
    midBarSplitTick: null,
    beamGroupTicksEighth: 24,
    beamGroupTicksFine: 24,
    halfRestStarts: [0, 72, 144],
  },
};

export function resolveTimeSignature(ts) {
  if (ts && typeof ts === 'object' && Number.isFinite(ts.ticksPerBar)) {
    return ts;
  }
  if (typeof ts === 'string' && TIME_SIGNATURES[ts]) {
    return TIME_SIGNATURES[ts];
  }
  return TIME_SIGNATURES['4:4'];
}

function getCurrentTimeSignatureSpec() {
  return resolveTimeSignature(state.chuckState && state.chuckState.timeSignature);
}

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
  { ticks: 96, type: 'whole',            hollow: true,  hasStem: false, beams: 0, dots: 0, tuplet: 0 },
  { ticks: 72, type: 'dotted-half',      hollow: true,  hasStem: true,  beams: 0, dots: 1, tuplet: 0 },
  { ticks: 48, type: 'half',             hollow: true,  hasStem: true,  beams: 0, dots: 0, tuplet: 0 },
  { ticks: 36, type: 'dotted-quarter',   hollow: false, hasStem: true,  beams: 0, dots: 1, tuplet: 0 },
  { ticks: 24, type: 'quarter',          hollow: false, hasStem: true,  beams: 0, dots: 0, tuplet: 0 },
  { ticks: 18, type: 'dotted-eighth',    hollow: false, hasStem: true,  beams: 1, dots: 1, tuplet: 0 },
  { ticks: 12, type: 'eighth',           hollow: false, hasStem: true,  beams: 1, dots: 0, tuplet: 0 },
  { ticks: 8,  type: 'triplet-eighth',   hollow: false, hasStem: true,  beams: 1, dots: 0, tuplet: 3 },
  { ticks: 6,  type: 'sixteenth',        hollow: false, hasStem: true,  beams: 2, dots: 0, tuplet: 0 },
  { ticks: 4,  type: 'triplet-sixteenth',hollow: false, hasStem: true,  beams: 2, dots: 0, tuplet: 3 },
  { ticks: 3,  type: 'thirty-second',    hollow: false, hasStem: true,  beams: 3, dots: 0, tuplet: 0 },
];

const TRIPLET_QUARTER = { ticks: 16, type: 'triplet-quarter', hollow: false, hasStem: true, beams: 0, dots: 0, tuplet: 3 };
const TRIPLET_EIGHTH  = { ticks: 8,  type: 'triplet-eighth',  hollow: false, hasStem: true, beams: 1, dots: 0, tuplet: 3 };

// Percussion staff positions (relative to percussion center step = 0, each 1 = half-space)
// Center line = 0, bottom line = -4, top line = +4
const DRUM_STAFF_MAP = {
  36: { step: -3, head: 'x',      stemDir: -1 }, // Bass Drum (bottom space)
  35: { step: -3, head: 'x',      stemDir: -1 },
  41: { step: -2, head: 'x',      stemDir: 1 },  // Low Floor Tom
  45: { step: -1, head: 'x',      stemDir: 1 },  // Low Tom
  40: { step: 1,  head: 'x',      stemDir: 1 },  // Snare Drum (3rd space)
  38: { step: 1,  head: 'x',      stemDir: 1 },
  39: { step: 1,  head: 'x',      stemDir: 1 },  // Clap
  47: { step: 2,  head: 'x',      stemDir: 1 },  // Mid Tom
  50: { step: 3,  head: 'x',      stemDir: 1 },  // Hi Tom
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

function quantizeBarCapped(rawTicks, maxRemaining, allowTuplet = true) {
  const cap = Math.max(3, maxRemaining);
  let best = null;
  let bestDist = Infinity;
  for (const cand of DURATION_TABLE) {
    if (!allowTuplet && cand.tuplet !== 0) continue;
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

function decomposeBarSegment(bar, barStart, barEnd, hardCapEnd = null, timeSignature = '4:4') {
  const ts = resolveTimeSignature(timeSignature);
  const ticksPerBar = ts.ticksPerBar;
  const barBase = bar * ticksPerBar;
  const effHardCap = hardCapEnd == null ? ticksPerBar : hardCapEnd;
  const rawTicks = barEnd - barStart;
  if (rawTicks <= 0) return [];

  if (ts.compound) {
    // Full 6/8 bar = dotted half note; full 3/8 bar = dotted quarter note
    if (barStart === 0 && barEnd === ticksPerBar && ticksPerBar === 72) {
      return [{
        bar,
        startTick: barBase,
        rawTicks: 72,
        quant: { ...DURATION_TABLE[1] },
      }];
    }
    if (barStart === 0 && barEnd === ticksPerBar && ticksPerBar === 36) {
      return [{
        bar,
        startTick: barBase,
        rawTicks: 36,
        quant: { ...DURATION_TABLE[3] },
      }];
    }
    // Clean 2-beat dotted-half (72 ticks) on compound half-bar boundaries (e.g. 12:8)
    if (ts.pulseTicks === 36 && rawTicks === 72 && (barStart === 0 || barStart === 72)) {
      return [{
        bar,
        startTick: barBase + barStart,
        rawTicks: 72,
        quant: { ...DURATION_TABLE[1] },
      }];
    }
    // Split across compound beat boundaries (ts.pulseTicks: 36 for x:8, 18 for 9:16)
    const splitTick = (Math.floor(barStart / ts.pulseTicks) + 1) * ts.pulseTicks;
    if (barStart < splitTick && barEnd > splitTick) {
      return [
        ...decomposeBarSegment(bar, barStart, splitTick, splitTick, ts),
        ...decomposeBarSegment(bar, splitTick, barEnd, effHardCap, ts),
      ];
    }
    const cap = Math.max(3, effHardCap - barStart);
    const single = quantizeBarCapped(rawTicks, cap, false);
    if (Math.abs(rawTicks - single.ticks) <= 2) {
      return [{
        bar,
        startTick: barBase + barStart,
        rawTicks,
        quant: single,
      }];
    }
    const parts = [];
    let cur = barStart;
    while (cur < barEnd) {
      const rem = barEnd - cur;
      let chosen = null;
      for (const cand of DURATION_TABLE) {
        if (cand.tuplet === 0 && cand.ticks <= rem) {
          chosen = cand;
          break;
        }
      }
      if (!chosen) {
        chosen = DURATION_TABLE[DURATION_TABLE.length - 1];
      }
      const left = rem - chosen.ticks;
      if (left <= 2) {
        parts.push({
          bar,
          startTick: barBase + cur,
          rawTicks: rem,
          quant: { ...chosen },
        });
        break;
      }
      parts.push({
        bar,
        startTick: barBase + cur,
        rawTicks: chosen.ticks,
        quant: { ...chosen },
      });
      cur += chosen.ticks;
    }
    return parts;
  }

  const startIsTriplet = barStart % 8 === 0 && barStart % 6 !== 0;
  const endIsTriplet = barEnd % 8 === 0 && barEnd % 6 !== 0;
  if (startIsTriplet) {
    const nextBeat = Math.floor(barStart / TICKS_PER_BEAT) * TICKS_PER_BEAT + TICKS_PER_BEAT;
    if (barEnd > nextBeat) {
      return [
        ...decomposeBarSegment(bar, barStart, nextBeat, nextBeat, ts),
        ...decomposeBarSegment(bar, nextBeat, barEnd, effHardCap, ts),
      ];
    }
  }
  if (endIsTriplet) {
    const prevBeat = Math.floor(barEnd / TICKS_PER_BEAT) * TICKS_PER_BEAT;
    if (barStart < prevBeat) {
      return [
        ...decomposeBarSegment(bar, barStart, prevBeat, prevBeat, ts),
        ...decomposeBarSegment(bar, prevBeat, barEnd, effHardCap, ts),
      ];
    }
  }

  if (
    rawTicks < TICKS_PER_BEAT &&
    barStart % 8 === 0 &&
    barEnd % 8 === 0 &&
    (barStart % 6 !== 0 || barEnd % 6 !== 0)
  ) {
    if (rawTicks === 16) {
      return [{
        bar,
        startTick: barBase + barStart,
        rawTicks: 16,
        quant: { ...TRIPLET_QUARTER },
      }];
    }
    if (rawTicks === 8) {
      return [{
        bar,
        startTick: barBase + barStart,
        rawTicks: 8,
        quant: { ...TRIPLET_EIGHTH },
      }];
    }
  }

  // Full 5/4 bar splits cleanly as dotted-half (3 beats) + half (2 beats)
  if (ts.id === '5:4' && barStart === 0 && barEnd === 120) {
    return [
      ...decomposeBarSegment(bar, 0, 72, 72, ts),
      ...decomposeBarSegment(bar, 72, 120, effHardCap, ts),
    ];
  }

  // Full 9/4 bar splits cleanly as three dotted-half notes (3 + 3 + 3 beats)
  if (ts.id === '9:4' && barStart === 0 && barEnd === 216) {
    return [
      ...decomposeBarSegment(bar, 0, 72, 72, ts),
      ...decomposeBarSegment(bar, 72, 144, 144, ts),
      ...decomposeBarSegment(bar, 144, 216, effHardCap, ts),
    ];
  }

  const onStraightOnly = (barStart % 3 === 0 && barStart % 4 !== 0) || (barEnd % 3 === 0 && barEnd % 4 !== 0);
  const cap = Math.max(3, effHardCap - barStart);
  const single = quantizeBarCapped(rawTicks, cap, !onStraightOnly);
  if (Math.abs(rawTicks - single.ticks) <= 2 && !(barStart > 0 && single.type === 'whole')) {
    return [{
      bar,
      startTick: barBase + barStart,
      rawTicks,
      quant: single,
    }];
  }

  if (ts.midBarSplitTick != null && barStart > 0 && barStart < ts.midBarSplitTick && barEnd > ts.midBarSplitTick) {
    return [
      ...decomposeBarSegment(bar, barStart, ts.midBarSplitTick, ts.midBarSplitTick, ts),
      ...decomposeBarSegment(bar, ts.midBarSplitTick, barEnd, effHardCap, ts),
    ];
  }

  const parts = [];
  let cur = barStart;
  while (cur < barEnd) {
    const rem = barEnd - cur;
    let chosen = null;
    for (const cand of DURATION_TABLE) {
      if (cand.type === 'whole' && cur > 0) continue;
      if (cand.tuplet === 0 && cand.ticks <= rem) {
        chosen = cand;
        break;
      }
    }
    if (!chosen) {
      for (const cand of DURATION_TABLE) {
        if (cand.type === 'whole' && cur > 0) continue;
        if (cand.ticks <= rem) {
          chosen = cand;
          break;
        }
      }
    }
    if (!chosen) {
      chosen = DURATION_TABLE[DURATION_TABLE.length - 1];
    }

    const left = rem - chosen.ticks;
    if (left <= 2) {
      parts.push({
        bar,
        startTick: barBase + cur,
        rawTicks: rem,
        quant: { ...chosen },
      });
      break;
    }

    parts.push({
      bar,
      startTick: barBase + cur,
      rawTicks: chosen.ticks,
      quant: { ...chosen },
    });
    cur += chosen.ticks;
  }
  return parts;
}

export function splitNoteByBars(startTick, endTick, timeSignature = '4:4') {
  const ts = resolveTimeSignature(timeSignature);
  const ticksPerBar = ts.ticksPerBar;
  let sTick = Math.max(0, Math.round(startTick));
  let eTick = Math.max(sTick + 3, Math.round(endTick));

  const firstBarEnd = (Math.floor(sTick / ticksPerBar) + 1) * ticksPerBar;
  if (eTick > firstBarEnd && (firstBarEnd - sTick) <= 2 && (eTick - firstBarEnd) >= 3) {
    sTick = firstBarEnd;
  }

  const lastBarStart = Math.floor((eTick - 1) / ticksPerBar) * ticksPerBar;
  if (sTick < lastBarStart && (eTick - lastBarStart) <= 2 && (lastBarStart - sTick) >= 3) {
    eTick = lastBarStart;
  }

  const segments = [];
  let cur = sTick;
  while (cur < eTick) {
    const bar = Math.floor(cur / ticksPerBar);
    const barBase = bar * ticksPerBar;
    const barEnd = barBase + ticksPerBar;
    const segEnd = Math.min(eTick, barEnd);
    const barParts = decomposeBarSegment(bar, cur - barBase, segEnd - barBase, ticksPerBar, ts);
    for (const p of barParts) {
      segments.push(p);
    }
    cur = segEnd;
  }
  for (let i = 0; i < segments.length; i++) {
    segments[i].tiedFromPrev = i > 0;
    segments[i].tiedToNext = i < segments.length - 1;
  }
  return segments;
}

export function separateGraceNotes(notes, currentTick, timeSignature = '4:4') {
  if (!Array.isArray(notes) || notes.length === 0) {
    return { mainNotes: [], graceNotes: [] };
  }
  const ts = resolveTimeSignature(timeSignature);
  const tpf = ts.ticksPerFrameworkBeat;
  const ticksPerBar = ts.ticksPerBar;

  const getRawDurTicks = (n) => {
    if (!n || n.isDrum) return Infinity;
    if (Number.isFinite(n.endBeat)) return Math.max(0, (n.endBeat - n.startBeat) * tpf);
    if (Number.isFinite(n.plannedEndBeat)) return Math.max(0, (n.plannedEndBeat - n.startBeat) * tpf);
    return Infinity;
  };
  const isShortGraceCandidate = (n) => {
    if (!n || n.isDrum) return false;
    const d = getRawDurTicks(n);
    return d > 0 && d < 2.25;
  };

  const sorted = notes.slice().sort((a, b) => (a.startBeat - b.startBeat) || (a.midi - b.midi));
  const clusters = [];
  for (const n of sorted) {
    const last = clusters.length > 0 ? clusters[clusters.length - 1] : null;
    if (last && (n.startBeat - last.startBeat) * tpf <= 0.15) {
      last.items.push(n);
      if (!isShortGraceCandidate(n)) last.allShort = false;
    } else {
      clusters.push({
        startBeat: n.startBeat,
        rawStartTick: n.startBeat * tpf,
        startTick: n.startTick,
        items: [n],
        allShort: isShortGraceCandidate(n),
      });
    }
  }

  const mainNotes = [];
  const graceNotes = [];
  const startOverrides = new Map();

  let c = 0;
  while (c < clusters.length) {
    const cluster = clusters[c];
    if (!cluster.allShort) {
      const ov = startOverrides.get(c);
      if (ov) {
        for (const item of cluster.items) {
          mainNotes.push({ ...item, startTick: ov.startTick, startBeat: ov.startBeat });
        }
      } else {
        for (const item of cluster.items) {
          mainNotes.push(item);
        }
      }
      c++;
      continue;
    }

    let k = c;
    while (
      k + 1 < clusters.length &&
      clusters[k + 1].allShort &&
      (clusters[k + 1].startBeat - clusters[k].startBeat) * tpf <= 2.3
    ) {
      k++;
    }

    const chainLen = k - c + 1;
    const anchorIdx = k + 1;
    const anchor = anchorIdx < clusters.length ? clusters[anchorIdx] : null;

    const qualifiesAnchored =
      chainLen >= 1 &&
      chainLen <= 3 &&
      anchor != null &&
      !anchor.allShort &&
      (anchor.startBeat - clusters[k].startBeat) * tpf <= 2.3 &&
      (anchor.startBeat - clusters[c].startBeat) * tpf <= 4.2;

    if (qualifiesAnchored) {
      let anchorTick = anchor.startTick;
      const firstOnBeat = Math.abs(clusters[c].rawStartTick - clusters[c].startTick) <= 0.35;
      if (
        firstOnBeat &&
        anchor.startTick > clusters[c].startTick &&
        anchor.startTick - clusters[c].startTick <= 4 &&
        Math.floor(clusters[c].startTick / ticksPerBar) === Math.floor(anchor.startTick / ticksPerBar)
      ) {
        anchorTick = clusters[c].startTick;
        startOverrides.set(anchorIdx, {
          startTick: clusters[c].startTick,
          startBeat: clusters[c].startBeat,
        });
      }
      const anchorMidi = anchor.items[0].midi;
      for (let m = c; m <= k; m++) {
        for (const gNote of clusters[m].items) {
          graceNotes.push({
            note: gNote,
            midi: gNote.midi,
            anchorTick,
            bar: Math.floor(anchorTick / ticksPerBar),
            groupSize: chainLen,
            indexInGroup: m - c,
            anchorMidi,
            createdMs: gNote.createdMs || 0,
            startBeat: gNote.startBeat,
          });
        }
      }
      c = k + 1;
      continue;
    }

    const qualifiesLivePreBeat =
      anchor === null &&
      chainLen >= 1 &&
      chainLen <= 3 &&
      clusters[c].startTick > clusters[c].rawStartTick + 0.35 &&
      (clusters[k].startBeat - clusters[c].startBeat) * tpf <= 4.2 &&
      currentTick <= clusters[k].startTick + 2;

    if (qualifiesLivePreBeat) {
      const anchorTick = clusters[k].startTick;
      for (let m = c; m <= k; m++) {
        for (const gNote of clusters[m].items) {
          graceNotes.push({
            note: gNote,
            midi: gNote.midi,
            anchorTick,
            bar: Math.floor(anchorTick / ticksPerBar),
            groupSize: chainLen,
            indexInGroup: m - c,
            anchorMidi: null,
            createdMs: gNote.createdMs || 0,
            startBeat: gNote.startBeat,
          });
        }
      }
      c = k + 1;
      continue;
    }

    for (let m = c; m <= k; m++) {
      for (const item of clusters[m].items) {
        mainNotes.push(item);
      }
    }
    c = k + 1;
  }

  return { mainNotes, graceNotes };
}

export function normalizeStaffNotesForDisplay(notes, currentTick, timeSignature = '4:4') {
  if (!Array.isArray(notes) || notes.length === 0) return [];
  const ts = resolveTimeSignature(timeSignature);
  const ticksPerBar = ts.ticksPerBar;

  const sorted = notes.slice().sort((a, b) => (a.startTick - b.startTick) || (a.midi - b.midi));

  // Detect triplet/swing vs straight bars (simple meters) or fine subdivision bars (compound meters)
  const barStats = new Map();
  const sextupletBeats = new Set();
  const sixteenthBars = new Set();
  const thirtySecondBars = new Set();
  const ensureBarStats = (b) => {
    let st = barStats.get(b);
    if (!st) {
      st = { tripletOnsets: 0, sextupletOnsets: 0, straightFineOnsets: 0, straightEighthOnsets: 0 };
      barStats.set(b, st);
    }
    return st;
  };

  if (ts.compound) {
    for (const n of sorted) {
      const b = Math.floor(n.startTick / ticksPerBar);
      const sub12 = ((n.startTick % 12) + 12) % 12;
      if (sub12 === 6) {
        sixteenthBars.add(b);
      } else if (sub12 === 3 || sub12 === 9) {
        thirtySecondBars.add(b);
      }
    }
  } else {
    for (const n of sorted) {
      const b = Math.floor(n.startTick / ticksPerBar);
      const beatIdx = Math.floor(n.startTick / TICKS_PER_BEAT);
      const sub = ((n.startTick % TICKS_PER_BEAT) + TICKS_PER_BEAT) % TICKS_PER_BEAT;
      const st = ensureBarStats(b);
      if (sub === 8 || sub === 16) {
        st.tripletOnsets++;
      } else if (sub === 4 || sub === 20) {
        st.sextupletOnsets++;
        sextupletBeats.add(beatIdx);
      } else if (sub === 3 || sub === 6 || sub === 9 || sub === 15 || sub === 18 || sub === 21) {
        st.straightFineOnsets++;
      } else if (sub === 12) {
        st.straightEighthOnsets++;
      }
    }
  }

  const tripletBars = new Set();
  if (!ts.compound) {
    for (const [b, st] of barStats.entries()) {
      if (
        (st.tripletOnsets > 0 || st.sextupletOnsets > 0) &&
        st.straightFineOnsets === 0 &&
        (st.straightEighthOnsets === 0 || st.sextupletOnsets > 0)
      ) {
        tripletBars.add(b);
      }
    }

    // Propagate triplet/swing context into neighboring sparse bars (e.g. quarter-only bars)
    let changed = true;
    while (changed) {
      changed = false;
      for (const [b, st] of barStats.entries()) {
        if (tripletBars.has(b)) continue;
        if (st.straightFineOnsets === 0 && st.straightEighthOnsets === 0) {
          if (tripletBars.has(b - 1) || tripletBars.has(b + 1)) {
            tripletBars.add(b);
            changed = true;
          }
        }
      }
    }
  }

  // Group simultaneous notes by identical startTick
  const groups = [];
  for (const n of sorted) {
    const lastGrp = groups.length > 0 ? groups[groups.length - 1] : null;
    if (lastGrp && lastGrp.startTick === n.startTick) {
      lastGrp.items.push(n);
    } else {
      groups.push({ startTick: n.startTick, items: [n] });
    }
  }

  const out = [];
  for (let i = 0; i < groups.length; i++) {
    const grp = groups[i];
    const startTick = grp.startTick;
    const nextStartTick = (i + 1 < groups.length) ? groups[i + 1].startTick : Infinity;
    const startBar = Math.floor(startTick / ticksPerBar);
    const startBeatIdx = Math.floor(startTick / TICKS_PER_BEAT);

    const groupResults = [];
    for (const n of grp.items) {
      const live = n.endTick === null;
      const hasPlannedEnd = live && !n.isDrum && Number.isFinite(n.plannedEndBeat);
      let effEnd;
      if (live && !hasPlannedEnd) {
        const liveMin = ts.compound
          ? ((ts.pulseTicks <= 18 || sixteenthBars.has(startBar) || thirtySecondBars.has(startBar)) ? 6 : 12)
          : (tripletBars.has(startBar) ? 8 : 12);
        effEnd = Math.max(startTick + liveMin, currentTick);
        if (nextStartTick < Infinity && effEnd > nextStartTick) {
          effEnd = nextStartTick;
        }
      } else {
        let rawEnd;
        if (hasPlannedEnd) {
          rawEnd = Math.round(n.plannedEndBeat * ts.ticksPerFrameworkBeat);
        } else {
          rawEnd = (!n.isDrum && Number.isFinite(n.endBeat))
            ? Math.round(n.endBeat * ts.ticksPerFrameworkBeat)
            : n.endTick;
        }
        if (!Number.isFinite(rawEnd)) {
          rawEnd = hasPlannedEnd ? n.plannedEndTick : n.endTick;
        }

        // Cap single-voice overlap at next onset on the same staff
        if (nextStartTick < Infinity && rawEnd > nextStartTick) {
          rawEnd = nextStartTick;
        }

        // Close tiny articulation gaps immediately before the next onset
        if (nextStartTick < Infinity && rawEnd < nextStartTick) {
          const gap = nextStartTick - rawEnd;
          const endBar = Math.floor(rawEnd / ticksPerBar);
          const nextBar = Math.floor(nextStartTick / ticksPerBar);
          if (ts.compound) {
            const hasFine = sixteenthBars.has(startBar) || sixteenthBars.has(endBar) || sixteenthBars.has(nextBar)
              || thirtySecondBars.has(startBar) || thirtySecondBars.has(endBar) || thirtySecondBars.has(nextBar);
            if ((!hasFine && gap < 6) || gap <= 2) {
              rawEnd = nextStartTick;
            }
          } else {
            const inTriplet = tripletBars.has(startBar) || tripletBars.has(endBar) || tripletBars.has(nextBar);
            if (inTriplet) {
              if ((!sextupletBeats.has(Math.floor(rawEnd / TICKS_PER_BEAT)) && gap < 6) || gap <= 2) {
                rawEnd = nextStartTick;
              }
            } else if (gap <= 2 || (gap <= 3 && nextStartTick - startTick >= 12)) {
              rawEnd = nextStartTick;
            }
          }
        }

        // Snap free releases to the active metric/triplet grid
        if (rawEnd < nextStartTick) {
          const endBar = Math.floor(rawEnd / ticksPerBar);
          if (ts.compound) {
            if (thirtySecondBars.has(endBar)) {
              rawEnd = Math.max(startTick + 3, snapToValidTick(rawEnd, ts));
            } else if (ts.pulseTicks <= 18 || sixteenthBars.has(endBar)) {
              rawEnd = Math.max(startTick + 6, Math.round(rawEnd / 6) * 6);
            } else {
              rawEnd = Math.max(startTick + 12, Math.round(rawEnd / 12) * 12);
            }
            if (nextStartTick < Infinity && rawEnd > nextStartTick) {
              rawEnd = nextStartTick;
            }
          } else {
            const endBeatIdx = Math.floor(rawEnd / TICKS_PER_BEAT);
            if (tripletBars.has(endBar)) {
              if (sextupletBeats.has(endBeatIdx)) {
                rawEnd = Math.round(rawEnd / 4) * 4;
              } else {
                const overBeat = rawEnd - endBeatIdx * TICKS_PER_BEAT;
                if (rawEnd - startTick > 16 && overBeat > 0 && overBeat <= 4) {
                  rawEnd = endBeatIdx * TICKS_PER_BEAT;
                } else {
                  rawEnd = Math.round(rawEnd / 8) * 8;
                }
              }
              const minStep = sextupletBeats.has(startBeatIdx) ? 4 : 8;
              rawEnd = Math.max(startTick + minStep, rawEnd);
              if (nextStartTick < Infinity && rawEnd > nextStartTick) {
                rawEnd = nextStartTick;
              }
            } else {
              rawEnd = Math.max(startTick + 3, snapToValidTick(rawEnd, ts));
              if (nextStartTick < Infinity && rawEnd > nextStartTick) {
                rawEnd = nextStartTick;
              }
            }
          }
        }

        const minFinal = ts.compound
          ? ((ts.pulseTicks <= 18 || sixteenthBars.has(startBar)) ? 6 : (thirtySecondBars.has(startBar) ? 3 : 12))
          : ((tripletBars.has(startBar) && !sextupletBeats.has(startBeatIdx)) ? 8 : 3);
        effEnd = Math.max(startTick + minFinal, rawEnd);
        if (nextStartTick < Infinity && effEnd > nextStartTick) {
          effEnd = nextStartTick;
        }
      }
      groupResults.push({ note: n, startTick, endTick: effEnd, live, hasKnownEnd: !live || hasPlannedEnd });
    }

    // Unify simultaneous completed/planned chord releases differing by <= 2 ticks
    if (groupResults.length >= 2) {
      let minCompletedEnd = Infinity;
      let maxCompletedEnd = -Infinity;
      let completedCount = 0;
      for (const r of groupResults) {
        if (r.hasKnownEnd) {
          completedCount++;
          if (r.endTick < minCompletedEnd) minCompletedEnd = r.endTick;
          if (r.endTick > maxCompletedEnd) maxCompletedEnd = r.endTick;
        }
      }
      if (completedCount >= 2 && (maxCompletedEnd - minCompletedEnd) <= 2) {
        for (const r of groupResults) {
          if (r.hasKnownEnd) r.endTick = maxCompletedEnd;
        }
      }
    }

    for (const r of groupResults) {
      out.push(r);
    }
  }
  return out;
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

function getBeatGroupIndex(startTick, quantTicks, ts) {
  const barTick = ((startTick % ts.ticksPerBar) + ts.ticksPerBar) % ts.ticksPerBar;
  if (quantTicks === 12) {
    return Math.floor(barTick / ts.beamGroupTicksEighth);
  }
  return Math.floor(barTick / ts.beamGroupTicksFine);
}

export function groupChordsAndBeams(segments, timeSignature = '4:4') {
  if (!Array.isArray(segments) || segments.length === 0) {
    return { events: [], beamGroups: [] };
  }
  const ts = resolveTimeSignature(timeSignature);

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

  const fineBeatKey = (ev) => {
    const barTick = ((ev.startTick % ts.ticksPerBar) + ts.ticksPerBar) % ts.ticksPerBar;
    return `${ev.bar}:${Math.floor(barTick / ts.beamGroupTicksFine)}`;
  };
  const mixedFineBeats = new Set();
  for (const ev of events) {
    if (ev.quant.beams >= 1 && (ev.quant.ticks !== 12 || ev.quant.tuplet !== 0)) {
      mixedFineBeats.add(fineBeatKey(ev));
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
    let groupHasNonEighth = first.quant.ticks !== 12 || first.quant.tuplet !== 0;
    const firstFineKey = fineBeatKey(first);
    let j = i + 1;
    while (j < events.length) {
      const prev = events[group[group.length - 1]];
      const next = events[j];
      if (next.bar !== prev.bar) break;
      if (next.quant.beams < 1 || next.quant.tuplet !== prev.quant.tuplet) break;
      const nextFineKey = fineBeatKey(next);
      const prevFineKey = fineBeatKey(prev);
      const canGroupAcrossEighths =
        first.quant.ticks === 12 &&
        first.quant.tuplet === 0 &&
        !groupHasNonEighth &&
        next.quant.ticks === 12 &&
        !mixedFineBeats.has(firstFineKey) &&
        !mixedFineBeats.has(nextFineKey);
      if (canGroupAcrossEighths) {
        if (getBeatGroupIndex(next.startTick, 12, ts) !== getBeatGroupIndex(prev.startTick, 12, ts)) {
          break;
        }
      } else if (nextFineKey !== prevFineKey) {
        break;
      }
      const tol = prev.quant.ticks <= 4 ? 1 : 2;
      if (next.startTick <= prev.startTick || next.startTick > prev.startTick + prev.quant.ticks + tol) {
        break;
      }
      group.push(j);
      if (next.quant.ticks !== 12 || next.quant.tuplet !== 0) {
        groupHasNonEighth = true;
      }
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

export function snapToValidTick(tick, timeSignature = '4:4') {
  const ts = resolveTimeSignature(timeSignature);
  const t = Math.max(0, Math.round(tick));
  if (ts.compound) {
    const eighthStart = Math.floor(t / 12) * 12;
    const sub12 = t - eighthStart;
    if (sub12 === 1 || sub12 === 2) return eighthStart;
    if (sub12 === 4 || sub12 === 5 || sub12 === 7 || sub12 === 8) return eighthStart + 6;
    if (sub12 === 10 || sub12 === 11) return eighthStart + 12;
    return t;
  }
  const beatStart = Math.floor(t / TICKS_PER_BEAT) * TICKS_PER_BEAT;
  const sub = t - beatStart;
  if (sub === 1 || sub === 2) return beatStart;
  if (sub === 5 || sub === 7) return beatStart + 6;
  if (sub === 10 || sub === 11 || sub === 13) return beatStart + 12;
  if (sub === 14) return beatStart + 15;
  if (sub === 17 || sub === 19) return beatStart + 18;
  if (sub === 22 || sub === 23) return beatStart + 24;
  return t;
}

function snapToMetricGrid(tick, maxT, ts = TIME_SIGNATURES['4:4']) {
  return Math.max(0, Math.min(maxT, snapToValidTick(tick, ts)));
}

export function computeBarRests(bar, occupiedIntervals, maxBarTick = null, timeSignature = '4:4') {
  const ts = resolveTimeSignature(timeSignature);
  const ticksPerBar = ts.ticksPerBar;
  const effMax = maxBarTick == null ? ticksPerBar : maxBarTick;
  const maxT = Math.max(0, Math.min(ticksPerBar, Math.round(effMax)));
  if (maxT < 4) return [];

  const norm = [];
  if (Array.isArray(occupiedIntervals)) {
    for (const pair of occupiedIntervals) {
      if (!pair || pair.length < 2) continue;
      const a = Math.max(0, Math.min(maxT, Math.round(pair[0])));
      const b = Math.max(0, Math.min(maxT, Math.round(pair[1])));
      if (b > a) norm.push([a, b]);
    }
  }
  norm.sort((p, q) => (p[0] - q[0]) || (p[1] - q[1]));

  const merged = [];
  for (const [a, b] of norm) {
    if (merged.length === 0) {
      merged.push([a < 3 ? 0 : a, b]);
    } else {
      const last = merged[merged.length - 1];
      if (a <= last[1] + 2) {
        if (b > last[1]) last[1] = b;
      } else {
        merged.push([a, b]);
      }
    }
  }
  if (merged.length > 0 && maxT - merged[merged.length - 1][1] < 3) {
    merged[merged.length - 1][1] = maxT;
  }

  if (merged.length === 0 && maxT === ticksPerBar) {
    return [{
      bar,
      startTick: bar * ticksPerBar,
      centerTick: bar * ticksPerBar + ticksPerBar / 2,
      ticks: ticksPerBar,
      type: 'whole',
      dots: 0,
      tuplet: 0,
    }];
  }

  const gaps = [];
  let cursor = 0;
  for (const [a, b] of merged) {
    if (a > cursor) gaps.push([cursor, a]);
    if (b > cursor) cursor = b;
  }
  if (cursor < maxT) gaps.push([cursor, maxT]);

  const rests = [];
  const pushRest = (barTick, ticks, type, tuplet = 0, dots = 0) => {
    rests.push({
      bar,
      startTick: bar * ticksPerBar + barTick,
      centerTick: bar * ticksPerBar + barTick,
      ticks,
      type,
      dots,
      tuplet,
    });
  };

  for (const [gStart, gEnd] of gaps) {
    const s = snapToMetricGrid(gStart, maxT, ts);
    const e = snapToMetricGrid(gEnd, maxT, ts);
    if (ts.compound) {
      if (e - s < 6) continue;
      const pulse = ts.pulseTicks;
      let cur = s;
      while (cur < e) {
        if (pulse === 36) {
          if (cur % 36 === 0 && e - cur >= 36) {
            pushRest(cur, 36, 'quarter', 0, 1);
            cur += 36;
            continue;
          }
          const beatStart = Math.floor(cur / 36) * 36;
          const beatEnd = Math.min(e, beatStart + 36);
          const subStart = cur - beatStart;
          const subEnd = beatEnd - beatStart;
          let p = subStart;
          while (p < subEnd) {
            if (p === 0 && subEnd - p >= 24) {
              pushRest(beatStart + p, 24, 'quarter', 0, 0);
              p += 24;
            } else if (p % 12 === 0 && subEnd - p >= 12) {
              pushRest(beatStart + p, 12, 'eighth', 0, 0);
              p += 12;
            } else if (subEnd - p >= 6) {
              pushRest(beatStart + p, 6, 'sixteenth', 0, 0);
              p += 6;
            } else {
              break;
            }
          }
          cur = beatEnd;
        } else {
          // 9:16 compound pulse = 18 ticks (dotted eighth)
          if (cur % 18 === 0 && e - cur >= 18) {
            pushRest(cur, 18, 'eighth', 0, 1);
            cur += 18;
            continue;
          }
          const beatStart = Math.floor(cur / 18) * 18;
          const beatEnd = Math.min(e, beatStart + 18);
          const subStart = cur - beatStart;
          const subEnd = beatEnd - beatStart;
          let p = subStart;
          while (p < subEnd) {
            if (p === 0 && subEnd - p >= 12) {
              pushRest(beatStart + p, 12, 'eighth', 0, 0);
              p += 12;
            } else if (p % 6 === 0 && subEnd - p >= 6) {
              pushRest(beatStart + p, 6, 'sixteenth', 0, 0);
              p += 6;
            } else {
              break;
            }
          }
          cur = beatEnd;
        }
      }
      continue;
    }

    const isPureSextupletGap = s % 4 === 0 && e % 4 === 0 && (s % 6 !== 0 || e % 6 !== 0);
    if (e - s < (isPureSextupletGap ? 4 : 6)) continue;

    let cur = s;
    while (cur < e) {
      if (ts.halfRestStarts.includes(cur) && e - cur >= 48) {
        pushRest(cur, 48, 'half', 0, 0);
        cur += 48;
        continue;
      }
      if (cur % TICKS_PER_BEAT === 0 && e - cur >= TICKS_PER_BEAT) {
        pushRest(cur, TICKS_PER_BEAT, 'quarter', 0, 0);
        cur += TICKS_PER_BEAT;
        continue;
      }

      const beatStart = Math.floor(cur / TICKS_PER_BEAT) * TICKS_PER_BEAT;
      const beatEnd = Math.min(e, beatStart + TICKS_PER_BEAT);
      const subStart = cur - beatStart;
      const subEnd = beatEnd - beatStart;
      const isBeatSextuplet = subStart % 4 === 0 && subEnd % 4 === 0 && (subStart % 6 !== 0 || subEnd % 6 !== 0);

      if (subEnd - subStart >= (isBeatSextuplet ? 4 : 6)) {
        if (subStart % 6 === 0 && subEnd % 6 === 0) {
          let p = subStart;
          while (p < subEnd) {
            if ((p === 0 || p === 12) && subEnd - p >= 12) {
              pushRest(beatStart + p, 12, 'eighth', 0, 0);
              p += 12;
            } else if (subEnd - p >= 6) {
              pushRest(beatStart + p, 6, 'sixteenth', 0, 0);
              p += 6;
            } else {
              break;
            }
          }
        } else if (subStart % 8 === 0 && subEnd % 8 === 0) {
          let p = subStart;
          while (p < subEnd) {
            if (p === 0 && subEnd - p >= 16) {
              pushRest(beatStart + p, 16, 'quarter', 3, 0);
              p += 16;
            } else if (subEnd - p >= 8) {
              pushRest(beatStart + p, 8, 'eighth', 3, 0);
              p += 8;
            } else {
              break;
            }
          }
        } else if (isBeatSextuplet) {
          let p = subStart;
          while (p < subEnd) {
            if (p === 0 && subEnd - p >= 16) {
              pushRest(beatStart + p, 16, 'quarter', 3, 0);
              p += 16;
            } else if (p % 8 === 0 && subEnd - p >= 8) {
              pushRest(beatStart + p, 8, 'eighth', 3, 0);
              p += 8;
            } else if (subEnd - p >= 4) {
              pushRest(beatStart + p, 4, 'sixteenth', 3, 0);
              p += 4;
            } else {
              break;
            }
          }
        } else {
          let p = subStart;
          while (p < subEnd) {
            if ((p === 0 || p === 12) && subEnd - p >= 12) {
              pushRest(beatStart + p, 12, 'eighth', 0, 0);
              p += 12;
            } else if (p % 8 === 0 && p % 6 !== 0 && subEnd - p >= 8) {
              pushRest(beatStart + p, 8, 'eighth', 3, 0);
              p += 8;
            } else if (subEnd - p >= 6) {
              pushRest(beatStart + p, 6, 'sixteenth', 0, 0);
              p += 6;
            } else {
              break;
            }
          }
        }
      }

      cur = beatEnd;
    }
  }
  return rests;
}

// ── Musical Clock & Note Store ─────────────────────────────────────────────

const recordedNotes = [];
const activeNotes = new Map();
const openDrumHitsByDev = new Map();
const deviceClefMemory = new Map();

let currentBeat = 0;
let lastFrameMs = null;
let hasBeatAnchor = false;
let hasExternalClock = false;
let clockBpm = null;
let activeTimeSigId = '4:4';

function syncActiveTimeSignature(ts) {
  if (ts.id === activeTimeSigId) return;
  activeTimeSigId = ts.id;
  for (const n of recordedNotes) {
    n.startTick = snapToValidTick(Math.round(n.startBeat * ts.ticksPerFrameworkBeat), ts);
    if (n.plannedEndBeat != null && Number.isFinite(n.plannedEndBeat)) {
      n.plannedEndTick = Math.max(n.startTick + 3, snapToValidTick(Math.round(n.plannedEndBeat * ts.ticksPerFrameworkBeat), ts));
    }
    if (n.endBeat !== null) {
      n.endTick = Math.max(n.startTick + 3, snapToValidTick(Math.round(n.endBeat * ts.ticksPerFrameworkBeat), ts));
    }
  }
}

function getEffectiveBpm() {
  const liveEff = state.chuckState && state.chuckState.effectiveBpm != null ? Number(state.chuckState.effectiveBpm) : null;
  const stateBpm = state.chuckState && state.chuckState.bpm != null ? Number(state.chuckState.bpm) : null;
  const raw = (clockBpm !== null && Number.isFinite(clockBpm))
    ? clockBpm
    : ((liveEff !== null && Number.isFinite(liveEff)) ? liveEff : ((stateBpm !== null && Number.isFinite(stateBpm)) ? stateBpm : 120));
  return Math.max(5, Math.min(400, Number.isFinite(raw) ? raw : 120));
}

export function notationOnTempoUpdate(effectiveBpm) {
  if (effectiveBpm != null && Number.isFinite(effectiveBpm) && effectiveBpm >= 5 && effectiveBpm <= 400) {
    clockBpm = effectiveBpm;
  }
}

function isPlaybackPaused() {
  return Boolean(state.chuckState && state.chuckState.isPaused);
}

export function getNotationClockState() {
  const lastNote = recordedNotes.length > 0 ? recordedNotes[recordedNotes.length - 1] : null;
  return {
    currentBeat,
    hasBeatAnchor,
    hasExternalClock,
    clockBpm,
    recordedCount: recordedNotes.length,
    lastNoteStartTick: lastNote ? lastNote.startTick : null,
    lastNoteEndTick: lastNote ? lastNote.endTick : null,
  };
}

export function notationClearNotes() {
  recordedNotes.length = 0;
  activeNotes.clear();
  openDrumHitsByDev.clear();
  deviceClefMemory.clear();
  currentBeat = 0;
  lastFrameMs = null;
  hasBeatAnchor = false;
  hasExternalClock = false;
  clockBpm = null;
  activeTimeSigId = getCurrentTimeSignatureSpec().id;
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

export function notationOnBeat(bar, beatInBar, totalBeat, bpm = null, nowMs = performance.now()) {
  const authBeat = Number.isFinite(totalBeat)
    ? totalBeat
    : (Number.isFinite(bar) && Number.isFinite(beatInBar) ? bar * 4 + beatInBar : null);
  if (authBeat === null || authBeat < 0) return;

  if (bpm != null && Number.isFinite(bpm) && bpm >= 5 && bpm <= 400) {
    clockBpm = bpm;
  }

  notationAdvanceClock(nowMs);

  if (hasExternalClock && authBeat < currentBeat - 1.0) {
    // External restart (e.g., terminal or LaunchControl) jumped clock backward
    recordedNotes.length = 0;
    activeNotes.clear();
    openDrumHitsByDev.clear();
    deviceClefMemory.clear();
    currentBeat = authBeat;
    hasBeatAnchor = true;
    hasExternalClock = true;
    lastFrameMs = nowMs;
    return;
  }

  if (!hasBeatAnchor || !hasExternalClock) {
    currentBeat = authBeat;
    hasBeatAnchor = true;
    hasExternalClock = true;
    lastFrameMs = nowMs;
    return;
  }

  const err = authBeat - currentBeat;
  if (Math.abs(err) > 0.15) {
    currentBeat = authBeat;
  } else {
    currentBeat += err * 0.35;
  }
  lastFrameMs = nowMs;
}

function finalizeOpenDrumHitsBefore(dev, newStartTick, ts = TIME_SIGNATURES['4:4']) {
  const list = openDrumHitsByDev.get(dev);
  if (!list || list.length === 0) return;
  const remaining = [];
  for (const hit of list) {
    if (hit.startTick < newStartTick) {
      const endTick = Math.min(newStartTick, hit.startTick + ts.pulseTicks);
      hit.endTick = Math.max(hit.startTick + 3, endTick);
      hit.endBeat = hit.endTick / ts.ticksPerFrameworkBeat;
    } else {
      remaining.push(hit);
    }
  }
  if (remaining.length > 0) openDrumHitsByDev.set(dev, remaining);
  else openDrumHitsByDev.delete(dev);
}

export function notationOnNoteOn(dev, note, vel = 100, beat = null, durBeats = null, nowMs = performance.now()) {
  const ts = getCurrentTimeSignatureSpec();
  syncActiveTimeSignature(ts);
  notationAdvanceClock(nowMs);

  const hasAuthBeat = beat != null && Number.isFinite(beat) && beat >= 0;
  let noteBeat;
  if (hasAuthBeat) {
    if (hasExternalClock && beat < currentBeat - 1.0) {
      recordedNotes.length = 0;
      activeNotes.clear();
      openDrumHitsByDev.clear();
      deviceClefMemory.clear();
      currentBeat = beat;
    } else if (!hasBeatAnchor || !hasExternalClock || Math.abs(beat - currentBeat) > 0.25) {
      currentBeat = beat;
    }
    hasBeatAnchor = true;
    hasExternalClock = true;
    lastFrameMs = nowMs;
    noteBeat = beat;
  } else {
    if (!hasBeatAnchor) {
      currentBeat = 0;
      hasBeatAnchor = true;
      lastFrameMs = nowMs;
    } else {
      const exactTick = currentBeat * ts.ticksPerFrameworkBeat;
      const errTicks = Math.round(exactTick) - exactTick;
      if (Math.abs(errTicks) < 0.35) {
        currentBeat += (errTicks * 0.08) / ts.ticksPerFrameworkBeat;
      }
    }
    noteBeat = currentBeat;
  }

  const startTick = snapToValidTick(Math.round(noteBeat * ts.ticksPerFrameworkBeat), ts);
  const isDrum = isDrumDevice(dev);

  if (isDrum) {
    finalizeOpenDrumHitsBefore(dev, startTick, ts);
    const hit = {
      dev,
      midi: note,
      vel,
      isDrum: true,
      startBeat: noteBeat,
      startTick,
      plannedDurBeats: null,
      plannedEndBeat: null,
      plannedEndTick: null,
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
      prev.endBeat = Math.max(prev.startBeat + 0.08, noteBeat);
      prev.endTick = Math.max(prev.startTick + 3, snapToValidTick(Math.round(prev.endBeat * ts.ticksPerFrameworkBeat), ts));
      activeNotes.delete(key);
    }
    const hasPlannedDur = durBeats != null && Number.isFinite(durBeats) && durBeats > 0;
    const plannedDurBeats = hasPlannedDur ? durBeats : null;
    const plannedEndBeat = hasPlannedDur ? (noteBeat + durBeats) : null;
    const plannedEndTick = hasPlannedDur
      ? Math.max(startTick + 3, snapToValidTick(Math.round(plannedEndBeat * ts.ticksPerFrameworkBeat), ts))
      : null;
    const entry = {
      dev,
      midi: note,
      vel,
      isDrum: false,
      startBeat: noteBeat,
      startTick,
      plannedDurBeats,
      plannedEndBeat,
      plannedEndTick,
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

export function notationOnNoteOff(dev, note, beat = null, nowMs = performance.now()) {
  const ts = getCurrentTimeSignatureSpec();
  syncActiveTimeSignature(ts);
  notationAdvanceClock(nowMs);
  if (isDrumDevice(dev)) return;

  const hasAuthBeat = beat != null && Number.isFinite(beat) && beat >= 0;
  const offBeat = hasAuthBeat ? beat : currentBeat;

  const key = `${dev}-${note}`;
  const entry = activeNotes.get(key);
  if (entry) {
    entry.endBeat = Math.max(entry.startBeat + 0.08, offBeat);
    entry.endTick = Math.max(entry.startTick + 3, snapToValidTick(Math.round(entry.endBeat * ts.ticksPerFrameworkBeat), ts));
    activeNotes.delete(key);
  }
}

export function notationOnAllNotesOff(dev) {
  const ts = getCurrentTimeSignatureSpec();
  syncActiveTimeSignature(ts);
  const nowMs = performance.now();
  notationAdvanceClock(nowMs);
  for (const [key, entry] of activeNotes.entries()) {
    if (!dev || entry.dev === dev) {
      entry.endBeat = Math.max(entry.startBeat + 0.08, currentBeat);
      entry.endTick = Math.max(entry.startTick + 3, snapToValidTick(Math.round(entry.endBeat * ts.ticksPerFrameworkBeat), ts));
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

function wrapTextTwoLines(ctx, text, maxW) {
  if (!text) return [];
  if (ctx.measureText(text).width <= maxW) return [text];
  const words = text.split(/\s+/).filter(Boolean);
  if (words.length < 2) return [truncateTextToWidth(ctx, text, maxW)];
  let bestIdx = 1;
  let bestMax = Infinity;
  for (let i = 1; i < words.length; i++) {
    const a = words.slice(0, i).join(' ');
    const b = words.slice(i).join(' ');
    const m = Math.max(ctx.measureText(a).width, ctx.measureText(b).width);
    if (m < bestMax) {
      bestMax = m;
      bestIdx = i;
    }
  }
  return [
    truncateTextToWidth(ctx, words.slice(0, bestIdx).join(' '), maxW),
    truncateTextToWidth(ctx, words.slice(bestIdx).join(' '), maxW),
  ];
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

function drawTimeSignature(ctx, cx, centerY, s, color, ts = TIME_SIGNATURES['4:4']) {
  ctx.save();
  ctx.fillStyle = color;
  ctx.globalAlpha = 0.85;
  const twoDigit = ts.num >= 10 || ts.den >= 10;
  const fontSize = twoDigit
    ? Math.max(8, Math.round(s * 1.78))
    : Math.max(9, Math.round(s * 2.15));
  ctx.font = `700 ${fontSize}px Georgia, "Times New Roman", serif`;
  ctx.textAlign = 'center';
  ctx.textBaseline = 'middle';
  ctx.fillText(String(ts.num), cx, centerY - s * 0.98);
  ctx.fillText(String(ts.den), cx, centerY + s * 1.02);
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
  } else if (beams === 2) {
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
  } else if (beams >= 3) {
    const drawUpperFlag = (uOff) => {
      ctx.beginPath();
      ctx.moveTo(x0, py(uOff));
      ctx.bezierCurveTo(x0 + 0.10 * s, py(uOff + 0.32), x0 + 0.86 * s, py(uOff + 0.58), x0 + 1.04 * s, py(uOff + 1.18));
      ctx.bezierCurveTo(x0 + 1.10 * s, py(uOff + 1.42), x0 + 1.03 * s, py(uOff + 1.62), x0 + 0.92 * s, py(uOff + 1.76));
      ctx.bezierCurveTo(x0 + 0.96 * s, py(uOff + 1.54), x0 + 0.92 * s, py(uOff + 1.30), x0 + 0.84 * s, py(uOff + 1.10));
      ctx.bezierCurveTo(x0 + 0.66 * s, py(uOff + 0.74), x0 + 0.28 * s, py(uOff + 0.60), x0, py(uOff + 0.50));
      ctx.closePath();
      ctx.fill();
    };
    drawUpperFlag(0.0);
    drawUpperFlag(0.72);
    // 3rd (lowest) flag with curled tail
    ctx.beginPath();
    ctx.moveTo(x0, py(1.44));
    ctx.bezierCurveTo(x0 + 0.12 * s, py(1.78), x0 + 0.92 * s, py(2.06), x0 + 1.08 * s, py(2.68));
    ctx.bezierCurveTo(x0 + 1.16 * s, py(3.06), x0 + 1.00 * s, py(3.42), x0 + 0.72 * s, py(3.68));
    ctx.bezierCurveTo(x0 + 0.90 * s, py(3.36), x0 + 0.96 * s, py(3.00), x0 + 0.86 * s, py(2.66));
    ctx.bezierCurveTo(x0 + 0.70 * s, py(2.26), x0 + 0.30 * s, py(2.08), x0, py(1.98));
    ctx.closePath();
    ctx.fill();
  }
  ctx.restore();
}

function drawRest(ctx, rest, x, centerY, s, color, alpha = 0.76, showTuplet = true) {
  ctx.save();
  ctx.fillStyle = color;
  ctx.strokeStyle = color;
  ctx.globalAlpha = alpha;
  ctx.lineCap = 'round';
  ctx.lineJoin = 'round';

  if (rest.type === 'whole') {
    const rw = s * 1.15;
    const rh = s * 0.48;
    ctx.fillRect(x - rw / 2, centerY - s, rw, rh);
  } else if (rest.type === 'half') {
    const rw = s * 1.15;
    const rh = s * 0.48;
    ctx.fillRect(x - rw / 2, centerY - rh, rw, rh);
  } else if (rest.type === 'quarter') {
    // Classic filled calligraphic quarter rest centered on middle line
    ctx.beginPath();
    ctx.moveTo(x - 0.18 * s, centerY - 1.45 * s);
    ctx.lineTo(x + 0.34 * s, centerY - 0.72 * s);
    ctx.bezierCurveTo(x + 0.14 * s, centerY - 0.44 * s, x - 0.04 * s, centerY - 0.24 * s, x + 0.06 * s, centerY - 0.02 * s);
    ctx.lineTo(x + 0.42 * s, centerY + 0.48 * s);
    ctx.bezierCurveTo(x + 0.10 * s, centerY + 0.32 * s, x - 0.24 * s, centerY + 0.46 * s, x - 0.18 * s, centerY + 0.80 * s);
    ctx.bezierCurveTo(x - 0.12 * s, centerY + 1.04 * s, x + 0.06 * s, centerY + 1.24 * s, x + 0.24 * s, centerY + 1.45 * s);
    ctx.bezierCurveTo(x - 0.16 * s, centerY + 1.32 * s, x - 0.46 * s, centerY + 0.96 * s, x - 0.42 * s, centerY + 0.56 * s);
    ctx.bezierCurveTo(x - 0.38 * s, centerY + 0.24 * s, x - 0.06 * s, centerY + 0.14 * s, x + 0.12 * s, centerY + 0.24 * s);
    ctx.lineTo(x - 0.32 * s, centerY - 0.32 * s);
    ctx.bezierCurveTo(x - 0.10 * s, centerY - 0.58 * s, x + 0.06 * s, centerY - 0.78 * s, x - 0.02 * s, centerY - 1.00 * s);
    ctx.lineTo(x - 0.28 * s, centerY - 1.36 * s);
    ctx.closePath();
    ctx.fill();
  } else if (rest.type === 'eighth') {
    const bulbR = Math.max(1.8, s * 0.27);
    const bx = x - 0.28 * s;
    const by = centerY - 0.48 * s;
    ctx.beginPath();
    ctx.arc(bx, by, bulbR, 0, Math.PI * 2);
    ctx.fill();

    ctx.lineWidth = Math.max(1.4, s * 0.20);
    ctx.beginPath();
    ctx.moveTo(bx + bulbR * 0.35, by + bulbR * 0.45);
    ctx.quadraticCurveTo(x + 0.08 * s, centerY - 0.24 * s, x + 0.34 * s, centerY - 0.62 * s);
    ctx.lineTo(x - 0.14 * s, centerY + 1.05 * s);
    ctx.stroke();
  } else if (rest.type === 'sixteenth') {
    const bulbR = Math.max(1.7, s * 0.25);
    const b1x = x - 0.22 * s;
    const b1y = centerY - 0.56 * s;
    const b2x = x - 0.38 * s;
    const b2y = centerY + 0.34 * s;

    ctx.beginPath();
    ctx.arc(b1x, b1y, bulbR, 0, Math.PI * 2);
    ctx.arc(b2x, b2y, bulbR, 0, Math.PI * 2);
    ctx.fill();

    ctx.lineWidth = Math.max(1.35, s * 0.19);
    ctx.beginPath();
    ctx.moveTo(b1x + bulbR * 0.35, b1y + bulbR * 0.45);
    ctx.quadraticCurveTo(x + 0.12 * s, centerY - 0.34 * s, x + 0.40 * s, centerY - 0.72 * s);
    ctx.lineTo(x - 0.24 * s, centerY + 1.68 * s);
    ctx.moveTo(b2x + bulbR * 0.35, b2y + bulbR * 0.45);
    ctx.quadraticCurveTo(x - 0.04 * s, centerY + 0.56 * s, x + 0.18 * s, centerY + 0.16 * s);
    ctx.stroke();
  }

  if (rest.dots > 0) {
    const dotOffX = rest.type === 'half' ? 0.9 : (rest.type === 'quarter' ? 0.72 : 0.65);
    ctx.beginPath();
    ctx.arc(x + s * dotOffX, centerY - s * 0.5, Math.max(1.4, s * 0.19), 0, Math.PI * 2);
    ctx.fill();
  }

  if (showTuplet && rest.tuplet === 3) {
    ctx.font = `700 ${Math.max(8.5, Math.round(s * 1.05))}px "Inter", sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'bottom';
    ctx.fillText('3', x, centerY - s * 1.55);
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
    deviceColor,
    bandBg = '#ffffff',
    getBandBgAtY = null,
    rawSegments,
    graceNotes = [],
    barToX,
    tickToX,
    barW,
    gutterW,
    playheadX,
    nowMs,
    minBar,
    maxBar,
    currentTick,
    ts = TIME_SIGNATURES['4:4'],
  } = params;
  const ticksPerBar = ts.ticksPerBar;

  const centerStep = staffRole === 'treble' ? 34 : (staffRole === 'bass' ? 22 : 0);
  const topLineY = centerY - 2 * s;
  const bottomLineY = centerY + 2 * s;

  // Map raw segments and grace notes to diatonic/percussion steps + accidental resolution per bar
  const mapped = [];
  const mappedGrace = [];
  if (staffRole === 'percussion') {
    for (const seg of rawSegments) {
      const spec = DRUM_STAFF_MAP[seg.midi] || { step: 0, head: 'x', stemDir: 1 };
      mapped.push({
        ...seg,
        step: spec.step,
        accToDraw: null,
        drumHead: spec.head,
        drumStemDir: spec.stemDir,
      });
    }
  } else {
    const combined = [];
    for (const seg of rawSegments) {
      combined.push({ isGrace: false, sortTick: seg.startTick, midi: seg.midi, item: seg });
    }
    for (const g of graceNotes) {
      combined.push({ isGrace: true, sortTick: g.anchorTick - 0.5 + g.indexInGroup * 0.01, midi: g.midi, item: g });
    }
    combined.sort((a, b) => (a.sortTick - b.sortTick) || (a.midi - b.midi));
    const barAccState = new Map();
    for (const entry of combined) {
      if (entry.isGrace) {
        const g = entry.item;
        const d = midiToDiatonic(g.midi);
        const key = `${g.bar}:${d.step}`;
        const prevAcc = barAccState.get(key) ?? null;
        let accToDraw = null;
        if (d.acc !== prevAcc) {
          accToDraw = d.acc === null ? 'n' : d.acc;
          barAccState.set(key, d.acc);
        }
        mappedGrace.push({
          ...g,
          step: d.step,
          accToDraw,
        });
      } else {
        const seg = entry.item;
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
  }

  const { events, beamGroups } = groupChordsAndBeams(mapped, ts);
  const rx = s * 0.62;
  const ry = s * 0.44;
  const stemLen = Math.max(s * 3.2, 18.5);

  // Compute screen coordinates & stem directions for all events
  const evGeom = events.map((ev) => {
    const x = tickToX(ev.startTick);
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

  // Align stem direction across each beam group and track max beam depth per group
  const beamGroupMaxBeams = beamGroups.map((grp) => {
    let maxB = 1;
    let sumOffset = 0;
    for (const idx of grp) {
      sumOffset += evGeom[idx].midStep - centerStep;
      if (evGeom[idx].ev.quant.beams > maxB) {
        maxB = evGeom[idx].ev.quant.beams;
      }
    }
    const groupStemDir = sumOffset >= 0 ? -1 : 1;
    for (const idx of grp) {
      evGeom[idx].stemDir = groupStemDir;
    }
    return maxB;
  });

  // Finalize stemX and initial tipY
  for (const g of evGeom) {
    if (!g.ev.quant.hasStem) continue;
    g.stemX = g.stemDir > 0 ? (g.x + rx * 0.88) : (g.x - rx * 0.88);
    const outerStep = g.stemDir > 0 ? g.maxStep : g.minStep;
    const outerY = stepToY(outerStep, centerStep, centerY, s);
    let effStemLen = stemLen;
    if (g.ev.beamGroupId === -1) {
      if (g.ev.quant.beams >= 3) {
        effStemLen = Math.max(s * 4.25, 25);
      } else if (g.ev.quant.beams === 2) {
        effStemLen = Math.max(s * 3.85, 22);
      } else if (g.ev.quant.beams === 1) {
        effStemLen = Math.max(s * 3.45, 20);
      }
    } else if (beamGroupMaxBeams[g.ev.beamGroupId] >= 3) {
      effStemLen = Math.max(s * 3.7, 22);
    }
    g.tipY = outerY - g.stemDir * effStemLen;
  }

  // Compute beam line geometry for each beam group and adjust stems to meet it
  const beamGeoms = [];
  for (let gi = 0; gi < beamGroups.length; gi++) {
    const grp = beamGroups[gi];
    const maxBeams = beamGroupMaxBeams[gi];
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
    const minClear = maxBeams >= 3
      ? Math.max(s * 3.1, stemLen * 0.94)
      : Math.max(s * 2.5, stemLen * 0.82);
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
      beams: maxBeams,
      tuplet: firstG.ev.quant.tuplet,
      notes: grp.map((idx) => ({
        x: evGeom[idx].stemX,
        beams: evGeom[idx].ev.quant.beams,
        startTick: evGeom[idx].ev.startTick,
      })),
    });
  }

  // Compute rests and per-beat tuplet brackets across notes and rests
  const occupiedByBar = new Map();
  for (const seg of mapped) {
    const barStart = seg.bar * ticksPerBar;
    const startInBar = Math.max(0, seg.startTick - barStart);
    const segSpan = Math.max(seg.quant.ticks, seg.rawTicks || 0);
    const endInBar = Math.min(ticksPerBar, startInBar + segSpan);
    if (endInBar <= startInBar) continue;
    let list = occupiedByBar.get(seg.bar);
    if (!list) {
      list = [];
      occupiedByBar.set(seg.bar, list);
    }
    list.push([startInBar, endInBar]);
  }

  const lastActiveBar = Math.min(maxBar, Math.floor(currentTick / ticksPerBar));
  const barRests = [];
  for (let b = minBar; b <= lastActiveBar; b++) {
    const occupiedForBar = occupiedByBar.get(b) || [];
    let maxBarTick;
    if ((b + 1) * ticksPerBar <= currentTick) {
      maxBarTick = ticksPerBar;
    } else {
      const barLocalCur = Math.max(0, currentTick - b * ticksPerBar);
      let maxOccupiedEndInBar = 0;
      for (const pair of occupiedForBar) {
        if (pair[1] > maxOccupiedEndInBar) maxOccupiedEndInBar = pair[1];
      }
      maxBarTick = Math.min(
        ticksPerBar,
        Math.max(maxOccupiedEndInBar, Math.floor(barLocalCur / 12) * 12)
      );
    }

    const rests = computeBarRests(b, occupiedForBar, maxBarTick, ts);
    for (const rest of rests) {
      const rxPos = rest.type === 'whole'
        ? barToX(b) + barW / 2
        : tickToX(rest.startTick);
      barRests.push({ rest, rxPos });
    }
  }

  const tupletBeats = new Map();
  const ensureTupletBeat = (beatIdx) => {
    let info = tupletBeats.get(beatIdx);
    if (!info) {
      info = {
        minX: Infinity,
        maxX: -Infinity,
        minTopY: Infinity,
        hasRest: false,
        hasUnbeamedNote: false,
        beamGroupIds: new Set(),
      };
      tupletBeats.set(beatIdx, info);
    }
    return info;
  };

  for (const g of evGeom) {
    if (g.ev.quant.tuplet !== 3) continue;
    const beatIdx = Math.floor(g.ev.startTick / ts.pulseTicks);
    const info = ensureTupletBeat(beatIdx);
    const headTopY = stepToY(g.maxStep, centerStep, centerY, s) - ry;
    const itemTopY = g.ev.quant.hasStem ? Math.min(headTopY, g.tipY) : headTopY;
    if (g.x < info.minX) info.minX = g.x;
    if (g.x > info.maxX) info.maxX = g.x;
    if (itemTopY < info.minTopY) info.minTopY = itemTopY;
    if (g.ev.beamGroupId !== -1) {
      info.beamGroupIds.add(g.ev.beamGroupId);
    } else {
      info.hasUnbeamedNote = true;
    }
  }

  for (const item of barRests) {
    if (item.rest.tuplet !== 3) continue;
    const beatIdx = Math.floor(item.rest.startTick / ts.pulseTicks);
    const info = ensureTupletBeat(beatIdx);
    const restTopY = centerY - s * 1.15;
    if (item.rxPos < info.minX) info.minX = item.rxPos;
    if (item.rxPos > info.maxX) info.maxX = item.rxPos;
    if (restTopY < info.minTopY) info.minTopY = restTopY;
    info.hasRest = true;
  }

  const bracketedBeats = new Set();
  const tupletBrackets = [];
  for (const [beatIdx, info] of tupletBeats.entries()) {
    const pureSingleBeam = !info.hasRest && !info.hasUnbeamedNote && info.beamGroupIds.size === 1;
    if (pureSingleBeam) continue;
    bracketedBeats.add(beatIdx);
    tupletBrackets.push({
      beatIdx,
      x0: info.minX - rx * 0.9,
      x1: info.maxX + rx * 0.9,
      minTopY: info.minTopY,
    });
  }

  // Track note coordinates for cross-bar ties and anchor layout metadata for grace notes
  const segDrawCoords = new Map();
  const anchorMetaByTick = new Map();
  const eventXsByBar = new Map();

  // Draw notes, ledger lines, accidentals, dots, and stems
  for (const g of evGeom) {
    const { ev, x, stemDir, stemX, tipY } = g;
    let barXs = eventXsByBar.get(ev.bar);
    if (!barXs) {
      barXs = [];
      eventXsByBar.set(ev.bar, barXs);
    }
    barXs.push(x);
    let accCountForEv = 0;
    for (const n of ev.notes) {
      if (n.accToDraw && staffRole !== 'percussion') accCountForEv++;
    }
    const existingMeta = anchorMetaByTick.get(ev.startTick);
    if (!existingMeta) {
      anchorMetaByTick.set(ev.startTick, {
        x,
        accCount: accCountForEv,
        minStep: g.minStep,
        maxStep: g.maxStep,
        stemDir,
      });
    } else {
      if (accCountForEv > existingMeta.accCount) existingMeta.accCount = accCountForEv;
      if (g.minStep < existingMeta.minStep) existingMeta.minStep = g.minStep;
      if (g.maxStep > existingMeta.maxStep) existingMeta.maxStep = g.maxStep;
    }

    if (x < gutterW - 30 || x > playheadX + 24) continue;

    const age = nowMs - ev.createdMs;
    const flashAlpha = (age >= 0 && age < 280) ? (1 - age / 280) : 0;

    // Ledger lines for chord outer notes
    const ledgerStroke = 'rgba(17, 17, 24, 0.72)';
    if (staffRole !== 'percussion') {
      const topStaffStep = centerStep + 4;
      const botStaffStep = centerStep - 4;
      const lw = rx * 1.65;
      ctx.save();
      ctx.strokeStyle = ledgerStroke;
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
        ctx.strokeStyle = ledgerStroke;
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

      // Standalone (un-beamed) triplet note gets a '3' marker unless beat uses a tuplet bracket
      if (
        ev.quant.tuplet === 3 &&
        ev.beamGroupId === -1 &&
        !bracketedBeats.has(Math.floor(ev.startTick / ts.pulseTicks))
      ) {
        ctx.save();
        ctx.fillStyle = color;
        ctx.font = `700 ${Math.max(9, Math.round(s * 1.15))}px "Inter", sans-serif`;
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText('3', stemX, tipY - stemDir * s * 0.85);
        ctx.restore();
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
        ctx.shadowColor = deviceColor || '#7c3aed';
        ctx.shadowBlur = 6 * flashAlpha;
      }

      if (staffRole === 'percussion') {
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
          ctx.fillStyle = getBandBgAtY ? getBandBgAtY(ny) : bandBg;
          ctx.fill();
          ctx.lineWidth = Math.max(1.5, s * 0.22);
          ctx.strokeStyle = color;
          ctx.stroke();
        } else {
          ctx.fillStyle = color;
          ctx.fill();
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

  // Draw beams (primary, secondary, tertiary, and partial beamlets) and triplet markers
  for (const bg of beamGeoms) {
    if (bg.x1 < gutterW - 30 || bg.x0 > playheadX + 24) continue;
    const beamThickness = bg.beams >= 3 ? Math.max(2.0, s * 0.34) : Math.max(2.6, s * 0.44);
    const beamGap = bg.beams >= 3 ? Math.max(1.6, s * 0.44) : Math.max(2, s * 0.56);
    const dirSign = bg.stemDir > 0 ? 1 : -1;
    const spanDx = Math.max(1, bg.x1 - bg.x0);
    const yAtX = (x) => bg.y0 + (bg.y1 - bg.y0) * ((x - bg.x0) / spanDx);

    const drawBeamSegment = (xA, xB, yOff, thick) => {
      const yA = yAtX(xA) + yOff;
      const yB = yAtX(xB) + yOff;
      ctx.beginPath();
      ctx.moveTo(xA, yA);
      ctx.lineTo(xB, yB);
      ctx.lineTo(xB, yB + dirSign * thick);
      ctx.lineTo(xA, yA + dirSign * thick);
      ctx.closePath();
      ctx.fill();
    };

    ctx.save();
    ctx.fillStyle = color;
    // Primary beam
    drawBeamSegment(bg.x0, bg.x1, 0, beamThickness);

    // Secondary (level 2: 16ths / triplet 16ths / 32nds) and tertiary (level 3: 32nds) sub-beams / beamlets
    const stepOff = beamThickness + beamGap * 0.55;
    const notes = bg.notes || [];
    for (let level = 2; level <= bg.beams; level++) {
      const yOff = dirSign * stepOff * (level - 1);
      const subThick = beamThickness * (bg.beams >= 3 ? 0.92 : 0.85);
      let idx = 0;
      while (idx < notes.length) {
        if (notes[idx].beams < level) {
          idx++;
          continue;
        }
        const a = idx;
        while (idx + 1 < notes.length && notes[idx + 1].beams >= level) {
          idx++;
        }
        const b = idx;
        if (b > a) {
          drawBeamSegment(notes[a].x, notes[b].x, yOff, subThick);
        } else {
          let hookDir;
          if (a === 0) {
            hookDir = 1;
          } else if (a === notes.length - 1) {
            hookDir = -1;
          } else {
            const leftB = notes[a - 1].beams;
            const rightB = notes[a + 1].beams;
            if (rightB > leftB) hookDir = 1;
            else if (leftB > rightB) hookDir = -1;
            else hookDir = (notes[a].startTick % 12 === 0) ? 1 : -1;
          }
          const neighborX = hookDir > 0 ? notes[a + 1].x : notes[a - 1].x;
          const adjDist = Math.abs(neighborX - notes[a].x);
          const hookLen = Math.max(3, Math.min(s * 1.15, adjDist * 0.48));
          const xStart = notes[a].x;
          const xEnd = xStart + hookDir * hookLen;
          drawBeamSegment(Math.min(xStart, xEnd), Math.max(xStart, xEnd), yOff, subThick);
        }
        idx++;
      }
    }

    // Tuplet '3' numeral on pure beamed triplet groups
    const beamBeatIdx = bg.grp.length > 0 ? Math.floor(evGeom[bg.grp[0]].ev.startTick / ts.pulseTicks) : -1;
    if (bg.tuplet === 3 && !bracketedBeats.has(beamBeatIdx)) {
      const mx = (bg.x0 + bg.x1) / 2;
      const my = (bg.y0 + bg.y1) / 2 - dirSign * (s * 0.9);
      ctx.font = `700 ${Math.max(9, Math.round(s * 1.15))}px "Inter", sans-serif`;
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      ctx.fillText('3', mx, my);
    }
    ctx.restore();
  }

  // Draw miniature grace notes (single slashed acciaccatura or beamed 2-3 note ornament)
  if (staffRole !== 'percussion' && mappedGrace.length > 0) {
    const graceByAnchor = new Map();
    for (const gn of mappedGrace) {
      let arr = graceByAnchor.get(gn.anchorTick);
      if (!arr) {
        arr = [];
        graceByAnchor.set(gn.anchorTick, arr);
      }
      arr.push(gn);
    }
    const grx = rx * 0.64;
    const gry = ry * 0.64;
    const gStemLen = Math.max(s * 2.15, 12.5);
    const gStemW = Math.max(0.95, s * 0.12);
    const topStaffStep = centerStep + 4;
    const botStaffStep = centerStep - 4;
    const ledgerStroke = 'rgba(17, 17, 24, 0.72)';

    for (const [anchorTick, items] of graceByAnchor.entries()) {
      const anchorX = tickToX(anchorTick);
      if (anchorX < gutterW - 36 || anchorX > playheadX + 24) continue;

      const anchorBar = Math.floor(anchorTick / ticksPerBar);
      const anchorMeta = anchorMetaByTick.get(anchorTick) || null;
      const anchorLeftX = (anchorMeta && anchorMeta.accCount > 0)
        ? (anchorX - rx * 2.1 - (anchorMeta.accCount - 1) * s * 0.85 - s * 0.55)
        : (anchorX - rx * 1.35);
      const maxX = anchorLeftX - grx * 1.25;

      let prevX = null;
      const barXs = eventXsByBar.get(anchorBar);
      if (barXs) {
        for (const ex of barXs) {
          if (ex < anchorX - 1 && (prevX === null || ex > prevX)) {
            prevX = ex;
          }
        }
      }
      const minX = prevX !== null ? (prevX + rx + grx * 0.95) : null;

      // Group grace notes by slot indexInGroup
      items.sort((a, b) => (a.indexInGroup - b.indexInGroup) || (a.midi - b.midi));
      const slots = [];
      for (const gn of items) {
        const lastSlot = slots.length > 0 ? slots[slots.length - 1] : null;
        if (lastSlot && lastSlot.idx === gn.indexInGroup) {
          lastSlot.notes.push(gn);
        } else {
          slots.push({ idx: gn.indexInGroup, notes: [gn] });
        }
      }
      const groupSize = slots.length;
      const idealStep = Math.max(grx * 2.5, s * 1.05);
      let step = idealStep;
      let rightX = maxX;
      if (groupSize === 1) {
        const gx = (minX !== null && maxX < minX) ? ((minX + maxX) / 2) : maxX;
        slots[0].x = gx;
      } else {
        if (minX !== null) {
          const avail = Math.max(0, maxX - minX);
          const minStep = grx * 1.85;
          step = Math.max(minStep, Math.min(idealStep, avail / (groupSize - 1)));
          const totalW = step * (groupSize - 1);
          if (maxX - totalW < minX) {
            rightX = minX + totalW;
            if (rightX > maxX) {
              rightX = maxX + (rightX - maxX) * 0.35;
            }
          }
        }
        for (let si = 0; si < groupSize; si++) {
          slots[si].x = rightX - (groupSize - 1 - si) * step;
        }
      }

      // Compute notehead extremes and stem positions (always stem-up)
      for (const slot of slots) {
        let minStep = Infinity;
        let maxStep = -Infinity;
        for (const gn of slot.notes) {
          if (gn.step < minStep) minStep = gn.step;
          if (gn.step > maxStep) maxStep = gn.step;
        }
        slot.minStep = minStep;
        slot.maxStep = maxStep;
        slot.stemX = slot.x + grx * 0.88;
        slot.tipY = stepToY(maxStep, centerStep, centerY, s) - gStemLen;
      }

      // Draw ledger lines, accidentals, and miniature noteheads
      for (const slot of slots) {
        const gx = slot.x;
        if (slot.maxStep >= topStaffStep + 2 || slot.minStep <= botStaffStep - 2) {
          const lw = grx * 1.65;
          ctx.save();
          ctx.strokeStyle = ledgerStroke;
          ctx.lineWidth = 0.9;
          ctx.beginPath();
          if (slot.maxStep >= topStaffStep + 2) {
            for (let st = topStaffStep + 2; st <= slot.maxStep; st += 2) {
              const ly = stepToY(st, centerStep, centerY, s);
              ctx.moveTo(gx - lw, ly);
              ctx.lineTo(gx + lw, ly);
            }
          }
          if (slot.minStep <= botStaffStep - 2) {
            for (let st = botStaffStep - 2; st >= slot.minStep; st -= 2) {
              const ly = stepToY(st, centerStep, centerY, s);
              ctx.moveTo(gx - lw, ly);
              ctx.lineTo(gx + lw, ly);
            }
          }
          ctx.stroke();
          ctx.restore();
        }

        let accSlot = 0;
        for (const gn of slot.notes) {
          const gy = stepToY(gn.step, centerStep, centerY, s);
          if (gn.accToDraw) {
            const accX = gx - grx * 2.15 - accSlot * s * 0.65;
            drawAccidental(ctx, gn.accToDraw, accX, gy, s * 0.72, color);
            accSlot++;
          }
          ctx.save();
          ctx.translate(gx, gy);
          ctx.rotate(-0.34);
          ctx.fillStyle = color;
          ctx.beginPath();
          ctx.ellipse(0, 0, grx, gry, 0, 0, Math.PI * 2);
          ctx.fill();
          ctx.restore();
        }
      }

      // Draw stems, flag+slash (single acciaccatura) or double beam (2-3 note ornament)
      if (groupSize === 1) {
        const slot = slots[0];
        const anchorY = stepToY(slot.minStep, centerStep, centerY, s) - s * 0.06;
        ctx.save();
        ctx.strokeStyle = color;
        ctx.lineWidth = gStemW;
        ctx.beginPath();
        ctx.moveTo(slot.stemX, anchorY);
        ctx.lineTo(slot.stemX, slot.tipY);
        ctx.stroke();
        ctx.restore();

        drawFlag(ctx, slot.stemX, slot.tipY, 1, 1, s * 0.65, color);

        // Diagonal acciaccatura slash
        ctx.save();
        ctx.strokeStyle = color;
        ctx.lineWidth = Math.max(0.9, s * 0.11);
        ctx.lineCap = 'round';
        ctx.beginPath();
        ctx.moveTo(slot.stemX - s * 0.32, slot.tipY + s * 0.95);
        ctx.lineTo(slot.stemX + s * 0.78, slot.tipY + s * 0.18);
        ctx.stroke();
        ctx.restore();
      } else {
        const firstSlot = slots[0];
        const lastSlot = slots[groupSize - 1];
        const dx = Math.max(1, lastSlot.stemX - firstSlot.stemX);
        let y0 = firstSlot.tipY;
        let y1 = lastSlot.tipY;
        const maxSlope = Math.min(s * 0.95, dx * 0.28);
        if (Math.abs(y1 - y0) > maxSlope) {
          const mid = (y0 + y1) / 2;
          const half = (Math.sign(y1 - y0) * maxSlope) / 2;
          y0 = mid - half;
          y1 = mid + half;
        }
        const minClear = Math.max(s * 1.9, gStemLen * 0.85);
        let shift = 0;
        for (const slot of slots) {
          const t = (slot.stemX - firstSlot.stemX) / dx;
          const beamY = y0 + (y1 - y0) * t;
          const needed = stepToY(slot.maxStep, centerStep, centerY, s) - minClear;
          if (beamY > needed) shift = Math.min(shift, needed - beamY);
        }
        y0 += shift;
        y1 += shift;

        ctx.save();
        ctx.strokeStyle = color;
        ctx.lineWidth = gStemW;
        ctx.beginPath();
        for (const slot of slots) {
          const t = (slot.stemX - firstSlot.stemX) / dx;
          const tipY = y0 + (y1 - y0) * t;
          const anchorY = stepToY(slot.minStep, centerStep, centerY, s) - s * 0.06;
          ctx.moveTo(slot.stemX, anchorY);
          ctx.lineTo(slot.stemX, tipY);
        }
        ctx.stroke();

        // Miniature double beam (16th-note ornament beams)
        const bThick = Math.max(1.5, s * 0.24);
        const bGap = Math.max(1.4, s * 0.34);
        const drawGraceBeam = (yOff) => {
          ctx.beginPath();
          ctx.moveTo(firstSlot.stemX, y0 + yOff);
          ctx.lineTo(lastSlot.stemX, y1 + yOff);
          ctx.lineTo(lastSlot.stemX, y1 + yOff + bThick);
          ctx.lineTo(firstSlot.stemX, y0 + yOff + bThick);
          ctx.closePath();
          ctx.fill();
        };
        ctx.fillStyle = color;
        drawGraceBeam(0);
        drawGraceBeam(bThick + bGap * 0.65);
        ctx.restore();
      }

      // Draw subtle curved slur underneath from first grace note to principal note
      if (anchorMeta && anchorX - slots[0].x > 4) {
        const g1Y = stepToY(slots[0].minStep, centerStep, centerY, s);
        const aY = stepToY(anchorMeta.minStep, centerStep, centerY, s);
        const sx1 = slots[0].x + grx * 0.25;
        const sy1 = g1Y + gry * 1.15;
        const sx2 = anchorX - rx * 0.35;
        const sy2 = aY + ry * 1.15;
        const ctrlY = Math.max(sy1, sy2) + Math.max(s * 0.58, Math.min(s * 1.05, (sx2 - sx1) * 0.22));
        ctx.save();
        ctx.strokeStyle = color;
        ctx.lineWidth = Math.max(0.95, s * 0.12);
        ctx.lineCap = 'round';
        ctx.beginPath();
        ctx.moveTo(sx1, sy1);
        ctx.bezierCurveTo(
          sx1 + (sx2 - sx1) * 0.28, ctrlY,
          sx2 - (sx2 - sx1) * 0.28, ctrlY,
          sx2, sy2
        );
        ctx.stroke();
        ctx.restore();
      }
    }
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

  // Draw rests for silent gaps within each bar
  for (const item of barRests) {
    if (item.rxPos < gutterW - 16 || item.rxPos > playheadX - 4) continue;
    const beatIdx = Math.floor(item.rest.startTick / ts.pulseTicks);
    drawRest(ctx, item.rest, item.rxPos, centerY, s, color, 0.9, !bracketedBeats.has(beatIdx));
  }

  // Draw one clean per-beat tuplet bracket above mixed/un-beamed triplet beats
  if (tupletBrackets.length > 0) {
    ctx.save();
    ctx.strokeStyle = color;
    ctx.fillStyle = color;
    ctx.lineWidth = Math.max(1.1, s * 0.14);
    ctx.font = `700 ${Math.max(9, Math.round(s * 1.12))}px "Inter", sans-serif`;
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    const hookH = Math.max(3, s * 0.45);
    const numGap = s * 0.62;
    for (const tb of tupletBrackets) {
      if (tb.x1 < gutterW - 20 || tb.x0 > playheadX + 20) continue;
      const bracketY = Math.min(topLineY - s * 1.15, tb.minTopY - s * 0.6);
      const midX = (tb.x0 + tb.x1) / 2;
      if (tb.x1 - tb.x0 >= s * 1.4 && midX - tb.x0 > numGap + 2) {
        ctx.beginPath();
        ctx.moveTo(tb.x0, bracketY + hookH);
        ctx.lineTo(tb.x0, bracketY);
        ctx.lineTo(midX - numGap, bracketY);
        ctx.moveTo(midX + numGap, bracketY);
        ctx.lineTo(tb.x1, bracketY);
        ctx.lineTo(tb.x1, bracketY + hookH);
        ctx.stroke();
      }
      ctx.fillText('3', midX, bracketY);
    }
    ctx.restore();
  }

  return { topLineY, bottomLineY };
}

export function computeBarGeometry(currentBeat, playheadX, s, barW = null, timeSignature = '4:4') {
  const ts = resolveTimeSignature(timeSignature);
  const effBarW = barW == null ? ts.barW : barW;
  const barPadLeft = Math.max(16, Math.round(s * 2.0));
  const barPadRight = Math.max(10, Math.round(s * 1.1));
  const barContentW = Math.max(40, effBarW - barPadLeft - barPadRight);
  const barToX = (barIdx) => playheadX - barPadLeft - (currentBeat / ts.frameworkBeatsPerBar - barIdx) * effBarW;
  const tickToX = (tick) => {
    const b = Math.floor(tick / ts.ticksPerBar);
    const u = (tick - b * ts.ticksPerBar) / ts.ticksPerBar;
    return barToX(b) + barPadLeft + u * barContentW;
  };
  return { barW: effBarW, barPadLeft, barPadRight, barContentW, barToX, tickToX };
}

export function sortDeviceLayouts(layouts) {
  return layouts.slice().sort((a, b) => {
    const aDrum = (a.isDrum || a.clefMode === 'percussion') ? 1 : 0;
    const bDrum = (b.isDrum || b.clefMode === 'percussion') ? 1 : 0;
    if (aDrum !== bDrum) return aDrum - bDrum;
    return a.devIdx - b.devIdx;
  });
}

export function buildStaffDisplayData(notes, currentTick, timeSignature = '4:4') {
  const { mainNotes, graceNotes } = separateGraceNotes(notes, currentTick, timeSignature);
  const segments = [];
  const normNotes = normalizeStaffNotesForDisplay(mainNotes, currentTick, timeSignature);
  for (const entry of normNotes) {
    const segs = splitNoteByBars(entry.startTick, entry.endTick, timeSignature);
    for (const seg of segs) {
      if (seg.tiedFromPrev && seg.startTick > currentTick) continue;
      segments.push({
        ...seg,
        midi: entry.note.midi,
        createdMs: entry.note.createdMs,
        live: entry.live,
        sourceNote: entry.note,
      });
    }
  }
  return { segments, graceNotes };
}

export function buildStaffDisplaySegments(notes, currentTick, timeSignature = '4:4') {
  return buildStaffDisplayData(notes, currentTick, timeSignature).segments;
}

export function renderNotationFrame(ctx, w, h, nowMs = performance.now()) {
  const ts = getCurrentTimeSignatureSpec();
  syncActiveTimeSignature(ts);
  ctx.fillStyle = '#ffffff';
  ctx.fillRect(0, 0, w, h);

  const gutterW = Math.max(162, Math.min(220, Math.round(w * 0.19)));
  const rightPad = 24;
  const playheadX = Math.max(gutterW + 60, w - rightPad);
  const barW = ts.barW;
  const pxPerBeat = barW / ts.frameworkBeatsPerBar;
  const minVisibleBeat = currentBeat - (playheadX - gutterW) / pxPerBeat;

  // Safety timeouts for stale active notes & finalize aged drum hits
  for (const [key, entry] of activeNotes.entries()) {
    if (entry.endBeat === null && (nowMs - entry.createdMs) > 15000) {
      entry.endBeat = Number.isFinite(entry.plannedEndBeat)
        ? Math.max(entry.startBeat + 0.08, entry.plannedEndBeat)
        : Math.max(entry.startBeat + 0.08, currentBeat);
      entry.endTick = Math.max(entry.startTick + 3, snapToValidTick(Math.round(entry.endBeat * ts.ticksPerFrameworkBeat), ts));
      activeNotes.delete(key);
    }
  }
  for (const [dev, list] of openDrumHitsByDev.entries()) {
    const keep = [];
    for (const hit of list) {
      if ((currentBeat - hit.startBeat) >= 1.0) {
        hit.endTick = hit.startTick + 12; // isolated drum hit defaults to eighth note
        hit.endBeat = hit.endTick / ts.ticksPerFrameworkBeat;
      } else {
        keep.push(hit);
      }
    }
    if (keep.length > 0) openDrumHitsByDev.set(dev, keep);
    else openDrumHitsByDev.delete(dev);
  }

  // Prune notes far off the left edge (keep at least 2 bars so Full Screen reveals recent bars)
  const pruneBeforeBeat = minVisibleBeat - Math.max(12, ts.frameworkBeatsPerBar * 2);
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
    ctx.strokeStyle = 'rgba(20, 20, 28, 0.25)';
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (let l = -2; l <= 2; l++) {
      const y = midY + l * s;
      ctx.moveTo(gutterW, y);
      ctx.lineTo(playheadX, y);
    }
    ctx.stroke();
    ctx.fillStyle = 'rgba(40, 40, 55, 0.70)';
    ctx.font = '500 12.5px "Inter", sans-serif';
    ctx.textAlign = 'center';
    ctx.textBaseline = 'middle';
    ctx.fillText('Waiting for active instruments…', (gutterW + playheadX) / 2, midY - s * 3.6);
    ctx.restore();
    return;
  }

  // Classify active devices and compute proportional staff bands
  let deviceLayouts = [];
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
    deviceLayouts.push({ devIdx, dev, color, notes, clefMode, isDrum, units });
  }
  deviceLayouts = sortDeviceLayouts(deviceLayouts);

  const topHeaderH = 22;
  const bottomPad = 10;
  const availH = Math.max(60, h - topHeaderH - bottomPad);
  const unitH = availH / totalUnits;
  const s = Math.max(4.5, Math.min(11, unitH / 8.8));
  const { barToX, tickToX } = computeBarGeometry(currentBeat, playheadX, s, barW, ts);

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
  const minBar = Math.max(0, Math.floor(minVisibleBeat / ts.frameworkBeatsPerBar) - 1);
  const maxBar = Math.max(minBar, Math.ceil(currentBeat / ts.frameworkBeatsPerBar) + 1);

  // ── Scrolling Notation Area (clipped to [gutterW, playheadX + 18]) ──────────
  ctx.save();
  ctx.beginPath();
  ctx.rect(gutterW, 0, Math.max(0, w - gutterW), h);
  ctx.clip();

  // Bar numbers along top header
  ctx.save();
  ctx.fillStyle = 'rgba(45, 45, 60, 0.75)';
  ctx.font = '600 10.5px "JetBrains Mono", monospace';
  ctx.textAlign = 'left';
  ctx.textBaseline = 'middle';
  for (let b = minBar; b <= maxBar; b++) {
    const bx = barToX(b);
    if (bx >= gutterW - 4 && bx <= playheadX - 8) {
      ctx.fillText(String(b + 1), bx + 5, topHeaderH / 2);
    }
  }
  ctx.restore();

  // Draw staff lines & barlines per active device
  const baseBg = '#ffffff';
  const altBandBg = '#f3f3f3';
  const staffLineStroke = 'rgba(20, 20, 28, 0.38)';
  const barlineStroke = 'rgba(17, 17, 24, 0.68)';
  const getBandBgAtY = (y) => {
    for (let i = 0; i < deviceLayouts.length; i++) {
      const b = deviceLayouts[i];
      if (y >= b.bandTop && y < b.bandTop + b.bandH) {
        return (i % 2 === 1) ? altBandBg : baseBg;
      }
    }
    return baseBg;
  };

  // Pass 1: alternating device band backgrounds, dividers, staves, and barlines
  for (let idx = 0; idx < deviceLayouts.length; idx++) {
    const item = deviceLayouts[idx];
    const centers = item.clefMode === 'grand'
      ? [item.trebleCenterY, item.bassCenterY]
      : [item.singleCenterY];

    // Alternating device band background & subtle divider
    if (idx % 2 === 1) {
      ctx.fillStyle = altBandBg;
      ctx.fillRect(gutterW, item.bandTop, playheadX - gutterW, item.bandH);
    }
    if (idx > 0) {
      ctx.strokeStyle = 'rgba(0, 0, 0, 0.08)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(gutterW, item.bandTop);
      ctx.lineTo(playheadX, item.bandTop);
      ctx.stroke();
    }

    // Horizontal 5-line staves
    ctx.strokeStyle = staffLineStroke;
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
    ctx.strokeStyle = barlineStroke;
    ctx.lineWidth = 1.25;
    ctx.beginPath();
    for (let b = minBar; b <= maxBar; b++) {
      const bx = barToX(b);
      if (bx >= gutterW && bx <= playheadX) {
        ctx.moveTo(bx, sysTopY);
        ctx.lineTo(bx, sysBotY);
      }
    }
    ctx.stroke();
  }

  // Pass 2: render all notes/stems/beams/ledger lines on top of all band backgrounds
  const currentTick = Math.max(0, Math.round(currentBeat * ts.ticksPerFrameworkBeat));
  for (let idx = 0; idx < deviceLayouts.length; idx++) {
    const item = deviceLayouts[idx];
    const bandBg = (idx % 2 === 1) ? altBandBg : baseBg;

    // Build bar-split segments per staff role after normalizing voice/chord timing
    const staffBuckets = item.clefMode === 'grand'
      ? { treble: [], bass: [] }
      : (item.clefMode === 'bass'
          ? { bass: [] }
          : (item.clefMode === 'percussion' ? { percussion: [] } : { treble: [] }));
    const notesByRole = item.clefMode === 'grand'
      ? { treble: [], bass: [] }
      : (item.clefMode === 'bass'
          ? { bass: [] }
          : (item.clefMode === 'percussion' ? { percussion: [] } : { treble: [] }));

    for (const n of item.notes) {
      let targetRole = item.clefMode;
      if (item.clefMode === 'grand') {
        targetRole = n.midi >= 60 ? 'treble' : 'bass';
      }
      if (notesByRole[targetRole]) {
        notesByRole[targetRole].push(n);
      }
    }

    for (const role of Object.keys(staffBuckets)) {
      staffBuckets[role] = buildStaffDisplayData(notesByRole[role], currentTick, ts);
    }

    const inkColor = '#111111';
    if (item.clefMode === 'grand') {
      renderStaffGroup(ctx, {
        devIdx: item.devIdx,
        staffRole: 'treble',
        centerY: item.trebleCenterY,
        s,
        color: inkColor,
        deviceColor: item.color,
        bandBg,
        getBandBgAtY,
        rawSegments: staffBuckets.treble.segments,
        graceNotes: staffBuckets.treble.graceNotes,
        barToX,
        tickToX,
        barW,
        gutterW,
        playheadX,
        nowMs,
        minBar,
        maxBar,
        currentTick,
        ts,
      });
      renderStaffGroup(ctx, {
        devIdx: item.devIdx,
        staffRole: 'bass',
        centerY: item.bassCenterY,
        s,
        color: inkColor,
        deviceColor: item.color,
        bandBg,
        getBandBgAtY,
        rawSegments: staffBuckets.bass.segments,
        graceNotes: staffBuckets.bass.graceNotes,
        barToX,
        tickToX,
        barW,
        gutterW,
        playheadX,
        nowMs,
        minBar,
        maxBar,
        currentTick,
        ts,
      });
    } else {
      const role = item.clefMode;
      renderStaffGroup(ctx, {
        devIdx: item.devIdx,
        staffRole: role,
        centerY: item.singleCenterY,
        s,
        color: inkColor,
        deviceColor: item.color,
        bandBg,
        getBandBgAtY,
        rawSegments: staffBuckets[role].segments,
        graceNotes: staffBuckets[role].graceNotes,
        barToX,
        tickToX,
        barW,
        gutterW,
        playheadX,
        nowMs,
        minBar,
        maxBar,
        currentTick,
        ts,
      });
    }
  }

  // Playhead line at right edge
  ctx.save();
  ctx.strokeStyle = 'rgba(124, 58, 237, 0.65)';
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
  const bracePad = 14;
  const twoDigitTs = ts.num >= 10 || ts.den >= 10;
  const clefInnerW = twoDigitTs ? Math.max(46, s * 5.8) : Math.max(40, s * 5.2);
  const clefZoneW = clefInnerW + bracePad;
  const clefStart = gutterW - clefZoneW;
  const staffLeft = clefStart + bracePad;
  const labelZoneW = Math.max(36, gutterW - clefZoneW - 12);

  // Keep Active Parts column dark/colored while clef margin is white paper
  ctx.fillStyle = '#0a0718';
  ctx.fillRect(0, 0, clefStart, h);
  ctx.fillStyle = '#ffffff';
  ctx.fillRect(clefStart, 0, clefZoneW, h);
  ctx.strokeStyle = 'rgba(110, 70, 240, 0.35)';
  ctx.lineWidth = 1;
  ctx.beginPath();
  ctx.moveTo(clefStart, 0);
  ctx.lineTo(clefStart, h);
  ctx.stroke();

  // Header label in gutter
  ctx.fillStyle = 'rgba(149, 133, 200, 0.78)';
  ctx.font = '700 9.5px "Inter", sans-serif';
  ctx.textAlign = 'left';
  ctx.textBaseline = 'middle';
  ctx.fillText('ACTIVE PARTS', 12, topHeaderH / 2);

  const gutterClefColor = '#111111';
  const gutterTimeColor = '#111111';
  const gutterSysBarStroke = 'rgba(17, 17, 24, 0.72)';

  for (let idx = 0; idx < deviceLayouts.length; idx++) {
    if (idx % 2 === 1) {
      const { bandTop, bandH } = deviceLayouts[idx];
      ctx.fillStyle = altBandBg;
      ctx.fillRect(clefStart, bandTop, clefZoneW, bandH);
    }
  }

  for (let idx = 0; idx < deviceLayouts.length; idx++) {
    const item = deviceLayouts[idx];
    const { devIdx, dev, color, clefMode, bandTop, bandH } = item;

    if (idx > 0) {
      ctx.strokeStyle = 'rgba(110, 70, 240, 0.18)';
      ctx.lineWidth = 1;
      ctx.beginPath();
      ctx.moveTo(6, bandTop);
      ctx.lineTo(clefStart - 6, bandTop);
      ctx.stroke();
      ctx.strokeStyle = 'rgba(0, 0, 0, 0.08)';
      ctx.beginPath();
      ctx.moveTo(clefStart, bandTop);
      ctx.lineTo(gutterW, bandTop);
      ctx.stroke();
    }

    // Color stripe on far left
    ctx.fillStyle = color;
    ctx.fillRect(0, bandTop + 4, 4, Math.max(4, bandH - 8));

    // Device badge + name on left side of gutter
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
    const primaryFitsOneLine = ctx.measureText(primary).width <= maxTextW;
    if (!primaryFitsOneLine && bandH >= 48) {
      ctx.font = '600 10.5px "Inter", sans-serif';
      const lines = wrapTextTwoLines(ctx, primary, maxTextW);
      if (lines.length === 2) {
        if (secondary && bandH >= 62) {
          ctx.fillText(lines[0], textX, midBandY - 11);
          ctx.fillText(lines[1], textX, midBandY);
          ctx.fillStyle = 'rgba(149, 133, 200, 0.82)';
          ctx.font = '500 9.5px "JetBrains Mono", monospace';
          ctx.fillText(truncateTextToWidth(ctx, secondary, maxTextW), textX, midBandY + 12);
        } else {
          ctx.fillText(lines[0], textX, midBandY - 5.5);
          ctx.fillText(lines[1], textX, midBandY + 5.5);
        }
      } else {
        if (secondary && bandH >= 42) {
          ctx.fillText(lines[0], textX, midBandY - 6);
          ctx.fillStyle = 'rgba(149, 133, 200, 0.82)';
          ctx.font = '500 9.5px "JetBrains Mono", monospace';
          ctx.fillText(truncateTextToWidth(ctx, secondary, maxTextW), textX, midBandY + 7);
        } else {
          ctx.fillText(lines[0], textX, midBandY);
        }
      }
    } else if (secondary && bandH >= 42) {
      ctx.fillText(truncateTextToWidth(ctx, primary, maxTextW), textX, midBandY - 6);
      ctx.fillStyle = 'rgba(149, 133, 200, 0.82)';
      ctx.font = '500 9.5px "JetBrains Mono", monospace';
      ctx.fillText(truncateTextToWidth(ctx, secondary, maxTextW), textX, midBandY + 7);
    } else {
      ctx.fillText(truncateTextToWidth(ctx, primary, maxTextW), textX, midBandY);
    }
    ctx.restore();

    // Staff extension inside right edge of gutter + clef + 4/4
    const clefX = staffLeft + clefInnerW * 0.40;
    const timeX = gutterW - (twoDigitTs ? Math.max(12, s * 1.35) : Math.max(10, s * 1.15));
    const centers = clefMode === 'grand'
      ? [item.trebleCenterY, item.bassCenterY]
      : [item.singleCenterY];

    ctx.save();
    ctx.strokeStyle = staffLineStroke;
    ctx.lineWidth = 1;
    ctx.beginPath();
    for (const cy of centers) {
      for (let l = -2; l <= 2; l++) {
        const y = cy + l * s;
        ctx.moveTo(staffLeft, y);
        ctx.lineTo(gutterW, y);
      }
    }
    ctx.stroke();

    if (clefMode === 'grand') {
      const sysTopY = item.trebleCenterY - 2 * s;
      const sysBotY = item.bassCenterY + 2 * s;
      ctx.strokeStyle = gutterSysBarStroke;
      ctx.lineWidth = 1.4;
      ctx.beginPath();
      ctx.moveTo(staffLeft, sysTopY);
      ctx.lineTo(staffLeft, sysBotY);
      ctx.stroke();

      drawGrandBrace(ctx, staffLeft - 2, sysTopY, sysBotY, '#111111');
      drawTrebleClef(ctx, clefX, item.trebleCenterY, s, gutterClefColor);
      drawBassClef(ctx, clefX, item.bassCenterY, s, gutterClefColor);
      drawTimeSignature(ctx, timeX, item.trebleCenterY, s, gutterTimeColor, ts);
      drawTimeSignature(ctx, timeX, item.bassCenterY, s, gutterTimeColor, ts);
    } else if (clefMode === 'bass') {
      drawBassClef(ctx, clefX, item.singleCenterY, s, gutterClefColor);
      drawTimeSignature(ctx, timeX, item.singleCenterY, s, gutterTimeColor, ts);
    } else if (clefMode === 'percussion') {
      drawPercussionClef(ctx, clefX, item.singleCenterY, s, gutterClefColor);
      drawTimeSignature(ctx, timeX, item.singleCenterY, s, gutterTimeColor, ts);
    } else {
      drawTrebleClef(ctx, clefX, item.singleCenterY, s, gutterClefColor);
      drawTimeSignature(ctx, timeX, item.singleCenterY, s, gutterTimeColor, ts);
    }
    ctx.restore();
  }
}
