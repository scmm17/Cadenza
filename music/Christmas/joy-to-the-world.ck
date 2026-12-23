@import "../../framework/cadenza.ck"

// ============================================================
// joy-to-the-world.ck -- "Joy to the World" (Isaac Watts / Lowell Mason / G. F. Handel)
//
// Driven directly by the Standard MIDI File from MIDIWorld (public-domain
// Mannheim Steamroller "Christmas in the Aire" style arrangement):
//   music/midi/joy-to-the-world.mid
//   • Format 1, 12 tracks, 240 TPQ, 4/4, F major, 160 BPM, 134 bars, 10,453 notes
//   • 11 active MIDI channels -> 10 V3 voices + SH-4d Drum Kit (skips GM Ch 10):
//       - MIDI Ch  1 (Synth Pad/Lead) -> V3 Ch  1: BellPad 4
//       - MIDI Ch  2 (Crystal Bells)  -> V3 Ch  2: DXBell
//       - MIDI Ch  3 (Harpsichord)    -> V3 Ch  3: Harpsichord - 2
//       - MIDI Ch  4 (Clavier/Piano)  -> V3 Ch  4: Grand Piano Hamburg
//       - MIDI Ch  5 (Strings)        -> V3 Ch  5: Full Strings Orchestra 2 6
//       - MIDI Ch  6 (Choir)          -> V3 Ch  6: Choir Classic Aah 2
//       - MIDI Ch  7 (Timpani)        -> V3 Ch  7: Timpani
//       - MIDI Ch  8 (Tubular Bells)  -> V3 Ch  8: Tubular Bell
//       - MIDI Ch  9 (Finger Bass)    -> V3 Ch  9: E-Bass US 1
//       - MIDI Ch 10 (Drums)          -> SH-4d Ch 10: Drums
//       - MIDI Ch 11 (Brass Section)  -> V3 Ch 11: Brass Section Classic 4
//
// 8 linearly-linked fragments split cleanly at zero-crossing barlines
// (skips empty tail bar 134):
//   1. Intro: Harpsichord & Bells                (mm.   1-8,    8 bars)
//   2. Theme I: Brass Fanfare (F Major)          (mm.   9-24,  16 bars)
//   3. Interlude I: Strings & Choir (Ab Major)   (mm.  25-40,  16 bars)
//   4. Theme II: Full Baroque Ensemble           (mm.  41-59,  19 bars)
//   5. Bridge: Synth Lead & Counterpoint         (mm.  60-78,  19 bars)
//   6. Theme III: Brass Reprise (F Major)        (mm.  79-94,  16 bars)
//   7. Interlude II: Strings & Choir (Ab Major)  (mm.  95-110, 16 bars)
//   8. Grand Finale & Coda                       (mm. 111-133, 23 bars; rit. 160->84 BPM mm. 130-132)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (160 BPM)
65 => int root;            // F4 (F major)

// ------------------------------------------------------------
// Devices -- 10 V3 Voices + SH-4d Drum Kit (order matches usedChannels [0..10])
// ------------------------------------------------------------
V3GrandPiano leadPad(1, "BellPad 4", 90);                      // MIDI Ch 1 (Synth Pad/Lead)
V3GrandPiano crystalBells(2, "DXBell", 84);                    // MIDI Ch 2 (Crystal Bells)
V3GrandPiano harpsichord(3, "Harpsichord - 2", 88);            // MIDI Ch 3 (Harpsichord)
V3GrandPiano clavier(4, "Grand Piano Hamburg", 82);            // MIDI Ch 4 (Clavier/Piano)
V3GrandPiano strings(5, "Full Strings Orchestra 2 6", 84);     // MIDI Ch 5 (Strings)
V3GrandPiano choir(6, "Choir Classic Aah 2", 86);              // MIDI Ch 6 (Choir)
V3GrandPiano timpani(7, "Timpani", 92);                        // MIDI Ch 7 (Timpani)
V3GrandPiano tubularBells(8, "Tubular Bell", 90);              // MIDI Ch 8 (Tubular Bells)
V3GrandPiano bass(9, "E-Bass US 1", 94);                       // MIDI Ch 9 (Finger Bass)
RolandSH4d   drumKit(10, "Drums", 86);                         // MIDI Ch 10 (Drums)
V3GrandPiano brass(11, "Brass Section Classic 4", 92);         // MIDI Ch 11 (Brass Section)

[leadPad, crystalBells, harpsichord, clavier, strings, choir,
 timpani, tubularBells, bass, drumKit, brass] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/joy-to-the-world.mid", devices);
imp.setGate(0.95);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based 4/4 bar ranges)
// ------------------------------------------------------------
imp.addSection("Intro: Harpsichord & Bells",                 1,   8);
imp.addSection("Theme I: Brass Fanfare (F Major)",           9,  24);
imp.addSection("Interlude I: Strings & Choir (Ab Major)",   25,  40);
imp.addSection("Theme II: Full Baroque Ensemble",           41,  59);
imp.addSection("Bridge: Synth Lead & Counterpoint",         60,  78);
imp.addSection("Theme III: Brass Reprise (F Major)",        79,  94);
imp.addSection("Interlude II: Strings & Choir (Ab Major)",  95, 110);
imp.addSection("Grand Finale & Coda",                      111, 133);

imp.build() @=> Fragment @ startFrag;

// Broad ease-in ritardando across the closing cadence (mm. 130-132 -> final F major chord on m. 133)
imp.fragments() @=> Fragment @ frags[];
if (frags.cap() > 0) {
    frags[frags.cap() - 1].ritardando(20, 3, 84.0);
}

imp.printSummary();

(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Joy to the World", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
