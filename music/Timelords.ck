@import "../framework/cadenza.ck"

// ============================================================
// Timelords.ck -- Avant-garde chronometric fantasy in D (root = 50)
//
// An ensemble of 9 Arturia Collection virtual instruments navigating
// shifting harmonic worlds (octatonic / Messiaen Mode 2, whole-tone,
// Lydian Dominant, Scriabin Mystic, Petrushka bitonal polychords,
// quartal stacks, and a 12-tone expanding wedge row), polymetric
// rhythms (5:7:12:4, 14- and 15-step asymmetries, phase canons, and
// 4-way Zappa hockets), and heavy beat-accurate TempoMap choreography
// spanning 32 to 208 BPM.
//
// Fragment graph: weighted random walk modeled on NothingDoing.ck
// (tos[0] traces the chronological Golden Mode tour).
// Default sequence: "Tempo Showcase" (in music/Timelords.sequences/),
// with "Random" always selectable from the Live Dashboard.
// ============================================================

108.0 => float BPM;      // Baseline BPM (fragments sweep 32..208 BPM)
50    => int root;       // D3

// ------------------------------------------------------------
// Devices (9 Arturia Collection synths -- order locked for .patch-sets/*.yaml)
// ------------------------------------------------------------
AugmentedMallets     malletsDev("Warm Marimba", 96);         // Slot 1: Clockwork ostinati & Nancarrow canons
AugmentedGrandPiano  pianoDev("Prepared Cage Piano", 92);    // Slot 2: Prepared clusters, quartal stabs, counterpoint
BuchlaEaselV         buchlaDev("FM Bell Evolver", 90);       // Slot 3: West-Coast plucks, odd-meter bursts, hockets
SynthiV              synthiDev("Bellissima", 88);            // Slot 4: Radiophonic lead & improvising soloist
SynclavierV          synclavierDev("Crystal Bells", 86);     // Slot 5: Additive glass chimes & Mystic washes
ARP2600V3            bassDev("Bass Reso", 96);               // Slot 6: Elastic analog bass (34..208 BPM)
AugmentedBrass       brassDev("Brass Hit", 88);              // Slot 7: Fanfares & Petrushka polychord stabs
AugmentedStrings     stringsDev("Spiccato Cloud", 84);       // Slot 8: Spiccato clouds & cluster sustains
AugmentedWoodwinds   windsDev("Staccato Augmented", 86);     // Slot 9: Darting woodwind hockets & canons

[malletsDev, pianoDev, buchlaDev, synthiDev, synclavierDev,
 bassDev, brassDev, stringsDev, windsDev] @=> Patch @ devices[];

// ------------------------------------------------------------
// Avant-Garde Harmonic Vocabulary
//
// All intervals are semitone offsets relative to D (root = 50, D3).
//   • octaScale      : Messiaen Mode 2 (half-whole octatonic, 2 octaves) --
//                      symmetrical every minor 3rd, rich in tritones & b9/#9 color.
//   • wholeToneScale : Symmetrical hexatonic scale (all major 2nds) --
//                      dissolves tonal gravity for floating, dreamlike passages.
//   • lydDomScale    : Lydian Dominant / "Acoustic" scale (#4, b7) --
//                      bright Bartók / Zappa bite without minor-3rd blues clichés.
//   • wedgeRow       : 12-tone expanding all-interval wedge from D
//                      (0, +1, -1, +2, -2, ..., +6) -- fans out symmetrically
//                      across all 12 pitch classes before landing on the tritone.
//   • wedgeRowHi     : Upper-octave transposition (+12) for layered canons.
//   • quartalScale   : Stacked perfect 4ths (0, 5, 10, 15, 20...) -- open,
//                      modernist McCoy Tyner / Hindemith intervallic tension.
//   • tritoneBass    : Angular bass axis emphasizing tritone (6) & semitone (1) leaps.
// ------------------------------------------------------------
NoteCollection octaScale(      [0, 1, 3, 4, 6, 7, 9, 10, 12, 13, 15, 16, 18, 19, 21, 22]);
NoteCollection wholeToneScale( [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 22]);
NoteCollection lydDomScale(    [0, 2, 4, 6, 7, 9, 10, 12, 14, 16, 18, 19, 21, 22]);
NoteCollection wedgeRow(       [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]);
NoteCollection wedgeRowHi(     [12, 13, 11, 14, 10, 15, 9, 16, 8, 17, 7, 18]);
NoteCollection quartalScale(   [0, 5, 10, 15, 20, 17, 12, 7, 2]);
NoteCollection tritoneBass(    [0, 6, 1, 7, -6, 0, 3, -3]);

// Custom avant-garde chord voicings
//   • mystic*     : Scriabin "Mystic" chord (synthetic quartal-tritone hexachord:
//                   D–G#–C–F#–B–E) -- luminous, ambiguous, neither major nor minor.
//   • petrushka*  : Stravinsky "Petrushka" bitonal polychord stacking D major
//                   against Ab major (two major triads a tritone apart).
//   • quartal*    : Five-note stacks of perfect 4ths (planar voicings).
//   • cluster*    : Ligeti-inspired tight semitone/minor-3rd tone clusters.
//   • wholeChord* : Whole-tone shimmer voicings with augmented triads + major 9th.
Chord mysticLow(    new NoteCollection([0, 6, 10, 16, 21, 26]), -1);
Chord mysticMid(    new NoteCollection([0, 6, 10, 16, 21, 26]),  0);
Chord mysticHi(     new NoteCollection([0, 6, 10, 16, 21, 26]),  1);
Chord petrushkaA(   new NoteCollection([0, 4, 7, 18, 22, 25]),   0); // D major + Ab major
Chord petrushkaB(   new NoteCollection([6, 10, 13, 12, 16, 19]), 0); // Ab/F# color inverted
Chord quartalA(     new NoteCollection([0, 5, 10, 15, 20]),      0);
Chord quartalB(     new NoteCollection([2, 7, 12, 17, 22]),      0);
Chord quartalHi(    new NoteCollection([0, 5, 10, 15, 20]),      1);
Chord clusterA(     new NoteCollection([0, 1, 3, 6, 7]),         0);
Chord clusterB(     new NoteCollection([2, 3, 5, 8, 9]),         0);
Chord clusterC(     new NoteCollection([6, 7, 9, 12, 13]),       0);
Chord wholeChordA(  new NoteCollection([0, 4, 8, 14, 18]),       0);
Chord wholeChordB(  new NoteCollection([2, 6, 10, 16, 20]),      0);

// Exotic 6-bar ChordCharts driven by non-functional root motion (tritones,
// chromatic mediants, and semitone slips) paired with altered/extended qualities.
ChordChart.MAJ7S11() => int Q_Lyd;
ChordChart.DOM7B9()  => int Q_7b9;
ChordChart.DOM7S9()  => int Q_7s9;
ChordChart.DIM7()    => int Q_dim;
ChordChart.MIN7B5()  => int Q_m7b5;
ChordChart.MIN11()   => int Q_m11;
ChordChart.SUS2()    => int Q_sus2;

// pendulumChart: D (0) -> Ab (6) -> F (3) -> B (9) -> Eb (1) -> A (7)
// (interleaved tritone & minor-3rd symmetry with Lydian #11 and altered dominants).
ChordChart pendulumChart([0, 6, 3, 9, 1, 7],
                         [Q_Lyd, Q_7b9, Q_m11, Q_dim, Q_Lyd, Q_7s9]);
// vortexChart: D -> E -> Ab -> Bb -> F -> C (whole-tone-leaning root spiral).
ChordChart vortexChart(  [0, 2, 6, 8, 3, 10],
                         [Q_7s9, Q_m7b5, Q_Lyd, Q_7b9, Q_dim, Q_sus2]);
// paradoxChart: D -> Ab -> F# -> C -> Eb -> A (major-3rd & tritone shifts for the climax).
ChordChart paradoxChart( [0, 6, 4, 10, 1, 7],
                         [Q_Lyd, Q_7s9, Q_Lyd, Q_7b9, Q_m11, Q_7s9]);

// ------------------------------------------------------------
// Part Builder Helpers (always initialize non-empty velocities!)
// ------------------------------------------------------------
int noMask[0];

fun ChordProgression mkArp(Patch p, Chord ch[], int mel[], int npm, int numBars,
                           float probs[], float durs[], int vels[], float mutate)
{
    int offs[ch.cap()];
    for (0 => int i; i < offs.cap(); i++) { 0 => offs[i]; }
    ChordProgression cp(p, ch, offs, true, npm, numBars, probs);
    true => cp.useMelody;
    mel @=> cp.melody;
    durs @=> cp.durations;
    vels @=> cp.velocities;
    mutate => cp.mutateProbabilityRange;
    return cp;
}

fun ChordProgression mkBlock(Patch p, Chord ch[], int offsets[], int npm, int numBars, int vels[])
{
    ChordProgression cp(p, ch, offsets, false, npm, numBars, [1.0]);
    vels @=> cp.velocities;
    return cp;
}

fun SequentialMelody mkSeq(Patch p, NoteCollection nc, int npm, int numBars,
                           float probs[], float durs[], int vels[], int mask[])
{
    SequentialMelody m(p, nc, npm, numBars, probs);
    true => m.useAllNotes;
    durs @=> m.durations;
    vels @=> m.velocities;
    if (mask != null && mask.cap() > 0) mask @=> m.barMask;
    return m;
}

fun AleatoricMelody mkAlea(Patch p, NoteCollection nc, int npm, int numBars,
                           float probs[], float durs[], int vels[], float mutate, int mask[])
{
    AleatoricMelody m(p, nc, npm, numBars, probs);
    durs @=> m.durations;
    vels @=> m.velocities;
    mutate => m.mutateProbabilityRange;
    if (mask != null && mask.cap() > 0) mask @=> m.barMask;
    return m;
}

fun ImprovProfile mkAvantProfile(int sustained, float probs[], float offDur, float susDur)
{
    ImprovProfile prof;
    probs @=> prof.stepProbs;
    probs @=> prof.flurryStepProbs;
    offDur => prof.offbeatDur;
    susDur => prof.sustainDur;
    sustained => prof.sustainedStyle;
    0.0 => prof.sweetenB3Prob;
    0.15 => prof.doubleStopProb;
    -6 => prof.doubleStopInterval; // tritone double-stops!
    -12 => prof.doubleStopVelOffset;
    3 => prof.startScaleIdx;
    return prof;
}

fun ImprovPart mkImprov(Patch p, ChordChart chart, NoteCollection sc, ImprovProfile prof,
                        int npm, int numBars, int octOff, int vel, int mask[])
{
    ImprovPart s(p, chart, sc, prof, npm, numBars, octOff, vel);
    if (mask != null && mask.cap() > 0) mask @=> s.barMask;
    return s;
}

// ------------------------------------------------------------
// I. Ticking Awakening (4 bars) -- Smooth exponential ramp 54 -> 108 BPM
//
// Techniques:
//   • Harmony: Alternates Scriabin Mystic chords (bar 1 & 3), whole-tone
//     shimmer (bar 2), and the Petrushka bitonal polychord (bar 4) on Synclavier
//     over a stark D/Ab tritone pedal in the bass and prepared piano.
//   • Rhythm & Orchestration: Mallets play an asymmetrical 12-step octatonic
//     clockwork pattern with short staccato gates (0.35–0.55) against sparse
//     ScorePart low-register pings -- sounding like a giant watch winding up.
//   • Tempo Choreography: Single 16-beat EXPONENTIAL ramp doubles the pulse
//     from 54 to 108 BPM so the acceleration feels smooth and organic (perceptually
//     even rate of tempo increase) right into the main baseline tempo.
// ------------------------------------------------------------
mkSeq(malletsDev, octaScale, 12, 4,
      [1.0, 0.0, 0.7, 0.0, 0.0, 0.9, 0.0, 1.0, 0.0, 0.6, 0.0, 0.8],
      [0.45, 0.35, 0.55], [96, 62, 78, 88, 56], noMask) @=> SequentialMelody p1Mallets;

mkBlock(synclavierDev, [mysticMid, wholeChordA, mysticMid, petrushkaA],
        [0, 0, 0, 0], 1, 4, [66, 58, 62, 54, 52, 48]) @=> ChordProgression p1Synclav;

ScorePart p1Piano(pianoDev, 4);
p1Piano.setGate(0.65).addVoiceBars([
    "@mp D2:q r:q A2:q r:q",
    "@mf D2:e r:e+q Ab2:q r:q",
    "@mp Eb2:q r:h C#3:q",
    "@mf D2:q r:q Ab2:e F#3:e r:q"
]);

ScorePart p1Bass(bassDev, 4);
p1Bass.setGate(0.85).addVoiceBars([
    "@mf D2:h r:h",
    "@mf Ab1:h r:h",
    "@f D2:q. r:e Ab2:h",
    "@f D2:q r:q Eb2:q A1:q"
]);

Fragment fTicking("I. Ticking Awakening", 1, [p1Mallets, p1Synclav, p1Piano, p1Bass]);
TempoMap tm1;
tm1.rampFromToBeats(0.0, 16.0, 54.0, 108.0, TempoCurve.EXPONENTIAL());
fTicking.setTempoMap(tm1);

// ------------------------------------------------------------
// II. Chrono Clockwork (5:7) (4 bars) -- Breathing pendulum waves
//
// Techniques:
//   • Harmony: Combines octatonic (mallets), quartal stacks (Buchla), shifting
//     quartal/cluster chords (piano), a tritone-axis bass line, and whole-tone
//     string clouds on alternate bars for layered bitonal friction.
//   • Rhythm & Orchestration: True 7 : 5 : 12 : 4 simultaneous polymeter!
//     Because Cadenza's Part/GridPart classes schedule against MusicalClock in
//     beats, each voice subdivides every bar independently without drifting:
//       - Mallets: 7 equal septuplets/bar   (SequentialMelody, npm=7)
//       - Buchla:  5 equal quintuplets/bar  (SequentialMelody, npm=5)
//       - Piano:  12 steps/bar with 3+3+2+2+2 accents + 0.15 probability mutation
//       - Bass:    4 grounding quarters/bar (anchors the shifting tuplets)
//       - Strings: aleatoric clouds gated via barMask=[0,1,0,1]
//   • Tempo Choreography: Four 4-beat EASE_IN_OUT waves swing the ensemble
//     like a breathing pendulum (108 -> 138 -> 92 -> 124 -> 108 BPM).
// ------------------------------------------------------------
mkSeq(malletsDev, octaScale, 7, 4,
      [1.0, 0.85, 0.9, 0.7, 1.0, 0.8, 0.95],
      [0.52, 0.42, 0.65], [100, 72, 86, 68, 92, 74, 80], noMask) @=> SequentialMelody p2Mallets;

mkSeq(buchlaDev, quartalScale, 5, 4,
      [1.0, 0.8, 0.9, 0.75, 0.95],
      [0.6, 0.45, 0.7], [92, 66, 84, 72, 88], noMask) @=> SequentialMelody p2Buchla;

mkArp(pianoDev, [quartalA, clusterA, quartalB, clusterC],
      [0, 3, 2, 4, 1, 3, 4, 0, 2], 12, 4,
      [1.0, 0.0, 0.65, 1.0, 0.0, 0.55, 0.9, 0.0, 0.95, 0.0, 0.8, 0.0],
      [0.55, 0.45, 0.7], [94, 58, 76, 88, 60, 70], 0.15) @=> ChordProgression p2Piano;

mkSeq(bassDev, tritoneBass, 4, 4,
      [1.0, 0.85, 1.0, 0.9],
      [0.82, 0.65], [102, 78, 96, 84], noMask) @=> SequentialMelody p2Bass;

mkAlea(stringsDev, wholeToneScale, 8, 4,
       [0.8, 0.35, 0.6, 0.3, 0.75, 0.25, 0.55, 0.35],
       [1.6, 2.2], [72, 54, 66], 0.12, [0, 1, 0, 1]) @=> AleatoricMelody p2Strings;

Fragment fChronoClock("II. Chrono Clockwork (5:7)", 1, [p2Mallets, p2Buchla, p2Piano, p2Bass, p2Strings]);
TempoMap tm2;
tm2.rampFromToBeats(0.0, 4.0, 108.0, 138.0, TempoCurve.EASE_IN_OUT());
tm2.rampFromToBeats(4.0, 4.0, 138.0, 92.0, TempoCurve.EASE_IN_OUT());
tm2.rampFromToBeats(8.0, 4.0, 92.0, 124.0, TempoCurve.EASE_IN_OUT());
tm2.rampFromToBeats(12.0, 4.0, 124.0, 108.0, TempoCurve.EASE_IN_OUT());
fChronoClock.setTempoMap(tm2);

// ------------------------------------------------------------
// III. Warp Gate (Step Jumps) (4 bars) -- 108 | 144 | 72 | 162 BPM
//
// Techniques:
//   • Harmony: Tightly voiced Petrushka-style bitonal brass & piano stabs,
//     dissonant semitone/tritone string sustains (e.g., D4+Eb4+Ab4, F#4+G4+C#5),
//     and jagged octatonic woodwind/mallet runs.
//   • Rhythm & Orchestration: Through-composed ScoreParts mixing quarter-note
//     triplets (q3), eighth-note triplets (e3), 16ths (s), and ties (~) across
//     the barline; aleatoric 16th-note mallets double bars 2 & 4 (barMask=[0,1,0,1])
//     to heighten the faster metric terraces.
//   • Tempo Choreography: Instantaneous STEP changes per bar via atBar()
//     create dramatic metric modulations (4:3, 1:2, and 9:4 ratios:
//     108 -> 144 -> 72 -> 162 BPM) with razor-sharp ensemble synchronization.
// ------------------------------------------------------------
ScorePart p3Brass(brassDev, 4);
p3Brass.setGate(0.78).addVoiceBars([
    "@f D4+F#4+Ab4:q r:e C5+Eb5:e D4+A4+Eb5:q. r:e",
    "@ff Ab3+C4+F#4:q3 D4+G4+C#5:q3 Eb4+A4+D5:q3 r:h",
    "@mf D3+Ab3+C4+F#4:h @f Eb3+A3+C#4+G4:q r:q",
    "@ff F#4+C5:e r:e D4+Ab4+E5:e r:e Ab4+D5+G5:e3 C5:e3 D5:e3 F#4+C5+Bb4:q"
]);

ScorePart p3Winds(windsDev, 4);
p3Winds.setGate(0.55).addVoiceBars([
    "@mf r:q D5:e3 F5:e3 Ab5:e3 G5:s Eb5:s C#5:s B4:s Bb4:e r:e",
    "@f C#5:e D5:e F5:e Ab5:e B5:q3 A5:q3 F#5:q3",
    "@mp G4:q. Ab4:e D5:q C#5:e Bb4:e",
    "@ff D5:s F5:s Ab5:s B5:s C6:e Ab5:e F#5:s Eb5:s D5:s C#5:s D5:q"
]);

ScorePart p3Piano(pianoDev, 4);
p3Piano.setGate(0.72).addVoiceBars([
    "@f D3+F#3+A3:q r:q Ab3+C4+Eb4:q r:e D3+Eb3+Ab3:e",
    "@ff D2+Ab2:e r:e Eb2+A2:e r:e D3+G3+C#4:q. r:e",
    "@mp C3+Db3+F#3:h~ @mp ~:e r:e D3+Ab3+E4:q",
    "@ff D3+F#3+Ab3:e r:e G2+C#3+F3:e r:e Ab2+D3+G3:q D3+A3+Eb4:q"
]);

ScorePart p3Bass(bassDev, 4);
p3Bass.setGate(0.8).addVoiceBars([
    "@f D2:q r:e D2:e Ab1:q G1:q",
    "@ff D2:e Eb2:e F2:e Ab2:e G2:q3 F#2:q3 C2:q3",
    "@mf D2:h Ab1:q. A1:e",
    "@ff D2:e D3:e Ab2:e D2:e Eb2:e A2:e D2:q"
]);

ScorePart p3Strings(stringsDev, 4);
p3Strings.setGate(0.95).addVoiceBars([
    "@mf r:h D4+Eb4+Ab4:h",
    "@f F#4+G4+C#5:q r:q C4+Db4+G4:h",
    "@mp D4+G#4+B4:h. r:q",
    "@f Eb4+A4+D5:h D4+F#4+Ab4+C5:h"
]);

mkAlea(malletsDev, octaScale, 16, 4,
       [1.0, 0.8, 0.9, 0.7, 1.0, 0.6, 0.8, 0.9, 1.0, 0.7, 0.85, 0.65, 0.95, 0.75, 0.85, 0.9],
       [0.45], [90, 66, 82, 72], 0.1, [0, 1, 0, 1]) @=> AleatoricMelody p3Mallets;

Fragment fWarpGate("III. Warp Gate (Step Jumps)", 1,
                   [p3Brass, p3Winds, p3Piano, p3Bass, p3Strings, p3Mallets]);
TempoMap tm3;
tm3.atBar(1, 108.0);
tm3.atBar(2, 144.0);
tm3.atBar(3, 72.0);
tm3.atBar(4, 162.0);
fWarpGate.setTempoMap(tm3);

// ------------------------------------------------------------
// IV. Rubber Pendulum (6 bars) -- Swell down to 36 BPM fermata, snap to 156
//
// Techniques:
//   • Harmony: Driven by pendulumChart (6-bar tritone/minor-3rd root cycle
//     with MAJ7#11, 7b9, m11, dim7, and 7#9). Synthi V improvises in Lydian
//     Dominant with sweetenB3Prob=0.0 (no blues inflection) and tritone
//     double-stops (doubleStopInterval = -6).
//   • Rhythm & Orchestration: Live ImprovPart soloist over a ChordChart-driven
//     walking ARP 2600 bass (BassPart.WALKING), while mallets and woodwinds
//     interlock in hocketed 12-step open-spread/shell arpeggios and prepared
//     piano adds sparse 8-step comping punches.
//   • Tempo Choreography: Starts brisk (126 BPM), melts down via an 8-beat
//     EASE_IN_OUT ritardando to 64 BPM, suspends in a 2-beat 36 BPM fermata
//     at beat 12 (bar 4 downbeat), snaps back to 128 BPM, and surges to 156 BPM
//     with EASE_IN -- stretching the live soloist's phrasing like elastic.
// ------------------------------------------------------------
mkAvantProfile(0, [0.85, 0.25, 0.65, 0.72, 0.18, 0.75, 0.8, 0.2, 0.6, 0.7, 0.22, 0.65], 1.1, 3.8)
    @=> ImprovProfile pendProf;
mkImprov(synthiDev, pendulumChart, lydDomScale, pendProf, 12, 6, 1, 98, noMask) @=> ImprovPart p4Synthi;

BassPart p4Bass(bassDev, pendulumChart, 12, 6, BassPart.WALKING());
98 => p4Bass.baseVel;

pendulumChart.buildChords(0, ChordChart.VOICING_OPEN_SPREAD()) @=> Chord pendMid[];
pendulumChart.buildChords(1, ChordChart.VOICING_OPEN_SHELL())  @=> Chord pendHi[];

mkArp(malletsDev, pendMid, [0, 2, 4, 1, 3, 2, 0, 4], 12, 6,
      [1.0, 0.0, 0.75, 0.0, 0.0, 0.85, 0.0, 0.7, 0.0, 0.9, 0.0, 0.0],
      [0.55, 0.7], [88, 64, 78, 70], 0.15) @=> ChordProgression p4Mallets;

mkArp(windsDev, pendHi, [4, 2, 0, 3, 1, 4], 12, 6,
      [0.0, 0.8, 0.0, 0.7, 0.85, 0.0, 0.75, 0.0, 0.8, 0.0, 0.65, 0.9],
      [0.45, 0.6], [82, 60, 74], 0.18) @=> ChordProgression p4Winds;

mkArp(pianoDev, pendMid, [0, 3, 1, 4, 2], 8, 6,
      [1.0, 0.0, 0.0, 0.8, 0.0, 0.65, 0.0, 0.75],
      [0.9, 1.4], [90, 66, 78], 0.12) @=> ChordProgression p4Piano;

Fragment fPendulum("IV. Rubber Pendulum", 1, [p4Synthi, p4Bass, p4Mallets, p4Winds, p4Piano]);
TempoMap tm4;
tm4.atBar(1, 126.0);
tm4.rampFromToBeats(4.0, 8.0, 126.0, 64.0, TempoCurve.EASE_IN_OUT());
tm4.fermata(12.0, 36.0, 2.0, 128.0);
tm4.rampFromToBeats(16.0, 8.0, 128.0, 156.0, TempoCurve.EASE_IN());
fPendulum.setTempoMap(tm4);

// ------------------------------------------------------------
// V. Nancarrow Escalator (6 bars) -- Exponential ramp 84 -> 208 BPM
//
// Techniques:
//   • Harmony: Serial 12-tone expanding wedge row (wedgeRow in piano,
//     wedgeRowHi an octave above in mallets) colliding with quartal Buchla
//     arps, octatonic woodwinds, tritone bass, and polychord/cluster brass.
//   • Rhythm & Orchestration: Inspired by Conlon Nancarrow's player-piano
//     acceleration canons. Piano steps through the 12-note row at npm=16 with
//     a 7-step probability cycle; mallets run at npm=12 with a 5-step cycle
//     (coprime lengths ensure continuous phase drift). Staggered barMask
//     entries build density over time: bass bar 2, Buchla (npm=10 quintuplets!)
//     & winds bar 3, and brass polychord stabs bar 4.
//   • Tempo Choreography: Relentless 24-beat EXPONENTIAL acceleration from
//     84 to 208 BPM turns the contrapuntal canon into a runaway mechanism.
// ------------------------------------------------------------
mkSeq(pianoDev, wedgeRow, 16, 6,
      [1.0, 0.8, 0.0, 0.9, 0.75, 1.0, 0.0], // 7-step cycle against 12-note row!
      [0.45, 0.35], [96, 68, 84, 72, 92, 64], noMask) @=> SequentialMelody p5Piano;

mkSeq(malletsDev, wedgeRowHi, 12, 6,
      [1.0, 0.0, 0.85, 0.95, 0.7], // 5-step cycle against 12-note row -> 16:12 phase canon!
      [0.5, 0.4], [94, 70, 86, 76], noMask) @=> SequentialMelody p5Mallets;

mkSeq(buchlaDev, quartalScale, 10, 6,
      [1.0, 0.75, 0.9, 0.0, 0.85],
      [0.48, 0.38], [88, 66, 80, 74], [0, 0, 1, 1, 1, 1]) @=> SequentialMelody p5Buchla;

mkAlea(windsDev, octaScale, 8, 6,
       [1.0, 0.65, 0.85, 0.7, 0.95, 0.5, 0.8, 0.9],
       [0.42], [86, 68, 80], 0.12, [0, 0, 1, 1, 1, 1]) @=> AleatoricMelody p5Winds;

mkBlock(brassDev,
        [clusterA, petrushkaA, clusterB, petrushkaB, clusterC, quartalA,
         clusterA, petrushkaA, clusterB, petrushkaB, clusterC, quartalB,
         clusterA, petrushkaA, clusterB, petrushkaB, clusterC, quartalA,
         clusterA, petrushkaA, clusterB, petrushkaB, clusterC, quartalB],
        [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        4, 6, [92, 74, 86, 78, 70]) @=> ChordProgression p5Brass;
[0, 0, 0, 1, 1, 1] @=> p5Brass.barMask;

mkSeq(bassDev, tritoneBass, 8, 6,
      [1.0, 0.0, 0.9, 0.75, 1.0, 0.8, 0.95, 0.7],
      [0.65, 0.5], [102, 78, 92, 84], [0, 1, 1, 1, 1, 1]) @=> SequentialMelody p5Bass;

Fragment fNancarrow("V. Nancarrow Escalator", 1,
                    [p5Piano, p5Mallets, p5Buchla, p5Winds, p5Brass, p5Bass]);
TempoMap tm5;
tm5.rampFromToBeats(0.0, 24.0, 84.0, 208.0, TempoCurve.EXPONENTIAL());
fNancarrow.setTempoMap(tm5);

// ------------------------------------------------------------
// VI. Tachyon Sprint (4 bars) -- Blistering 196 BPM -> brake to 132 BPM
//
// Techniques:
//   • Harmony: Built directly on the alternating Petrushka bitonal polychords
//     (D major + Ab major) in mallets & winds, layered with Lydian Dominant
//     (Synthi V), octatonic (Buchla), and whole-tone (strings) aleatoric runs.
//   • Rhythm & Orchestration: Tight 8-step hocketed interleaving between
//     mallets ([1,0,1,0,0,1,0,1]) and winds ([0,1,0,1,1,0,1,0]) over a driving
//     tritone bass ostinato. Synthi V and Buchla trade bars via complementary
//     barMasks ([1,0,1,1] vs [0,1,0,1]); brass punctuates only bars 1 & 4.
//   • Tempo Choreography: Launches abruptly at a manic 196 BPM plateau, then
//     slams an EASE_OUT brake across the final 4 beats (196 -> 132 BPM).
// ------------------------------------------------------------
mkSeq(bassDev, tritoneBass, 8, 4,
      [1.0, 0.9, 1.0, 0.85, 1.0, 0.9, 0.95, 0.85],
      [0.58, 0.48], [104, 80, 96, 86], noMask) @=> SequentialMelody p6Bass;

mkArp(malletsDev, [petrushkaA, petrushkaB], [0, 3, 1, 4, 2, 5], 8, 4,
      [1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0],
      [0.55], [98, 76, 90, 80], 0.08) @=> ChordProgression p6Mallets;

mkArp(windsDev, [petrushkaA, petrushkaB], [5, 2, 4, 1, 3, 0], 8, 4,
      [0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 0.0],
      [0.5], [94, 72, 88, 78], 0.08) @=> ChordProgression p6Winds;

mkAlea(synthiDev, lydDomScale, 8, 4,
       [1.0, 0.75, 0.9, 0.65, 1.0, 0.8, 0.85, 0.95],
       [0.65, 0.45], [96, 74, 88], 0.14, [1, 0, 1, 1]) @=> AleatoricMelody p6Synthi;

mkAlea(buchlaDev, octaScale, 6, 4,
       [1.0, 0.8, 0.95, 0.75, 0.9, 0.85],
       [0.55], [92, 70, 84], 0.14, [0, 1, 0, 1]) @=> AleatoricMelody p6Buchla;

mkAlea(stringsDev, wholeToneScale, 8, 4,
       [0.9, 0.6, 0.85, 0.55, 0.9, 0.65, 0.8, 0.75],
       [0.5], [76, 58, 70], 0.1, noMask) @=> AleatoricMelody p6Strings;

ScorePart p6Brass(brassDev, 4);
p6Brass.setGate(0.6).addVoiceBars([
    "@ff D4+F#4+Ab4:e r:e+q Ab3+C4+Eb4:e r:e+q",
    "@mp r:w",
    "@mp r:w",
    "@ff D4+Ab4+E5:q r:q F#4+C5+Bb4:e r:e D4+F#4+Ab4+C5:q"
]);

Fragment fHyperdrive("VI. Tachyon Sprint", 1,
                     [p6Bass, p6Mallets, p6Winds, p6Synthi, p6Buchla, p6Strings, p6Brass]);
TempoMap tm6;
tm6.atBar(1, 196.0);
tm6.rampFromToBeats(12.0, 4.0, 196.0, 132.0, TempoCurve.EASE_OUT());
fHyperdrive.setTempoMap(tm6);

// ------------------------------------------------------------
// VII. Event Horizon (Time Freeze) (4 bars) -- Glacial 96 -> 32 -> 36 BPM
//
// Techniques:
//   • Harmony: Pure suspended color -- Scriabin Mystic and whole-tone chords
//     in Synclavier, tight Ligeti-style cluster swells in strings (e.g.,
//     D4+Eb4+G#4 tied across the barline), and wide tritone/minor-9th sighs
//     in Synthi V above a subterranean D2–Ab1–E2–D2 bass pedal.
//   • Rhythm & Orchestration: All-ScorePart chamber texture with overlapping
//     legato gates (0.96–1.08) and extreme rhythmic sparseness (whole notes,
//     tied halves, and single-note prepared piano bell pings) to spotlight
//     timbre and decay as musical time dilates.
//   • Tempo Choreography: EASE_OUT deceleration pulls time down from 96 to
//     40 BPM across bars 1–2, freezes into a 2-beat 32 BPM fermata at beat 10,
//     steps briefly to 44 BPM, and drifts gently down to 36 BPM (EASE_IN).
// ------------------------------------------------------------
ScorePart p7Synclav(synclavierDev, 4);
p7Synclav.setGate(1.05).addVoiceBars([
    "@mp D4+G#4+C5+F#5+B5+E6:w",
    "@p Ab3+D4+F#4+C5+E5:h~ @pp ~:h",
    "@mp E4+G#4+C5+D5+F#5:w",
    "@p D4+G#4+C#5+F#5:w"
]);

ScorePart p7Strings(stringsDev, 4);
p7Strings.setGate(1.08).addVoiceBars([
    "@p D4+Eb4+G#4:w~",
    "@pp ~:h C#4+D4+G4:h",
    "@mp F4+F#4+B4:w",
    "@pp D4+E4+F#4+A4:w"
]);

ScorePart p7Synthi(synthiDev, 4);
p7Synthi.setGate(0.96).addVoiceBars([
    "@mp r:q D5:h Ab4:q",
    "@p G#4:h. C#5:q",
    "@mp F#5:h B4:q. D5:e",
    "@pp Eb5:h D5:h"
]);

ScorePart p7Piano(pianoDev, 4);
p7Piano.setGate(1.0).addVoiceBars([
    "@mp D3:q r:h+q",
    "@p r:h Ab2:q r:q",
    "@mp r:q E3:q r:h",
    "@p D2+A2:h r:h"
]);

ScorePart p7Bass(bassDev, 4);
p7Bass.setGate(1.05).addVoiceBars([
    "@mp D2:w",
    "@p Ab1:w",
    "@mp E2:w",
    "@p D2:w"
]);

Fragment fTimeFreeze("VII. Event Horizon (Time Freeze)", 1,
                     [p7Synclav, p7Strings, p7Synthi, p7Piano, p7Bass]);
TempoMap tm7;
tm7.rampFromToBeats(0.0, 8.0, 96.0, 40.0, TempoCurve.EASE_OUT());
tm7.fermata(10.0, 32.0, 2.0, 44.0);
tm7.rampFromToBeats(12.0, 4.0, 44.0, 36.0, TempoCurve.EASE_IN());
fTimeFreeze.setTempoMap(tm7);

// ------------------------------------------------------------
// VIII. Zappa Hocket Machine (4 bars) -- Staircase jumps every 2 beats
//
// Techniques:
//   • Harmony: Angular chromatic/octatonic intervals and pungent tritone
//     dyads/triads (e.g., C#4+G4, F4+B4, D3+Ab3, Eb4+A4+C#5) punctuated by
//     rubbery tritone-leaping bass lines.
//   • Rhythm & Orchestration: A classic 4-way ScorePart hocket (Klangfarbenmelodie
//     meets Frank Zappa's chamber writing): a single jagged line is passed
//     note-by-note between mallets, piano, winds, and Buchla using 16ths (s),
//     8ths (e), and 8th-note triplets (e3), with brass interjecting sharp
//     offbeat sforzando stabs on the rhythmic gaps.
//   • Tempo Choreography: Rapid staircase STEP jumps every 2 beats
//     (120 | 150 | 100 | 160 | 90 | 140 | 110 | 170 BPM) turn the locked
//     hocket into a kinetic Rube Goldberg clockwork machine.
// ------------------------------------------------------------
ScorePart p8Mallets(malletsDev, 4);
p8Mallets.setGate(0.68).addVoiceBars([
    "@f D5:s r:s+e Eb5:s r:s+e G#5:s r:s+e C5:e3 r:e3+e3",
    "@f F#5:e r:e+q B4:s r:s+e D5:e r:e",
    "@ff A5:s r:s Eb5:s r:s r:q C#5:e3 r:e3+e3 Bb4:s r:s+e",
    "@f D5:e r:e r:q F#5:s r:s+e D6:q"
]);

ScorePart p8Piano(pianoDev, 4);
p8Piano.setGate(0.65).addVoiceBars([
    "@f r:s F#4:s r:e r:s B4:s r:e r:s D5:s r:e r:e3 A4:e3 r:e3",
    "@f r:e C#4+G4:e r:q r:s F4+B4:s r:e r:e Eb4+A4:e",
    "@ff r:s C4:s r:s G4:s r:q r:e3 D5:e3 r:e3 r:s E4:s r:e",
    "@f r:e D3+Ab3:e r:q r:s A4:s r:e r:q"
]);

ScorePart p8Winds(windsDev, 4);
p8Winds.setGate(0.55).addVoiceBars([
    "@f r:e C#5:e r:e F5:e r:e Bb4:e r:e3+e3 G#5:e3",
    "@f r:q D5:s F5:s Ab5:e r:q G5:e C6:e",
    "@ff r:q Eb5:s F#5:s A5:s C6:s r:q r:e F5:e",
    "@f r:q B4:e3 D5:e3 F#5:e3 Ab5:e r:e r:q"
]);

ScorePart p8Buchla(buchlaDev, 4);
p8Buchla.setGate(0.6).addVoiceBars([
    "@f r:h+q+q",
    "@f r:q+e E5:e r:h",
    "@ff r:h D6:e r:e r:q",
    "@f r:q r:e C#5:e r:e Eb5:e r:q"
]);

ScorePart p8Brass(brassDev, 4);
p8Brass.setGate(0.65).addVoiceBars([
    "@ff r:q D4+Ab4:e r:e r:h",
    "@ff r:h+e Eb4+A4+C#5:e r:q",
    "@ff r:q+e F4+B4:e r:q D4+G#4:q",
    "@ff r:h r:e Ab4+D5+G5:e D4+F#4+Ab4+C#5:q"
]);

ScorePart p8Bass(bassDev, 4);
p8Bass.setGate(0.75).addVoiceBars([
    "@f D2:e r:e Ab1:e r:e Eb2:q A1:q",
    "@f D2:q r:e C#2:e G1:q r:e F#1:e",
    "@ff Ab1:e D2:e r:e E2:e Bb1:q C#2:q",
    "@ff D2:e r:e Ab1:e r:e D2:e Eb2:e D2:q"
]);

Fragment fHocket("VIII. Zappa Hocket Machine", 1,
                 [p8Mallets, p8Piano, p8Winds, p8Buchla, p8Brass, p8Bass]);
TempoMap tm8;
tm8.atBeat(0.0, 120.0);
tm8.atBeat(2.0, 150.0);
tm8.atBeat(4.0, 100.0);
tm8.atBeat(6.0, 160.0);
tm8.atBeat(8.0, 90.0);
tm8.atBeat(10.0, 140.0);
tm8.atBeat(12.0, 110.0);
tm8.atBeat(14.0, 170.0);
fHocket.setTempoMap(tm8);

// ------------------------------------------------------------
// IX. Radiophonic Vortex (6 bars) -- Sawtooth spiral waves + 15-step Buchla
//
// Techniques:
//   • Harmony: Powered by vortexChart (whole-tone-leaning root spiral with
//     7#9, m7b5, MAJ7#11, 7b9, dim7, and sus2). Synclavier holds open-shell
//     sustained pads while Synthi V pays homage to the BBC Radiophonic
//     Workshop with a lyrical/sustained octatonic ImprovPart solo.
//   • Rhythm & Orchestration: Buchla spins an asymmetrical 15-step arpeggio
//     (npm=15, grouped roughly 3+3+2+3+2+2) against the 12-step octatonic
//     soloist and a riffing ARP 2600 bass (BassPart.RIFF with custom tritone/
//     diminished riffIntervals). Strings drift in on bars 2, 4, 5, and 6.
//   • Tempo Choreography: Sawtooth spiral waves -- drops 136 -> 80 (LINEAR),
//     snaps up to 148 and plunges to 76 (EASE_IN), then slingshots back up
//     from 76 to 164 BPM (EXPONENTIAL) like a dizzying time-vortex descent.
// ------------------------------------------------------------
mkAvantProfile(1, [0.88, 0.22, 0.55, 0.65, 0.25, 0.58, 0.85, 0.18, 0.6, 0.5, 0.2, 0.55], 1.5, 4.4)
    @=> ImprovProfile radProf;
mkImprov(synthiDev, vortexChart, octaScale, radProf, 12, 6, 1, 96, noMask) @=> ImprovPart p9Synthi;

vortexChart.buildChords(1, ChordChart.VOICING_OPEN_SPREAD()) @=> Chord vortHi[];
vortexChart.buildChords(0, ChordChart.VOICING_OPEN_SHELL())  @=> Chord vortMid[];

mkArp(buchlaDev, vortHi, [0, 3, 1, 4, 2, 0, 4, 1], 15, 6,
      [1.0, 0.0, 0.8, 1.0, 0.0, 0.75, 1.0, 0.0, 1.0, 0.0, 0.85, 1.0, 0.0, 0.9, 0.0],
      [0.48, 0.38], [90, 62, 78, 84, 58], 0.16) @=> ChordProgression p9Buchla;

mkBlock(synclavierDev, vortMid, [0, 0, 0, 0, 0, 0], 1, 6, [68, 60, 56, 52, 48]) @=> ChordProgression p9Synclav;

BassPart p9Bass(bassDev, vortexChart, 12, 6, BassPart.RIFF());
[0, 6, 3, 7, 10, 6, 1, 0] @=> p9Bass.riffIntervals;
98 => p9Bass.baseVel;

mkAlea(stringsDev, wholeToneScale, 6, 6,
       [0.0, 0.75, 0.0, 0.6, 0.85, 0.0],
       [1.5, 2.0], [74, 56, 68], 0.15, [0, 1, 0, 1, 1, 1]) @=> AleatoricMelody p9Strings;

Fragment fRadiophonic("IX. Radiophonic Vortex", 1,
                      [p9Synthi, p9Buchla, p9Synclav, p9Bass, p9Strings]);
TempoMap tm9;
tm9.rampFromToBeats(0.0, 8.0, 136.0, 80.0, TempoCurve.LINEAR());
tm9.rampFromToBeats(8.0, 8.0, 148.0, 76.0, TempoCurve.EASE_IN());
tm9.rampFromToBeats(16.0, 8.0, 76.0, 164.0, TempoCurve.EXPONENTIAL());
fRadiophonic.setTempoMap(tm9);

// ------------------------------------------------------------
// X. Asymmetric Brass Fanfare (4 bars) -- Symphonic rubato arch 76 -> 132 -> 72
//
// Techniques:
//   • Harmony: Heroic modernist quartal stacks (D+G+C, F+Bb+Eb, Ab+Db+Gb)
//     and Varèse-inspired polychordal brass/piano slabs over heavy low bass
//     pedal drops (D–Ab–Eb–A–G–F–D).
//   • Rhythm & Orchestration: Scored brass fanfare mixing dotted quarters
//     (q.) and broad quarter-note triplets (q3) answered by contrapuntal
//     woodwind chattering in e3 triplets and 16ths. Underneath, low-velocity
//     aleatoric strings and mallets (entering bar 2) add a shimmering
//     octatonic 16th-note halo without obscuring the brass attacks.
//   • Tempo Choreography: Symphonic rubato arch -- two mirrored 8-beat
//     EASE_IN_OUT ramps swell from 76 to 132 BPM at the midpoint and settle
//     solemnly back down to 72 BPM.
// ------------------------------------------------------------
ScorePart p10Brass(brassDev, 4);
p10Brass.setGate(0.86).addVoiceBars([
    "@f D4+G4+C5:q. F4+Bb4+Eb5:e Ab4+Db5+Gb5:h",
    "@ff D4+A4+Eb5:q3 F#4+C5+E5:q3 Ab4+D5+G5:q3 B4+E5+A5:h",
    "@mf C4+F#4+B4:q. Db4+G4+C5:e @f D4+Ab4+C#5:h",
    "@ff D4+F#4+Ab4+E5:q. r:e D3+G#3+D4+F#4:h"
]);

ScorePart p10Winds(windsDev, 4);
p10Winds.setGate(0.6).addVoiceBars([
    "@mf r:q D5:e3 F#5:e3 A5:e3 Ab5:s F5:s D5:s B4:s C5:q",
    "@f r:e D5:e F5:e Ab5:e B5:e3 A5:e3 F#5:e3 D5:q",
    "@mf Eb5:s D5:s C#5:s B4:s Bb4:e Ab4:e G4:q. r:e",
    "@f D5:e3 F#5:e3 Ab5:e3 C6:e3 Bb5:e3 G5:e3 D5:h"
]);

ScorePart p10Piano(pianoDev, 4);
p10Piano.setGate(0.8).addVoiceBars([
    "@f D2+Eb2+Ab2:h r:q G2+C#3+F3:q",
    "@ff D2+Ab2:q r:q Eb2+A2+D3:h",
    "@mp F2+Gb2+C3:h @f Ab2+D3+G3:h",
    "@ff D2+A2+Eb3:q r:q D2+Ab2+D3:h"
]);

ScorePart p10Bass(bassDev, 4);
p10Bass.setGate(0.9).addVoiceBars([
    "@f D2:h Ab1:h",
    "@ff Eb2:q. A1:e G1:h",
    "@f F1:h Ab1:q A1:q",
    "@ff D2:q. Ab1:e D2:h"
]);

mkAlea(malletsDev, octaScale, 16, 4,
       [1.0, 0.7, 0.9, 0.6, 0.85, 0.5, 0.9, 0.75, 1.0, 0.65, 0.8, 0.55, 0.95, 0.7, 0.85, 0.6],
       [0.45], [88, 64, 78], 0.1, [0, 1, 1, 1]) @=> AleatoricMelody p10Mallets;

mkAlea(stringsDev, octaScale, 16, 4,
       [0.7, 0.45, 0.65, 0.4, 0.75, 0.5, 0.6, 0.35],
       [0.5], [64, 48, 58], 0.12, noMask) @=> AleatoricMelody p10Strings;

Fragment fPolySwing("X. Asymmetric Brass Fanfare", 1,
                    [p10Brass, p10Winds, p10Piano, p10Bass, p10Mallets, p10Strings]);
TempoMap tm10;
tm10.rampFromToBeats(0.0, 8.0, 76.0, 132.0, TempoCurve.EASE_IN_OUT());
tm10.rampFromToBeats(8.0, 8.0, 132.0, 72.0, TempoCurve.EASE_IN_OUT());
fPolySwing.setTempoMap(tm10);

// ------------------------------------------------------------
// XI. Chromatic Wedge Canon (6 bars) -- Mirror palindrome tempo 66 -> 165 -> 66
//
// Techniques:
//   • Harmony: Strict 12-tone expanding wedge row (wedgeRow & wedgeRowHi)
//     played simultaneously across five registers over a palindromic slow
//     whole-note bass wedge (D2 -> Eb2 -> C2 -> E2 -> Bb1 -> D2).
//   • Rhythm & Orchestration: Multi-speed mensuration canon with symmetrical
//     arch orchestration mirroring the tempo curve:
//       - Bars 1–6: Mallets (npm=6)   [always on, outer frame]
//       - Bars 2–5: Synclavier (npm=8), Winds (npm=10), Strings (npm=4)
//       - Bars 3–4: Buchla (npm=12)   [center peak density]
//     Simultaneous 4:6:8:10:12 speeds blossom outward and retract symmetrically.
//   • Tempo Choreography: Messiaen-inspired non-retrogradable mirror tempo --
//     10-beat EXPONENTIAL climb (66 -> 165), 4-beat peak plateau (165 BPM at
//     beats 10–14), and mirrored 10-beat EXPONENTIAL descent (165 -> 66 BPM).
// ------------------------------------------------------------
mkSeq(malletsDev, wedgeRow, 6, 6,
      [1.0, 0.9, 0.95, 0.85, 1.0, 0.9],
      [0.65, 0.55], [96, 74, 86, 78], [1, 1, 1, 1, 1, 1]) @=> SequentialMelody p11Mallets;

mkSeq(synclavierDev, wedgeRowHi, 8, 6,
      [1.0, 0.75, 0.9, 0.8, 1.0, 0.7, 0.85, 0.9],
      [0.62, 0.5], [84, 62, 76], [0, 1, 1, 1, 1, 0]) @=> SequentialMelody p11Synclav;

mkSeq(windsDev, wedgeRow, 10, 6,
      [1.0, 0.85, 0.75, 0.95, 0.8],
      [0.5], [86, 66, 78], [0, 1, 1, 1, 1, 0]) @=> SequentialMelody p11Winds;

mkSeq(buchlaDev, wedgeRowHi, 12, 6,
      [1.0, 0.9, 0.8, 1.0, 0.85, 0.75],
      [0.48], [90, 68, 82], [0, 0, 1, 1, 0, 0]) @=> SequentialMelody p11Buchla;

mkSeq(stringsDev, wedgeRow, 4, 6,
      [1.0, 0.8, 1.0, 0.75],
      [1.3, 1.6], [76, 58, 70], [0, 1, 1, 1, 1, 0]) @=> SequentialMelody p11Strings;

ScorePart p11Bass(bassDev, 6);
p11Bass.setGate(0.95).addVoiceBars([
    "@mp D2:w",
    "@mf Eb2:w",
    "@f C2:w",
    "@f E2:w",
    "@mf Bb1:w",
    "@mp D2:w"
]);

Fragment fWedgeCanon("XI. Chromatic Wedge Canon", 1,
                     [p11Mallets, p11Synclav, p11Winds, p11Buchla, p11Strings, p11Bass]);
TempoMap tm11;
tm11.rampFromToBeats(0.0, 10.0, 66.0, 165.0, TempoCurve.EXPONENTIAL());
tm11.atBeat(10.0, 165.0);
tm11.rampFromToBeats(14.0, 10.0, 165.0, 66.0, TempoCurve.EXPONENTIAL());
fWedgeCanon.setTempoMap(tm11);

// ------------------------------------------------------------
// XII. Broken Metronome (4 bars) -- Stuttering pocket-watch tempo jumps
//
// Techniques:
//   • Harmony: Pointed dissonant dyads (tritones, minor 2nds, minor 9ths)
//     in piano paired with sparse chromatic octave/tritone stabs in bass
//     and brass, keeping harmony crisp so rhythm & tempo take center stage.
//   • Rhythm & Orchestration: Piano, mallets, and bass play tightly locked
//     jerky unison rhythms (ScorePart) so every sudden tempo hiccup snaps
//     with razor-tight precision. Buchla and Synthi V only fire during beats
//     3's 12-step probability window -- sneaking witty chirps and squeaks
//     right inside the slow "stumble" pockets!
//   • Tempo Choreography: Comic stuttering STEP jumps (152 -> 52 -> 176 ->
//     44 -> 184 -> 60 -> 144 BPM) simulating a malfunctioning pocket watch
//     that lurches between sluggish drag and frantic catch-up.
// ------------------------------------------------------------
ScorePart p12Piano(pianoDev, 4);
p12Piano.setGate(0.6).addVoiceBars([
    "@f D3+Ab3:e r:e D3+Eb3:e r:e G3+C#4:q r:e F#3+C4:e",
    "@ff D3+G3:e r:e Eb3+A3:q D2+Ab2:e r:e C#3+G3:q",
    "@f D3+F#3+Ab3:e r:e+e E3+Bb3:e r:q D3+Eb3+A3:q",
    "@ff D2+Ab2:q r:e D3+Ab3:e Eb3+A3:e r:e D3+F#3+C4:q"
]);

ScorePart p12Mallets(malletsDev, 4);
p12Mallets.setGate(0.52).addVoiceBars([
    "@f D5:e r:e Eb5:e r:e G#5:q r:e F#5:e",
    "@ff D5:e r:e A5:q D4:e r:e G5:q",
    "@f D5:e r:e+e Bb5:e r:q Eb5:q",
    "@ff D5:q r:e Ab5:e A5:e r:e D6:q"
]);

ScorePart p12Bass(bassDev, 4);
p12Bass.setGate(0.7).addVoiceBars([
    "@f D2:e r:e Ab1:e r:e G1:q r:e F#1:e",
    "@ff D2:e r:e Eb2:q D2:e r:e C#2:q",
    "@f D2:e r:e+e E2:e r:q Eb2:q",
    "@ff D2:q r:e Ab1:e A1:e r:e D2:q"
]);

ScorePart p12Brass(brassDev, 4);
p12Brass.setGate(0.62).addVoiceBars([
    "@ff r:h D4+G#4:e r:e+q",
    "@ff r:q+q Ab3+D4+F#4:q r:q",
    "@ff D4+Eb4+Ab4:q r:h+q",
    "@ff r:h r:e Eb4+A4:e D4+F#4+Ab4:q"
]);

mkAlea(buchlaDev, octaScale, 12, 4,
       [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.85, 0.9, 0.0, 0.0, 0.0],
       [0.4], [92, 68, 82], 0.15, noMask) @=> AleatoricMelody p12Buchla;

mkAlea(synthiDev, lydDomScale, 12, 4,
       [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.95, 0.0, 0.0, 0.0],
       [0.45], [88, 66, 80], 0.15, noMask) @=> AleatoricMelody p12Synthi;

Fragment fGlitch("XII. Broken Metronome", 1,
                 [p12Piano, p12Mallets, p12Bass, p12Brass, p12Buchla, p12Synthi]);
TempoMap tm12;
tm12.atBeat(0.0, 152.0);
tm12.atBeat(2.0, 52.0);
tm12.atBeat(3.0, 176.0);
tm12.atBeat(6.0, 44.0);
tm12.atBeat(8.0, 184.0);
tm12.atBeat(12.0, 60.0);
tm12.atBeat(14.0, 144.0);
fGlitch.setTempoMap(tm12);

// ------------------------------------------------------------
// XIII. Temporal Paradox (All Hands) (6 bars) -- All 9 Arturia synths!
//
// Techniques:
//   • Harmony: paradoxChart (D -> Ab -> F# -> C -> Eb -> A with MAJ7#11,
//     7#9, 7b9, and m11) unifying open-spread mid chords, open-shell high
//     chords, octatonic strings, and Lydian Dominant woodwinds/solo lines.
//   • Rhythm & Orchestration: Full 9-synth tutti climax combining:
//       - Complementary 16th-note interlocking arps (mallets on even-biased
//         steps, piano on odd-biased steps)
//       - Driving BassPart.RIFF (tritone/b9/10th riff intervals)
//       - Sustained brass polychord slabs + aleatoric spiccato strings
//       - Trading ImprovPart solos: Synthi V ([1,1,0,0,1,1], Lydian Dom.)
//         vs. Buchla ([0,0,1,1,1,1], Octatonic), joining forces in bars 5–6
//       - Synclavier bell cascades entering on bars 3, 5, and 6
//       - Asymmetrical 14-step staccato woodwinds (5+5+4 feel!)
//   • Tempo Choreography: Double-surge arc -- EXPONENTIAL launch 116 -> 172,
//     abrupt 2-beat mid-climax gravity freeze (48 BPM fermata at beat 8),
//     re-ignition to 196 BPM (LINEAR), and an EASE_IN brake to 120 BPM.
// ------------------------------------------------------------
paradoxChart.buildChords(0, ChordChart.VOICING_OPEN_SPREAD()) @=> Chord paraMid[];
paradoxChart.buildChords(1, ChordChart.VOICING_OPEN_SHELL())  @=> Chord paraHi[];

mkArp(malletsDev, paraMid, [0, 2, 4, 1, 3, 2, 4, 0], 16, 6,
      [1.0, 0.0, 0.9, 0.75, 1.0, 0.0, 0.85, 0.8, 1.0, 0.65, 0.9, 0.0, 1.0, 0.75, 0.85, 0.9],
      [0.45, 0.55], [96, 68, 86, 74], 0.1) @=> ChordProgression p13Mallets;

mkArp(pianoDev, paraMid, [4, 1, 3, 0, 2, 4], 16, 6,
      [0.0, 1.0, 0.0, 0.85, 0.0, 0.95, 0.0, 0.8, 0.0, 1.0, 0.0, 0.9, 0.0, 0.85, 0.0, 0.9],
      [0.48, 0.58], [94, 66, 82, 72], 0.1) @=> ChordProgression p13Piano;

BassPart p13Bass(bassDev, paradoxChart, 12, 6, BassPart.RIFF());
[0, 0, 6, 4, 10, 7, 3, 1] @=> p13Bass.riffIntervals;
104 => p13Bass.baseVel;

mkBlock(brassDev, paraMid, [0, 0, 0, 0, 0, 0], 1, 6, [90, 78, 84, 74, 70]) @=> ChordProgression p13Brass;

mkAlea(stringsDev, octaScale, 8, 6,
       [1.0, 0.5, 0.85, 0.45, 0.95, 0.55, 0.8, 0.6],
       [0.7, 1.1], [78, 60, 72], 0.1, noMask) @=> AleatoricMelody p13Strings;

mkAvantProfile(0, [0.9, 0.25, 0.75, 0.8, 0.2, 0.7, 0.85, 0.3, 0.65, 0.75, 0.25, 0.7], 0.9, 3.2)
    @=> ImprovProfile paraProfA;
mkAvantProfile(0, [0.85, 0.35, 0.7, 0.6, 0.3, 0.8, 0.9, 0.25, 0.72, 0.65, 0.3, 0.75], 0.85, 2.8)
    @=> ImprovProfile paraProfB;

mkImprov(synthiDev, paradoxChart, lydDomScale, paraProfA, 12, 6, 1, 102, [1, 1, 0, 0, 1, 1]) @=> ImprovPart p13Synthi;
mkImprov(buchlaDev, paradoxChart, octaScale,   paraProfB, 12, 6, 1, 96,  [0, 0, 1, 1, 1, 1]) @=> ImprovPart p13Buchla;

mkArp(synclavierDev, paraHi, [0, 4, 2, 3, 1], 12, 6,
      [1.0, 0.0, 0.7, 0.0, 0.85, 0.0, 1.0, 0.0, 0.65, 0.0, 0.9, 0.0],
      [0.8, 1.2], [84, 62, 76], 0.12) @=> ChordProgression p13Synclav;
[0, 0, 1, 0, 1, 1] @=> p13Synclav.barMask;

mkSeq(windsDev, lydDomScale, 14, 6,
      [1.0, 0.0, 0.85, 0.75, 0.0, 1.0, 0.0, 0.9, 0.7, 0.0, 1.0, 0.85, 0.0, 0.8],
      [0.45, 0.35], [88, 66, 80, 72], noMask) @=> SequentialMelody p13Winds;

Fragment fParadox("XIII. Temporal Paradox (All Hands)", 1,
                  [p13Mallets, p13Piano, p13Bass, p13Brass, p13Strings,
                   p13Synthi, p13Buchla, p13Synclav, p13Winds]);
TempoMap tm13;
tm13.rampFromToBeats(0.0, 8.0, 116.0, 172.0, TempoCurve.EXPONENTIAL());
tm13.fermata(8.0, 48.0, 2.0, 144.0);
tm13.rampFromToBeats(12.0, 8.0, 144.0, 196.0, TempoCurve.LINEAR());
tm13.rampFromToBeats(20.0, 4.0, 196.0, 120.0, TempoCurve.EASE_IN());
fParadox.setTempoMap(tm13);

// ------------------------------------------------------------
// XIV. Unwinding the Mainspring (5 bars) -- Final decel 124 -> 44 -> 34 BPM
//
// Techniques:
//   • Harmony: Gradually resolves dissonance into luminosity -- drifting
//     from tritone-laden D/Ab polychords (bars 1–2) through E and A quartal/
//     suspended harmonies (bars 3–4) to a glowing final D Lydian-Mystic
//     chord on bar 5 (D2 bass, D3+A3+E4 piano, F#4+G#4+C#5+E5 Synclavier,
//     A4+C#5+F#5 strings -- spelling D major 9 with #11).
//   • Rhythm & Orchestration: All-ScorePart subtractive fadeout where voices
//     retire layer by layer (brass & winds exit after bar 2, Buchla & Synthi
//     after bar 3, mallets slow to one final chime on bar 5 beat 1) while
//     core sustaining voices hold long 1.05–1.08 overlapping gates.
//   • Tempo Choreography: 16-beat EASE_IN deceleration winds the mainspring
//     down from 124 to 44 BPM, resting on a final 4-beat 34 BPM fermata bar
//     before releasing into Silence.
// ------------------------------------------------------------
ScorePart p14Brass(brassDev, 5);
p14Brass.setGate(0.88).addVoiceBars([
    "@f D4+Ab4+C#5:h Eb4+A4+D5:h",
    "@mp D4+G#4+C5:h r:h",
    "@p r:w",
    "@p r:w",
    "@p r:w"
]);

ScorePart p14Winds(windsDev, 5);
p14Winds.setGate(0.7).addVoiceBars([
    "@mf F#5:q D5:q C#5:q Ab4:q",
    "@mp B4:h r:h",
    "@p r:w",
    "@p r:w",
    "@p r:w"
]);

ScorePart p14Buchla(buchlaDev, 5);
p14Buchla.setGate(0.8).addVoiceBars([
    "@mf A5:e r:e Eb5:q r:q F#5:q",
    "@mp r:q D5:q r:h",
    "@p G#5:q r:h+q",
    "@pp r:w",
    "@pp r:w"
]);

ScorePart p14Synthi(synthiDev, 5);
p14Synthi.setGate(0.95).addVoiceBars([
    "@mf D5:h Ab4:q G4:q",
    "@mp F#4:h. r:q",
    "@p E5:h r:h",
    "@pp r:w",
    "@pp r:w"
]);

ScorePart p14Mallets(malletsDev, 5);
p14Mallets.setGate(0.75).addVoiceBars([
    "@mf D5:q F#5:q Ab5:q E5:q",
    "@mp D5:q r:q C#5:q r:q",
    "@p A4:h r:h",
    "@pp F#5:q r:h+q",
    "@p D5:q r:h+q"
]);

ScorePart p14Piano(pianoDev, 5);
p14Piano.setGate(1.05).addVoiceBars([
    "@mf D3+A3+Eb4:h r:h",
    "@mp Ab2+D3+F#3:h r:h",
    "@p E3+B3+F#4:h r:h",
    "@p A2+E3+B3:w",
    "@mp D3+A3+E4:w"
]);

ScorePart p14Synclav(synclavierDev, 5);
p14Synclav.setGate(1.08).addVoiceBars([
    "@mp D4+G#4+C#5+F#5:w",
    "@p Ab3+D4+G4+C5:w",
    "@p E4+A4+D5+G#5:w",
    "@p C#4+F#4+A4+E5:w",
    "@mp F#4+G#4+C#5+E5:w"
]);

ScorePart p14Strings(stringsDev, 5);
p14Strings.setGate(1.08).addVoiceBars([
    "@mp D4+Eb4+A4:w",
    "@p C#4+D4+G#4:w",
    "@p B3+E4+F#4:w",
    "@p A3+C#4+E4:w",
    "@mp A4+C#5+F#5:w"
]);

ScorePart p14Bass(bassDev, 5);
p14Bass.setGate(1.05).addVoiceBars([
    "@mf D2:w",
    "@mp Ab1:w",
    "@p E2:w",
    "@p A1:w",
    "@mp D2:w"
]);

Fragment fUnwind("XIV. Unwinding the Mainspring", 1,
                 [p14Brass, p14Winds, p14Buchla, p14Synthi, p14Mallets,
                  p14Piano, p14Synclav, p14Strings, p14Bass]);
TempoMap tm14;
tm14.rampFromToBeats(0.0, 16.0, 124.0, 44.0, TempoCurve.EASE_IN());
tm14.fermata(16.0, 34.0, 4.0, 34.0);
fUnwind.setTempoMap(tm14);

// ------------------------------------------------------------
// Silence (2 bars) -- resets baseline BPM before looping
//
// Techniques:
//   • RestPart inserts 2 silent bars to let long Synclavier/string/piano
//     tails decay cleanly; setTempo(BPM) explicitly resets MusicalClock back
//     to the 108 BPM baseline before re-entering I. Ticking Awakening.
// ------------------------------------------------------------
RestPart silPart(2);
Fragment fSilence("Silence", 1, [silPart]);
fSilence.setTempo(BPM);

// ------------------------------------------------------------
// Transition Graph (weighted random walk as in NothingDoing.ck)
//
//   • Every fragment links to 4–5 weighted neighbors using randomized weights
//     (Math.random2f), deliberately pairing contrasting harmonic worlds and
//     tempo behaviors (e.g., fast sprint -> glacial freeze, smooth ramp ->
//     step-jump hocket) so Random mode feels unpredictable and playful.
//   • tos[0] on every fragment traces the chronological Golden Mode tour
//     (I -> II -> ... -> XIV -> Silence -> I).
//   • fParadox weights fUnwind highest so random walks naturally arrive at a
//     satisfying unwinding finale, breathe through Silence, and begin again.
//   • The default sequence "Tempo Showcase" overrides this graph to play
//     I -> XIV in exact order; switch to "Random" in the dashboard anytime.
// ------------------------------------------------------------
fTicking.link([fChronoClock, fWarpGate, fPendulum, fRadiophonic],
              [Math.random2f(1.8, 3.2), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);

fChronoClock.link([fWarpGate, fNancarrow, fHocket, fTimeFreeze, fRadiophonic],
                  [Math.random2f(1.6, 3.0), Math.random2f(1.1, 2.3), Math.random2f(1.0, 2.2), Math.random2f(0.7, 1.5), Math.random2f(0.9, 1.9)]);

fWarpGate.link([fPendulum, fHyperdrive, fGlitch, fPolySwing, fWedgeCanon],
               [Math.random2f(1.5, 2.9), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.1), Math.random2f(0.9, 1.8), Math.random2f(0.8, 1.7)]);

fPendulum.link([fNancarrow, fTimeFreeze, fHocket, fWedgeCanon, fChronoClock],
               [Math.random2f(1.6, 3.0), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.9), Math.random2f(0.7, 1.5)]);

fNancarrow.link([fHyperdrive, fGlitch, fParadox, fTimeFreeze, fHocket],
                [Math.random2f(1.8, 3.2), Math.random2f(1.0, 2.1), Math.random2f(1.1, 2.2), Math.random2f(0.9, 2.0), Math.random2f(0.9, 1.8)]);

fHyperdrive.link([fTimeFreeze, fRadiophonic, fGlitch, fPolySwing, fParadox],
                 [Math.random2f(1.7, 3.1), Math.random2f(1.0, 2.2), Math.random2f(1.1, 2.2), Math.random2f(0.9, 1.8), Math.random2f(1.0, 2.0)]);

fTimeFreeze.link([fHocket, fWarpGate, fPolySwing, fWedgeCanon, fNancarrow],
                 [Math.random2f(1.7, 3.0), Math.random2f(1.1, 2.3), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.1), Math.random2f(0.9, 1.9)]);

fHocket.link([fRadiophonic, fGlitch, fHyperdrive, fChronoClock, fPolySwing],
             [Math.random2f(1.6, 3.0), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.1), Math.random2f(0.8, 1.7), Math.random2f(0.9, 1.9)]);

fRadiophonic.link([fPolySwing, fWedgeCanon, fTimeFreeze, fParadox, fPendulum],
                  [Math.random2f(1.6, 2.9), Math.random2f(1.1, 2.3), Math.random2f(0.9, 1.9), Math.random2f(1.0, 2.1), Math.random2f(0.8, 1.7)]);

fPolySwing.link([fWedgeCanon, fParadox, fHocket, fGlitch, fTimeFreeze],
                [Math.random2f(1.7, 3.0), Math.random2f(1.1, 2.3), Math.random2f(0.9, 1.9), Math.random2f(0.9, 1.9), Math.random2f(0.8, 1.6)]);

fWedgeCanon.link([fGlitch, fParadox, fNancarrow, fPendulum, fRadiophonic],
                 [Math.random2f(1.6, 2.9), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.1), Math.random2f(0.9, 1.8), Math.random2f(0.9, 1.9)]);

fGlitch.link([fParadox, fHyperdrive, fHocket, fTimeFreeze, fWarpGate],
             [Math.random2f(1.9, 3.3), Math.random2f(1.1, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.9), Math.random2f(0.8, 1.7)]);

fParadox.link([fUnwind, fNancarrow, fHocket, fGlitch, fTimeFreeze],
              [Math.random2f(2.2, 3.6), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.8), Math.random2f(0.8, 1.7), Math.random2f(0.7, 1.6)]);

fUnwind.linkTo(fSilence);
fSilence.linkTo(fTicking);

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
Song song("Timelords", BPM, root, fTicking, devices);
song.setTimeSignature("4:4");

song.play();
