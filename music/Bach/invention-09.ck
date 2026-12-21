@import "../../framework/cadenza.ck"

// ============================================================
// invention-09.ck -- Invention No. 9 in F Minor, BWV 780 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv780-invention-09.mid
//   • Format 1, 3 tracks, 384 TPQ, 3/4, F minor, 94 BPM, 34 bars, 558 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Exposition              (mm.  1-8,   8 bars)
//   2. Development I: Ab Major (mm.  9-16,  8 bars)
//   3. Development II: C Minor (mm. 17-28, 12 bars)
//   4. Recapitulation & Coda   (mm. 29-34,  6 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (94 BPM)
65 => int root;            // F4 (F minor)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv780-invention-09.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",               1,  8);
imp.addSection("Development I: Ab Major",  9, 16);
imp.addSection("Development II: C Minor", 17, 28);
imp.addSection("Recapitulation & Coda",   29, 34);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 34)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 9 in F Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
