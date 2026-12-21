@import "../../framework/cadenza.ck"

// ============================================================
// invention-13.ck -- Invention No. 13 in A Minor, BWV 784 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv784-invention-13.mid
//   • Format 1, 3 tracks, 384 TPQ, 4/4, A minor, 100 BPM, 25 bars, 564 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition                     (mm.  1-6,  6 bars)
//   2. Development I: C Major         (mm.  7-13, 7 bars)
//   3. Development II: E Minor & Return (mm. 14-18, 5 bars)
//   4. Recapitulation & Coda          (mm. 19-25, 7 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (100 BPM)
69 => int root;            // A4 (A minor; explicit because SMF omits key sig)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv784-invention-13.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                        1,  6);
imp.addSection("Development I: C Major",            7, 13);
imp.addSection("Development II: E Minor & Return", 14, 18);
imp.addSection("Recapitulation & Coda",            19, 25);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 25)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 13 in A Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
