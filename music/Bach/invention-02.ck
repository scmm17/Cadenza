@import "../../framework/cadenza.ck"

// ============================================================
// invention-02.ck -- Invention No. 2 in C Minor, BWV 773 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv773-invention-02.mid
//   • Format 1, 3 tracks, 384 TPQ, 4/4, C minor, 64 BPM, 27 bars, 634 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Canon I: C Minor          (mm.  1-11, 11 bars)
//   2. Canon II: Voices Inverted (mm. 12-22, 11 bars)
//   3. Coda                      (mm. 23-27,  5 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (64 BPM)
60 => int root;            // C4 (C minor)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv773-invention-02.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Canon I: C Minor",           1, 11);
imp.addSection("Canon II: Voices Inverted", 12, 22);
imp.addSection("Coda",                      23, 27);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 27)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 2 in C Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
