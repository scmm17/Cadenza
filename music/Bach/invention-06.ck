@import "../../framework/cadenza.ck"

// ============================================================
// invention-06.ck -- Invention No. 6 in E Major, BWV 777 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv777-invention-06.mid
//   • Format 1, 3 tracks, 384 TPQ, 3/8, E major, 40 BPM, 62 bars, 547 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Part A: Exposition            (mm.  1-16, 16 bars)
//   2. Part A: Dominant & Transition (mm. 17-24,  8 bars)
//   3. Part B: Development           (mm. 25-40, 16 bars)
//   4. Part B: Recapitulation & Coda (mm. 41-62, 22 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (40 BPM; try 52..60 for brisker pace)
64 => int root;            // E4 (E major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv777-invention-06.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Part A: Exposition",             1, 16);
imp.addSection("Part A: Dominant & Transition", 17, 24);
imp.addSection("Part B: Development",           25, 40);
imp.addSection("Part B: Recapitulation & Coda", 41, 62);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 62)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 6 in E Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
