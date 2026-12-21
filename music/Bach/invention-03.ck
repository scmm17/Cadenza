@import "../../framework/cadenza.ck"

// ============================================================
// invention-03.ck -- Invention No. 3 in D Major, BWV 774 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv774-invention-03.mid
//   • Format 1, 3 tracks, 384 TPQ, 3/8, D major, 80 BPM, 60 bars, 495 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Exposition              (mm.  1-16, 16 bars)
//   2. Development I: Dominant (mm. 17-32, 16 bars)
//   3. Development II & Return (mm. 33-48, 16 bars)
//   4. Coda                    (mm. 49-60, 12 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (80 BPM)
62 => int root;            // D4 (D major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv774-invention-03.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",               1, 16);
imp.addSection("Development I: Dominant", 17, 32);
imp.addSection("Development II & Return", 33, 48);
imp.addSection("Coda",                    49, 60);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 60)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 3 in D Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
