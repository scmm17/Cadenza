@import "../../framework/cadenza.ck"

// ============================================================
// invention-08.ck -- Invention No. 8 in F Major, BWV 779 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv779-invention-08.mid
//   • Format 1, 3 tracks, 384 TPQ, 3/4, F major, 90 BPM, 34 bars, 598 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Exposition: Canon              (mm.  1-12, 12 bars)
//   2. Development: C Major & D Minor (mm. 13-24, 12 bars)
//   3. Recapitulation & Coda          (mm. 25-34, 10 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (90 BPM)
65 => int root;            // F4 (F major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv779-invention-08.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition: Canon",               1, 12);
imp.addSection("Development: C Major & D Minor", 13, 24);
imp.addSection("Recapitulation & Coda",          25, 34);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 34)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 8 in F Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
