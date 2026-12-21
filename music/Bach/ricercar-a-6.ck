@import "../../framework/cadenza.ck"

// ============================================================
// ricercar-a-6.ck -- The Musical Offering: Ricercar a 6, BWV 1079 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv1079-ricercar-a-6.mid
//   • Format 1, 7 tracks, 384 TPQ, 2/2, C minor, 120 BPM, 206 bars, 2,693 notes
//   • 6 active MIDI channels -> 6 distinct V3 chamber consort voices:
//       - MIDI Ch 1 (Voice 1 / Soprano I)  -> V3 Ch 1: Flute 2
//       - MIDI Ch 2 (Voice 2 / Soprano II) -> V3 Ch 2: Oboe 2
//       - MIDI Ch 3 (Voice 3 / Alto)       -> V3 Ch 3: Violin
//       - MIDI Ch 4 (Voice 4 / Tenor I)    -> V3 Ch 4: Viola
//       - MIDI Ch 5 (Voice 5 / Tenor II)   -> V3 Ch 5: Cello
//       - MIDI Ch 6 (Voice 6 / Bass)       -> V3 Ch 6: Contrabass
//
// 6 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition I: First Entries  (mm.   1-32, 32 bars)
//   2. Exposition II: Six Voices    (mm.  33-93, 61 bars)
//   3. Episode I & Middle Entries   (mm.  94-134, 41 bars)
//   4. Episode II & Chromaticism    (mm. 135-165, 31 bars)
//   5. Stretto & Climax             (mm. 166-191, 26 bars)
//   6. Final Entry & Coda           (mm. 192-206, 15 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (120 BPM)
60 => int root;            // C4 (C minor)

// ------------------------------------------------------------
// Devices -- 6 V3 Chamber Consort Voices (order matches usedChannels [0..5])
// ------------------------------------------------------------
V3GrandPiano v1(1, "Flute 2", 84);     // MIDI Ch 1 (Soprano I)
V3GrandPiano v2(2, "Oboe 2", 82);      // MIDI Ch 2 (Soprano II)
V3GrandPiano v3(3, "Violin", 82);      // MIDI Ch 3 (Alto)
V3GrandPiano v4(4, "Viola", 82);       // MIDI Ch 4 (Tenor I)
V3GrandPiano v5(5, "Cello", 84);       // MIDI Ch 5 (Tenor II)
V3GrandPiano v6(6, "Contrabass", 88);  // MIDI Ch 6 (Bass)

[v1, v2, v3, v4, v5, v6] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv1079-ricercar-a-6.mid", devices);
imp.setGate(0.96);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition I: First Entries",   1,  32);
imp.addSection("Exposition II: Six Voices",    33,  93);
imp.addSection("Episode I & Middle Entries",   94, 134);
imp.addSection("Episode II & Chromaticism",   135, 165);
imp.addSection("Stretto & Climax",            166, 191);
imp.addSection("Final Entry & Coda",          192, 206);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Musical Offering: Ricercar a 6", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
