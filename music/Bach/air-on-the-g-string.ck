@import "../../framework/cadenza.ck"

// ============================================================
// air-on-the-g-string.ck -- Air on the G String (Suite No. 3, BWV 1068) (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central:
//   music/midi/bwv1068-air-on-the-g-string.mid
//   • Format 1, 6 tracks, 192 TPQ, 4/4, D major, ~35 BPM, 37 bars, 1,016 notes
//   • 4 active MIDI channels -> 4 distinct V3 baroque string voices:
//       - MIDI Ch 1 (Violin I / Air) -> V3 Ch 1: Solo Violin Vibrato 2
//       - MIDI Ch 2 (Violin II)      -> V3 Ch 2: Violin
//       - MIDI Ch 3 (Viola)          -> V3 Ch 3: Viola
//       - MIDI Ch 4 (Basso Continuo) -> V3 Ch 4: Contrabass
//
// 4 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Part A                   (mm.  1-6,   6 bars)
//   2. Part A (Repeat)          (mm.  7-12,  6 bars)
//   3. Part B                   (mm. 13-23, 11 bars)
//   4. Part B (Repeat) & Coda   (mm. 24-37, 14 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~35 BPM)
62 => int root;            // D4 (D major)

// ------------------------------------------------------------
// Devices -- 4 V3 Baroque String Voices (order matches usedChannels [0..3])
// ------------------------------------------------------------
V3GrandPiano violin1(1, "Solo Violin Vibrato 2", 90);  // MIDI Ch 1 (Air melody)
V3GrandPiano violin2(2, "Violin", 80);                 // MIDI Ch 2 (Violin II)
V3GrandPiano viola(3, "Viola", 80);                    // MIDI Ch 3 (Viola)
V3GrandPiano bass(4, "Contrabass", 86);                // MIDI Ch 4 (Continuo bass)

[violin1, violin2, viola, bass] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv1068-air-on-the-g-string.mid", devices);
imp.setGate(0.98);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Part A",                  1,  6);
imp.addSection("Part A (Repeat)",         7, 12);
imp.addSection("Part B",                 13, 23);
imp.addSection("Part B (Repeat) & Coda", 24, 37);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Air on the G String", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
