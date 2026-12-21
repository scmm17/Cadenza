@import "../../framework/cadenza.ck"

// ============================================================
// brandenburg-3.ck -- Brandenburg Concerto No. 3 in G Major, BWV 1048 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central
// (10 orchestral parts split onto 10 dedicated MIDI channels):
//   music/midi/bwv1048-brandenburg-3.mid
//   • Format 1, 11 tracks, 120 TPQ, 4/4 + 12/8, G major, 105 BPM, 282 bars, 25,151 notes
//   • 10 active MIDI channels -> 10 distinct V3 solo string voices (skips GM Ch 10):
//       - MIDI Ch  1 (Violino I)       -> V3 Ch  1: Violin
//       - MIDI Ch  2 (Violino II)      -> V3 Ch  2: Violin
//       - MIDI Ch  3 (Violino III)     -> V3 Ch  3: Violin
//       - MIDI Ch  4 (Viola I)         -> V3 Ch  4: Viola
//       - MIDI Ch  5 (Viola II)        -> V3 Ch  5: Viola
//       - MIDI Ch  6 (Viola III)       -> V3 Ch  6: Viola
//       - MIDI Ch  7 (Violoncello I)   -> V3 Ch  7: Cello
//       - MIDI Ch  8 (Violoncello II)  -> V3 Ch  8: Cello
//       - MIDI Ch  9 (Violoncello III) -> V3 Ch  9: Cello
//       - MIDI Ch 11 (Violone)         -> V3 Ch 11: Contrabass
//
// 11 linearly-linked fragments split cleanly at zero-crossing barlines:
//    1. I. Allegro: Ritornello I        (mm.   1-16, 16 bars)
//    2. I. Allegro: Episode I & D Major (mm.  17-47, 31 bars)
//    3. I. Allegro: G Major & E Minor   (mm.  48-78, 31 bars)
//    4. I. Allegro: Development         (mm.  79-97, 19 bars)
//    5. I. Allegro: Pedal & Climax      (mm.  98-126, 29 bars)
//    6. I. Allegro: Final Ritornello    (mm. 127-137, 11 bars)
//    7. II. Adagio (Phrygian Cadence)   (mm. 138-138,  1 bar)
//    8. III. Allegro: Part A            (mm. 139-156, 18 bars)
//    9. III. Allegro: Part A (Repeat)   (mm. 157-174, 18 bars)
//   10. III. Allegro: Part B            (mm. 175-228, 54 bars)
//   11. III. Allegro: Part B (Repeat)   (mm. 229-282, 54 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (105 BPM)
67 => int root;            // G4 (G major; explicit because SMF omits key sig)

// ------------------------------------------------------------
// Devices -- 10 V3 Solo String Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano violin1(1, "Violin", 88);         // MIDI Ch 1  (Violino I)
V3GrandPiano violin2(2, "Violin", 84);         // MIDI Ch 2  (Violino II)
V3GrandPiano violin3(3, "Violin", 84);         // MIDI Ch 3  (Violino III)
V3GrandPiano viola1(4, "Viola", 82);           // MIDI Ch 4  (Viola I)
V3GrandPiano viola2(5, "Viola", 80);           // MIDI Ch 5  (Viola II)
V3GrandPiano viola3(6, "Viola", 80);           // MIDI Ch 6  (Viola III)
V3GrandPiano cello1(7, "Cello", 84);           // MIDI Ch 7  (Violoncello I)
V3GrandPiano cello2(8, "Cello", 82);           // MIDI Ch 8  (Violoncello II)
V3GrandPiano cello3(9, "Cello", 82);           // MIDI Ch 9  (Violoncello III)
V3GrandPiano violone(11, "Contrabass", 92);    // MIDI Ch 11 (Violone; skips GM Ch 10)

[violin1, violin2, violin3, viola1, viola2, viola3,
 cello1, cello2, cello3, violone] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv1048-brandenburg-3.mid", devices);

// Crisp Baroque string articulation
imp.setGate(0.94);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 4/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("I. Allegro: Ritornello I",        1,  16);
imp.addSection("I. Allegro: Episode I & D Major",17,  47);
imp.addSection("I. Allegro: G Major & E Minor",  48,  78);
imp.addSection("I. Allegro: Development",        79,  97);
imp.addSection("I. Allegro: Pedal & Climax",     98, 126);
imp.addSection("I. Allegro: Final Ritornello",  127, 137);
imp.addSection("II. Adagio (Phrygian Cadence)", 138, 138);
imp.addSection("III. Allegro: Part A",          139, 156);
imp.addSection("III. Allegro: Part A (Repeat)", 157, 174);
imp.addSection("III. Allegro: Part B",          175, 228);
imp.addSection("III. Allegro: Part B (Repeat)", 229, 282);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 282)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Brandenburg Concerto No. 3 in G Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
