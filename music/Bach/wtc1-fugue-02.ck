@import "../../framework/cadenza.ck"

// ============================================================
// wtc1-fugue-02.ck -- WTC Book I: Fugue No. 2 in C Minor, BWV 847 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central:
//   music/midi/bwv847-wtc1-fugue-02.mid
//   • Format 1, 4 tracks, 240 TPQ, 4/4, C minor, ~66 BPM, 32 bars, 754 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Alto)    -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition                  (mm.  1-10, 10 bars)
//   2. Episode & Middle Entries    (mm. 11-17,  7 bars)
//   3. Recapitulation & Pedal Coda (mm. 18-32, 15 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~66 BPM; try 78..88 for brisker pace)
60 => int root;            // C4 (C minor)

// ------------------------------------------------------------
// Devices -- 3 V3 Harpsichord Voices (order matches usedChannels [0..2])
// ------------------------------------------------------------
V3GrandPiano soprano(1, "Harpsichord - 2", 92);  // MIDI Ch 1
V3GrandPiano alto(2, "Harpsichord - 2", 86);     // MIDI Ch 2
V3GrandPiano bass(3, "Harpsichord - 2", 90);     // MIDI Ch 3

[soprano, alto, bass] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv847-wtc1-fugue-02.mid", devices);
imp.setGate(0.90);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                   1, 10);
imp.addSection("Episode & Middle Entries",    11, 17);
imp.addSection("Recapitulation & Pedal Coda", 18, 32);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("WTC I: Fugue No. 2 in C Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
