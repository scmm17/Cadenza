@import "../../framework/cadenza.ck"

// ============================================================
// sinfonia-06.ck -- Sinfonia (Three-Part Invention) No. 6 in E Major, BWV 792 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (3 separate contrapuntal voices assigned to MIDI Ch 1, 2, 3):
//   music/midi/bwv792-sinfonia-06.mid
//   • Format 1, 4 tracks, 240 TPQ, 9/8, E major, 180 BPM, 42 bars, 527 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Middle Voice / Alto)   -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition                (mm.  1-16, 16 bars)
//   2. Development: B & C# Minor (mm. 17-32, 16 bars)
//   3. Recapitulation & Coda     (mm. 33-42, 10 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (180 BPM)
64 => int root;            // E4 (E major)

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
MidiImporter imp("music/midi/bwv792-sinfonia-06.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                 1, 16);
imp.addSection("Development: B & C# Minor", 17, 32);
imp.addSection("Recapitulation & Coda",     33, 42);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 42)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Sinfonia No. 6 in E Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
