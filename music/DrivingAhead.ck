@import "../framework/cadenza.ck"

// ============================================================
// DrivingAhead.ck -- Boogie-Woogie Jazz Septet in Bb ("Driving Ahead")
//
// Form & Architecture:
//   - 7-piece jazz septet in Bb (root = 58, 136 BPM baseline):
//       Upright Jazz Bass, SH-4d Jazz Drum Kit, Grand Piano Hamburg,
//       Jazz Guitar, Tenor Saxophone, Trumpet, and Vibraphone.
//   - Two chord-quality-aware boogie-woogie GridPart generators:
//       * JazzBoogieLH   (rolling 8-to-the-bar, walking octaves,
//                         shuffle dyads, jazz-boogie stride)
//       * JazzBoogieBass (swung 8-to-the-bar boogie upright bass)
//     Both honor chart.thirdAt/fifthAt/seventhAt/qualityAt so minor,
//     diminished, and half-diminished jazz changes never clash.
//   - Scored jazz Head melody (Trumpet lead, harmonized Tenor Sax,
//     call-and-response Vibraphone fills) and full-band Head
//     Recapitulation with octave-doubled Vibraphone shimmer.
//   - Full individual ImprovPart solos over Jazz-Blues & Bird-Blues
//     changes using tailored jazz scales, Trading Fours, Trading Twos,
//     randomized 4-bar Jazz Drum Breaks with stop-time horn stabs,
//     and an 8-bar Big-Band Coda with final-pass ritardando.
// ============================================================

136.0 => float BPM;
58    => int root;       // Bb3 -- classic jazz horn & boogie key

// ------------------------------------------------------------
// Devices (7-piece Jazz Septet -- order locked for .patch-sets/*.yaml)
// ------------------------------------------------------------
V3GrandPiano bassDev(1, "Upright Jazz Bass Random", 112);        // Slot 1: Upright bass
RolandSH4d   drumKit(10, "Drums", 74);                            // Slot 2: Ch 10 drum kit
V3GrandPiano pianoDev(2, "Grand Piano Hamburg", 92);              // Slot 3: Acoustic grand piano
V3GrandPiano guitarDev(3, "Git. Jazz 1", 84);                     // Slot 4: Archtop jazz guitar
V3GrandPiano saxDev(4, "Max Jazz Tenor velo. split 96", 96);      // Slot 5: Tenor saxophone
V3GrandPiano trumpetDev(5, "Trumpet velo. split 48 - 96", 94);    // Slot 6: Jazz trumpet
V3GrandPiano vibesDev(6, "Vibraphone Tremolo", 88);               // Slot 7: Vibraphone

// Stage panning for clear ensemble separation
bassDev.setPan(62);
pianoDev.setPan(46);
guitarDev.setPan(86);
saxDev.setPan(50);
trumpetDev.setPan(78);
vibesDev.setPan(34);

[bassDev, drumKit, pianoDev, guitarDev, saxDev, trumpetDev, vibesDev] @=> Patch @ devices[];

// ------------------------------------------------------------
// Local Chord-Quality-Aware Boogie-Woogie Generators
// ------------------------------------------------------------
class JazzBoogieLH extends GridPart
{
    fun static int ROLLING()         { return 0; }
    fun static int WALKING_OCTAVES() { return 1; }
    fun static int SHUFFLE_DYADS()   { return 2; }
    fun static int JAZZ_STRIDE()     { return 3; }

    ChordChart @ chart;
    int style;
    int stylePool[];
    int activeStyle;
    int octOffset;
    int maxRootOffset;
    int baseVel;
    int velJitter;
    int walkdownBar;
    int vTurnaroundBar;

    fun JazzBoogieLH(Patch p, ChordChart c, int numBars, int st, int vel)
    {
        initGrid(p, 12, numBars, 1);
        c @=> chart;
        st => style;
        st => activeStyle;
        int emptyPool[0];
        emptyPool @=> stylePool;
        -1 => octOffset;
        7 => maxRootOffset;
        vel => baseVel;
        4 => velJitter;
        -1 => walkdownBar;
        -1 => vTurnaroundBar;
    }

    fun JazzBoogieLH randomizeFrom(int pool[])
    {
        pool @=> stylePool;
        return this;
    }

    fun JazzBoogieLH enable12BarTurnaround()
    {
        10 => walkdownBar;
        11 => vTurnaroundBar;
        return this;
    }

    fun void onPlayStart(SongContext song)
    {
        if (stylePool != null && stylePool.cap() > 0) {
            stylePool[Math.random2(0, stylePool.cap() - 1)] => activeStyle;
        } else {
            style => activeStyle;
        }
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (chart == null) return;
        song.rootNote + octOffset * 12 => int lhBase;
        foldToRange(lhBase + chart.rootAt(bar), lhBase, lhBase + maxRootOffset) => int lhRoot;
        foldToRange(lhBase + chart.nextRootAt(bar), lhBase, lhBase + maxRootOffset) => int nextLhRoot;

        chart.thirdAt(bar) => int third;
        chart.fifthAt(bar) => int fifth;
        chart.seventhAt(bar) => int seventh;
        chart.qualityAt(bar) => int qual;
        ((qual == ChordChart.DIM7() || qual == ChordChart.MIN7B5()) ? fifth : 9) => int sixth;

        if (activeStyle == JAZZ_STRIDE()) {
            if (bar == walkdownBar) {
                if (step == 0 || step == 3 || step == 6 || step == 9) {
                    [12, 10, 9, 8] @=> int walkDown[];
                    playNote(lhRoot + walkDown[step / 3], baseVel - 4, stepDur * 2.3, remain, velJitter);
                    if (step == 0 || step == 6) {
                        playNote(lhRoot, baseVel - 10, stepDur * 2.3, remain, velJitter);
                    }
                }
                return;
            }
            if (bar == vTurnaroundBar) {
                if (step == 0 || step == 3 || step == 6 || step == 9) {
                    [0, third, fifth, seventh] @=> int vLine[];
                    playNote(lhRoot + vLine[step / 3], baseVel - 4, stepDur * 2.2, remain, velJitter);
                } else if (step == 11) {
                    playNote(nextLhRoot - 1, baseVel - 12, stepDur * 0.9, remain, velJitter);
                }
                return;
            }
            if (step == 0) {
                playNote(lhRoot, baseVel - 4, stepDur * 2.2, remain, velJitter);
                playNote(lhRoot + fifth, baseVel - 10, stepDur * 2.2, remain, velJitter);
            } else if (step == 3) {
                playNote(lhRoot + third, baseVel - 8, stepDur * 1.9, remain, velJitter);
                playNote(lhRoot + seventh, baseVel - 10, stepDur * 1.9, remain, velJitter);
            } else if (step == 6) {
                playNote(lhRoot, baseVel - 6, stepDur * 2.2, remain, velJitter);
                playNote(lhRoot + fifth, baseVel - 12, stepDur * 2.2, remain, velJitter);
            } else if (step == 9) {
                playNote(lhRoot + third, baseVel - 8, stepDur * 1.9, remain, velJitter);
                playNote(lhRoot + seventh, baseVel - 10, stepDur * 1.9, remain, velJitter);
            } else if (step == 11 && Math.random2f(0.0, 1.0) < 0.70) {
                playNote(nextLhRoot - 1, baseVel - 14, stepDur * 0.85, remain, velJitter);
            }
            return;
        }

        // Swung 8th-note boogie grid
        if (step % 3 == 1) return;
        (step / 3) * 2 + (step % 3 == 2 ? 1 : 0) => int bi;
        (step % 3 == 0) => int isDown;
        (isDown ? stepDur * 1.65 : stepDur * 0.85) => dur d;
        (isDown ? baseVel : baseVel - 10) => int v;

        if (bar == walkdownBar) {
            [12, 12, 10, 10, 9, 9, 8, 8] @=> int walkDown[];
            playNote(lhRoot + walkDown[bi], v, d, remain, velJitter);
            if (isDown) playNote(lhRoot, v - 6, d, remain, velJitter);
            return;
        }
        if (bar == vTurnaroundBar) {
            if (bi == 7) {
                playNote(nextLhRoot - 1, v - 4, d, remain, velJitter);
                return;
            }
            [0, 0, third, third, fifth, fifth, seventh, seventh] @=> int vWalk[];
            playNote(lhRoot + vWalk[bi], v, d, remain, velJitter);
            if (bi == 0) playNote(lhRoot + fifth, v - 8, d, remain, velJitter);
            return;
        }

        if (activeStyle == ROLLING()) {
            [0, third, fifth, sixth, seventh, sixth, fifth, third] @=> int roll[];
            playNote(lhRoot + roll[bi], v + 2, d, remain, velJitter);
            if (bi == 0) playNote(lhRoot + 12, v - 8, d, remain, velJitter);
        } else if (activeStyle == WALKING_OCTAVES()) {
            [0, 0, third, third, fifth, fifth, sixth, seventh] @=> int walk[];
            playNote(lhRoot + walk[bi], v + 2, d, remain, velJitter);
            if (bi == 0) playNote(lhRoot + 12, v - 10, d, remain, velJitter);
        } else {
            // SHUFFLE_DYADS
            [fifth, fifth, sixth, sixth, seventh, seventh, sixth, sixth] @=> int upper[];
            playNote(lhRoot, v, d, remain, velJitter);
            playNote(lhRoot + upper[bi], v - 4, d, remain, velJitter);
        }
    }
}

class JazzBoogieBass extends GridPart
{
    ChordChart @ chart;
    int walkingOctaves;
    int octOffset;
    int maxRootAboveBase;
    int baseVel;
    int velJitter;
    int walkdownBar;
    int vTurnaroundBar;

    fun JazzBoogieBass(Patch p, ChordChart c, int numBars, int octWalkMode, int vel)
    {
        initGrid(p, 12, numBars, 1);
        c @=> chart;
        octWalkMode => walkingOctaves;
        -2 => octOffset;
        10 => maxRootAboveBase;
        vel => baseVel;
        4 => velJitter;
        -1 => walkdownBar;
        -1 => vTurnaroundBar;
    }

    fun JazzBoogieBass enable12BarTurnaround()
    {
        10 => walkdownBar;
        11 => vTurnaroundBar;
        return this;
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (chart == null) return;
        song.rootNote + octOffset * 12 => int bassBase;
        bassBase + maxRootAboveBase => int bassCeil;
        foldToRange(bassBase + chart.rootAt(bar), bassBase, bassCeil) => int bassRoot;
        foldToRange(bassBase + chart.nextRootAt(bar), bassBase, bassCeil) => int nextBassRoot;

        chart.thirdAt(bar) => int third;
        chart.fifthAt(bar) => int fifth;
        chart.seventhAt(bar) => int seventh;
        chart.qualityAt(bar) => int qual;
        ((qual == ChordChart.DIM7() || qual == ChordChart.MIN7B5()) ? fifth : 9) => int sixth;

        if (bar == walkdownBar) {
            if (step == 0 || step == 3 || step == 6 || step == 9) {
                [12, 10, 9, 8] @=> int walkDown[];
                playNote(bassRoot + walkDown[step / 3], baseVel + 2, stepDur * 2.75, remain, velJitter);
            }
            return;
        }
        if (bar == vTurnaroundBar) {
            if (step == 0 || step == 3 || step == 6 || step == 9) {
                [0, third, fifth, seventh] @=> int vLine[];
                (step == 0 ? baseVel + 2 : baseVel - 6) => int vv;
                playNote(bassRoot + vLine[step / 3], vv, stepDur * 2.5, remain, velJitter);
            } else if (step == 11) {
                playNote(nextBassRoot - 1, baseVel - 16, stepDur * 0.9, remain, velJitter);
            }
            return;
        }

        if (step % 3 == 1) return;
        (step / 3) * 2 + (step % 3 == 2 ? 1 : 0) => int bi;
        (step % 3 == 0) => int isDown;
        (isDown ? stepDur * 1.85 : stepDur * 0.85) => dur d;
        (isDown ? baseVel + 2 : baseVel - 16) => int v;

        if (walkingOctaves) {
            [0, 0, third, third, fifth, fifth, sixth, seventh] @=> int octLine[];
            playNote(bassRoot + octLine[bi], v, d, remain, velJitter);
        } else {
            [0, third, fifth, sixth, seventh, sixth, fifth, third] @=> int rollLine[];
            playNote(bassRoot + rollLine[bi], v, d, remain, velJitter);
        }
    }
}

// ------------------------------------------------------------
// Chord Charts (relative to Bb = 0)
// ------------------------------------------------------------
ChordChart.DOM9()   => int D9;
ChordChart.DOM7B9() => int D7B9;
ChordChart.DOM7S9() => int D7S9;
ChordChart.MAJ9()   => int MAJ9;
ChordChart.MIN9()   => int M9;
ChordChart.DIM7()   => int DIM;
ChordChart.MIN7B5() => int M7B5;

// 4-bar boogie-jazz intro vamp: Bb9 | Eb9 | Bb9 | F7b9
ChordChart introChart(
    [0, 5, 0, 7],
    [D9, D9, D9, D7B9]
);

// 12-bar classic hard-bop jazz-blues:
//   Bb9 | Eb9 | Bb9 | Bb7#9 | Eb9 | Edim7 | Bb9 | G7b9 | Cm9 | F9 | Bb9 | F7b9
ChordChart jazzBluesChart(
    [0, 5, 0, 0,  5, 6, 0, 9,  2, 7, 0, 7],
    [D9, D9, D9, D7S9,  D9, DIM, D9, D7B9,  M9, D9, D9, D7B9]
);

// 12-bar chromatic bebop "Bird Blues":
//   Bbmaj9 | Am7b5 | D7b9 | Gm9 | Eb9 | Ab9 | Dm9 | G7b9 | Cm9 | F7#9 | Bb9 | F7b9
ChordChart birdBluesChart(
    [0, 11, 4, 9,  5, 10, 4, 9,  2, 7, 0, 7],
    [MAJ9, M7B5, D7B9, M9,  D9, D9, M9, D7B9,  M9, D7S9, D9, D7B9]
);

// 4-bar stop-time drum break chart: Bb9 | Eb9 | Cm9 | F7#9
ChordChart stopTimeChart(
    [0, 5, 2, 7],
    [D9, D9, M9, D7S9]
);

// 8-bar big-band coda: Cm9 | F9 | Dm9 | G7b9 | Cm9 | F7#9 | Bb9 | Bb9
ChordChart codaChart(
    [2, 7, 4, 9,  2, 7, 0, 0],
    [M9, D9, M9, D7B9,  M9, D7S9, D9, D9]
);

// ------------------------------------------------------------
// Jazz Scales (tailored to each instrument's natural tessitura)
// ------------------------------------------------------------
NoteCollection saxJazzBluesScale(
    [0, 2, 3, 4, 5, 6, 7, 9, 10, 12, 14, 15, 16, 17, 18, 19, 21, 22]
); // Bb3..Ab5: Hybrid Bb Jazz-Blues

NoteCollection tptBebopScale(
    [7, 9, 10, 11, 12, 14, 16, 17, 19, 21, 22, 23, 24, 26]
); // F4..D6: Bb Bebop Dominant

NoteCollection pianoBoogieScale(
    [7, 9, 10, 12, 14, 15, 16, 17, 18, 19, 21, 22, 24, 26, 27, 29]
); // F4..Eb6: RH Boogie-Blues above LH

NoteCollection vibesMixoScale(
    [5, 7, 9, 10, 12, 14, 16, 17, 18, 19, 21, 22, 24]
); // Eb4..Bb5: Mixolydian-Blues shimmer

NoteCollection guitarDorianBluesScale(
    [0, 2, 3, 5, 6, 7, 9, 10, 12, 14, 15, 17, 18, 19, 21, 22]
); // Bb3..Ab5: Soul-Jazz Dorian-Blues

NoteCollection bassSoloScale(
    [0, 2, 3, 4, 5, 7, 9, 10, 12, 14, 15, 16, 17, 19]
); // Bb2..F4 (with octOffset = -1): thumb-position jazz bass solo

// ------------------------------------------------------------
// Drum Builders (Boogie-Woogie Shuffle, Swing Ride, Breaks, Coda)
// ------------------------------------------------------------
DrumMachine.BassDrum()  => int BD;
DrumMachine.SnareDrum() => int SD;
DrumMachine.LowTom()    => int LT;
DrumMachine.HiTom()     => int HT;
DrumMachine.Clap()      => int CL;
DrumMachine.Cymbal()    => int CY;
DrumMachine.OpenHat()   => int OH;
DrumMachine.ClosedHat() => int CH;

fun DrumKitPart mkBoogieDrums(int numBars, int style)
{
    // style:
    //   0 = Boogie-Woogie Shuffle (Intro, Head)
    //   1 = Swinging Jazz-Boogie Ride (Sax, Trumpet, Vibes, Guitar solos)
    //   2 = All-Out Boogie Train (Boogie Piano, Trading, Recap)
    //   3 = Intimate Brush/Ride (Upright Bass solo)
    DrumKitPart dk(drumKit, 12, numBars);

    if (style == 3) {
        dk.addStepPattern(CY, [1.0, 0.0, 0.0, 1.0, 0.0, 0.85, 1.0, 0.0, 0.0, 1.0, 0.0, 0.85],
                              [58,  0,   0,   52,  0,   42,   58,  0,   0,   52,  0,   42]);
        dk.addStepPattern(CH, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 54);
        dk.addStepPattern(BD, [0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.85, 0.0, 0.0, 0.0, 0.0, 0.0], 52);
        return dk;
    }

    // Section crash on phrase starts
    dk.addStepPattern(CY, [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0],
                          (style == 2 ? 108 : (style == 1 ? 88 : 98))).setBars([0, 4, 8]);

    if (style == 0) {
        // Boogie-Woogie Shuffle
        dk.addStepPattern(CY, [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
                              [82,  0,   64,  86,  0,   66,  82,  0,   64,  86,  0,   66]);
        dk.addStepPattern(CH, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 78);
        dk.addStepPattern(BD, [1.0, 0.0, 0.65, 0.0, 0.0, 0.0, 1.0, 0.0, 0.65, 0.0, 0.0, 0.45],
                              [102, 0,   82,   0,   0,   0,   100, 0,   82,   0,   0,   78]);
        dk.addStepPattern(SD, [0.0, 0.0, 0.0, 1.0, 0.0, 0.30, 0.0, 0.0, 0.25, 1.0, 0.0, 0.0],
                              [0,   0,   0,   98,  0,   52,   0,   0,   50,   98,  0,   0]);
    } else if (style == 1) {
        // Swinging Jazz-Boogie Ride ("spang-a-lang")
        dk.addStepPattern(CY, [1.0, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0],
                              [80,  0,   0,   84,  0,   64,  80,  0,   0,   84,  0,   64]);
        dk.addStepPattern(CH, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 76);
        dk.addStepPattern(BD, [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.90, 0.0, 0.0, 0.0, 0.0, 0.30],
                              [78,  0,   0,   0,   0,   0,   74,   0,   0,   0,   0,   66]);
        dk.addStepPattern(SD, [0.0, 0.0, 0.22, 0.70, 0.0, 0.35, 0.0, 0.0, 0.30, 0.75, 0.0, 0.25],
                              [0,   0,   48,   74,   0,   52,   0,   0,   52,   76,   0,   48]);
    } else {
        // All-Out Boogie Train
        dk.addStepPattern(CY, [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
                              [94,  0,   74,  98,  0,   76,  94,  0,   74,  98,  0,   76]);
        dk.addStepPattern(CH, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 86);
        dk.addStepPattern(OH, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.65], 88).setBarModulo(4, 3);
        dk.addStepPattern(BD, [1.0, 0.0, 0.85, 0.0, 0.0, 0.0, 1.0, 0.0, 0.85, 0.0, 0.0, 0.55],
                              [110, 0,   88,   0,   0,   0,   108, 0,   88,   0,   0,   84]);
        dk.addStepPattern(SD, [0.0, 0.0, 0.0, 1.0, 0.0, 0.40, 0.0, 0.0, 0.35, 1.0, 0.0, 0.0],
                              [0,   0,   0,   108, 0,   58,   0,   0,   56,   108, 0,   0]);
        dk.addStepPattern(CL, [0.0, 0.0, 0.0, 0.45, 0.0, 0.0, 0.0, 0.0, 0.0, 0.45, 0.0, 0.0], 70);
    }

    // Triplet fills on bars 4, 8, 12 (0-based: 3, 7, 11)
    dk.setFillBars([3, 7, 11], 6);
    dk.addFillLane(new DrumLane(BD, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.5],
                                    [0,0,0,0, 0,0, 102, 0, 0, 0, 0, 96]));
    dk.addFillLane(new DrumLane(SD, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0, 0.5, 1.0, 0.0, 0.6, 0.0],
                                    [0,0,0,0, 0,0, 96,  72,  104, 0,   82,  0]));
    dk.addFillLane(new DrumLane(HT, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0],
                                    [0,0,0,0, 0,0, 0,   0,   98,  0,   104, 0]));
    dk.addFillLane(new DrumLane(LT, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0],
                                    [0,0,0,0, 0,0, 0,   0,   0,   102, 0,   110]));
    if (style == 2) {
        dk.addFillLane(new DrumLane(OH, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0], 92));
    }

    return dk;
}

fun DrumBreak mkBlakeyPressBreak()
{
    DrumBreak b;
    // Bar 0: horn-stab space then Blakey press-roll swell
    b.hit(0,0,CY,116);  b.hit(0,0,BD,118);  b.hit(0,6,CH,74);
    b.hit(0,10,SD,52);  b.hit(0,11,SD,58);  b.hit(0,12,SD,68);  b.hit(0,13,SD,74);
    b.hit(0,14,SD,84);  b.hit(0,16,HT,98);  b.hit(0,18,SD,114); b.hit(0,18,OH,90);
    b.hit(0,20,LT,106); b.hit(0,22,BD,112); b.hit(0,23,SD,92);
    // Bar 1: triplet ride & snare/tom dialogue
    b.hit(1,0,CY,108);  b.hit(1,0,BD,110);  b.hit(1,4,SD,54);   b.hit(1,6,CH,80);
    b.hit(1,6,SD,108);  b.hit(1,8,HT,100);  b.hit(1,10,LT,106); b.hit(1,12,BD,112);
    b.hit(1,14,SD,96);  b.hit(1,16,HT,104); b.hit(1,18,LT,112); b.hit(1,18,OH,92);
    b.hit(1,20,BD,114); b.hit(1,22,SD,112); b.hit(1,23,SD,78);
    // Bar 2: second horn-stab hit + syncopated rim/tom cascade
    b.hit(2,0,CY,118);  b.hit(2,0,BD,120);  b.hit(2,6,CH,78);   b.hit(2,8,SD,56);
    b.hit(2,10,SD,102); b.hit(2,12,HT,106); b.hit(2,13,HT,92);  b.hit(2,14,SD,110);
    b.hit(2,16,LT,112); b.hit(2,17,BD,110); b.hit(2,18,SD,116); b.hit(2,20,HT,110);
    b.hit(2,22,LT,116); b.hit(2,23,BD,114);
    // Bar 3: building press roll into head shout
    b.hit(3,0,SD,74);   b.hit(3,2,SD,78);   b.hit(3,4,SD,82);   b.hit(3,6,SD,90);
    b.hit(3,6,CH,82);   b.hit(3,8,SD,96);   b.hit(3,10,HT,104); b.hit(3,12,SD,108);
    b.hit(3,14,HT,112); b.hit(3,16,LT,116); b.hit(3,17,BD,116); b.hit(3,18,SD,120);
    b.hit(3,18,CL,84);  b.hit(3,20,LT,118); b.hit(3,22,BD,120); b.hit(3,22,OH,100);
    b.hit(3,23,SD,122);
    return b;
}

fun DrumBreak mkBoogieShuffleBreak()
{
    DrumBreak b;
    // Bar 0: Krupa/Rich floor-tom shuffle pulse
    b.hit(0,0,CY,118);  b.hit(0,0,BD,120);  b.hit(0,4,LT,96);   b.hit(0,6,SD,112);
    b.hit(0,6,CH,84);   b.hit(0,8,LT,92);   b.hit(0,10,HT,100); b.hit(0,12,LT,108);
    b.hit(0,12,BD,112); b.hit(0,16,HT,98);  b.hit(0,18,SD,116); b.hit(0,18,OH,92);
    b.hit(0,20,LT,108); b.hit(0,22,LT,112); b.hit(0,23,BD,106);
    // Bar 1: double-time snare shuffle flurry
    b.hit(1,0,SD,114);  b.hit(1,0,BD,116);  b.hit(1,2,SD,68);   b.hit(1,4,SD,72);
    b.hit(1,6,SD,116);  b.hit(1,6,CL,78);   b.hit(1,8,HT,104);  b.hit(1,10,HT,108);
    b.hit(1,12,SD,114); b.hit(1,14,LT,110); b.hit(1,16,BD,114); b.hit(1,18,SD,118);
    b.hit(1,18,CY,102); b.hit(1,20,HT,108); b.hit(1,22,LT,114); b.hit(1,23,SD,96);
    // Bar 2: horn hit + boogie kick-tom interplay
    b.hit(2,0,CY,120);  b.hit(2,0,BD,122);  b.hit(2,6,CH,84);   b.hit(2,8,BD,110);
    b.hit(2,10,HT,106); b.hit(2,12,LT,112); b.hit(2,14,BD,114); b.hit(2,16,SD,114);
    b.hit(2,18,HT,110); b.hit(2,19,SD,94);  b.hit(2,20,LT,114); b.hit(2,21,BD,116);
    b.hit(2,22,SD,118); b.hit(2,23,OH,96);
    // Bar 3: triumphant big-band setup fill
    b.hit(3,0,BD,116);  b.hit(3,0,CY,108);  b.hit(3,4,SD,62);   b.hit(3,6,SD,116);
    b.hit(3,6,CH,88);   b.hit(3,8,HT,104);  b.hit(3,10,LT,110); b.hit(3,12,SD,114);
    b.hit(3,13,SD,100); b.hit(3,14,HT,112); b.hit(3,15,HT,106); b.hit(3,16,LT,118);
    b.hit(3,17,BD,116); b.hit(3,18,SD,122); b.hit(3,18,CL,86);  b.hit(3,18,CY,114);
    b.hit(3,22,LT,116); b.hit(3,22,BD,118); b.hit(3,23,SD,122); b.hit(3,23,OH,104);
    return b;
}

fun DrumKitPart mkJazzDrumBreak()
{
    DrumKitPart dk(drumKit, 24, 4);
    dk.addBreak(mkBlakeyPressBreak());
    dk.addBreak(mkBoogieShuffleBreak());
    return dk;
}

fun DrumKitPart mkCodaDrums()
{
    DrumKitPart dk(drumKit, 12, 8);
    dk.addStepPattern(CY, [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
                          [86,  0,   68,  90,  0,   70,  86,  0,   68,  90,  0,   70]).setBars([0, 1, 2, 3]);
    dk.addStepPattern(CH, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 78).setBars([0, 1, 2, 3]);
    dk.addStepPattern(BD, [1.0, 0.0, 0.65, 0.0, 0.0, 0.0, 1.0, 0.0, 0.65, 0.0, 0.0, 0.45],
                          [104, 0,   82,   0,   0,   0,   102, 0,   82,   0,   0,   80]).setBars([0, 1, 2, 3]);
    dk.addStepPattern(SD, [0.0, 0.0, 0.0, 1.0, 0.0, 0.30, 0.0, 0.0, 0.25, 1.0, 0.0, 0.0],
                          [0,   0,   0,   100, 0,   54,   0,   0,   52,   100, 0,   0]).setBars([0, 1, 2, 3]);

    // Bars 4-5: big-band building snare/tom roll into cadence (during ritardando)
    dk.addStepPattern(BD, [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0], 106).setBars([4, 5]);
    dk.addStepPattern(SD, [0.0, 0.0, 0.0, 1.0, 0.0, 0.8, 1.0, 0.0, 0.8, 1.0, 0.0, 0.9],
                          [0,   0,   0,   86,  0,   76,  92,  0,   82,  98,  0,   92]).setBars([4]);
    dk.addStepPattern(SD, [1.0, 0.8, 0.9, 1.0, 0.8, 0.9, 1.0, 0.9, 0.9, 0.0, 0.0, 0.0],
                          [94,  82,  88,  100, 86,  94,  106, 98,  102, 0,   0,   0]).setBars([5]);
    dk.addStepPattern(HT, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 108).setBars([5]);
    dk.addStepPattern(LT, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 1.0], 112).setBars([5]);

    // Bar 6 beat 1: massive final unison hit ringing through bars 6-7
    dk.addFixedHit(6, 0, CY, 120);
    dk.addFixedHit(6, 0, BD, 122);
    dk.addFixedHit(6, 0, SD, 114);
    return dk;
}

// ------------------------------------------------------------
// Scored Jazz Head Melody, Recapitulation, Stop-Time & Coda
// ------------------------------------------------------------
fun ScorePart mkHeadTrumpet(int vel)
{
    ScorePart sp(trumpetDev, 12);
    sp.setVelocity(vel);
    sp.setGate(0.84);
    sp.addVoiceBars([
        "@f g=0.82 r:q3 F4:e3 Bb4:q3 D5:e3 C5:q3 Bb4:e3 G4:q3 F4:e3",
        "g=0.90 G4:q+q3 Db5:e3 g=0.82 C5:q3 Bb4:e3 g=0.78 G4:q",
        "g=0.82 r:q3 Bb4:e3 D5:q3 F5:e3 D5:q3 C5:e3 g=0.80 Bb4:q",
        "g=0.84 r:q3 Db5:e3 C5:e3 Db5:e3 C5:e3 Bb4:q3 Ab4:e3 G4:q3 F4:e3",
        "g=0.90 G4:q+q3 Bb4:e3 g=0.84 Db5:q3 C5:e3 g=0.80 Bb4:q",
        "g=0.84 r:q3 G4:e3 Bb4:q3 Db5:e3 E5:q3 Db5:e3 g=0.82 Bb4:q",
        "@ff g=0.92 F5:h g=0.84 D5:q3 C5:e3 g=0.82 Bb4:q",
        "@f g=0.84 r:q3 D5:e3 F5:q3 E5:e3 D5:q3 B4:e3 g=0.86 Ab4:q",
        "g=0.84 G4:q3 Bb4:e3 D5:q3 C5:e3 Bb4:q3 G4:e3 g=0.80 Eb4:q",
        "g=0.84 r:q3 F4:e3 A4:q3 C5:e3 Eb5:e3 D5:e3 C5:e3 g=0.82 A4:q",
        "@ff g=0.94 Bb4:h+q3 g=0.82 G4:e3 F4:q",
        "@f g=0.82 r:q F4:q3 A4:e3 C5:q3 Gb5:e3 g=0.88 F5:q"
    ], vel);
    return sp;
}

fun ScorePart mkHeadSax(int vel)
{
    ScorePart sp(saxDev, 12);
    sp.setVelocity(vel);
    sp.setGate(0.84);
    sp.addVoiceBars([
        "@f g=0.82 r:q3 F4:e3 Bb4:q3 D5:e3 C5:q3 Bb4:e3 G4:q3 F4:e3",
        "g=0.90 Eb4:q+q3 Bb4:e3 g=0.82 Ab4:q3 G4:e3 g=0.78 Eb4:q",
        "g=0.82 r:q3 F4:e3 Bb4:q3 D5:e3 Bb4:q3 A4:e3 g=0.80 G4:q",
        "g=0.84 r:q3 Ab4:e3 G4:e3 Ab4:e3 G4:e3 F4:q3 Eb4:e3 D4:q3 C4:e3",
        "g=0.90 Eb4:q+q3 G4:e3 g=0.84 Bb4:q3 Ab4:e3 g=0.80 G4:q",
        "g=0.84 r:q3 E4:e3 G4:q3 Bb4:e3 Db5:q3 Bb4:e3 g=0.82 G4:q",
        "@ff g=0.92 D5:h g=0.84 Bb4:q3 A4:e3 g=0.82 G4:q",
        "@f g=0.84 r:q3 B4:e3 D5:q3 C5:e3 B4:q3 G4:e3 g=0.86 F4:q",
        "g=0.84 Eb4:q3 G4:e3 Bb4:q3 A4:e3 G4:q3 Eb4:e3 g=0.80 C4:q",
        "g=0.84 r:q3 C4:e3 Eb4:q3 A4:e3 C5:e3 Bb4:e3 A4:e3 g=0.82 Eb4:q",
        "@ff g=0.94 Ab4:h+q3 g=0.82 D4:e3 D4:q",
        "@f g=0.82 r:q F4:q3 A4:e3 C5:q3 Eb5:e3 g=0.88 A4:q"
    ], vel);
    return sp;
}

fun ScorePart mkHeadVibes(int vel, int shoutMode)
{
    ScorePart sp(vibesDev, 12);
    sp.setVelocity(vel);
    sp.setGate(0.88);
    if (shoutMode == 0) {
        // Sparkling call-and-response fills in the horns' breath spaces
        sp.addVoiceBars([
            "r:w",
            "@mf r:h+q G4+Bb4+Db5:q3 F4+A4+C5:e3",
            "r:w",
            "@mf r:h r:q3 Db5:e3 C5:e3 Bb4:e3 G4:e3",
            "r:w",
            "@mf r:h+q Bb4+Db5+E5+G5:q3 r:e3",
            "@f r:h D5+F5+Ab5+C6:q3 r:e3 r:q",
            "@mf r:h+q F4+B4+Eb5:q3 Ab4+D5+F5:e3",
            "r:w",
            "r:w",
            "@f r:h D5+Ab5+C6:q3 F5:e3 G5:q3 F5:e3",
            "@mf r:q3 Eb5:e3 C5:q3 A4:e3 Gb4:q3 F4:e3 Eb4+A4+Db5:q"
        ], vel);
    } else {
        // Recapitulation shout chorus: octave-doubled shimmer & chord tremors
        sp.addVoiceBars([
            "@f g=0.86 r:q3 F5:e3 Bb5:q3 D6:e3 C6:q3 Bb5:e3 G5:q3 F5:e3",
            "g=0.92 G5:q+q3 Db6:e3 g=0.86 C6:q3 Bb5:e3 g=0.84 G5:q",
            "g=0.86 r:q3 Bb5:e3 D6:q3 F6:e3 D6:q3 C6:e3 g=0.84 Bb5:q",
            "g=0.86 r:q3 Db6:e3 C6:e3 Db6:e3 C6:e3 Bb5:q3 Ab5:e3 G5:q3 F5:e3",
            "g=0.92 G5:q+q3 Bb5:e3 g=0.86 Db6:q3 C6:e3 g=0.84 Bb5:q",
            "g=0.86 r:q3 G5:e3 Bb5:q3 Db6:e3 E6:q3 Db6:e3 g=0.84 Bb5:q",
            "@ff g=0.94 D5+F5+Ab5+C6:h g=0.86 D6:q3 C6:e3 g=0.84 Bb5:q",
            "@f g=0.86 r:q3 D6:e3 F6:q3 E6:e3 D6:q3 B5:e3 g=0.88 Ab5:q",
            "g=0.86 G5:q3 Bb5:e3 D6:q3 C6:e3 Bb5:q3 G5:e3 g=0.84 Eb5:q",
            "g=0.86 r:q3 F5:e3 A5:q3 C6:e3 Eb6:e3 D6:e3 C6:e3 g=0.84 A5:q",
            "@ff g=0.96 Bb4+D5+Ab5+C6:h+q3 g=0.86 G5:e3 F5:q",
            "@f g=0.86 r:q F5:q3 A5:e3 C6:q3 Gb6:e3 g=0.92 Eb5+A5+Db6+F6:q"
        ], vel);
    }
    return sp;
}

fun ScorePart mkStopStabTrumpet()
{
    ScorePart sp(trumpetDev, 4);
    sp.setVelocity(104);
    sp.setGate(0.75);
    sp.addVoiceBars([
        "@ff Bb4:q r:h+q",
        "r:w",
        "@ff Eb5:q r:h+q",
        "r:w"
    ], 104);
    return sp;
}

fun ScorePart mkStopStabSax()
{
    ScorePart sp(saxDev, 4);
    sp.setVelocity(102);
    sp.setGate(0.75);
    sp.addVoiceBars([
        "@ff D4:q r:h+q",
        "r:w",
        "@ff Bb4:q r:h+q",
        "r:w"
    ], 102);
    return sp;
}

fun ScorePart mkStopStabVibes()
{
    ScorePart sp(vibesDev, 4);
    sp.setVelocity(96);
    sp.setGate(0.78);
    sp.addVoiceBars([
        "@f D4+Ab4+C5+F5:q r:h+q",
        "r:w",
        "@f Eb4+G4+Bb4+D5:q r:h+q",
        "r:w"
    ], 96);
    return sp;
}

fun ScorePart mkCodaTrumpet()
{
    ScorePart sp(trumpetDev, 8);
    sp.setVelocity(98);
    sp.setGate(0.88);
    sp.addVoiceBars([
        "@f g=0.84 r:q3 G4:e3 Bb4:q3 D5:e3 C5:q3 Bb4:e3 G4:q3 F4:e3",
        "g=0.90 G4:q+q3 Eb5:e3 g=0.84 D5:q3 C5:e3 g=0.82 A4:q",
        "g=0.84 r:q3 A4:e3 C5:q3 E5:e3 D5:q3 C5:e3 A4:q3 G4:e3",
        "g=0.90 Ab4:q+q3 F5:e3 g=0.86 E5:q3 D5:e3 g=0.84 B4:q",
        "@ff g=0.88 G4:q3 Bb4:e3 D5:q3 Eb5:e3 D5:q3 C5:e3 Bb4:q",
        "g=0.92 C5:q+q3 Ab5:e3 G5:q3 F5:e3 Eb5:q",
        "@fff g=0.98 F5:w~",
        "~:w"
    ], 98);
    return sp;
}

fun ScorePart mkCodaSax()
{
    ScorePart sp(saxDev, 8);
    sp.setVelocity(98);
    sp.setGate(0.88);
    sp.addVoiceBars([
        "@f g=0.84 r:q3 Eb4:e3 G4:q3 Bb4:e3 A4:q3 G4:e3 Eb4:q3 D4:e3",
        "g=0.90 Eb4:q+q3 C5:e3 g=0.84 Bb4:q3 A4:e3 g=0.82 Eb4:q",
        "g=0.84 r:q3 F4:e3 A4:q3 C5:e3 B4:q3 A4:e3 F4:q3 E4:e3",
        "g=0.90 F4:q+q3 D5:e3 g=0.86 C5:q3 B4:e3 g=0.84 G4:q",
        "@ff g=0.88 Eb4:q3 G4:e3 Bb4:q3 C5:e3 Bb4:q3 A4:e3 G4:q",
        "g=0.92 A4:q+q3 Eb5:e3 D5:q3 C5:e3 A4:q",
        "@fff g=0.98 D5:w~",
        "~:w"
    ], 98);
    return sp;
}

fun ScorePart mkCodaVibes()
{
    ScorePart sp(vibesDev, 8);
    sp.setVelocity(92);
    sp.setGate(0.92);
    sp.addVoiceBars([
        "@mf r:h+q Eb4+G4+Bb4+D5:q",
        "r:h+q Eb4+A4+C5+G5:q",
        "r:h+q F4+A4+C5+E5:q",
        "r:h+q F4+B4+Eb5+Ab5:q",
        "@f Eb4+G4+Bb4+D5:h r:h",
        "Eb4+A4+C5+Ab5:h r:h",
        "@ff g=0.98 D5+G5+Ab5+C6:w~",
        "~:w"
    ], 92);
    return sp;
}

fun ScorePart mkCodaPiano()
{
    ScorePart sp(pianoDev, 8);
    sp.setVelocity(92);
    sp.setGate(0.92);
    sp.addVoiceBars([
        "@f C3+Bb3+D4+Eb4+G4:h r:h",
        "F2+Eb3+G3+A3+C4:h r:h",
        "D3+C4+E4+F4+A4:h r:h",
        "G2+F3+Ab3+B3+D4:h r:h",
        "@ff C3+Bb3+D4+Eb4+G4:q r:q G3+Bb3+D4:q r:q",
        "F2+Eb3+A3+C4+Ab4:h F2+Eb3+A3+C4+G4:h",
        "@fff g=0.98 Bb1+Bb2+D3+Ab3+C4+G4+Bb4:w~",
        "~:w"
    ], 92);
    return sp;
}

fun ScorePart mkCodaBass()
{
    ScorePart sp(bassDev, 8);
    sp.setVelocity(104);
    sp.setGate(0.88);
    sp.addVoiceBars([
        "@f C2:q Eb2:q G2:q Bb2:q",
        "F2:q A2:q C3:q Eb3:q",
        "D2:q F2:q A2:q C3:q",
        "G2:q B2:q D3:q F3:q",
        "@ff C2:h G2:h",
        "F2:h C2:q B1:q",
        "@fff g=0.98 Bb1:w~",
        "~:w"
    ], 104);
    return sp;
}

// ------------------------------------------------------------
// Accompaniment & Soloist Builder Helpers
// ------------------------------------------------------------
fun CompPart mkGuitarComp(ChordChart chart, int numBars, int vel)
{
    CompPart cp(guitarDev, chart, 12, numBars, 0, vel, CompPart.VOICING_SHELL_3_7());
    [0.95, 0.0, 0.0, 0.0, 0.0, 0.72, 0.0, 0.0, 0.62, 0.0, 0.0, 0.50] @=> cp.stepProbs;
    [2.4,  0.0, 0.0, 0.0, 0.0, 1.8,  0.0, 0.0, 1.6,  0.0, 0.0, 0.9]  @=> cp.stepDurs;
    [4,    0,   0,   0,   0,   -4,   0,   0,   -6,   0,   0,   -4]   @=> cp.stepVelOffsets;
    return cp;
}

fun CompPart mkVibesComp(ChordChart chart, int numBars, int vel)
{
    CompPart cp(vibesDev, chart, 12, numBars, 0, vel, CompPart.VOICING_CHORD());
    [0.80, 0.0, 0.0, 0.0, 0.0, 0.45, 0.0, 0.0, 0.55, 0.0, 0.0, 0.0] @=> cp.stepProbs;
    [4.2,  0.0, 0.0, 0.0, 0.0, 2.2,  0.0, 0.0, 2.4,  0.0, 0.0, 0.0] @=> cp.stepDurs;
    [2,    0,   0,   0,   0,   -6,   0,   0,   -4,   0,   0,   0]   @=> cp.stepVelOffsets;
    return cp;
}

fun BassPart mkWalkBass(ChordChart chart, int numBars, int vel)
{
    BassPart b(bassDev, chart, 12, numBars, BassPart.WALKING());
    vel => b.baseVel;
    if (numBars == 12) b.enable12BarTurnaround();
    return b;
}

fun JazzBoogieBass mkBoogieBass(ChordChart chart, int numBars, int octWalkMode, int vel)
{
    JazzBoogieBass b(bassDev, chart, numBars, octWalkMode, vel);
    if (numBars == 12) b.enable12BarTurnaround();
    return b;
}

fun JazzBoogieLH mkBoogieLH(ChordChart chart, int numBars, int st, int vel)
{
    JazzBoogieLH lh(pianoDev, chart, numBars, st, vel);
    if (numBars == 12) lh.enable12BarTurnaround();
    return lh;
}

fun ImprovPart mkSolo(Patch p, ChordChart chart, NoteCollection scale, ImprovProfile prof,
                      int numBars, int oct, int vel, int mask[])
{
    ImprovPart s(p, chart, scale, prof, 12, numBars, oct, vel);
    if (mask != null && mask.cap() > 0) mask @=> s.barMask;
    if (numBars == 12) s.enable12BarBluesTurnaround();
    return s;
}

// ------------------------------------------------------------
// Shared Rhythm Section Parts
// ------------------------------------------------------------
mkBoogieBass(introChart,     4,  0, 102) @=> JazzBoogieBass bassIntro;
mkBoogieBass(jazzBluesChart, 12, 0, 104) @=> JazzBoogieBass bassBoogieHead;
mkBoogieBass(jazzBluesChart, 12, 1, 106) @=> JazzBoogieBass bassBoogieRecap;
mkWalkBass(  jazzBluesChart, 12, 102)    @=> BassPart       bassWalkJazz;
mkWalkBass(  birdBluesChart, 12, 102)    @=> BassPart       bassWalkBird;
BassPart bassStop(bassDev, stopTimeChart, 12, 4, BassPart.STOP_TIME());
[0, 2] @=> bassStop.stopHitBars;
112 => bassStop.baseVel;
mkCodaBass() @=> ScorePart bassCoda;

mkBoogieDrums(4,  0) @=> DrumKitPart drumIntro;
mkBoogieDrums(12, 0) @=> DrumKitPart drumHead;
mkBoogieDrums(12, 1) @=> DrumKitPart drumSwing;
mkBoogieDrums(12, 2) @=> DrumKitPart drumBoogieTrain;
mkBoogieDrums(12, 3) @=> DrumKitPart drumBrush;
mkJazzDrumBreak()    @=> DrumKitPart drumBreakPart;
mkCodaDrums()        @=> DrumKitPart drumCoda;

mkBoogieLH(introChart,     4,  JazzBoogieLH.ROLLING(),         82) @=> JazzBoogieLH pianoLHIntro;
mkBoogieLH(jazzBluesChart, 12, JazzBoogieLH.ROLLING(),         84) @=> JazzBoogieLH pianoLHHead;
mkBoogieLH(jazzBluesChart, 12, JazzBoogieLH.JAZZ_STRIDE(),     78) @=> JazzBoogieLH pianoLHJazz;
mkBoogieLH(birdBluesChart, 12, JazzBoogieLH.JAZZ_STRIDE(),     78) @=> JazzBoogieLH pianoLHBird;
mkBoogieLH(jazzBluesChart, 12, JazzBoogieLH.WALKING_OCTAVES(), 90) @=> JazzBoogieLH pianoLHRecap;

mkBoogieLH(jazzBluesChart, 12, JazzBoogieLH.ROLLING(), 118) @=> JazzBoogieLH boogieSoloLH;
boogieSoloLH.randomizeFrom([
    JazzBoogieLH.ROLLING(),
    JazzBoogieLH.WALKING_OCTAVES(),
    JazzBoogieLH.SHUFFLE_DYADS()
]);

CompPart.pianoComp(pianoDev, introChart,     4,  0, 76) @=> CompPart pianoCompIntro;
CompPart.pianoComp(pianoDev, jazzBluesChart, 12, 0, 76) @=> CompPart pianoCompJazz;
CompPart.pianoComp(pianoDev, birdBluesChart, 12, 0, 76) @=> CompPart pianoCompBird;
CompPart.pianoComp(pianoDev, jazzBluesChart, 12, 0, 82) @=> CompPart pianoCompRecap;
CompPart.stopTime( pianoDev, stopTimeChart,  4,  0, 96, [0, 2]) @=> CompPart pianoStop;
mkCodaPiano() @=> ScorePart pianoCoda;

mkGuitarComp(introChart,     4,  76) @=> CompPart gtrIntro;
mkGuitarComp(jazzBluesChart, 12, 76) @=> CompPart gtrCompJazz;
mkGuitarComp(birdBluesChart, 12, 76) @=> CompPart gtrCompBird;
mkGuitarComp(jazzBluesChart, 12, 82) @=> CompPart gtrCompRecap;
CompPart.stopTime( guitarDev, stopTimeChart, 4, 0, 92, [0, 2]) @=> CompPart gtrStop;
CompPart.outroHold(guitarDev, codaChart,     8, 0, 86, 6, 23.0) @=> CompPart gtrCoda;

mkVibesComp(jazzBluesChart, 12, 68) @=> CompPart vibesCompJazz;
mkVibesComp(birdBluesChart, 12, 68) @=> CompPart vibesCompBird;
mkVibesComp(jazzBluesChart, 12, 62) @=> CompPart vibesCompSoft;

// ------------------------------------------------------------
// Scored Head, Recapitulation, Stop-Time Horn Stabs & Coda
// ------------------------------------------------------------
mkHeadTrumpet(100) @=> ScorePart headTpt;
mkHeadSax(96)      @=> ScorePart headSax;
mkHeadVibes(84, 0) @=> ScorePart headVibes;

mkHeadTrumpet(108) @=> ScorePart recapTpt;
mkHeadSax(104)     @=> ScorePart recapSax;
mkHeadVibes(94, 1) @=> ScorePart recapVibes;

mkStopStabTrumpet() @=> ScorePart stopTpt;
mkStopStabSax()     @=> ScorePart stopSax;
mkStopStabVibes()   @=> ScorePart stopVibes;

mkCodaTrumpet() @=> ScorePart codaTpt;
mkCodaSax()     @=> ScorePart codaSax;
mkCodaVibes()   @=> ScorePart codaVibes;

// ------------------------------------------------------------
// Improvised Solos (one spotlight per instrument)
// ------------------------------------------------------------
int noMask[0];

// 1. Tenor Saxophone over Jazz-Blues (double-time bebop ornaments)
mkSolo(saxDev, jazzBluesChart, saxJazzBluesScale, ImprovProfile.swungLicks(), 12, 0, 108, noMask) @=> ImprovPart soloSax;
soloSax.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());

// 2. Trumpet over Bird-Blues (triplet bebop runs + double-time ornaments)
mkSolo(trumpetDev, birdBluesChart, tptBebopScale, ImprovProfile.tripletRuns(), 12, 0, 106, noMask) @=> ImprovPart soloTrumpet;
soloTrumpet.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());

// 3. Boogie Piano RH over Jazz-Blues (paired with boogieSoloLH)
ImprovProfile.swungLicks() @=> ImprovProfile pianoSoloProf;
0.45 => pianoSoloProf.doubleStopProb;
-6   => pianoSoloProf.doubleStopVelOffset;
mkSolo(pianoDev, jazzBluesChart, pianoBoogieScale, pianoSoloProf, 12, 0, 125, noMask) @=> ImprovPart soloPianoRH;
2 => soloPianoRH.velJitter;
soloPianoRH.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());

// 4. Vibraphone over Bird-Blues (lyrical flowing phrases)
ImprovProfile.lyrical() @=> ImprovProfile vibesSoloProf;
0.45 => vibesSoloProf.doubleStopProb;
-5   => vibesSoloProf.doubleStopInterval;
-6   => vibesSoloProf.doubleStopVelOffset;
mkSolo(vibesDev, birdBluesChart, vibesMixoScale, vibesSoloProf, 12, 0, 125, noMask) @=> ImprovPart soloVibes;
2 => soloVibes.velJitter;

// 5. Jazz Guitar over Jazz-Blues (Wes-style octave/fourth double-stops)
ImprovProfile.swungLicks() @=> ImprovProfile gtrProf;
0.30 => gtrProf.doubleStopProb;
-12  => gtrProf.doubleStopInterval;
-10  => gtrProf.doubleStopVelOffset;
mkSolo(guitarDev, jazzBluesChart, guitarDorianBluesScale, gtrProf, 12, 0, 102, noMask) @=> ImprovPart soloGuitar;

// 6. Upright Bass Solo (thumb position, intimate brush/ride backing)
mkSolo(bassDev, jazzBluesChart, bassSoloScale, ImprovProfile.sustained(), 12, -1, 112, noMask) @=> ImprovPart soloBass;
40 => soloBass.minMidi;
68 => soloBass.maxMidi;

// ------------------------------------------------------------
// Trading Fours (Horns & Keys, 12 bars)
// ------------------------------------------------------------
[1, 1, 1, 1,  0, 0, 0, 0,  0, 0, 0, 0] @=> int mask4A[];
[0, 0, 0, 0,  1, 1, 1, 1,  0, 0, 0, 0] @=> int mask4B[];
[0, 0, 0, 0,  0, 0, 0, 0,  1, 1, 1, 1] @=> int mask4C[];

mkSolo(saxDev,     jazzBluesChart, saxJazzBluesScale, ImprovProfile.swungLicks(),  12, 0, 110, mask4A) @=> ImprovPart trade4Sax;
mkSolo(trumpetDev, jazzBluesChart, tptBebopScale,     ImprovProfile.tripletRuns(), 12, 0, 108, mask4B) @=> ImprovPart trade4Tpt;
mkSolo(pianoDev,   jazzBluesChart, pianoBoogieScale,  ImprovProfile.swungLicks(),  12, 0, 112, mask4C) @=> ImprovPart trade4Pno;
trade4Sax.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());
trade4Tpt.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());
trade4Pno.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());

// ------------------------------------------------------------
// Trading Twos (Full Band, 12 bars)
// ------------------------------------------------------------
[1, 1,  0, 0,  0, 0,  0, 0,  0, 0,  1, 1] @=> int mask2Sax[];
[0, 0,  1, 1,  0, 0,  0, 0,  0, 0,  1, 1] @=> int mask2Tpt[];
[0, 0,  0, 0,  1, 1,  0, 0,  0, 0,  0, 0] @=> int mask2Vibes[];
[0, 0,  0, 0,  0, 0,  1, 1,  0, 0,  0, 0] @=> int mask2Gtr[];
[0, 0,  0, 0,  0, 0,  0, 0,  1, 1,  1, 1] @=> int mask2Pno[];

mkSolo(saxDev,     jazzBluesChart, saxJazzBluesScale,      ImprovProfile.swungLicks(),  12, 0, 112, mask2Sax)   @=> ImprovPart trade2Sax;
mkSolo(trumpetDev, jazzBluesChart, tptBebopScale,          ImprovProfile.tripletRuns(), 12, 0, 110, mask2Tpt)   @=> ImprovPart trade2Tpt;
mkSolo(vibesDev,   jazzBluesChart, vibesMixoScale,         ImprovProfile.lyrical(),     12, 0, 102, mask2Vibes) @=> ImprovPart trade2Vibes;
mkSolo(guitarDev,  jazzBluesChart, guitarDorianBluesScale, gtrProf,                     12, 0, 104, mask2Gtr)   @=> ImprovPart trade2Gtr;
mkSolo(pianoDev,   jazzBluesChart, pianoBoogieScale,       ImprovProfile.swungLicks(),  12, 0, 112, mask2Pno)   @=> ImprovPart trade2Pno;

RestPart silPart(2);

// ------------------------------------------------------------
// Fragments (14 sections with scoped tempo energy arc)
// ------------------------------------------------------------
Fragment fIntro(      "Intro (Boogie Vamp)",           1, [bassIntro, drumIntro, pianoLHIntro, pianoCompIntro, gtrIntro]);
Fragment fHead(       "Head (Driving Ahead)",          1, [bassBoogieHead, drumHead, pianoLHHead, pianoCompJazz, gtrCompJazz, headSax, headTpt, headVibes]);
Fragment fSoloSax(    "Solo: Tenor Sax",               1, [bassWalkJazz, drumSwing, pianoLHJazz, pianoCompJazz, gtrCompJazz, soloSax]);
Fragment fSoloTpt(    "Solo: Trumpet",                 1, [bassWalkBird, drumSwing, pianoLHBird, pianoCompBird, gtrCompBird, soloTrumpet]);
Fragment fSoloPiano(  "Solo: Boogie Piano",            1, [bassBoogieHead, drumBoogieTrain, gtrCompJazz, vibesCompJazz, boogieSoloLH, soloPianoRH]);
Fragment fSoloVibes(  "Solo: Vibraphone",              1, [bassWalkBird, drumSwing, pianoLHBird, pianoCompBird, gtrCompBird, soloVibes]);
Fragment fSoloGtr(    "Solo: Jazz Guitar",             1, [bassWalkJazz, drumSwing, pianoLHJazz, pianoCompJazz, vibesCompJazz, soloGuitar]);
Fragment fSoloBass(   "Solo: Upright Bass",            1, [drumBrush, pianoLHJazz, pianoCompJazz, gtrCompJazz, vibesCompSoft, soloBass]);
Fragment fTradeFours( "Trading Fours (Horns & Keys)",  1, [bassWalkJazz, drumBoogieTrain, pianoLHJazz, gtrCompJazz, trade4Sax, trade4Tpt, trade4Pno]);
Fragment fTradeTwos(  "Trading Twos (Full Band)",      1, [bassBoogieRecap, drumBoogieTrain, pianoLHRecap, gtrCompJazz, trade2Sax, trade2Tpt, trade2Vibes, trade2Gtr, trade2Pno]);
Fragment fDrumBreak(  "Drum Break (Boogie Showcase)",  1, [bassStop, drumBreakPart, pianoStop, gtrStop, stopSax, stopTpt, stopVibes]);
Fragment fHeadRecap(  "Head Recapitulation",           1, [bassBoogieRecap, drumBoogieTrain, pianoLHRecap, pianoCompRecap, gtrCompRecap, recapSax, recapTpt, recapVibes]);
Fragment fCoda(       "Coda (Driving Home)",           1, [bassCoda, drumCoda, pianoCoda, gtrCoda, codaSax, codaTpt, codaVibes]);
Fragment fSilence(    "Silence",                       1, [silPart]);

// Scoped tempi & ritardando energy arc
fSoloTpt.setTempo(138.0);
fSoloPiano.setTempo(138.0);
fSoloBass.setTempo(134.0);
fTradeFours.setTempo(140.0);
fTradeTwos.setTempo(142.0);
fDrumBreak.setTempo(140.0);
fHeadRecap.setTempo(138.0);
fCoda.ritardandoFinalPass(5, 2, 92.0);

// ------------------------------------------------------------
// Transition Graph (tos[0] traces full concert order for Golden Mode)
// ------------------------------------------------------------
fIntro.linkTo(fHead);

fHead.link(
    [fSoloSax, fSoloTpt, fSoloPiano, fSoloVibes, fSoloGtr],
    [3.0, 1.4, 1.3, 1.1, 1.0]
);
fSoloSax.link(
    [fSoloTpt, fSoloPiano, fSoloVibes, fSoloGtr, fTradeFours],
    [2.8, 1.4, 1.2, 1.0, 0.9]
);
fSoloTpt.link(
    [fSoloPiano, fSoloVibes, fSoloGtr, fSoloBass, fTradeFours],
    [2.8, 1.4, 1.1, 0.9, 1.0]
);
fSoloPiano.link(
    [fSoloVibes, fSoloGtr, fSoloBass, fTradeFours, fTradeTwos],
    [2.8, 1.3, 1.0, 1.2, 0.9]
);
fSoloVibes.link(
    [fSoloGtr, fSoloBass, fTradeFours, fSoloSax, fTradeTwos],
    [2.8, 1.3, 1.2, 0.9, 0.9]
);
fSoloGtr.link(
    [fSoloBass, fTradeFours, fTradeTwos, fDrumBreak, fHeadRecap],
    [2.8, 1.4, 1.1, 0.6, 0.8]
);
fSoloBass.link(
    [fTradeFours, fTradeTwos, fDrumBreak, fHeadRecap],
    [3.0, 1.5, 0.8, 1.0]
);
fTradeFours.link(
    [fTradeTwos, fDrumBreak, fSoloPiano, fHeadRecap],
    [3.0, 1.1, 0.9, 1.1]
);
fTradeTwos.link(
    [fDrumBreak, fHeadRecap, fTradeFours],
    [3.0, 1.4, 0.7]
);
fDrumBreak.link(
    [fHeadRecap, fTradeTwos],
    [3.5, 0.8]
);
fHeadRecap.linkTo(fCoda);
fCoda.linkTo(fSilence);
fSilence.linkTo(fIntro);

Song song("Driving Ahead", BPM, root, fIntro, devices);
song.setTimeSignature("6:8");

song.play();
