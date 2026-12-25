@import "../../framework/cadenza.ck"

// ============================================================
// watermelon-in-easter-hay.ck -- "Watermelon in Easter Hay" (Frank Zappa, Joe's Garage, 1979)
//
// Driven directly by the Standard MIDI File from MIDIfind (with 30 guitar
// pitch-bend curves merged from the Guitar Pro v3 source on gprotab.net):
//   music/midi/watermelon-in-easter-hay.mid
//   • Format 1, 8 tracks, 480 TPQ, 9/4, 52 BPM, 28 bars, 2,565 notes, 396 pitch bends
//   • 8 active MIDI channels -> 8 distinct devices (order locked for .patch-sets/*.yaml):
//       - MIDI Ch  1 (Frank Zappa / Lead)  -> V3 Ch  1: E-Guitar Distortion  (21 bends)
//       - MIDI Ch  3 (Guitar Echo)         -> V3 Ch  2: Overdrive Guitar 2   (9 bends)
//       - MIDI Ch  5 (Keyboard / Atmos)    -> V3 Ch  3: Atmosguitar
//       - MIDI Ch  7 (Sitar)               -> V3 Ch  4: Sitar
//       - MIDI Ch 10 (Drumkit)             -> SH-4d Ch 10: Drums
//       - MIDI Ch 11 (Tubular Bells)       -> V3 Ch  5: Tubular Bell
//       - MIDI Ch 13 (GlockenSpiel)        -> V3 Ch  6: Glockenspiel
//       - MIDI Ch 15 (Bass)                -> V3 Ch  7: EBass Fretless
//
// 7 linearly-linked 4-bar 9/4 fragments (zero barline crossings throughout):
//   1. Intro Vamp               (mm.  1-4,  4 bars)
//   2. Theme A                  (mm.  5-8,  4 bars)
//   3. Theme A (Repeat)         (mm.  9-12, 4 bars)
//   4. Bridge: Sitar & Bells    (mm. 13-16, 4 bars)
//   5. Climax A: Full Ensemble  (mm. 17-20, 4 bars)
//   6. Climax B: Reprise        (mm. 21-24, 4 bars)
//   7. Outro Vamp               (mm. 25-28, 4 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (52 BPM)
52 => int root;            // E3 (E major)

// ------------------------------------------------------------
// Devices -- 7 V3 Voices + SH-4d Drum Kit (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano leadGuitar1(1, "E-Guitar Distortion", 96);  // MIDI Ch  1 (Frank Zappa)
V3GrandPiano leadGuitar2(2, "Overdrive Guitar 2", 82);   // MIDI Ch  3 (Guitar Echo)
V3GrandPiano atmosDev(3, "Atmosguitar", 86);             // MIDI Ch  5 (Keyboard / Atmos)
V3GrandPiano sitarDev(4, "Sitar", 84);                   // MIDI Ch  7 (Sitar)
RolandSH4d   drumKit(10, "Drums", 88);                   // MIDI Ch 10 (Drumkit)
V3GrandPiano bellsDev(5, "Tubular Bell", 82);            // MIDI Ch 11 (Tubular Bells)
V3GrandPiano glockDev(6, "Glockenspiel", 80);            // MIDI Ch 13 (GlockenSpiel)
V3GrandPiano bassDev(7, "EBass Fretless", 104);          // MIDI Ch 15 (Bass)

[leadGuitar1, leadGuitar2, atmosDev, sitarDev,
 drumKit, bellsDev, glockDev, bassDev] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/watermelon-in-easter-hay.mid", devices);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 9/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("Intro Vamp",              1,  4);
imp.addSection("Theme A",                 5,  8);
imp.addSection("Theme A (Repeat)",        9, 12);
imp.addSection("Bridge: Sitar & Bells",  13, 16);
imp.addSection("Climax A: Full Ensemble",17, 20);
imp.addSection("Climax B: Reprise",      21, 24);
imp.addSection("Outro Vamp",             25, 28);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 28)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Watermelon in Easter Hay", BPM, root, startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
