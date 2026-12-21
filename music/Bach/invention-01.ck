@import "../../framework/cadenza.ck"

// ============================================================
// invention-01.ck -- Invention No. 1 in C Major, BWV 772 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv772-invention-01.mid
//   • Format 1, 3 tracks, 384 TPQ, 4/4, C major, 80 BPM, 22 bars, 458 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition             (mm.  1-6,   6 bars)
//   2. Development I: Dominant (mm. 7-14,  8 bars)
//   3. Development II & Coda  (mm. 15-22,  8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (80 BPM)
60 => int root;            // C4 (C major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv772-invention-01.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",               1,  6);
imp.addSection("Development I: Dominant",  7, 14);
imp.addSection("Development II & Coda",   15, 22);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 22)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 1 in C Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
