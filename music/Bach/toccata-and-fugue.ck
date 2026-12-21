@import "../../framework/cadenza.ck"

// ============================================================
// toccata-and-fugue.ck -- Toccata and Fugue in D Minor, BWV 565 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project (Bach-Gesellschaft Ausgabe, 1867):
//   music/midi/bwv565-toccata-and-fugue.mid
//   • Format 1, 4 tracks, 384 TPQ, 4/4, D minor, 143 bars
//   • 3 active MIDI channels -> 3 distinct V3 pipe organ divisions:
//       - MIDI Ch 1 (RH / Great Manual)  -> V3 Ch 1: Classic Organ Pipe Combi Funds 8
//       - MIDI Ch 2 (LH / Positiv)       -> V3 Ch 2: Classic Organ Pipe Pos Nazard
//       - MIDI Ch 3 (Pedalboard)         -> V3 Ch 3: Classic Organ Pedal Flute 16
//
// 8 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Toccata I: Adagio         (mm.   1-11,  11 bars)
//   2. Toccata II: Prestissimo   (mm.  12-30,  19 bars)
//   3. Fugue: Exposition         (mm.  31-52,  22 bars)
//   4. Fugue: Pedal Entry        (mm.  53-71,  19 bars)
//   5. Fugue: Episode & Cadenza  (mm.  72-85,  14 bars)
//   6. Fugue: Development        (mm.  86-102, 17 bars)
//   7. Fugue: Stretto & Climax   (mm. 103-126, 24 bars)
//   8. Recitativo & Coda         (mm. 127-143, 17 bars)
//
// Tweak BPM below to override the MIDI file's 60 BPM tempo, or set
// PEDAL_TRANSPOSE = -12 if swapping Device 3 to an 8' synth patch.
// ============================================================

0 => float BPM_OVERRIDE;   // 0 = use BPM from MIDI file (60 BPM)
0 => int PEDAL_TRANSPOSE;  // 0 for 16' organ pedal stop; set -12 for an 8' patch

// ------------------------------------------------------------
// Import MIDI File (auto-assigns one distinct V3 device per channel)
// ------------------------------------------------------------
// To assign custom synths instead of auto-assigned V3 organ stops:
//   V3GrandPiano great(1, "Classic Organ Pipe Combi Funds 8", 98);
//   V3GrandPiano positiv(2, "Classic Organ Pipe Pos Nazard", 90);
//   V3GrandPiano pedal(3, "Classic Organ Pedal Flute 16", 104);
//   [great, positiv, pedal] @=> Patch @ customDevices[];
//   MidiImporter imp("music/midi/bwv565-toccata-and-fugue.mid", customDevices);
MidiImporter imp("music/midi/bwv565-toccata-and-fugue.mid");

// Baroque organ articulation and optional pedal transposition
imp.setGate(0.96);
if (PEDAL_TRANSPOSE != 0) {
    imp.setChannelTranspose(2, PEDAL_TRANSPOSE);
}

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Toccata I: Adagio",        1,  11);
imp.addSection("Toccata II: Prestissimo", 12,  30);
imp.addSection("Fugue: Exposition",       31,  52);
imp.addSection("Fugue: Pedal Entry",      53,  71);
imp.addSection("Fugue: Episode & Cadenza",72,  85);
imp.addSection("Fugue: Development",      86, 102);
imp.addSection("Fugue: Stretto & Climax",103, 126);
imp.addSection("Recitativo & Coda",      127, 143);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 143)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Toccata and Fugue in D Minor", BPM, imp.rootNote(), startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
