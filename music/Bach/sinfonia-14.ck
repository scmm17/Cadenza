@import "../../framework/cadenza.ck"

// ============================================================
// sinfonia-14.ck -- Sinfonia (Three-Part Invention) No. 14 in Bb Major, BWV 800 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (3 separate contrapuntal voices assigned to MIDI Ch 1, 2, 3):
//   music/midi/bwv800-sinfonia-14.mid
//   • Format 1, 4 tracks, 240 TPQ, 4/4, Bb major, 96 BPM, 25 bars, 637 notes
//   • 3 active MIDI channels -> 3 distinct V3 harpsichord voices:
//       - MIDI Ch 1 (Upper Voice / Soprano) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 2 (Middle Voice / Alto)   -> V3 Ch 2: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / Bass)    -> V3 Ch 3: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition                  (mm.  1-7,  7 bars)
//   2. Development I: F Major      (mm.  8-11, 4 bars)
//   3. Development II: G & C Minor (mm. 12-20, 9 bars)
//   4. Recapitulation & Coda       (mm. 21-25, 5 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (96 BPM)
70 => int root;            // Bb4 (Bb major)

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
MidiImporter imp("music/midi/bwv800-sinfonia-14.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                   1,  7);
imp.addSection("Development I: F Major",       8, 11);
imp.addSection("Development II: G & C Minor", 12, 20);
imp.addSection("Recapitulation & Coda",       21, 25);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 25)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Sinfonia No. 14 in Bb Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
