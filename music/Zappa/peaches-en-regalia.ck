@import "../../framework/cadenza.ck"

// ============================================================
// peaches-en-regalia.ck -- "Peaches en Regalia" (Frank Zappa, 1969)
//
// Driven directly by the Standard MIDI File from MidiWorld:
//   music/midi/peaches-en-regalia.mid
//   • Format 1, 11 tracks, 480 TPQ, 4/4, 104 BPM, 91 bars, 4,985 notes
//   • 8 active MIDI channels -> 8 distinct devices (order locked for .patch-sets/*.yaml):
//       - MIDI Ch  1 (Keys)            -> V3 Ch  1: E-Piano Wurl. A200 - velocity splits 2
//       - MIDI Ch  2 (Bass)            -> V3 Ch  2: E-Bass Pick
//       - MIDI Ch  3 (Brass Section)   -> V3 Ch  3: Brass Section Pop 4
//       - MIDI Ch  4 (Tenor Sax)       -> V3 Ch  4: Tenor Saxophone - Jazz 2
//       - MIDI Ch  5 (Lead Guitar)     -> V3 Ch  5: Jazz Guitar 2
//       - MIDI Ch  6 (Clarinet)        -> V3 Ch  6: Clarinet 2
//       - MIDI Ch  7 (Synth Lead)      -> V3 Ch  7: Square Lead 4
//       - MIDI Ch 10 (Drums)           -> SH-4d Ch 10: Drums
//
// 11 linearly-linked fragments (skipping empty bar 1 so playback
// launches right into the drum-roll pickup on bar 2):
//   1. Intro                     (mm.  2-3,   2 bars)
//   2. Main Theme A              (mm.  4-11,  8 bars)
//   3. Theme B: Clarinet         (mm. 12-19,  8 bars)
//   4. Bridge I: Tenor Sax       (mm. 20-29, 10 bars)
//   5. Bridge II: Brass & Guitar (mm. 30-41, 12 bars)
//   6. Synth Fanfare I           (mm. 42-46,  5 bars)
//   7. Saxophone Interlude       (mm. 47-54,  8 bars)
//   8. Synth Fanfare II          (mm. 55-59,  5 bars)
//   9. Main Theme Reprise        (mm. 60-67,  8 bars)
//  10. Full Band Finale          (mm. 68-83, 16 bars)
//  11. Bass Outro                (mm. 84-91,  8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (104 BPM)
52 => int root;            // E3 (E major / Mixolydian)

// ------------------------------------------------------------
// Devices -- 7 V3 Voices + SH-4d Drum Kit (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano keysDev(1, "E-Piano Wurl. A200 - velocity splits 2", 88);  // MIDI Ch 1
V3GrandPiano bassDev(2, "E-Bass Pick", 104);                            // MIDI Ch 2
V3GrandPiano brassDev(3, "Brass Section Pop 4", 94);                    // MIDI Ch 3
V3GrandPiano saxDev(4, "Tenor Saxophone - Jazz 2", 96);                 // MIDI Ch 4
V3GrandPiano guitarDev(5, "Jazz Guitar 2", 98);                         // MIDI Ch 5
V3GrandPiano clarinetDev(6, "Clarinet 2", 90);                          // MIDI Ch 6
V3GrandPiano synthLeadDev(7, "Square Lead 4", 92);                      // MIDI Ch 7
RolandSH4d   drumKit(10, "Drums", 88);                                  // MIDI Ch 10

[keysDev, bassDev, brassDev, saxDev,
 guitarDev, clarinetDev, synthLeadDev, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/peaches-en-regalia.mid", devices);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges; skips empty bar 1)
// ------------------------------------------------------------
imp.addSection("Intro",                     2,  3);
imp.addSection("Main Theme A",              4, 11);
imp.addSection("Theme B: Clarinet",        12, 19);
imp.addSection("Bridge I: Tenor Sax",      20, 29);
imp.addSection("Bridge II: Brass & Guitar",30, 41);
imp.addSection("Synth Fanfare I",          42, 46);
imp.addSection("Saxophone Interlude",      47, 54);
imp.addSection("Synth Fanfare II",         55, 59);
imp.addSection("Main Theme Reprise",       60, 67);
imp.addSection("Full Band Finale",         68, 83);
// imp.addSection("Bass Outro",               84, 91);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 91)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Peaches en Regalia", BPM, root, startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
