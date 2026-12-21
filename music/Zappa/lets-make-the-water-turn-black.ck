@import "../../framework/cadenza.ck"

// ============================================================
// lets-make-the-water-turn-black.ck -- "Let's Make the Water Turn Black"
//                                      (Frank Zappa, We're Only in It for the Money, 1968)
//
// Driven directly by the Standard MIDI File from Midis101:
//   music/midi/lets-make-the-water-turn-black.mid
//   • Format 1, 9 tracks, 384 TPQ, 4/4, 120 BPM, 64 bars, 1,481 notes
//   • 3 active MIDI channels -> 3 distinct V3 devices (order locked for .patch-sets/*.yaml):
//       - MIDI Ch 1 (Charang Lead)      -> V3 Ch 1: Overdrive Guitar 2
//       - MIDI Ch 2 (Piano RH)          -> V3 Ch 2: Grand Piano Vienna
//       - MIDI Ch 3 (Piano LH / Bass)   -> V3 Ch 3: Grand Piano Hamburg - Rock
//
// 8 linearly-linked fragments (clean zero-crossing barlines):
//   1. Intro              (mm.  1-4,   4 bars)
//   2. Verse I            (mm.  5-12,  8 bars)
//   3. Verse II           (mm. 13-20,  8 bars)
//   4. Chorus I           (mm. 21-28,  8 bars)
//   5. Verse III          (mm. 29-36,  8 bars)
//   6. Bridge             (mm. 37-44,  8 bars)
//   7. Chorus II          (mm. 45-52,  8 bars)
//   8. Final Verse & Coda (mm. 53-64, 12 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (120 BPM)
60 => int root;            // C4 (opens on C2/G2/D3/C3)

// ------------------------------------------------------------
// Devices -- 3 V3 Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano leadDev(1, "Overdrive Guitar 2", 96);            // MIDI Ch 1
V3GrandPiano pianoRhDev(2, "Grand Piano Vienna", 92);         // MIDI Ch 2
V3GrandPiano pianoLhDev(3, "Grand Piano Hamburg - Rock", 96); // MIDI Ch 3

[leadDev, pianoRhDev, pianoLhDev] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/lets-make-the-water-turn-black.mid", devices);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Intro",               1,  4);
imp.addSection("Verse I",             5, 12);
imp.addSection("Verse II",           13, 20);
imp.addSection("Chorus I",           21, 28);
imp.addSection("Verse III",          29, 36);
imp.addSection("Bridge",             37, 44);
imp.addSection("Chorus II",          45, 52);
imp.addSection("Final Verse & Coda", 53, 64);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 64)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Let's Make the Water Turn Black", BPM, root, startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
