@import "../../framework/cadenza.ck"

// ============================================================
// night-school.ck -- "Night School" (Frank Zappa, Jazz from Hell, 1986)
//
// Driven directly by the Standard MIDI File from Midis101:
//   music/midi/night-school.mid
//   • Format 1, 10 tracks, 240 TPQ, 4/4, ~119 BPM, 148 bars, 8,054 notes
//   • 9 active MIDI channels -> 9 distinct devices (order locked for .patch-sets/*.yaml):
//       - MIDI Ch  1 (Low Piano LH)        -> V3 Ch  1: Grand Piano Hamburg - Rock
//       - MIDI Ch  2 (High Piano RH)       -> V3 Ch  2: Grand Piano Vienna
//       - MIDI Ch  3 (New Age / Pad)       -> V3 Ch  3: BellPad 4
//       - MIDI Ch  4 (Square Lead 1)       -> V3 Ch  4: Square Lead 4
//       - MIDI Ch  5 (Electric Grand 2)    -> V3 Ch  5: Electric Grand - - - 3
//       - MIDI Ch  6 (Sub Electric Bass)   -> V3 Ch  6: E-Bass Pick
//       - MIDI Ch  7 (Acoustic Bass Oct)   -> V3 Ch  7: Upright Bass finger attack
//       - MIDI Ch  8 (Clarinet Lead 3)     -> V3 Ch  8: Clarinet 2
//       - MIDI Ch 10 (Wank Kit Drums)      -> SH-4d Ch 10: Drums
//
// 10 linearly-linked fragments (skipping empty bar 1, split on clean barlines):
//   1. Drum Intro             (mm.   2-5,    4 bars)
//   2. Groove I: Piano & Pad  (mm.   6-24,  19 bars)
//   3. Groove II: Build       (mm.  25-41,  17 bars)
//   4. Synclavier Solo I      (mm.  42-58,  17 bars)
//   5. Synclavier Solo II     (mm.  59-72,  14 bars)
//   6. Synclavier Solo III    (mm.  73-86,  14 bars)
//   7. Synclavier Solo IV     (mm.  87-104, 18 bars)
//   8. Synclavier Solo V      (mm. 105-121, 17 bars)
//   9. Climax & Breakdown     (mm. 122-139, 18 bars)
//  10. Arpeggio Coda          (mm. 140-148,  9 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~119 BPM)
60 => int root;            // C4 (matches C2/G2/C3 ostinato bass)

// ------------------------------------------------------------
// Devices -- 8 V3 Voices + SH-4d Drum Kit (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano pianoLowDev(1, "Grand Piano Hamburg - Rock", 86);  // MIDI Ch 1
V3GrandPiano pianoHighDev(2, "Grand Piano Vienna", 92);         // MIDI Ch 2
V3GrandPiano padDev(3, "BellPad 4", 82);                        // MIDI Ch 3
V3GrandPiano squareLeadDev(4, "Square Lead 4", 88);             // MIDI Ch 4
V3GrandPiano eGrandDev(5, "Electric Grand - - - 3", 90);        // MIDI Ch 5
V3GrandPiano eBassDev(6, "E-Bass Pick", 100);                   // MIDI Ch 6
V3GrandPiano aBassDev(7, "Upright Bass finger attack", 96);     // MIDI Ch 7
V3GrandPiano clarinetDev(8, "Clarinet 2", 86);                  // MIDI Ch 8
RolandSH4d   drumKit(10, "Drums", 92);                          // MIDI Ch 10

[pianoLowDev, pianoHighDev, padDev, squareLeadDev, eGrandDev,
 eBassDev, aBassDev, clarinetDev, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/night-school.mid", devices);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges; skips empty bar 1)
// ------------------------------------------------------------
imp.addSection("Drum Intro",             2,   5);
imp.addSection("Groove I: Piano & Pad",  6,  24);
imp.addSection("Groove II: Build",      25,  41);
imp.addSection("Synclavier Solo I",     42,  58);
imp.addSection("Synclavier Solo II",    59,  72);
imp.addSection("Synclavier Solo III",   73,  86);
imp.addSection("Synclavier Solo IV",    87, 104);
imp.addSection("Synclavier Solo V",    105, 121);
imp.addSection("Climax & Breakdown",   122, 139);
imp.addSection("Arpeggio Coda",        140, 148);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 148)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Night School", BPM, root, startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
