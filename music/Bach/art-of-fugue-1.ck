@import "../../framework/cadenza.ck"

// ============================================================
// art-of-fugue-1.ck -- The Art of Fugue: Contrapunctus I, BWV 1080 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv1080-contrapunctus-1.mid
//   • Format 1, 5 tracks, 384 TPQ, 2/2, D minor, 120 BPM, 78 bars, 898 notes
//   • 4 active MIDI channels -> 4 distinct V3 string quartet voices:
//       - MIDI Ch 1 (Soprano) -> V3 Ch 1: Violin
//       - MIDI Ch 2 (Alto)    -> V3 Ch 2: Viola
//       - MIDI Ch 3 (Tenor)   -> V3 Ch 3: Cello
//       - MIDI Ch 4 (Bass)    -> V3 Ch 4: Contrabass
//
// 4 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition                    (mm.  1-24, 24 bars)
//   2. Episode I & Dominant          (mm. 25-41, 17 bars)
//   3. Development & Middle Entries  (mm. 42-58, 17 bars)
//   4. Stretto & Pedal Coda          (mm. 59-78, 20 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (120 BPM)
62 => int root;            // D4 (D minor)

// ------------------------------------------------------------
// Devices -- 4 V3 String Quartet Voices (order matches usedChannels [0..3])
// ------------------------------------------------------------
V3GrandPiano soprano(1, "Violin", 88);    // MIDI Ch 1 (Soprano)
V3GrandPiano alto(2, "Viola", 84);        // MIDI Ch 2 (Alto)
V3GrandPiano tenor(3, "Cello", 84);       // MIDI Ch 3 (Tenor)
V3GrandPiano bass(4, "Contrabass", 88);   // MIDI Ch 4 (Bass)

[soprano, alto, tenor, bass] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv1080-contrapunctus-1.mid", devices);
imp.setGate(0.95);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                    1, 24);
imp.addSection("Episode I & Dominant",         25, 41);
imp.addSection("Development & Middle Entries", 42, 58);
imp.addSection("Stretto & Pedal Coda",         59, 78);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Art of Fugue: Contrapunctus I", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
