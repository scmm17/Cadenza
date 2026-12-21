@import "../../framework/cadenza.ck"

// ============================================================
// invention-15.ck -- Invention No. 15 in B Minor, BWV 786 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv786-invention-15.mid
//   • Format 1, 3 tracks, 384 TPQ, 4/4, B minor, 105 BPM, 22 bars, 477 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition                     (mm.  1-6,  6 bars)
//   2. Development: D Major & E Minor (mm.  7-14, 8 bars)
//   3. Recapitulation & Coda          (mm. 15-22, 8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (105 BPM)
71 => int root;            // B4 (B minor)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv786-invention-15.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                      1,  6);
imp.addSection("Development: D Major & E Minor",  7, 14);
imp.addSection("Recapitulation & Coda",          15, 22);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 22)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 15 in B Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
