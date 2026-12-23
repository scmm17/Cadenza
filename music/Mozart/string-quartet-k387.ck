@import "../../framework/cadenza.ck"

// ============================================================
// string-quartet-k387.ck -- String Quartet No. 14 in G Major, K. 387 (W. A. Mozart)
//
// Driven directly by the public-domain Standard MIDI Files from The Mutopia Project
// (edited by Maurizio Tomasi from the 1882 Breitkopf & Härtel edition):
//   • music/midi/k387-mvt1.mid -- Mvt. I:   Allegro vivace assai (4/4, 170 bars, 120 BPM, 3,520 notes)
//   • music/midi/k387-mvt2.mid -- Mvt. II:  Menuetto & Trio      (3/4, 147 bars, 120 BPM, 1,265 notes)
//   • music/midi/k387-mvt3.mid -- Mvt. III: Andante cantabile    (3/4, 106 bars,  50 BPM, 2,350 notes)
//   • music/midi/k387-mvt4.mid -- Mvt. IV:  Molto allegro        (4/4, 298 bars, 240 BPM, 2,876 notes)
//
// Channel mapping (4 active MIDI channels -> 4 V3 solo string voices, stereo seating):
//   • MIDI Ch 1 (Violin I)  -> V3 Ch 1: Violin (pan 36, vol 94)
//   • MIDI Ch 2 (Violin II) -> V3 Ch 2: Violin (pan 54, vol 86)
//   • MIDI Ch 3 (Viola)     -> V3 Ch 3: Viola  (pan 74, vol 84)
//   • MIDI Ch 4 (Cello)     -> V3 Ch 4: Cello  (pan 92, vol 92)
//
// 17 linearly-linked fragments split at zero-crossing barlines across all 4 movements
// (internal 3/4 cuts in Mvts. II & III fall on 4-bar multiples for exact 4-beat alignment):
//    1. I. Allegro: Theme I                 (mm.   1-24)
//    2. I. Allegro: Theme II (D Major)      (mm.  25-55)
//    3. I. Allegro: Development             (mm.  56-107)
//    4. I. Allegro: Recapitulation I        (mm. 108-132)
//    5. I. Allegro: Recapitulation II & Coda(mm. 133-170)
//    6. II. Menuetto: Part A                (mm.   1-40)
//    7. II. Menuetto: Part B                (mm.  41-93)
//    8. II. Trio (G Minor)                  (mm.  94-147)
//    9. III. Andante: Exposition I          (mm.   1-24)
//   10. III. Andante: Exposition II         (mm.  25-48)
//   11. III. Andante: Development & Reprise (mm.  49-80)
//   12. III. Andante: Coda                  (mm.  81-106)
//   13. IV. Finale: Fugato Exposition       (mm.   1-50)
//   14. IV. Finale: Second Group (D Major)  (mm.  51-124)
//   15. IV. Finale: Development             (mm. 125-174)
//   16. IV. Finale: Recapitulation          (mm. 175-267)
//   17. IV. Finale: Coda                    (mm. 268-298)
// ============================================================

120.0 => float BPM;    // Mvt. I baseline BPM
67    => int root;     // G4 (G major)

// ------------------------------------------------------------
// Devices -- 4 V3 Solo String Voices (classic quartet seating)
// ------------------------------------------------------------
V3GrandPiano violin1(1, "Violin", 94);   // MIDI Ch 1 (Violin I)
V3GrandPiano violin2(2, "Violin", 86);   // MIDI Ch 2 (Violin II)
V3GrandPiano viola(3, "Viola",   84);    // MIDI Ch 3 (Viola)
V3GrandPiano cello(4, "Cello",   92);    // MIDI Ch 4 (Cello)

violin1.setPan(36);
violin2.setPan(54);
viola.setPan(74);
cello.setPan(92);

[violin1, violin2, viola, cello] @=> Patch @ devices[];

// Stamp each movement's tempo onto its fragments (single-tempo SMFs skip auto TempoMaps)
fun void setMovementTempo(Fragment frags[], float bpm)
{
    for (0 => int i; i < frags.cap(); i++) {
        frags[i].setTempo(bpm);
    }
}

// ------------------------------------------------------------
// Movement I: Allegro vivace assai (4/4, 120 BPM)
// ------------------------------------------------------------
MidiImporter imp1("music/midi/k387-mvt1.mid", devices);
imp1.setGate(0.95);
imp1.addSection("I. Allegro: Theme I",                  1,  24);
imp1.addSection("I. Allegro: Theme II (D Major)",      25,  55);
imp1.addSection("I. Allegro: Development",             56, 107);
imp1.addSection("I. Allegro: Recapitulation I",       108, 132);
imp1.addSection("I. Allegro: Recapitulation II & Coda", 133, 170);
imp1.build() @=> Fragment @ m1Start;
setMovementTempo(imp1.fragments(), 120.0);

// ------------------------------------------------------------
// Movement II: Menuetto & Trio (3/4, 120 BPM)
// ------------------------------------------------------------
MidiImporter imp2("music/midi/k387-mvt2.mid", devices);
imp2.setGate(0.95);
imp2.addSection("II. Menuetto: Part A",   1,  40);
imp2.addSection("II. Menuetto: Part B",  41,  93);
imp2.addSection("II. Trio (G Minor)",    94, 147);
imp2.build() @=> Fragment @ m2Start;
setMovementTempo(imp2.fragments(), 120.0);

// ------------------------------------------------------------
// Movement III: Andante cantabile (3/4, 50 BPM)
// ------------------------------------------------------------
MidiImporter imp3("music/midi/k387-mvt3.mid", devices);
imp3.setGate(0.95);
imp3.addSection("III. Andante: Exposition I",           1,  24);
imp3.addSection("III. Andante: Exposition II",         25,  48);
imp3.addSection("III. Andante: Development & Reprise", 49,  80);
imp3.addSection("III. Andante: Coda",                  81, 106);
imp3.build() @=> Fragment @ m3Start;
setMovementTempo(imp3.fragments(), 50.0);

// ------------------------------------------------------------
// Movement IV: Molto allegro (4/4, 240 BPM)
// ------------------------------------------------------------
MidiImporter imp4("music/midi/k387-mvt4.mid", devices);
imp4.setGate(0.95);
imp4.addSection("IV. Finale: Fugato Exposition",       1,  50);
imp4.addSection("IV. Finale: Second Group (D Major)", 51, 124);
imp4.addSection("IV. Finale: Development",           125, 174);
imp4.addSection("IV. Finale: Recapitulation",        175, 267);
imp4.addSection("IV. Finale: Coda",                  268, 298);
imp4.build() @=> Fragment @ m4Start;
setMovementTempo(imp4.fragments(), 240.0);

// ------------------------------------------------------------
// Chain Movements Linearly (17 fragments total)
// ------------------------------------------------------------
imp1.fragments()[imp1.fragments().cap() - 1].linkTo(m2Start);
imp2.fragments()[imp2.fragments().cap() - 1].linkTo(m3Start);
imp3.fragments()[imp3.fragments().cap() - 1].linkTo(m4Start);

imp1.printSummary();
imp2.printSummary();
imp3.printSummary();
imp4.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
Song song("String Quartet No. 14 in G Major (K. 387)", BPM, root, m1Start, devices);
song.setTimeSignature("4:4");

song.play();
