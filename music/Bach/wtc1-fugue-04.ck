@import "../../framework/cadenza.ck"

// ============================================================
// wtc1-fugue-04.ck -- WTC Book I: Fugue No. 4 in C# Minor, BWV 849 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (Track 5 split from Ch 4 onto Ch 5 so all 5 voices are independent):
//   music/midi/bwv849-wtc1-fugue-04.mid
//   • Format 1, 6 tracks, 240 TPQ, 2/2, C# minor, ~144 BPM, 116 bars, 1,316 notes
//   • 5 active MIDI channels -> 5 distinct V3 cathedral organ divisions:
//       - MIDI Ch 1 (Soprano) -> V3 Ch 1: Classic Organ Pipe Combi Funds 8
//       - MIDI Ch 2 (Alto)    -> V3 Ch 2: Classic Organ Pipe Pos Nazard
//       - MIDI Ch 3 (Tenor I) -> V3 Ch 3: Classic Organ Tutti 1
//       - MIDI Ch 4 (Tenor II)-> V3 Ch 4: Classic Organ Tutti 2
//       - MIDI Ch 5 (Bass)    -> V3 Ch 5: Classic Organ Pedal Flute 16
//
// 3 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Exposition: Subject I     (mm.   1-35, 35 bars)
//   2. Triple Fugue: Subject II  (mm.  36-52, 17 bars)
//   3. Development & Coda        (mm.  53-116, 64 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~144 BPM)
61 => int root;            // C#4 (C# minor)

// ------------------------------------------------------------
// Devices -- 5 V3 Organ Divisions (order matches usedChannels [0..4])
// ------------------------------------------------------------
V3GrandPiano soprano(1, "Classic Organ Pipe Combi Funds 8", 86);  // MIDI Ch 1
V3GrandPiano alto(2, "Classic Organ Pipe Pos Nazard", 82);        // MIDI Ch 2
V3GrandPiano tenor1(3, "Classic Organ Tutti 1", 80);              // MIDI Ch 3
V3GrandPiano tenor2(4, "Classic Organ Tutti 2", 80);              // MIDI Ch 4
V3GrandPiano bass(5, "Classic Organ Pedal Flute 16", 90);         // MIDI Ch 5

[soprano, alto, tenor1, tenor2, bass] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv849-wtc1-fugue-04.mid", devices);
imp.setGate(0.96);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition: Subject I",     1,  35);
imp.addSection("Triple Fugue: Subject II", 36,  52);
imp.addSection("Development & Coda",       53, 116);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("WTC I: Fugue No. 4 in C# Minor", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
