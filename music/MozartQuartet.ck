@import "../framework/cadenza.ck"

// ============================================================
// MozartQuartet.ck -- Original String Quartet in G Major
//
// A three-movement Classical string quartet in the style of W. A. Mozart
// (inspired by the "Haydn" Quartets, especially K. 387), scored for 4 V3
// Solo String voices with authentic quartet seating (stereo pan) using
// Cadenza's ScorePart notation engine and beat-accurate TempoMaps.
//
// Form (10 musical fragments x 8 bars = 80 bars + 2-bar Silence):
//   Movement I — Allegro vivace (G major, 124 BPM)
//     • I.1 Allegro: Theme I
//     • I.2 Allegro: Theme II (D Maj)
//     • I.3 Allegro: Development      (124 → 102 BPM)
//     • I.4 Allegro: Recapitulation   (124 → 112 BPM)
//   Movement II — Andante cantabile (C major, 64 BPM)
//     • II.1 Andante: Cantabile
//     • II.2 Andante: A Minor Episode (64 → 52 BPM)
//     • II.3 Andante: Reprise & Morendo (64 → 48 BPM)
//   Movement III — Molto allegro: Rondo-Fugato (G major, 138 BPM)
//     • III.1 Finale: Fugato
//     • III.2 Finale: Buffa Couplet
//     • III.3 Finale: Stretto & Coda  (138 → 120 → 138 BPM)
// ============================================================

124.0 => float BPM;    // Allegro vivace baseline
67    => int root;     // G4 (G major)

// ------------------------------------------------------------
// Devices -- 4 V3 Solo String Voices (classic quartet seating)
// ------------------------------------------------------------
V3GrandPiano vln1(1, "Violin", 94);   // Slot 1: Violin I
V3GrandPiano vln2(2, "Violin", 86);   // Slot 2: Violin II
V3GrandPiano vla(3, "Viola",   84);   // Slot 3: Viola
V3GrandPiano vcl(4, "Cello",   92);   // Slot 4: Cello

vln1.setPan(36);
vln2.setPan(54);
vla.setPan(74);
vcl.setPan(92);

[vln1, vln2, vla, vcl] @=> Patch @ devices[];

// ------------------------------------------------------------
// ScorePart Builder Helper
// ------------------------------------------------------------
fun ScorePart mkScore(Patch p, int vel, float gate)
{
    ScorePart sp(p);
    sp.setVelocity(vel);
    sp.setGate(gate);
    return sp;
}

// ============================================================
// MOVEMENT I — Allegro vivace (G major, 124 BPM)
// ============================================================

// ------------------------------------------------------------
// I.1 Allegro: Theme I (8 bars, 124 BPM)
//   Bars 1–2: Bold Mannheimer rocket opening (G | D7/F# -> G)
//   Bars 3–4: Subito p lyrical answer with Alberti Viola (C | G/B | Am7 -> D7)
//   Bars 5–8: Imitative dialogue & sparkling 16th-note cadence (G | Em | A7/C# -> D7 | G)
// ------------------------------------------------------------
mkScore(vln1, 96, 0.88) @=> ScorePart f1_1Vln1;
f1_1Vln1.addVoiceBars([
    "@f g=0.80 G4:e B4 D5 G5 g=0.92 B5:q A5",
    "g=0.92 G5:q F#5:e E5 g=0.80 D5:q r:q",
    "@p g=0.96 E5:q. D5:e C5:e B4 A4 G4",
    "F#4:e G4 A4 B4 C5:e B4 g=0.80 A4:q",
    "@mf g=0.90 B4:q D5:q G5:e F#5 E5 D5",
    "C5:q E5:q A5:e G5 F#5 E5",
    "@f g=0.88 D5:e E5:s F#5 G5 A5 B5 A5 G5 F#5 E5 D5 C5 D5 E5 F#5",
    "g=0.78 G5:q B4+D5:q G5:q r:q"
]);

mkScore(vln2, 86, 0.86) @=> ScorePart f1_1Vln2;
f1_1Vln2.addVoiceBars([
    "@f g=0.78 G4:q B3+G4:q D4+G4:q C4+F#4:q",
    "g=0.88 B3+G4:q C4+A4:q g=0.78 B3+G4:q r:q",
    "@p g=0.96 G4:q. F#4:e E4:e D4 C4 B3",
    "D4:q D4:q E4:q F#4:q",
    "@mf g=0.88 G4:q B4:q B4:q G4:q",
    "G4:q C5:q C#5:q A4:q",
    "@f g=0.86 B4:q B4:q A4:q A4:q",
    "g=0.78 B4:q G4:q B4:q r:q"
]);

mkScore(vla, 82, 0.88) @=> ScorePart f1_1Vla;
f1_1Vla.addVoiceBars([
    "@f g=0.78 B3:q D4:q B3:q D4:q",
    "D4:q C4:q g=0.78 B3:q r:q",
    "@p g=0.84 C4:e E4 G4 E4 G3:e B3 D4 B3",
    "A3:e C4 E4 C4 D3:e F#3 A3 C4",
    "@mf g=0.84 G3:e B3 D4 B3 E3:e G3 B3 G3",
    "A3:e C4 E4 C4 A3:e C#4 E4 C#4",
    "@f g=0.84 G3:e B3 D4 B3 D3:e F#3 A3 C4",
    "g=0.78 G3:q D4:q G3:q r:q"
]);

mkScore(vcl, 92, 0.72) @=> ScorePart f1_1Vcl;
f1_1Vcl.addVoiceBars([
    "@f g=0.72 G2:q G2:q G2:q D2:q",
    "G2:q D2:q G2:q r:q",
    "@p g=0.55 C3:q r:q B2:q r:q",
    "A2:q r:q D2:q D3:q",
    "@mf g=0.68 G2:q G3:q E2:q E3:q",
    "C3:q A2:q A2:q C#3:q",
    "@f g=0.72 D3:q G2:q A2:q D2:q",
    "g=0.78 G2:q G2:q G2:q r:q"
]);

Fragment f1_1("I.1 Allegro: Theme I", 1, [f1_1Vln1, f1_1Vln2, f1_1Vla, f1_1Vcl]);
f1_1.setTempo(124.0);

// ------------------------------------------------------------
// I.2 Allegro: Theme II (D Maj) (8 bars, 124 BPM)
//   Bars 1–4: Energetic transition G -> Em -> A7 -> D/F# -> E7/G# -> A7 + caesura
//   Bars 5–8: Singing p Second Theme in D major, blooming into f cadence
// ------------------------------------------------------------
mkScore(vln1, 92, 0.90) @=> ScorePart f1_2Vln1;
f1_2Vln1.addVoiceBars([
    "@f g=0.82 G4:e B4 D5 G5 F#5:e E5 D5 C5",
    "B4:e C5 D5 E5 C#5:q A4:q",
    "D5:e F#5 A5 F#5 E5:e G#5 B5 E5",
    "A5:q g=0.72 E5:q C#5:q r:q",
    "@p g=0.98 F#5:h E5:q D5:q",
    "B4:q. D5:e C#5:e D5 E5 C#5",
    "@mf D5:q F#5:q G#4:e B4 E5 G#5",
    "@f A5:e G5 F#5 E5 g=0.80 D5:q r:q"
]);

mkScore(vln2, 84, 0.88) @=> ScorePart f1_2Vln2;
f1_2Vln2.addVoiceBars([
    "@f g=0.82 B3:q D4:q D4:q D4:q",
    "G4:q E4:q E4:q E4:q",
    "F#4:q D4:q E4:q D4:q",
    "C#5:q g=0.72 C#5:q A4:q r:q",
    "@p g=0.98 D5:h C#5:q B4:q",
    "G4:q. B4:e A4:e B4 C#5 A4",
    "@mf B4:q D5:q D4:q E4:q",
    "@f E5:e D5 C#5 A4 g=0.80 F#4:q r:q"
]);

mkScore(vla, 80, 0.86) @=> ScorePart f1_2Vla;
f1_2Vla.addVoiceBars([
    "@f g=0.80 G3:e B3 D4 B3 A3:e C4 D4 C4",
    "G3:e B3 E4 B3 A3:e C#4 E4 C#4",
    "A3:e D4 F#4 D4 B3:e E4 G#4 E4",
    "A3:q g=0.72 E4:q E4:q r:q",
    "@p g=0.84 D3:e F#3 A3 F#3 E3:e A3 C#4 A3",
    "G3:e B3 D4 B3 E3:e G3 A3 G3",
    "@mf F#3:e B3 D4 B3 E3:e G#3 B3 D4",
    "@f A3:e C#4 E4 C#4 g=0.80 D4:q r:q"
]);

mkScore(vcl, 90, 0.68) @=> ScorePart f1_2Vcl;
f1_2Vcl.addVoiceBars([
    "@f g=0.75 G2:q G2:q D3:q D2:q",
    "E2:q E2:q A2:q A2:q",
    "F#2:q D2:q G#2:q E2:q",
    "A2:q g=0.72 A2:q A2:q r:q",
    "@p g=0.45 D3:q r:q A2:q r:q",
    "G2:q r:q A2:q r:q",
    "@mf g=0.65 B2:q B2:q E2:q E2:q",
    "@f g=0.75 A2:q A2:q D3:q r:q"
]);

Fragment f1_2("I.2 Allegro: Theme II (D Maj)", 1, [f1_2Vln1, f1_2Vln2, f1_2Vla, f1_2Vcl]);
f1_2.setTempo(124.0);

// ------------------------------------------------------------
// I.3 Allegro: Development (8 bars, 124 -> 102 BPM)
//   Bars 1–4: Sturm und Drang D minor 4-voice canon on Theme I head motif
//   Bars 5–6: Circle-of-fifths suspension chain w/ chromatic bass
//   Bars 7–8: Expectant D7 pedal slowing 124 -> 102 BPM into Recap
// ------------------------------------------------------------
mkScore(vln1, 94, 0.88) @=> ScorePart f1_3Vln1;
f1_3Vln1.addVoiceBars([
    "@f g=0.70 r:q D5+F5:q r:q A4+F5:q",
    "r:q D5+G5:q r:q C#5+A5:q",
    "r:q D5+F5:q r:q D#5+F#5:q",
    "@f g=0.84 E4:e G4 B4 E5 g=0.92 G5:q F#5:q",
    "@mf g=0.96 E5:h E5:q D5:q",
    "C5:q. B4:e C5:e B4 A4 G4",
    "@p g=0.96 F#4:h F4:q E4:q",
    "D#4:e E4 F#4 G4 A4:e B4 C5 A4"
]);

mkScore(vln2, 86, 0.86) @=> ScorePart f1_3Vln2;
f1_3Vln2.addVoiceBars([
    "@f g=0.70 r:q A4:q r:q F4:q",
    "r:q Bb4:q r:q A4:q",
    "@f g=0.84 D4:e F4 A4 D5 g=0.92 F5:q D#5:q",
    "g=0.80 E5:q B4:q B4:q A4:q",
    "@mf g=0.96 G4:q C5:q A4:q C5:q",
    "F#4:q D4:q G4:q F#4:q",
    "@p g=0.92 D4:q C4:q C4:q C4:q",
    "C4:q C4:q C4:q F#4:q"
]);

mkScore(vla, 84, 0.86) @=> ScorePart f1_3Vla;
f1_3Vla.addVoiceBars([
    "@f g=0.70 r:q F4:q r:q D4:q",
    "@f g=0.84 G3:e Bb3 D4 G4 g=0.92 Bb4:q A4:q",
    "g=0.78 A4:q F4:q F#4:q A4:q",
    "G4:q E4:q D#4:q F#4:q",
    "@mf g=0.88 E4:q G4:q E4:q A4:q",
    "D#4:q C4:q D4:q C4:q",
    "@p g=0.84 D3:e F#3 A3 F#3 D3:e F3 A3 F3",
    "D3:e F#3 A3 C4 F#3:e A3 C4 A3"
]);

mkScore(vcl, 92, 0.80) @=> ScorePart f1_3Vcl;
f1_3Vcl.addVoiceBars([
    "@f g=0.84 D2:e F2 A2 D3 g=0.92 F3:q D3:q",
    "g=0.78 G2:q G2:q A2:q A2:q",
    "D2:q D3:q B2:q B2:q",
    "E2:q G2:q B2:q B2:q",
    "@mf g=0.92 C3:h A2:h",
    "C3:q B2:q A2:q D2:q",
    "@p g=1.02 D2:w",
    "D2:h D2:q r:q"
]);

Fragment f1_3("I.3 Allegro: Development", 1, [f1_3Vln1, f1_3Vln2, f1_3Vla, f1_3Vcl]);
TempoMap tm1_3;
tm1_3.atBeat(0.0, 124.0);
tm1_3.rampFromToBeats(24.0, 8.0, 124.0, 102.0, TempoCurve.EASE_IN());
f1_3.setTempoMap(tm1_3);

// ------------------------------------------------------------
// I.4 Allegro: Recapitulation (8 bars, 124 -> 112 BPM)
//   Bars 1–4: Triumphant return of Theme I in G major + tonic transition
//   Bars 5–6: Theme II lovingly in G major with Cello tenor countermelody
//   Bars 7–8: Brilliant f/ff G major closing cadence (broadening bar 7–8)
// ------------------------------------------------------------
mkScore(vln1, 96, 0.88) @=> ScorePart f1_4Vln1;
f1_4Vln1.addVoiceBars([
    "@f g=0.80 G4:e B4 D5 G5 g=0.92 B5:q A5",
    "g=0.92 G5:q F#5:e E5 g=0.80 D5:q r:q",
    "@f g=0.84 E5:e G5 C5 E5 A5:e G5 F#5 E5",
    "D5:e G5 B5 G5 F#5:q r:q",
    "@p g=0.98 B5:h A5:q G5:q",
    "E5:q. G5:e F#5:e G5 A5 F#5",
    "@f g=0.90 G5:e B4 C5 D5 E5 F#5 G5 A5",
    "@ff g=0.82 B5:q D5+G5:q G5:q r:q"
]);

mkScore(vln2, 86, 0.86) @=> ScorePart f1_4Vln2;
f1_4Vln2.addVoiceBars([
    "@f g=0.78 G4:q B3+G4:q D4+G4:q C4+F#4:q",
    "g=0.88 B3+G4:q C4+A4:q g=0.78 B3+G4:q r:q",
    "@f g=0.82 G4:q E4:q G4:q C#5:q",
    "B4:q D5:q A4:q r:q",
    "@p g=0.98 G5:h F#5:q E5:q",
    "C5:q. E5:e D5:e E5 F#5 D5",
    "@f g=0.86 B4:q B4:q C5:q A4:q",
    "@ff g=0.82 G4:q B4:q B4:q r:q"
]);

mkScore(vla, 82, 0.86) @=> ScorePart f1_4Vla;
f1_4Vla.addVoiceBars([
    "@f g=0.78 B3:q D4:q B3:q D4:q",
    "D4:q C4:q g=0.78 B3:q r:q",
    "@f g=0.82 C4:e E4 G4 E4 C#4:e E4 A4 E4",
    "D4:e G4 B4 G4 D4:q r:q",
    "@p g=0.84 G3:e B3 D4 B3 A3:e D4 F#4 D4",
    "C4:e E4 G4 E4 A3:e C4 D4 C4",
    "@f g=0.84 G3:e B3 D4 B3 D3:e F#3 A3 C4",
    "@ff g=0.82 G3:q D4:q G3:q r:q"
]);

mkScore(vcl, 92, 0.78) @=> ScorePart f1_4Vcl;
f1_4Vcl.addVoiceBars([
    "@f g=0.72 G2:q G2:q G2:q D2:q",
    "G2:q D2:q G2:q r:q",
    "@f g=0.78 C3:q C3:q C#3:q A2:q",
    "D3:q D3:q D2:q r:q",
    "@mp g=0.96 B3:q D4:q C4:q A3:q",
    "G3:q C4:q D3:q D2:q",
    "@f g=0.80 G2:q G2:q C3:q D2:q",
    "@ff g=0.82 G2:q G2:q G2:q r:q"
]);

Fragment f1_4("I.4 Allegro: Recapitulation", 1, [f1_4Vln1, f1_4Vln2, f1_4Vla, f1_4Vcl]);
TempoMap tm1_4;
tm1_4.atBeat(0.0, 124.0);
tm1_4.rampFromToBeats(24.0, 8.0, 124.0, 112.0, TempoCurve.EASE_IN());
f1_4.setTempoMap(tm1_4);

// ============================================================
// MOVEMENT II — Andante cantabile (C major, 64 BPM)
// ============================================================

// ------------------------------------------------------------
// II.1 Andante: Cantabile (8 bars, 64 BPM)
//   Bars 1–4: Singing C major cantilena w/ dotted sighs & G7 half cadence
//   Bars 5–8: Secondary dominants (E7/B -> Am -> D7/F#) & Mozartean turn cadence
// ------------------------------------------------------------
mkScore(vln1, 88, 0.98) @=> ScorePart f2_1Vln1;
f2_1Vln1.addVoiceBars([
    "@p E5:q. F5:s E5 D5:q B4:q",
    "C5:q. D5:s E5 F5:h",
    "A5:q. F5:e E5:e D5 C5 B4",
    "D5:q C5:e B4 g=0.88 B4:q r:q",
    "@p g=0.98 G5:q. F5:s E5 D5:q B4:q",
    "C5:q. E5:e D5:e C5 B4 A4",
    "@mf G4:q E5:q D5:e E5:t F5 E5 D#5 F5:e D5",
    "@p g=0.96 C5:h. r:q"
]);

mkScore(vln2, 80, 0.96) @=> ScorePart f2_1Vln2;
f2_1Vln2.addVoiceBars([
    "@p G4:h G4:q F4:q",
    "E4:q G4:q A4:h",
    "A4:q A4:q G4:q F#4:q",
    "G4:h g=0.88 F4:q r:q",
    "@p g=0.96 G4:q G4:q G#4:q G#4:q",
    "A4:q C5:q A4:q F#4:q",
    "@mf E4:q G4:q G4:q F4:q",
    "@p g=0.96 E4:h. r:q"
]);

mkScore(vla, 78, 0.94) @=> ScorePart f2_1Vla;
f2_1Vla.addVoiceBars([
    "@p E4:q C4:q D4:q D4:q",
    "C4:q C4:q C4:e F4 E4 C4",
    "F4:q D4:q E4:q D4:q",
    "E4:q D4:q g=0.88 D4:q r:q",
    "@p g=0.94 E4:q C4:q E4:q D4:q",
    "E4:q E4:q C4:q C4:q",
    "@mf C4:q C4:q B3:q B3:q",
    "@p g=0.94 G3:h. r:q"
]);

mkScore(vcl, 84, 0.90) @=> ScorePart f2_1Vcl;
f2_1Vcl.addVoiceBars([
    "@p C3:h B2:h",
    "C3:h F2:h",
    "D2:h G2:q F#2:q",
    "G2:h g=0.82 G2:q r:q",
    "@p g=0.90 C3:h B2:h",
    "A2:h F#2:h",
    "@mf G2:h G2:h",
    "@p g=0.92 C2:h. r:q"
]);

Fragment f2_1("II.1 Andante: Cantabile", 1, [f2_1Vln1, f2_1Vln2, f2_1Vla, f2_1Vcl]);
f2_1.setTempo(64.0);

// ------------------------------------------------------------
// II.2 Andante: A Minor Episode (8 bars, 64 -> 52 BPM)
//   Bars 1–2: Warm Cello tenor solo in A minor
//   Bars 3–4: Violin I answers an octave higher (Dm -> G7 -> C -> E7)
//   Bars 5–6: Emotional f climax with F#dim7 tension
//   Bars 7–8: Tender sigh & ritardando back to C major (64 -> 52 BPM)
// ------------------------------------------------------------
mkScore(vln1, 90, 0.98) @=> ScorePart f2_2Vln1;
f2_2Vln1.addVoiceBars([
    "@p r:w",
    "r:h r:q E5:q",
    "@mp F5:q. E5:s D5 E5:q D5:q",
    "E5:q. F5:s G5 B4:q E5:q",
    "@f A5:q. G5:e F5:q D#5:q",
    "E5:q. C5:e D5:q B4:q",
    "@p G5:q. F5:s E5 D5:q C5:q",
    "@pp B4:h~ B4:q r:q"
]);

mkScore(vln2, 80, 0.90) @=> ScorePart f2_2Vln2;
f2_2Vln2.addVoiceBars([
    "@p C4:e E4 C4 E4 B3:e E4 B3 E4",
    "C4:e E4 C4 E4 C4:e E4 B3:q",
    "@mp A4:q F4:q G4:q F4:q",
    "G4:q G4:q G#4:q G#4:q",
    "@f C5:q A4:q A4:q A4:q",
    "G4:q G4:q G4:q F4:q",
    "@p G4:q B4:q G4:q F#4:q",
    "@pp F4:h~ F4:q r:q"
]);

mkScore(vla, 78, 0.90) @=> ScorePart f2_2Vla;
f2_2Vla.addVoiceBars([
    "@p A3:e C4 A3 C4 G#3:e B3 G#3 B3",
    "A3:e C4 A3 C4 A3:e C4 G#3:q",
    "@mp D4:q D4:q B3:q B3:q",
    "C4:q E4:q D4:q B3:q",
    "@f E4:q C4:q C4:q C4:q",
    "E4:q E4:q B3:q D4:q",
    "@p E4:q D4:q B3:q A3:q",
    "@pp D4:h~ D4:q r:q"
]);

mkScore(vcl, 92, 0.98) @=> ScorePart f2_2Vcl;
f2_2Vcl.addVoiceBars([
    "@mp E3:q A3:q C4:q B3:e. A3:s",
    "G#3:q B3:q E4:q C4:q",
    "@p g=0.88 D3:h G2:h",
    "C3:h E2:h",
    "@f A2:h F2:q F#2:q",
    "G2:h G2:h",
    "@p G2:h G2:h",
    "@pp G2:h~ G2:q r:q"
]);

Fragment f2_2("II.2 Andante: A Minor Episode", 1, [f2_2Vln1, f2_2Vln2, f2_2Vla, f2_2Vcl]);
TempoMap tm2_2;
tm2_2.atBeat(0.0, 64.0);
tm2_2.rampFromToBeats(24.0, 6.0, 64.0, 52.0, TempoCurve.EASE_IN());
tm2_2.atBeat(30.0, 52.0);
f2_2.setTempoMap(tm2_2);

// ------------------------------------------------------------
// II.3 Andante: Reprise & Morendo (8 bars, 64 -> 48 BPM)
//   Bars 1–4: Varied arabesque reprise & poignant borrowed F minor (iv)
//   Bars 5–6: Imitative p dialogue between Violin I and Cello
//   Bars 7–8: Plagal C-F/C-C coda fading to pp with half-bar silence
// ------------------------------------------------------------
mkScore(vln1, 88, 0.98) @=> ScorePart f2_3Vln1;
f2_3Vln1.addVoiceBars([
    "@p E5:e F5:s G5 F5 E5 D5 E5 D5:e E5:s F5 D5:e B4",
    "C5:q. D5:s E5 F5:e G5 F5 E5",
    "@mp Ab5:q. F5:e G5:e F5 Eb5 D5",
    "@p E5:q C5:q D5:q r:q",
    "@p G5:q E5:q C5:q E5:q",
    "F5:q D5:q B4:q D5:q",
    "@pp C5:h A4:q F4:q",
    "E4:h r:h"
]);

mkScore(vln2, 78, 0.96) @=> ScorePart f2_3Vln2;
f2_3Vln2.addVoiceBars([
    "@p G4:h G4:q F4:q",
    "E4:q G4:q A4:h",
    "@mp Ab4:h G4:q F4:q",
    "@p G4:h F4:q r:q",
    "@p G4:h A4:h",
    "A4:h F4:h",
    "@pp E4:h F4:h",
    "C4:h r:h"
]);

mkScore(vla, 76, 0.94) @=> ScorePart f2_3Vla;
f2_3Vla.addVoiceBars([
    "@p E4:q C4:q D4:q D4:q",
    "C4:q C4:q C4:h",
    "@mp F4:q C4:q C4:q B3:q",
    "@p C4:q E4:q B3:q r:q",
    "@p E4:h E4:h",
    "D4:h D4:h",
    "@pp G3:h C4:h",
    "G3:h r:h"
]);

mkScore(vcl, 84, 0.92) @=> ScorePart f2_3Vcl;
f2_3Vcl.addVoiceBars([
    "@p C3:h B2:h",
    "C3:h F2:h",
    "@mp F2:h G2:h",
    "@p G2:h G2:q r:q",
    "@p C3:q E3:q A2:q C3:q",
    "D3:q F3:q G2:q G2:q",
    "@pp C2:w",
    "C2:h r:h"
]);

Fragment f2_3("II.3 Andante: Reprise & Morendo", 1, [f2_3Vln1, f2_3Vln2, f2_3Vla, f2_3Vcl]);
TempoMap tm2_3;
tm2_3.atBeat(0.0, 64.0);
tm2_3.rampFromToBeats(24.0, 8.0, 64.0, 48.0, TempoCurve.EASE_IN());
f2_3.setTempoMap(tm2_3);

// ============================================================
// MOVEMENT III — Molto allegro: Rondo-Fugato (G major, 138 BPM)
// ============================================================

// ------------------------------------------------------------
// III.1 Finale: Fugato (8 bars, 138 BPM)
//   4-voice Classical fugato exposition (homage to K. 387 Finale):
//     Bars 1–2: Violin II solo subject (G major)
//     Bars 3–4: Violin I tonal answer (D major) + Vln II countersubject
//     Bars 5–6: Viola enters with subject (G major)
//     Bars 7–8: Cello enters in the bass, full 4-voice lock-in
// ------------------------------------------------------------
mkScore(vln1, 94, 0.78) @=> ScorePart f3_1Vln1;
f3_1Vln1.addVoiceBars([
    "@p r:w",
    "r:w",
    "@mp D5:h A5:q F#5:q",
    "G5:e F#5 E5 D5 C#5 D5 E5 C#5",
    "@mf D5:q E5:q F#5:e E5 D5 C5",
    "B4:e C5 D5 B4 C5:q A4:q",
    "@f B4:q G5:q F#5:e E5 D5 C5",
    "B4:e C5 D5 B4 A4:q B4:q"
]);

mkScore(vln2, 86, 0.76) @=> ScorePart f3_1Vln2;
f3_1Vln2.addVoiceBars([
    "@p G4:h D5:q B4:q",
    "C5:e B4 A4 G4 F#4 G4 A4 F#4",
    "@mp G4:q F#4:q E4:q A4:q",
    "B4:q G4:q A4:q E4:q",
    "@mf G4:q B4:q A4:q D4:q",
    "G4:q D4:q E4:q F#4:q",
    "@f G4:q B4:q A4:q F#4:q",
    "G4:q E4:q F#4:q G4:q"
]);

mkScore(vla, 84, 0.76) @=> ScorePart f3_1Vla;
f3_1Vla.addVoiceBars([
    "@p r:w",
    "r:w",
    "@mp r:w",
    "r:w",
    "@mf G3:h D4:q B3:q",
    "C4:e B3 A3 G3 F#3 G3 A3 F#3",
    "@f G3:q D4:q D4:q D4:q",
    "D4:q B3:q D4:q D4:q"
]);

mkScore(vcl, 92, 0.78) @=> ScorePart f3_1Vcl;
f3_1Vcl.addVoiceBars([
    "@p r:w",
    "r:w",
    "@mp r:w",
    "r:w",
    "@mf r:w",
    "r:w",
    "@f G2:h D3:q B2:q",
    "C3:e B2 A2 G2 D3:q G2:q"
]);

Fragment f3_1("III.1 Finale: Fugato", 1, [f3_1Vln1, f3_1Vln2, f3_1Vla, f3_1Vcl]);
f3_1.setTempo(138.0);

// ------------------------------------------------------------
// III.2 Finale: Buffa Couplet (8 bars, 138 BPM)
//   Bars 1–4: Subito p opera-buffa spiccato toss between Vln I & II
//   Bars 5–8: Mozart crescendo through rising chromatic bass to D7 hits
// ------------------------------------------------------------
mkScore(vln1, 92, 0.52) @=> ScorePart f3_2Vln1;
f3_2Vln1.addVoiceBars([
    "@p D5:e F#5 A5 F#5 r:h",
    "r:h A5:e G5 F#5 E5",
    "B4:e E5 G5 E5 r:h",
    "@f B5:q A5:q G5:q r:q",
    "@mp C5:e E5 G5 E5 A4:e C5 E5 C5",
    "@mf Bb4:e D5 G5 D5 C5:e E5 A5 E5",
    "@f C#5:e E5 G5 E5 D5:e F#5 A5 F#5",
    "@f g=0.60 C5+F#5:q C5+F#5:q C5+F#5:q r:q"
]);

mkScore(vln2, 84, 0.52) @=> ScorePart f3_2Vln2;
f3_2Vln2.addVoiceBars([
    "@p r:h C#5:e E5 G5 E5",
    "D5:e F#5 A5 F#5 r:h",
    "r:h D#5:e F#5 A5 F#5",
    "@f G5:q F#5:q D5:q r:q",
    "@mp E4:q G4:q E4:q A4:q",
    "@mf G4:q Bb4:q A4:q C5:q",
    "@f A4:q C#5:q A4:q D5:q",
    "@f g=0.60 A4:q A4:q A4:q r:q"
]);

mkScore(vla, 80, 0.54) @=> ScorePart f3_2Vla;
f3_2Vla.addVoiceBars([
    "@p r:q A3:q r:q A3:q",
    "r:q D4:q r:q C#4:q",
    "r:q B3:q r:q B3:q",
    "@f E4:q B3:q B3:q r:q",
    "@mp C4:q C4:q C4:q C4:q",
    "@mf D4:q D4:q E4:q E4:q",
    "@f E4:q E4:q F#4:q F#4:q",
    "@f g=0.60 D4:q D4:q D4:q r:q"
]);

mkScore(vcl, 88, 0.60) @=> ScorePart f3_2Vcl;
f3_2Vcl.addVoiceBars([
    "@p D3:q r:q A2:q r:q",
    "D3:q r:q A2:q r:q",
    "E3:q r:q B2:q r:q",
    "@f E2:q B2:q G2:q r:q",
    "@mp C3:q C3:q A2:q Bb2:q",
    "@mf B2:q B2:q C3:q C3:q",
    "@f C#3:q C#3:q D3:q D3:q",
    "@f g=0.60 D2:q D2:q D2:q r:q"
]);

Fragment f3_2("III.2 Finale: Buffa Couplet", 1, [f3_2Vln1, f3_2Vln2, f3_2Vla, f3_2Vcl]);
f3_2.setTempo(138.0);

// ------------------------------------------------------------
// III.3 Finale: Stretto & Coda (8 bars, 138 -> 120 -> 138 BPM)
//   Bars 1–4: Thrilling 4-voice stretto (1 bar apart: Vcl -> Vla -> Vln2 -> Vln1)
//   Bars 5–8: Brilliant ff Mozart coda w/ rhetorical broaden on bar 7
// ------------------------------------------------------------
mkScore(vln1, 96, 0.80) @=> ScorePart f3_3Vln1;
f3_3Vln1.addVoiceBars([
    "@mf r:w",
    "r:w",
    "r:w",
    "@f G4:h D5:q B4:q",
    "@ff C5:e B4 A4 G4 F#4:e G4 A4 F#4",
    "G4:e B4 D5 G5 A5:e G5 F#5 E5",
    "D5:e E5 F#5 G5 A5:t G5 F#5 G5 A5 G5 F#5 E5 F#5:q",
    "g=0.72 G5:q D5+F#5:q G5:q r:q"
]);

mkScore(vln2, 88, 0.78) @=> ScorePart f3_3Vln2;
f3_3Vln2.addVoiceBars([
    "@mf r:w",
    "r:w",
    "@mf G4:h D5:q B4:q",
    "@f C5:e B4 A4 G4 F#4 G4 A4 F#4",
    "@ff G4:q E4:q C4:q D4:q",
    "B4:q D5:q C5:q C5:q",
    "B4:q B4:q C5:q A4:q",
    "g=0.72 B4:q A4:q B4:q r:q"
]);

mkScore(vla, 86, 0.78) @=> ScorePart f3_3Vla;
f3_3Vla.addVoiceBars([
    "@mf r:w",
    "@mf G3:h D4:q B3:q",
    "C4:e B3 A3 G3 F#3 G3 A3 F#3",
    "@f G3:q B3:q A3:q D4:q",
    "@ff E4:q G4:q D4:q C4:q",
    "D4:q G4:q E4:q C4:q",
    "G3:e B3 D4 B3 D3:e F#3 A3 C4",
    "g=0.72 G3:q D4:q G3:q r:q"
]);

mkScore(vcl, 94, 0.80) @=> ScorePart f3_3Vcl;
f3_3Vcl.addVoiceBars([
    "@mf G2:h D3:q B2:q",
    "C3:e B2 A2 G2 F#2 G2 A2 F#2",
    "G2:q B2:q D3:q G2:q",
    "@f C3:q G2:q D3:q D2:q",
    "@ff C3:q B2:q A2:q D2:q",
    "G2:q B2:q C3:q A2:q",
    "D3:q G2:q D2:q D2:q",
    "g=0.72 G2:q D2:q G2:q r:q"
]);

Fragment f3_3("III.3 Finale: Stretto & Coda", 1, [f3_3Vln1, f3_3Vln2, f3_3Vla, f3_3Vcl]);
TempoMap tm3_3;
tm3_3.atBeat(0.0, 138.0);
tm3_3.rampFromToBeats(24.0, 4.0, 138.0, 120.0, TempoCurve.EASE_IN());
tm3_3.atBeat(28.0, 138.0);
f3_3.setTempoMap(tm3_3);

// ------------------------------------------------------------
// Silence (2 bars) -- resets baseline BPM before looping
// ------------------------------------------------------------
RestPart silPart(2);
Fragment fSilence("Silence", 1, [silPart]);
fSilence.setTempo(BPM);

// ------------------------------------------------------------
// Transition Graph
//   tos[0] traces the exact chronological Golden Mode tour:
//   I.1 -> I.2 -> I.3 -> I.4 -> II.1 -> II.2 -> II.3 ->
//   III.1 -> III.2 -> III.3 -> Silence -> I.1
//   Extra edges add tasteful Classical repeats in Random Mode.
// ------------------------------------------------------------
f1_1.linkTo(f1_2);
f1_2.link([f1_3, f1_1], [0.65, 0.35]);
f1_3.linkTo(f1_4);
f1_4.link([f2_1, f3_1], [0.75, 0.25]);
f2_1.linkTo(f2_2);
f2_2.linkTo(f2_3);
f2_3.link([f3_1, f2_2], [0.75, 0.25]);
f3_1.linkTo(f3_2);
f3_2.link([f3_3, f3_1], [0.70, 0.30]);
f3_3.linkTo(fSilence);
fSilence.linkTo(f1_1);

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
Song song("Mozart String Quartet in G Major", BPM, root, f1_1, devices);
song.setTimeSignature("4:4");

song.play();
