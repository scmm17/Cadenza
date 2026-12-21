@import "../../framework/cadenza.ck"

// ============================================================
// sinfonia-07.ck -- Sinfonia (Three-Part Invention) No. 7 in E Minor, BWV 793 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (3 separate contrapuntal voices assigned to MIDI Ch 1, 2, 3):
//   music/midi/bwv793-sinfonia-07.mid
//   • Format 1, 4 tracks, 240 TPQ, 3/4, E minor, 94 BPM, 45 bars, 725 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Middle Voice / Alto)   -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition               (mm.  1-8,   8 bars)
//   2. Episode I: G Major       (mm.  9-24, 16 bars)
//   3. Development: B & A Minor (mm. 25-36, 12 bars)
//   4. Coda                     (mm. 37-45,  9 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (94 BPM)
64 => int root;            // E4 (E minor)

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
MidiImporter imp("music/midi/bwv793-sinfonia-07.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                1,  8);
imp.addSection("Episode I: G Major",        9, 24);
imp.addSection("Development: B & A Minor", 25, 36);
imp.addSection("Coda",                     37, 45);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 45)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Sinfonia No. 7 in E Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
