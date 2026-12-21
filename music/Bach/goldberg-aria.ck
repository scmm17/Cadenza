@import "../../framework/cadenza.ck"

// ============================================================
// goldberg-aria.ck -- Goldberg Variations: Aria, BWV 988 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv988-goldberg-aria.mid
//   • Format 1, 3 tracks, 384 TPQ, 3/4, G major, 60 BPM, 32 bars, 418 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Part A: First Phrase     (mm.  1-8,  8 bars)
//   2. Part A: Cadence in D     (mm.  9-16, 8 bars)
//   3. Part B: Development      (mm. 17-24, 8 bars)
//   4. Part B: Return & Cadence (mm. 25-32, 8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (60 BPM)
67 => int root;            // G4 (G major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels [0..1])
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 92);  // MIDI Ch 1 (RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 86);   // MIDI Ch 2 (LH)

[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv988-goldberg-aria.mid", devices);
imp.setGate(0.95);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 3/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("Part A: First Phrase",     1,  8);
imp.addSection("Part A: Cadence in D",     9, 16);
imp.addSection("Part B: Development",     17, 24);
imp.addSection("Part B: Return & Cadence",25, 32);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Goldberg Variations: Aria", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
