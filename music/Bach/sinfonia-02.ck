@import "../../framework/cadenza.ck"

// ============================================================
// sinfonia-02.ck -- Sinfonia (Three-Part Invention) No. 2 in C Minor, BWV 788 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (3 separate contrapuntal voices assigned to MIDI Ch 1, 2, 3):
//   music/midi/bwv788-sinfonia-02.mid
//   • Format 1, 4 tracks, 240 TPQ, 12/8, C minor, 144 BPM, 33 bars, 877 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Middle Voice / Alto)   -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition                   (mm.  1-10, 10 bars)
//   2. Development I: Eb Major      (mm. 11-18,  8 bars)
//   3. Development II: G & F Minor  (mm. 19-28, 10 bars)
//   4. Coda                         (mm. 29-33,  5 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (144 BPM)
60 => int root;            // C4 (C minor)

// ------------------------------------------------------------
// Devices -- 3 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano soprano(1, "Harpsichord - 2", 94);  // MIDI Ch 1 (Upper Voice / Soprano)
V3GrandPiano alto(2, "Harpsichord - 2", 88);     // MIDI Ch 2 (Middle Voice / Alto)
V3GrandPiano bass(3, "Harpsichord - 2", 90);     // MIDI Ch 3 (Lower Voice / Bass)
[soprano, alto, bass] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv788-sinfonia-02.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                   1, 10);
imp.addSection("Development I: Eb Major",     11, 18);
imp.addSection("Development II: G & F Minor", 19, 28);
imp.addSection("Coda",                        29, 33);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 33)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Sinfonia No. 2 in C Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
