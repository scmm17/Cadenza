@import "../../framework/cadenza.ck"

// ============================================================
// deck-the-halls.ck -- "Deck the Halls" (Traditional Welsh Carol)
//
// Driven directly by the Standard MIDI File from BitMidi:
//   music/midi/deck-the-halls.mid
//   • Format 1, 11 tracks, 384 TPQ, 4/4, D major -> Eb major, ~126 BPM, 91 bars, 4,316 notes
//   • 7 active MIDI channels -> 6 V3 voices + SH-4d Drum Kit (order matches usedChannels):
//       - MIDI Ch  1 (KOOR)        -> V3 Ch  1: Choir Classic Aah 2
//       - MIDI Ch  2 (FINGERBASS)  -> V3 Ch  2: E-Bass US 1
//       - MIDI Ch  3 (ELECPIANO2)  -> V3 Ch  3: E-Piano MK1 Classic - velocity splits 2
//       - MIDI Ch  4 (STRINGS)     -> V3 Ch  4: Full Strings Orchestra 2 6
//       - MIDI Ch  6 (MUTEDGITR)   -> V3 Ch  5: Mute Guitar
//       - MIDI Ch  8 (TUBULARBEL)  -> V3 Ch  6: Tubular Bell
//       - MIDI Ch 10 (DRUMS)       -> SH-4d Ch 10: Drums
//
// 5 linearly-linked fragments split cleanly at zero-crossing barlines
// (skips empty bar 1 and trailing bars 88-91):
//   1. Intro & Verse I (D Major)        (mm.  2-20, 19 bars)
//   2. Verse II: Full Band (D Major)    (mm. 21-38, 18 bars)
//   3. Verse III: Full Band (D Major)   (mm. 39-56, 18 bars)
//   4. Verse IV: Key Change (Eb Major)  (mm. 57-75, 19 bars)
//   5. Finale & Coda (Eb Major)         (mm. 76-87, 12 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~126 BPM)
62 => int root;            // D4 (D major; modulates to Eb major at m. 57)

// ------------------------------------------------------------
// Devices -- 6 V3 Voices + SH-4d Drum Kit (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano choir(1, "Choir Classic Aah 2", 90);                      // MIDI Ch 1 (KOOR)
V3GrandPiano bass(2, "E-Bass US 1", 96);                               // MIDI Ch 2 (FINGERBASS)
V3GrandPiano epiano(3, "E-Piano MK1 Classic - velocity splits 2", 86); // MIDI Ch 3 (ELECPIANO2)
V3GrandPiano strings(4, "Full Strings Orchestra 2 6", 82);             // MIDI Ch 4 (STRINGS)
V3GrandPiano guitar(5, "Mute Guitar", 80);                             // MIDI Ch 6 (MUTEDGITR)
V3GrandPiano bells(6, "Tubular Bell", 88);                             // MIDI Ch 8 (TUBULARBEL)
RolandSH4d   drumKit(10, "Drums", 86);                                 // MIDI Ch 10 (DRUMS)

[choir, bass, epiano, strings, guitar, bells, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/deck-the-halls.mid", devices);
imp.setGate(0.95);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 4/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("Intro & Verse I (D Major)",        2, 20);
imp.addSection("Verse II: Full Band (D Major)",   21, 38);
imp.addSection("Verse III: Full Band (D Major)",  39, 56);
imp.addSection("Verse IV: Key Change (Eb Major)", 57, 75);
imp.addSection("Finale & Coda (Eb Major)",        76, 87);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Deck the Halls", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
