@import "../../framework/cadenza.ck"

// ============================================================
// brandenburg-5-mvt1.ck -- Brandenburg Concerto No. 5 in D Major, Mvt. 1, BWV 1050 (J. S. Bach)
//
// Driven directly by the Standard MIDI File from Bach Central:
//   music/midi/bwv1050-brandenburg-5-mvt1.mid
//   • Format 1, 10 tracks, 48 TPQ, 4/4, D major, ~86 BPM, 228 bars, 11,011 notes
//   • 8 active MIDI channels -> 8 distinct V3 voices:
//       - MIDI Ch 2 (Violin pr)   -> V3 Ch 1: Violin
//       - MIDI Ch 3 (2nd Violin)  -> V3 Ch 2: Violin
//       - MIDI Ch 4 (Flute)       -> V3 Ch 3: Flute 2
//       - MIDI Ch 5 (Viola)       -> V3 Ch 4: Viola
//       - MIDI Ch 6 (Cello)       -> V3 Ch 5: Cello
//       - MIDI Ch 7 (Bass)        -> V3 Ch 6: Contrabass
//       - MIDI Ch 8 (Cembalo LH)  -> V3 Ch 7: Harpsichord - 2
//       - MIDI Ch 9 (Cembalo RH)  -> V3 Ch 8: Harpsichord - 2
//
// 8 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Ritornello I & Concertino      (mm.   1-19, 19 bars)
//   2. Episode I: Flute & Violin      (mm.  20-46, 27 bars)
//   3. Ritornello II & Development I  (mm.  47-78, 32 bars)
//   4. Episode II: B Minor            (mm.  79-101, 23 bars)
//   5. Development II: Cembalo Drive  (mm. 102-134, 33 bars)
//   6. Ritornello III & Build         (mm. 135-153, 19 bars)
//   7. Cadenza I: Cembalo Solo        (mm. 154-172, 19 bars)
//   8. Cadenza II & Final Ritornello  (mm. 173-228, 56 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~86 BPM)
62 => int root;            // D4 (D major)

// ------------------------------------------------------------
// Devices -- 8 V3 Voices (order matches usedChannels [1..8])
// ------------------------------------------------------------
V3GrandPiano violinSolo(1, "Violin", 86);           // MIDI Ch 2 (Violin pr)
V3GrandPiano violin2(2, "Violin", 80);              // MIDI Ch 3 (2nd Violin)
V3GrandPiano flute(3, "Flute 2", 88);               // MIDI Ch 4 (Flute)
V3GrandPiano viola(4, "Viola", 80);                 // MIDI Ch 5 (Viola)
V3GrandPiano cello(5, "Cello", 84);                 // MIDI Ch 6 (Cello)
V3GrandPiano bass(6, "Contrabass", 88);             // MIDI Ch 7 (Bass)
V3GrandPiano cembaloLh(7, "Harpsichord - 2", 86);   // MIDI Ch 8 (Cembalo LH)
V3GrandPiano cembaloRh(8, "Harpsichord - 2", 90);   // MIDI Ch 9 (Cembalo RH)

[violinSolo, violin2, flute, viola,
 cello, bass, cembaloLh, cembaloRh] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv1050-brandenburg-5-mvt1.mid", devices);
imp.setGate(0.94);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Ritornello I & Concertino",      1,  19);
imp.addSection("Episode I: Flute & Violin",     20,  46);
imp.addSection("Ritornello II & Development I", 47,  78);
imp.addSection("Episode II: B Minor",           79, 101);
imp.addSection("Development II: Cembalo Drive",102, 134);
imp.addSection("Ritornello III & Build",       135, 153);
imp.addSection("Cadenza I: Cembalo Solo",      154, 172);
imp.addSection("Cadenza II & Final Ritornello",173, 228);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Brandenburg Concerto No. 5 in D Major (Mvt. 1)", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
