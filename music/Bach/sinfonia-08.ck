@import "../../framework/cadenza.ck"

// ============================================================
// sinfonia-08.ck -- Sinfonia (Three-Part Invention) No. 8 in F Major, BWV 794 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (3 separate contrapuntal voices assigned to MIDI Ch 1, 2, 3):
//   music/midi/bwv794-sinfonia-08.mid
//   • Format 1, 4 tracks, 240 TPQ, 4/4, F major, 98 BPM, 24 bars, 579 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Middle Voice / Alto)   -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition                     (mm.  1-8,  8 bars)
//   2. Development: C Major & D Minor (mm.  9-16, 8 bars)
//   3. Recapitulation & Coda          (mm. 17-24, 8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (98 BPM)
65 => int root;            // F4 (F major)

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
MidiImporter imp("music/midi/bwv794-sinfonia-08.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                      1,  8);
imp.addSection("Development: C Major & D Minor",  9, 16);
imp.addSection("Recapitulation & Coda",          17, 24);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 24)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Sinfonia No. 8 in F Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
