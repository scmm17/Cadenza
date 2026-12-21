@import "../../framework/cadenza.ck"

// ============================================================
// wachet-auf.ck -- Wachet Auf, ruft uns die Stimme, BWV 645 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv645-wachet-auf.mid
//   • Format 1, 4 tracks, 384 TPQ, 4/4, Eb major, 60 BPM, 56 bars, 865 notes
//   • 3 active MIDI channels -> 3 distinct V3 organ trio divisions:
//       - MIDI Ch 1 (Obligato Melody) -> V3 Ch 1: Classic Organ Pipe Pos Nazard
//       - MIDI Ch 2 (Chorale Cantus)  -> V3 Ch 2: Classic Organ Tutti 1
//       - MIDI Ch 3 (Walking Pedal)   -> V3 Ch 3: Classic Organ Pedal Flute 16
//
// 4 linearly-linked fragments split cleanly at 4-beat-aligned boundaries:
//   1. Ritornello I               (mm.  1-12, 12 bars)
//   2. Chorale Stanza I           (mm. 13-30, 18 bars)
//   3. Chorale Stanza II          (mm. 31-43, 13 bars)
//   4. Chorale Finale & Ritornello (mm. 44-56, 13 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (60 BPM)
63 => int root;            // Eb4 (Eb major)

// ------------------------------------------------------------
// Devices -- 3 V3 Organ Trio Divisions (order matches usedChannels [0..2])
// ------------------------------------------------------------
V3GrandPiano melody(1, "Classic Organ Pipe Pos Nazard", 90);  // MIDI Ch 1 (Upper obbligato)
V3GrandPiano chorale(2, "Classic Organ Tutti 1", 92);         // MIDI Ch 2 (Chorale cantus)
V3GrandPiano pedal(3, "Classic Organ Pedal Flute 16", 94);    // MIDI Ch 3 (Walking pedal)

[melody, chorale, pedal] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv645-wachet-auf.mid", devices);
imp.setGate(0.94);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Ritornello I",                 1, 12);
imp.addSection("Chorale Stanza I",            13, 30);
imp.addSection("Chorale Stanza II",           31, 43);
imp.addSection("Chorale Finale & Ritornello", 44, 56);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Wachet Auf, ruft uns die Stimme", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
