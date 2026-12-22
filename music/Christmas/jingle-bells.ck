@import "../../framework/cadenza.ck"

// ============================================================
// jingle-bells.ck -- "Jingle Bells" (James Lord Pierpont)
//
// Driven directly by the Standard MIDI File from BitMidi
// (festive German brass-band arrangement with Sleigh Bells on GM Ch 10 note 83):
//   music/midi/jingle-bells.mid
//   • Format 1, 12 tracks, 384 TPQ, 4/4, Bb major, ~110 BPM, 61 bars, 4,348 notes
//   • 8 active MIDI channels -> 7 V3 voices + SH-4d Drum Kit (order matches usedChannels):
//       - MIDI Ch  1 (F-Hoerne)  -> V3 Ch  1: Classic Horn Ensemble
//       - MIDI Ch  2 (Trompete)  -> V3 Ch  2: Trumpet 2
//       - MIDI Ch  3 (Baesse)    -> V3 Ch  3: Tuba
//       - MIDI Ch  4 (Bariton)   -> V3 Ch  4: Bariton horn vibrato
//       - MIDI Ch  5 (Posaunen)  -> V3 Ch  5: Trombone 2
//       - MIDI Ch  6 (Klarinet)  -> V3 Ch  6: Clarinet 2
//       - MIDI Ch  7 (S-Baesse)  -> V3 Ch  7: Tuba soft
//       - MIDI Ch 10 (Kl.Tromm)  -> SH-4d Ch 10: Drums
//
// 8 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Intro                              (mm.  1-3,   3 bars)
//   2. Chorus I: French Horns             (mm.  4-11,  8 bars)
//   3. Chorus II: Full Brass              (mm. 12-19,  8 bars)
//   4. Verse I: Dashing Through the Snow  (mm. 20-27,  8 bars)
//   5. Verse II: Full Band                (mm. 28-35,  8 bars)
//   6. Chorus III: Full Brass             (mm. 36-43,  8 bars)
//   7. Verse III & Modulating Turnaround  (mm. 44-53, 10 bars)
//   8. Final Chorus & Finale              (mm. 54-61,  8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (~110 BPM)
70 => int root;            // Bb4 (Bb major)

// ------------------------------------------------------------
// Devices -- 7 V3 Brass/Woodwind Voices + SH-4d Drum Kit (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano horns(1, "Classic Horn Ensemble", 90);  // MIDI Ch 1 (F-Hoerne)
V3GrandPiano trumpet(2, "Trumpet 2", 92);            // MIDI Ch 2 (Trompete)
V3GrandPiano tuba(3, "Tuba", 90);                    // MIDI Ch 3 (Baesse)
V3GrandPiano baritone(4, "Bariton horn vibrato", 86);// MIDI Ch 4 (Bariton / Tenorhorn)
V3GrandPiano trombones(5, "Trombone 2", 86);         // MIDI Ch 5 (Posaunen)
V3GrandPiano clarinet(6, "Clarinet 2", 88);          // MIDI Ch 6 (Klarinet)
V3GrandPiano subBass(7, "Tuba soft", 84);            // MIDI Ch 7 (S-Baesse)
RolandSH4d   drumKit(10, "Drums", 88);               // MIDI Ch 10 (Kl.Tromm / Sleigh Bells)

[horns, trumpet, tuba, baritone, trombones, clarinet, subBass, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/jingle-bells.mid", devices);
imp.setGate(0.95);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 4/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("Intro",                              1,  3);
imp.addSection("Chorus I: French Horns",             4, 11);
imp.addSection("Chorus II: Full Brass",             12, 19);
imp.addSection("Verse I: Dashing Through the Snow", 20, 27);
imp.addSection("Verse II: Full Band",               28, 35);
imp.addSection("Chorus III: Full Brass",            36, 43);
imp.addSection("Verse III & Modulating Turnaround", 44, 53);
imp.addSection("Final Chorus & Finale",             54, 61);

imp.build() @=> Fragment @ startFrag;
imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Jingle Bells", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
