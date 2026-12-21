@import "../../framework/cadenza.ck"

// ============================================================
// the-black-page-2.ck -- "The Black Page #2" (Frank Zappa, 1977)
//
// Driven directly by the Standard MIDI File from BitMidi:
//   music/midi/the-black-page-2.mid
//   • Format 1, 7 tracks, 192 TPQ, 4/4, 60 BPM, 60 bars, 2,783 notes
//   • Includes both the mallet version (mm. 1-30) and the "easy teenage
//     New York version" with disco vamp (mm. 31-60).
//   • 4 active MIDI channels -> 4 distinct devices (order locked for .patch-sets/*.yaml):
//       - MIDI Ch  2 (Melody, mm. 31-60)          -> V3 Ch  1: SawLead 4
//       - MIDI Ch  3 (Mallet Version, mm. 1-30)   -> V3 Ch  2: Marimba 1
//       - MIDI Ch  4 (Bass Notes, mm. 31-60)      -> V3 Ch  3: E-Bass Pick
//       - MIDI Ch 10 (Drum Melody + Disco Vamp)   -> SH-4d Ch 10: Drums
//
// 6 linearly-linked fragments (split on clean zero-crossing barlines):
//   1. Black Page #1: Mallets I   (mm.  1-15, 15 bars)
//   2. Black Page #1: Mallets II  (mm. 16-30, 15 bars)
//   3. Black Page #2: Theme       (mm. 31-40, 10 bars)
//   4. Black Page #2: Bar From Hell (mm. 41-45, 5 bars)
//   5. Black Page #2: Recap       (mm. 46-56, 11 bars)
//   6. Black Page #2: Finale      (mm. 57-60,  4 bars)
//
// Tweak BPM_OVERRIDE (e.g. 72..80) for a brisker live tempo.
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (60 BPM; try 72..80)
55 => int root;            // G3 (opens on G2 chord in Black Page #2)

// ------------------------------------------------------------
// Devices -- 3 V3 Voices + SH-4d Drum Kit (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano melodyDev(1, "SawLead 4", 96);     // MIDI Ch 2
V3GrandPiano malletDev(2, "Marimba 1", 94);     // MIDI Ch 3
V3GrandPiano bassDev(3, "E-Bass Pick", 102);    // MIDI Ch 4
RolandSH4d   drumKit(10, "Drums", 94);          // MIDI Ch 10

[melodyDev, malletDev, bassDev, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/the-black-page-2.mid", devices);

// Uncomment to drop bass notes an octave for deeper sub-bass:
// imp.setChannelTranspose(3, -12);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Black Page #1: Mallets I",      1, 15);
imp.addSection("Black Page #1: Mallets II",    16, 30);
imp.addSection("Black Page #2: Theme",         31, 40);
imp.addSection("Black Page #2: Bar From Hell", 41, 45);
imp.addSection("Black Page #2: Recap",         46, 56);
imp.addSection("Black Page #2: Finale",        57, 60);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 60)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("The Black Page #2", BPM, root, startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
