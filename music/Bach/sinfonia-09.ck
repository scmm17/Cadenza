@import "../../framework/cadenza.ck"

// ============================================================
// sinfonia-09.ck -- Sinfonia (Three-Part Invention) No. 9 in F Minor, BWV 795 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (3 separate contrapuntal voices assigned to MIDI Ch 1, 2, 3):
//   music/midi/bwv795-sinfonia-09.mid
//   • Format 1, 4 tracks, 240 TPQ, 4/4, F minor, 84 BPM, 36 bars, 655 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Middle Voice / Alto)   -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition                        (mm.  1-11, 11 bars)
//   2. Development I: Ab & C Minor       (mm. 12-19,  8 bars)
//   3. Development II: Chromatic Descent (mm. 20-27,  8 bars)
//   4. Recapitulation & Coda             (mm. 28-36,  9 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (84 BPM)
65 => int root;            // F4 (F minor)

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
MidiImporter imp("music/midi/bwv795-sinfonia-09.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                         1, 11);
imp.addSection("Development I: Ab & C Minor",       12, 19);
imp.addSection("Development II: Chromatic Descent", 20, 27);
imp.addSection("Recapitulation & Coda",             28, 36);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 36)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Sinfonia No. 9 in F Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
