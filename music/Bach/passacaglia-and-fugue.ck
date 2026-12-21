@import "../../framework/cadenza.ck"

// ============================================================
// passacaglia-and-fugue.ck -- Passacaglia and Fugue in C Minor, BWV 582 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv582-passacaglia-and-fugue.mid
//   • Format 1, 8 tracks, 384 TPQ, 3/4, C minor, ~72 BPM, 293 bars, 11,687 notes
//   • 7 active MIDI channels -> 7 distinct V3 pipe organ registrations:
//       - MIDI Ch 1 (Right / Principal) -> V3 Ch 1: Classic Organ Pipe Combi Funds 8
//       - MIDI Ch 2 (Upper 4' Layer)    -> V3 Ch 2: Classic Organ Pipe 4
//       - MIDI Ch 3 (Left / Positiv)    -> V3 Ch 3: Classic Organ Pipe Pos Nazard
//       - MIDI Ch 4 (Mid / Tutti I)     -> V3 Ch 4: Classic Organ Tutti 1
//       - MIDI Ch 5 (Pedal 8' Core)     -> V3 Ch 5: Classic Organ Tutti 2
//       - MIDI Ch 6 (Pedal 16' Bass)    -> V3 Ch 6: Classic Organ Pedal Flute 16
//       - MIDI Ch 7 (Pedal 4' Coupling) -> V3 Ch 7: Classic Organ Pipe 4
//
// 8 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Theme & Variations 1-4 (mm.   1-40,  40 bars)
//   2. Variations 5-8         (mm.  41-72,  32 bars)
//   3. Variations 9-12        (mm.  73-104, 32 bars)
//   4. Variations 13-16       (mm. 105-140, 36 bars)
//   5. Variations 17-20       (mm. 141-172, 32 bars)
//   6. Fugue: Exposition      (mm. 173-212, 40 bars)
//   7. Fugue: Development     (mm. 213-252, 40 bars)
//   8. Fugue: Climax & Coda   (mm. 253-293, 41 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~72 BPM)
60 => int root;            // C4 (C minor)

// ------------------------------------------------------------
// Devices -- 7 V3 Organ Registrations (order matches usedChannels [0..6])
// ------------------------------------------------------------
V3GrandPiano great(1, "Classic Organ Pipe Combi Funds 8", 86);  // MIDI Ch 1
V3GrandPiano upper4(2, "Classic Organ Pipe 4", 74);               // MIDI Ch 2
V3GrandPiano positiv(3, "Classic Organ Pipe Pos Nazard", 82);     // MIDI Ch 3
V3GrandPiano tutti1(4, "Classic Organ Tutti 1", 74);              // MIDI Ch 4
V3GrandPiano tutti2(5, "Classic Organ Tutti 2", 80);              // MIDI Ch 5
V3GrandPiano pedal16(6, "Classic Organ Pedal Flute 16", 90);      // MIDI Ch 6
V3GrandPiano pedal4(7, "Classic Organ Pipe 4", 70);               // MIDI Ch 7

[great, upper4, positiv, tutti1, tutti2, pedal16, pedal4] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv582-passacaglia-and-fugue.mid", devices);
imp.setGate(0.96);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 3/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("Theme & Variations 1-4",   1,  40);
imp.addSection("Variations 5-8",          41,  72);
imp.addSection("Variations 9-12",         73, 104);
imp.addSection("Variations 13-16",       105, 140);
imp.addSection("Variations 17-20",       141, 172);
imp.addSection("Fugue: Exposition",      173, 212);
imp.addSection("Fugue: Development",     213, 252);
imp.addSection("Fugue: Climax & Coda",   253, 293);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Passacaglia and Fugue in C Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
