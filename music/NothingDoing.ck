@import "../framework/cadenza.ck"

// ============================================================
// NothingDoing.ck -- 12-Bar Blues in A ("Nothing Doing")
//
// ARCHITECTURE OVERVIEW
// ---------------------
// 1. Overview & Timing
//    - 12-bar blues in A (root = 57, A3) at 96 BPM (specs/blues.md).
//    - Standard grid: 12-triplet steps per bar (song.whole() / 12).
//    - Double-time sextuplet grid: 24 steps per bar (song.whole() / 24)
//      used by the 4-bar Drum Solo breaks (BluesDrumPart style 3) and
//      the Piano Boogie & Wurli Funk solos (BluesImprovPart pers 2 & 4).
//
// 2. Devices & Registration Order (Slots 1-9)
//    - Song assigns device indices 1-9 in the order each Patch is first
//      added to `allP` (not declaration order). Per-song YAML patch
//      sets in `music/NothingDoing.patch-sets/` can swap synths/presets
//      while keeping these slot numbers stable:
//        1: bassDev       (MoogMessenger -- bass)
//        2: drumKit       (RolandSH4d    -- ch 10 drums)
//        3: rhythmGtrDev  (DX7V          -- rhythm guitar)
//        4: pianoDev      (PianoV3       -- piano comp & boogie solo)
//        5: organDev      (B3V2          -- organ comp & jam)
//        6: wurliDev      (WurliV3       -- Wurli comp & funky solo)
//        7: leadGtrDev    (EmulatorIIV   -- lead / SQ80 V clean & fire)
//        8: harpDev       (Jup8V4        -- blues harmonica)
//        9: synthLeadDev  (CS80V4        -- synth lead / Clavinet solo)
//
// 3. Custom Part Classes (Live Real-Time Generation)
//    - Every BluesPart subclass overrides `play(SongContext)` and
//      generates notes live on each fragment pass (looping or
//      revisiting a fragment always yields a fresh improvised take):
//      * BluesPart: shared MIDI/velocity clamping and bar duration.
//      * BluesBassPart: 5 styles (0=walking, 1=boogie shuffle,
//        2=stop-time, 3=sparse breakdown, 4=5-bar outro) with bar 11-12
//        turnarounds.
//      * BluesCompPart: 6 styles (0=rhythm guitar shuffle, 1=two-handed
//        piano comp, 2=organ swells, 3=Wurli comp, 4=stop-time hits,
//        5=5-bar outro) across dom7/dom9/dim7/min7 voicings.
//      * BluesImprovPart: live A-blues-scale soloist across 6
//        personalities (0=Lead Guitar/SQ80 V, 1=Harmonica, 2=Piano,
//        3=Organ/Clavinet, 4=Wurli, 5=Synth), 2-bar call-and-response
//        phrasing with breathing rests, `barMask` splits, fixed bar
//        11-12 turnarounds/outro tag, and 24-step double-time phrasing
//        for Piano Boogie (2) and Wurli Funk (4) pairing 12-triplet
//        left-hand grooves (`playBoogieLeftHand` / `playWurliFunkLeftHand`)
//        with sparing crushed grace notes, syncopated accents, soft
//        passing notes, soft trills, and held landing notes.
//      * BluesDrumPart: 5 styles (0=Chicago shuffle, 1=laid-back ride,
//        2=Texas shuffle, 3=4-bar 24-step Drum Breaks picking from 3
//        randomized break grooves, 4=5-bar outro) plus bar 4/8/12 fills.
//
// 4. Progressions, Masks & Part Factories
//    - Progressions: `stdRoots` (standard 12-bar), `qcRoots` (quick-
//      change IV in bar 2), `jazzRoots` (ii-V-vi turnaround), plus
//      4-bar `introRoots` / `soloStopRoots` and 5-bar `outroRoots`.
//    - `barMask` arrays (`allBars`, `maskLead`, `maskHarp`, `maskSynth`)
//      split trading/head/jam choruses across soloists.
//    - Factory helpers (`mkBass`, `mkDrum`, `mkComp`, `mkImprov`) append
//      all parts—alongside 2-bar `silPart`—into `allP`.
//
// 5. Fragments & Transition Graph
//    - 16 Fragment sections wired via `link(from, tos[], w[])` with
//      normalized random transition weights at script load.
//    - `tos[0]` defines the deterministic Golden Mode tour:
//        Intro -> SQ80 V — Fire -> SQ80 V — Clean ->
//        Harmonica — Slow Burn -> Piano — Boogie -> Clavinet — Smoky ->
//        Head (Full Band) -> Wurli — Funky -> Synth — Rainy Blues ->
//        Harmonica — Juke Joint -> Trading Licks ->
//        Breakdown (Keys & Harp) -> Drum Solo -> All-Out Jam ->
//        Outro -> Silence -> Intro
//    - Instantiates `Song("NothingDoing", BPM, root, fIntro, allP)`
//      and starts the scheduler with `song.play()`.
// ============================================================

96 => float BPM;
57 => int root;          // A3

// ------------------------------------------------------------
// Devices (9 instruments, zero channel/bus conflicts)
// ------------------------------------------------------------
MoogMessenger bassDev(1, 2, 1, 104);           // Classic Bass: 1
RolandSH4d    drumKit(10, "Drums", 96);        // Channel 10 Drum Kit
PianoV3       pianoDev("The Big Easy", 90);    // Blues acoustic piano
B3V2          organDev("Green Onionz", 86);    // Hammond B-3 organ
WurliV3       wurliDev("What'd He Say", 88);   // Blues electric piano
CS80V4        synthLeadDev("Rainy Blues", 86); // Analog blues synth lead
Jup8V4        harpDev("Harmonica", 90);        // Blues harmonica
DX7V          rhythmGtrDev("Swamp Guitar", 84);// Rhythm guitar
EmulatorIIV   leadGtrDev("Lead Guitar", 92);   // Lead guitar

// ------------------------------------------------------------
// Part registry
// ------------------------------------------------------------
Part @ allP[0];

// ============================================================
// BluesPart: Shared base with MIDI clamping helpers
// ============================================================
class BluesPart extends Part
{
    fun int clampMidi(int n)
    {
        if (n < 12) return 12;
        if (n > 115) return 115;
        return n;
    }

    fun int clampVel(int v)
    {
        if (v < 1) return 1;
        if (v > 127) return 127;
        return v;
    }

    fun dur totalDuration(SongContext song)
    {
        return song.whole() * numberOfMeasures;
    }
}

// ============================================================
// BluesBassPart: Moog Messenger walking, boogie, stop-time, outro
// ============================================================
class BluesBassPart extends BluesPart
{
    int roots[];
    int style; // 0=walking, 1=boogie shuffle, 2=stop-time solo, 3=sparse breakdown, 4=outro

    fun BluesBassPart(Patch p, int r[], int numBars, int st)
    {
        initPart(p);
        12 => notesPerMeasure;
        numBars => numberOfMeasures;
        r @=> roots;
        st => style;
    }

    fun void play(SongContext song)
    {
        song.whole() / notesPerMeasure => dur stepDur;
        song.rootNote - 24 => int bassBase; // A1 (33)
        numberOfMeasures * notesPerMeasure => int totalSteps;

        for (0 => int bar; bar < numberOfMeasures; bar++) {
            roots[bar % roots.cap()] => int curR;
            roots[(bar + 1) % roots.cap()] => int nextR;
            bassBase + curR => int rNote;
            if (rNote > 43) { rNote - 12 => rNote; } // keep bass anchored low (A1..G2)
            bassBase + nextR => int nNote;
            if (nNote > 43) { nNote - 12 => nNote; }

            // Compute 4 walking/boogie targets for the bar
            int qNotes[4];
            if (numberOfMeasures == 12 && bar == 10 && style != 2) {
                // Bar 11 turnaround walkdown: A -> G -> F# -> F
                rNote + 12 => qNotes[0];
                rNote + 10 => qNotes[1];
                rNote + 9  => qNotes[2];
                rNote + 8  => qNotes[3];
            } else if (numberOfMeasures == 12 && bar == 11 && style != 2) {
                // Bar 12 V7 turnaround: E -> B -> D -> G# (chromatically into A)
                rNote => qNotes[0];
                rNote + 7 => qNotes[1];
                rNote + 10 => qNotes[2];
                nNote - 1 => qNotes[3];
            } else {
                rNote => qNotes[0];
                rNote + 4 => qNotes[1];
                rNote + 7 => qNotes[2];
                if (Math.random2(0, 1) == 0) {
                    nNote - 1 => qNotes[3];
                } else {
                    rNote + 10 => qNotes[3];
                    if (qNotes[3] == nNote) { rNote + 9 => qNotes[3]; }
                }
            }

            // Boogie pattern offsets from chord root
            [0, 0, 4, 4, 7, 7, 9, 10] @=> int boogie[];

            for (0 => int s; s < 12; s++) {
                if (song.restartRequested) return;

                bar * 12 + s => int absStep;
                (totalSteps - absStep) * stepDur => dur remain;

                -1 => int noteToPlay;
                0 => int vel;
                stepDur => dur noteDur;

                if (style == 0) {
                    // Walking bass with occasional swung triplet pickup on step 11
                    if (s == 0 || s == 3 || s == 6 || s == 9) {
                        qNotes[s / 3] => noteToPlay;
                        (s == 0 ? 108 : (s == 6 ? 100 : 94)) => vel;
                        stepDur * 2.75 => noteDur;
                    } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.35) {
                        nNote - 1 => noteToPlay;
                        82 => vel;
                        stepDur * 0.9 => noteDur;
                    }
                } else if (style == 1) {
                    // Boogie-woogie shuffle (steps 0, 2, 3, 5, 6, 8, 9, 11)
                    if (s % 3 != 1) {
                        (s / 3) * 2 + (s % 3 == 2 ? 1 : 0) => int bi;
                        if (numberOfMeasures == 12 && (bar == 10 || bar == 11)) {
                            qNotes[s / 3] => noteToPlay;
                            (s % 3 == 0 ? 104 : 84) => vel;
                            (s % 3 == 0 ? stepDur * 1.85 : stepDur * 0.85) => noteDur;
                        } else {
                            rNote + boogie[bi % boogie.cap()] => noteToPlay;
                            (s % 3 == 0 ? 106 : 86) => vel;
                            (s % 3 == 0 ? stepDur * 1.85 : stepDur * 0.85) => noteDur;
                        }
                    }
                } else if (style == 2) {
                    // Stop-time hits for 4-bar Drum Solo (bars 1 & 3)
                    if ((bar == 0 || bar == 2) && s == 0) {
                        rNote => noteToPlay;
                        114 => vel;
                        stepDur * 2.5 => noteDur;
                    }
                } else if (style == 3) {
                    // Sparse breakdown bass
                    if (s == 0) {
                        rNote => noteToPlay;
                        96 => vel;
                        stepDur * 5.6 => noteDur;
                    } else if (s == 6 && Math.random2f(0.0, 1.0) < 0.75) {
                        rNote + 7 => noteToPlay;
                        86 => vel;
                        stepDur * 5.2 => noteDur;
                    } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.30) {
                        nNote - 1 => noteToPlay;
                        76 => vel;
                        stepDur * 0.9 => noteDur;
                    }
                } else if (style == 4) {
                    // 5-bar outro bass (2-bar final hold)
                    if (bar == 0 && (s == 0 || s == 3 || s == 6 || s == 9)) {
                        rNote + (s == 0 ? 12 : (s == 3 ? 10 : (s == 6 ? 9 : 8))) => noteToPlay;
                        102 => vel;
                        stepDur * 2.7 => noteDur;
                    } else if (bar == 1 && (s == 0 || s == 6)) {
                        rNote + (s == 0 ? 0 : 7) => noteToPlay;
                        100 => vel;
                        stepDur * 5.5 => noteDur;
                    } else if (bar == 2 && (s == 0 || s == 6 || s == 9)) {
                        (s == 0 ? rNote : (s == 6 ? rNote + 8 : rNote + 7)) => noteToPlay;
                        98 => vel;
                        stepDur * 2.8 => noteDur;
                    } else if (bar == 3 && s == 0) {
                        rNote => noteToPlay;
                        110 => vel;
                        stepDur * 23.0 => noteDur;
                    }
                }

                if (noteToPlay > 0) {
                    if (noteDur > remain) remain => noteDur;
                    if (noteDur >= 15::ms) {
                        patch.noteOn(clampMidi(noteToPlay), clampVel(vel + Math.random2(-4, 4)), noteDur);
                    }
                }
                song.advance(stepDur);
            }
        }
    }
}

// ============================================================
// BluesCompPart: Rhythm Guitar, Piano, B-3 Organ, Wurli comping
// ============================================================
class BluesCompPart extends BluesPart
{
    int roots[];
    int quals[]; // 0=dom7, 1=dom9, 2=dim7, 3=min7
    int style;   // 0=rhythm guitar shuffle, 1=piano comp, 2=B3 organ pad/stabs, 3=wurli funk, 4=stop-time hits, 5=outro
    int octOffset;
    int baseVel;

    fun BluesCompPart(Patch p, int r[], int q[], int numBars, int st, int oct, int vel)
    {
        initPart(p);
        12 => notesPerMeasure;
        numBars => numberOfMeasures;
        r @=> roots;
        q @=> quals;
        st => style;
        oct => octOffset;
        vel => baseVel;
    }

    fun void playVoicing(int chordRoot, int qual, int isOffbeat, int vel, dur d)
    {
        if (d < 15::ms) return;
        int notes[0];
        if (style == 0) {
            // Rhythm guitar shuffle: root + 5th on beat, root + 6th (or b7th) on swung offbeat
            notes << chordRoot;
            if (isOffbeat == 0) {
                notes << (chordRoot + 7);
            } else if (isOffbeat == 1) {
                notes << (chordRoot + 9);
            } else {
                notes << (chordRoot + 10);
            }
        } else if (qual == 2) {
            // dim7: [3, 6, 9, 12]
            notes << (chordRoot + 3) << (chordRoot + 6) << (chordRoot + 9) << (chordRoot + 12);
        } else if (qual == 3) {
            // min7: [3, 7, 10, 14]
            notes << (chordRoot + 3) << (chordRoot + 7) << (chordRoot + 10) << (chordRoot + 14);
        } else if (qual == 1) {
            // dom9: [4, 7, 10, 14]
            notes << (chordRoot + 4) << (chordRoot + 7) << (chordRoot + 10) << (chordRoot + 14);
        } else {
            // dom7: [4, 7, 10, 12]
            notes << (chordRoot + 4) << (chordRoot + 7) << (chordRoot + 10) << (chordRoot + 12);
        }

        for (0 => int i; i < notes.cap(); i++) {
            clampVel(vel + Math.random2(-5, 5)) => int nv;
            patch.noteOn(clampMidi(notes[i]), nv, d);
        }
    }

    fun void playPianoLeftHand(int lhRoot, int nextLhRoot, int qual, int bar, int s, dur stepDur, dur remain)
    {
        4 => int third;
        7 => int fifth;
        9 => int sixth;
        10 => int b7;
        if (qual == 2) {
            // dim7
            3 => third;
            6 => fifth;
            9 => sixth;
        } else if (qual == 3) {
            // min7
            3 => third;
            7 => fifth;
            7 => sixth;
            10 => b7;
        }

        stepDur => dur d;
        if (numberOfMeasures == 12 && bar == 10) {
            // Bar 11 turnaround walkdown: octave -> b7 -> 6 -> b6 over root pedal
            if (s == 0 || s == 3 || s == 6 || s == 9) {
                stepDur * 2.4 => d;
                if (d > remain) remain => d;
                if (d >= 15::ms) {
                    (s == 0 ? 12 : (s == 3 ? 10 : (s == 6 ? 9 : 8))) => int stepInt;
                    patch.noteOn(clampMidi(lhRoot + stepInt), clampVel(baseVel - 8 + Math.random2(-4, 4)), d);
                    if (s == 0 || s == 6) {
                        patch.noteOn(clampMidi(lhRoot), clampVel(baseVel - 12 + Math.random2(-4, 4)), d);
                    }
                }
            }
            return;
        }
        if (numberOfMeasures == 12 && bar == 11) {
            // Bar 12 V7 walking turnaround + chromatic approach
            if (s == 0 || s == 3 || s == 6 || s == 9) {
                stepDur * 2.2 => d;
                if (d > remain) remain => d;
                if (d >= 15::ms) {
                    (s == 0 ? lhRoot : (s == 3 ? lhRoot + third : (s == 6 ? lhRoot + fifth : nextLhRoot - 1))) => int n;
                    patch.noteOn(clampMidi(n), clampVel(baseVel - 8 + Math.random2(-4, 4)), d);
                }
            } else if (s == 11) {
                stepDur * 0.9 => d;
                if (d > remain) remain => d;
                if (d >= 15::ms) {
                    patch.noteOn(clampMidi(nextLhRoot - 1), clampVel(baseVel - 14 + Math.random2(-4, 4)), d);
                }
            }
            return;
        }

        // Standard bars: rocking Chicago blues shuffle/stride left hand
        if (s == 0) {
            stepDur * 2.2 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot), clampVel(baseVel - 6 + Math.random2(-4, 4)), d);
                patch.noteOn(clampMidi(lhRoot + fifth), clampVel(baseVel - 12 + Math.random2(-4, 4)), d);
            }
        } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.80) {
            stepDur * 0.85 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot), clampVel(baseVel - 16 + Math.random2(-4, 4)), d);
                patch.noteOn(clampMidi(lhRoot + sixth), clampVel(baseVel - 18 + Math.random2(-4, 4)), d);
            }
        } else if (s == 3) {
            stepDur * 1.9 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot + third), clampVel(baseVel - 10 + Math.random2(-4, 4)), d);
            }
        } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.70) {
            stepDur * 0.85 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot + sixth), clampVel(baseVel - 16 + Math.random2(-4, 4)), d);
            }
        } else if (s == 6) {
            stepDur * 2.1 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot), clampVel(baseVel - 8 + Math.random2(-4, 4)), d);
                patch.noteOn(clampMidi(lhRoot + fifth), clampVel(baseVel - 14 + Math.random2(-4, 4)), d);
            }
        } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.75) {
            stepDur * 0.85 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot), clampVel(baseVel - 16 + Math.random2(-4, 4)), d);
                patch.noteOn(clampMidi(lhRoot + b7), clampVel(baseVel - 18 + Math.random2(-4, 4)), d);
            }
        } else if (s == 9) {
            stepDur * 1.8 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(lhRoot + sixth), clampVel(baseVel - 10 + Math.random2(-4, 4)), d);
            }
        } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.65) {
            stepDur * 0.9 => d;
            if (d > remain) remain => d;
            if (d >= 15::ms) {
                patch.noteOn(clampMidi(nextLhRoot - 1), clampVel(baseVel - 12 + Math.random2(-4, 4)), d);
            }
        }
    }

    fun void play(SongContext song)
    {
        song.whole() / notesPerMeasure => dur stepDur;
        song.rootNote + octOffset * 12 => int base;
        song.rootNote - 12 => int lhBase;
        numberOfMeasures * notesPerMeasure => int totalSteps;

        for (0 => int bar; bar < numberOfMeasures; bar++) {
            roots[bar % roots.cap()] => int curR;
            roots[(bar + 1) % roots.cap()] => int nextR;
            quals[bar % quals.cap()] => int curQ;
            base + curR => int chordRoot;
            if (chordRoot > base + 7) { chordRoot - 12 => chordRoot; }
            lhBase + curR => int lhRoot;
            if (lhRoot > lhBase + 3) { lhRoot - 12 => lhRoot; }
            lhBase + nextR => int nextLhRoot;
            if (nextLhRoot > lhBase + 3) { nextLhRoot - 12 => nextLhRoot; }

            for (0 => int s; s < 12; s++) {
                if (song.restartRequested) return;
                bar * 12 + s => int absStep;
                (totalSteps - absStep) * stepDur => dur remain;

                false => int hit;
                0 => int offbeatMode;
                baseVel => int vel;
                stepDur => dur d;

                if (style == 0) {
                    // Rhythm guitar shuffle: chunky downbeats + swung 6th/b7th offbeats
                    if (s == 0 || s == 3 || s == 6 || s == 9) {
                        true => hit;
                        0 => offbeatMode;
                        (s == 0 || s == 6 ? baseVel + 4 : baseVel - 4) => vel;
                        stepDur * 1.65 => d;
                    } else if (s == 2 || s == 5 || s == 8 || s == 11) {
                        if (Math.random2f(0.0, 1.0) < 0.85) {
                            true => hit;
                            (s == 8 ? 2 : 1) => offbeatMode;
                            baseVel - 8 => vel;
                            stepDur * 0.85 => d;
                        }
                    }
                } else if (style == 1) {
                    // Piano blues comping: left-hand shuffle/stride + right-hand chord syncopations
                    playPianoLeftHand(lhRoot, nextLhRoot, curQ, bar, s, stepDur, remain);
                    if (s == 0) {
                        true => hit;
                        baseVel + 2 => vel;
                        stepDur * 3.5 => d;
                    } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.7) {
                        true => hit;
                        baseVel - 6 => vel;
                        stepDur * 2.2 => d;
                    } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.55) {
                        true => hit;
                        baseVel - 8 => vel;
                        stepDur * 2.0 => d;
                    } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.45) {
                        true => hit;
                        baseVel - 4 => vel;
                        stepDur * 1.0 => d;
                    }
                } else if (style == 2) {
                    // B-3 organ warm sustained swells (bar 1, or beat 1, plus turnaround push)
                    if (s == 0) {
                        true => hit;
                        baseVel => vel;
                        stepDur * 10.8 => d;
                    } else if (s == 11 && (bar == 3 || bar == 7 || bar == 11)) {
                        true => hit;
                        baseVel - 6 => vel;
                        stepDur * 0.95 => d;
                    }
                } else if (style == 3) {
                    // Wurli funky syncopated comp
                    if (s == 0 && Math.random2f(0.0, 1.0) < 0.85) {
                        true => hit;
                        baseVel => vel;
                        stepDur * 1.8 => d;
                    } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.65) {
                        true => hit;
                        baseVel - 10 => vel;
                        stepDur * 0.85 => d;
                    } else if (s == 6 && Math.random2f(0.0, 1.0) < 0.75) {
                        true => hit;
                        baseVel - 2 => vel;
                        stepDur * 2.2 => d;
                    } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.60) {
                        true => hit;
                        baseVel - 6 => vel;
                        stepDur * 0.95 => d;
                    }
                } else if (style == 4) {
                    // Stop-time hits for 4-bar Drum Solo (bars 1 & 3)
                    if ((bar == 0 || bar == 2) && s == 0) {
                        true => hit;
                        baseVel + 10 => vel;
                        stepDur * 2.2 => d;
                    }
                } else if (style == 5) {
                    // 5-bar outro chords (2-bar final hold)
                    if (bar < 3 && (s == 0 || s == 6)) {
                        true => hit;
                        baseVel => vel;
                        stepDur * 5.0 => d;
                    } else if (bar == 3 && s == 0) {
                        true => hit;
                        baseVel + 6 => vel;
                        stepDur * 23.0 => d;
                    }
                }

                if (hit) {
                    if (d > remain) remain => d;
                    playVoicing(chordRoot, curQ, offbeatMode, vel, d);
                }
                song.advance(stepDur);
            }
        }
    }
}

// ============================================================
// BluesImprovPart: Blues-scale soloist with call-and-response phrasing
// ============================================================
class BluesImprovPart extends BluesPart
{
    int roots[];
    int personality; // 0=Lead Guitar, 1=Harmonica, 2=Piano, 3=B3 Organ, 4=Wurli, 5=CS-80 Synth
    int octOffset;
    int baseVel;
    int barMask[];   // 1=play, 0=rest (empty = play all bars)
    int isOutro;

    // A Blues Scale over 2 octaves: R, b3, 4, b5, 5, b7, 8, b10, 11, #11, 12, b14, 15
    int bluesScale[];
    int curIdx;
    int dir;

    fun BluesImprovPart(Patch p, int r[], int numBars, int pers, int oct, int vel, int mask[], int outro)
    {
        initPart(p);
        ((pers == 2 || pers == 4) && !outro ? 24 : 12) => notesPerMeasure;
        numBars => numberOfMeasures;
        r @=> roots;
        pers => personality;
        oct => octOffset;
        vel => baseVel;
        mask @=> barMask;
        outro => isOutro;

        [0, 3, 5, 6, 7, 10, 12, 15, 17, 18, 19, 22, 24] @=> bluesScale;
        4 => curIdx; // Start around the 5th (E)
        1 => dir;
    }

    fun int isChordToneInterval(int semitone, int chordRoot)
    {
        (semitone - chordRoot + 120) % 12 => int rel;
        return (rel == 0 || rel == 4 || rel == 7 || rel == 10);
    }

    fun int pickNextScaleIndex(int bar, int step, int chordRoot)
    {
        Math.random2f(0.0, 1.0) => float r;
        if (r < 0.14) {
            // Repeat current pitch for rhythmic blues hook
            return curIdx;
        }
        if (Math.random2f(0.0, 1.0) < 0.22) {
            -dir => dir;
        }
        // Keep inside comfortable soloist range (2..11)
        if (curIdx <= 1) { 1 => dir; }
        if (curIdx >= bluesScale.cap() - 2) { -1 => dir; }

        1 => int delta;
        if (Math.random2f(0.0, 1.0) < 0.24) {
            2 => delta;
        } else if (Math.random2f(0.0, 1.0) < 0.08) {
            3 => delta;
        }
        curIdx + dir * delta => int nextIdx;
        if (nextIdx < 0) 0 => nextIdx;
        if (nextIdx >= bluesScale.cap()) bluesScale.cap() - 1 => nextIdx;

        // Nudge downbeats toward chord tones for melodic grounding
        if (step == 0 || step == 6) {
            if (!isChordToneInterval(bluesScale[nextIdx], chordRoot)) {
                for (-1 => int off; off <= 1; 2 +=> off) {
                    nextIdx + off => int cand;
                    if (cand >= 0 && cand < bluesScale.cap() && isChordToneInterval(bluesScale[cand], chordRoot)) {
                        cand => nextIdx;
                        break;
                    }
                }
            }
        }
        nextIdx => curIdx;
        return curIdx;
    }

    fun int pickPassingMidi(int soloBase, int chordRoot, int lastMidi)
    {
        if (lastMidi < 0) return soloBase + bluesScale[curIdx];
        ((lastMidi - soloBase) % 12 + 12) % 12 => int pc;
        if (dir > 0 && pc == 3 && chordRoot == 0) return lastMidi + 1;
        if (dir > 0 && pc == 5) return lastMidi + 1;
        if (dir < 0 && pc == 7) return lastMidi - 1;
        curIdx + dir => int nextIdx;
        if (nextIdx < 0) 0 => nextIdx;
        if (nextIdx >= bluesScale.cap()) bluesScale.cap() - 1 => nextIdx;
        nextIdx => curIdx;
        return soloBase + bluesScale[nextIdx];
    }

    fun void pickGracePair(int soloBase, int targetChordRoot, int outPair[])
    {
        Math.random2(0, 2) => int kind;
        0 => int semi;
        if (kind == 0) targetChordRoot + 3 => semi;
        else if (kind == 1) targetChordRoot + 6 => semi;
        else targetChordRoot + 11 => semi;
        while (semi > 17) { 12 -=> semi; }
        while (semi < 3) { 12 +=> semi; }
        soloBase + semi => outPair[0];
        soloBase + semi + 1 => outPair[1];
    }

    fun void pickTrillPair(int soloBase, int chordRoot, int outPair[])
    {
        Math.random2(0, 3) => int kind;
        if (kind == 0) {
            soloBase + 17 => outPair[0];
            soloBase + 19 => outPair[1];
        } else if (kind == 1) {
            soloBase + 10 => outPair[0];
            soloBase + 12 => outPair[1];
        } else if (kind == 2) {
            soloBase + 6 => outPair[0];
            soloBase + 7 => outPair[1];
        } else {
            soloBase + 15 => outPair[0];
            soloBase + (chordRoot == 0 ? 16 : 17) => outPair[1];
        }
    }

    fun void playBoogieLeftHand(int lhStyle, int lhRoot, int nextLhRoot, int bar, int s, dur stepDur, dur remain)
    {
        if (s % 3 == 1) return;
        (s / 3) * 2 + (s % 3 == 2 ? 1 : 0) => int bi;
        (s % 3 == 0) => int isDown;
        (isDown ? stepDur * 1.65 : stepDur * 0.85) => dur d;
        if (d > remain) remain => d;
        if (d < 15::ms) return;

        (isDown ? baseVel - 20 : baseVel - 30) => int v;

        if (numberOfMeasures == 12 && bar == 10) {
            // Bar 11 turnaround walkdown over pedal root
            [12, 12, 10, 10, 9, 9, 8, 8] @=> int walkDown[];
            patch.noteOn(clampMidi(lhRoot + walkDown[bi]), clampVel(v + Math.random2(-4, 4)), d);
            if (isDown) {
                patch.noteOn(clampMidi(lhRoot), clampVel(v - 6 + Math.random2(-4, 4)), d);
            }
            return;
        }
        if (numberOfMeasures == 12 && bar == 11) {
            // Bar 12 rising V7 turnaround + chromatic approach into bar 1
            [0, 0, 4, 4, 7, 7, 10, 10] @=> int vWalk[];
            (bi == 7 ? nextLhRoot - 1 : lhRoot + vWalk[bi]) => int n;
            patch.noteOn(clampMidi(n), clampVel(v + Math.random2(-4, 4)), d);
            if (bi == 0) {
                patch.noteOn(clampMidi(lhRoot + 7), clampVel(v - 8 + Math.random2(-4, 4)), d);
            }
            return;
        }

        if (lhStyle == 0) {
            // Classic Eight-to-the-Bar Boogie Shuffle (Pinetop Perkins / Albert Ammons)
            [7, 7, 9, 9, 10, 10, 9, 9] @=> int upper[];
            patch.noteOn(clampMidi(lhRoot), clampVel(v + Math.random2(-4, 4)), d);
            patch.noteOn(clampMidi(lhRoot + upper[bi]), clampVel(v - 4 + Math.random2(-4, 4)), d);
        } else if (lhStyle == 1) {
            // Honky-Tonk Walking Boogie (Meade Lux Lewis / Pete Johnson)
            [0, 0, 4, 4, 7, 7, 9, 10] @=> int walk[];
            patch.noteOn(clampMidi(lhRoot + walk[bi]), clampVel(v + 2 + Math.random2(-4, 4)), d);
            if (bi == 0) {
                patch.noteOn(clampMidi(lhRoot + 12), clampVel(v - 10 + Math.random2(-4, 4)), d);
            }
        } else {
            // Rolling Arpeggiated Boogie (Pine Top's Boogie / Otis Spann)
            [0, 4, 7, 9, 10, 9, 7, 4] @=> int roll[];
            patch.noteOn(clampMidi(lhRoot + roll[bi]), clampVel(v + 2 + Math.random2(-4, 4)), d);
            if (bi == 0) {
                patch.noteOn(clampMidi(lhRoot + 7), clampVel(v - 8 + Math.random2(-4, 4)), d);
            }
        }
    }

    fun void lhHit(int midi, int vel, dur d, dur remain)
    {
        if (d > remain) remain => d;
        if (d < 15::ms) return;
        patch.noteOn(clampMidi(midi), clampVel(vel + Math.random2(-4, 4)), d);
    }

    fun void playWurliFunkLeftHand(int lhStyle, int lhBase, int chordRoot, int nextChordRoot, int bar, int s, dur stepDur, dur remain)
    {
        lhBase + chordRoot => int wRoot;
        lhBase + chordRoot + 4 => int g3;
        if (g3 > lhBase + 13) { 12 -=> g3; }
        lhBase + chordRoot + 10 => int g7;
        if (g7 > lhBase + 13) { 12 -=> g7; }
        lhBase + nextChordRoot - 1 => int approach;
        baseVel - 22 => int v;

        if (numberOfMeasures == 12 && bar == 10) {
            if (s == 0 || s == 3 || s == 6 || s == 9) {
                [12, 10, 9, 8] @=> int walkDown[];
                stepDur * 1.9 => dur d;
                lhHit(wRoot + walkDown[s / 3], v, d, remain);
                lhHit(wRoot, v - 6, d, remain);
            }
            return;
        }
        if (numberOfMeasures == 12 && bar == 11) {
            if (s == 0) {
                stepDur * 2.2 => dur d;
                lhHit(wRoot, v, d, remain);
                lhHit(g3, v - 4, d, remain);
                lhHit(g7, v - 6, d, remain);
            } else if (s == 5) {
                stepDur * 0.90 => dur d;
                lhHit(g3, v - 4, d, remain);
                lhHit(g7, v - 4, d, remain);
            } else if (s == 8) {
                stepDur * 1.0 => dur d;
                lhHit(g3, v - 2, d, remain);
                lhHit(g7, v - 2, d, remain);
            } else if (s == 11) {
                lhHit(approach, v - 6, stepDur * 0.85, remain);
            }
            return;
        }

        if (lhStyle == 0) {
            // Ray Charles "What'd I Say" syncopated riff
            if (s == 0) {
                lhHit(wRoot, v, stepDur * 1.6, remain);
                lhHit(g3, v - 4, stepDur * 1.6, remain);
            } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.75) {
                lhHit(g7, v - 10, stepDur * 0.80, remain);
            } else if (s == 3 && Math.random2f(0.0, 1.0) < 0.85) {
                lhHit(g3, v - 4, stepDur * 0.95, remain);
                lhHit(g7, v - 4, stepDur * 0.95, remain);
            } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.80) {
                lhHit(g3, v - 2, stepDur * 1.35, remain);
                lhHit(g7, v - 2, stepDur * 1.35, remain);
            } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.70) {
                lhHit(wRoot, v - 8, stepDur * 0.85, remain);
            } else if (s == 9 && Math.random2f(0.0, 1.0) < 0.75) {
                lhHit(g3, v - 4, stepDur * 1.1, remain);
                lhHit(g7, v - 4, stepDur * 1.1, remain);
            } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.65) {
                lhHit((nextChordRoot != chordRoot ? approach : wRoot + 10), v - 8, stepDur * 0.85, remain);
            }
        } else if (lhStyle == 1) {
            // Dirty pocket shell comping
            if (s == 0) {
                lhHit(wRoot, v + 2, stepDur * 1.5, remain);
            } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.80) {
                lhHit(g3, v - 8, stepDur * 0.75, remain);
                lhHit(g7, v - 8, stepDur * 0.75, remain);
            } else if (s == 6 && Math.random2f(0.0, 1.0) < 0.85) {
                lhHit(wRoot, v, stepDur * 1.4, remain);
                lhHit(g3, v - 4, stepDur * 1.4, remain);
                lhHit(g7, v - 6, stepDur * 1.4, remain);
            } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.70) {
                lhHit(g3, v - 10, stepDur * 0.80, remain);
                lhHit(g7, v - 10, stepDur * 0.80, remain);
            } else if (s == 10 && Math.random2f(0.0, 1.0) < 0.40) {
                lhHit(g3, v - 8, stepDur * 0.75, remain);
                lhHit(g7, v - 8, stepDur * 0.75, remain);
            } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.65) {
                if (nextChordRoot != chordRoot) {
                    lhHit(approach, v - 6, stepDur * 0.90, remain);
                } else {
                    lhHit(g3, v - 6, stepDur * 0.90, remain);
                    lhHit(g7, v - 6, stepDur * 0.90, remain);
                }
            }
        } else {
            // Soul-blues sliding b3->3->5->6->b7 groove
            if (s == 0) {
                lhHit(wRoot, v + 2, stepDur * 1.7, remain);
                lhHit(wRoot + 7, v - 4, stepDur * 1.7, remain);
            } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.80) {
                lhHit(wRoot + 3, v - 10, stepDur * 0.80, remain);
            } else if (s == 3) {
                lhHit(wRoot + 4, v - 2, stepDur * 1.5, remain);
                lhHit(wRoot + 7, v - 6, stepDur * 1.5, remain);
            } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.75) {
                lhHit(wRoot + 9, v - 8, stepDur * 0.85, remain);
            } else if (s == 6) {
                lhHit(wRoot + 10, v, stepDur * 1.6, remain);
                lhHit(g3, v - 6, stepDur * 1.6, remain);
            } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.70) {
                lhHit(wRoot + 9, v - 10, stepDur * 0.80, remain);
            } else if (s == 9) {
                lhHit(wRoot + 7, v - 4, stepDur * 1.4, remain);
                lhHit(g7, v - 8, stepDur * 1.4, remain);
            } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.70) {
                lhHit((nextChordRoot != chordRoot ? approach : wRoot + 10), v - 8, stepDur * 0.85, remain);
            }
        }
    }

    fun void play(SongContext song)
    {
        (notesPerMeasure == 24) => int isDoubleTime;
        song.whole() / notesPerMeasure => dur tickDur;
        song.whole() / 12 => dur tripletDur;
        song.rootNote + octOffset * 12 => int soloBase;
        song.rootNote - 12 => int lhBase;
        numberOfMeasures * notesPerMeasure => int totalSteps;

        // Reset phrasing state cleanly at start of fragment
        (personality == 1 ? 5 : 4) => curIdx;
        1 => dir;
        Math.random2(0, 2) => int boogieLhStyle;

        // Decide phrase density per 2-bar pair
        1 => int phraseActive;

        // Double-time ornament tracking (Piano Boogie & Wurli Funk)
        0 => int trillRemain;
        0 => int trillStep;
        0 => int trillCount;
        0 => int nextTrillBar;
        int trillPair[2];
        int gracePair[2];
        -1 => int pendingResolveMidi;
        -1 => int lastPlayedMidi;
        -10 => int lastExtraTick;
        0 => int holdNextPassingLanding;
        -1 => int holdUntilTick;

        for (0 => int bar; bar < numberOfMeasures; bar++) {
            roots[bar % roots.cap()] => int chordRoot;
            roots[(bar + 1) % roots.cap()] => int nextR;
            lhBase + chordRoot => int lhRoot;
            if (lhRoot > lhBase + 3) { lhRoot - 12 => lhRoot; }
            lhBase + nextR => int nextLhRoot;
            if (nextLhRoot > lhBase + 3) { nextLhRoot - 12 => nextLhRoot; }
            true => int barEnabled;
            if (barMask != null && barMask.cap() > 0) {
                barMask[bar % barMask.cap()] != 0 => barEnabled;
            }

            // Pick a fresh phrase style at the start of every 2 bars
            if (bar % 2 == 0) {
                Math.random2(0, 2) => phraseActive; // 0=lyrical, 1=triplet flurry, 2=syncopated call
            }

            // Classic blues turnaround signature in bar 11-12
            [12, 10, 9, 8, 7, 5, 3, 4] @=> int turnaroundOffsets[];
            0 => int extraNotesThisBar;

            for (0 => int tick; tick < notesPerMeasure; tick++) {
                if (song.restartRequested) return;
                bar * notesPerMeasure + tick => int absTick;
                (totalSteps - absTick) * tickDur => dur remain;
                (!isDoubleTime || tick % 2 == 0) => int isMainStep;
                (isDoubleTime ? tick / 2 : tick) => int s;

                if (!barEnabled) {
                    0 => trillRemain;
                    -1 => pendingResolveMidi;
                    0 => holdNextPassingLanding;
                    -1 => holdUntilTick;
                    song.advance(tickDur);
                    continue;
                }

                if (personality == 2 && !isOutro && isMainStep) {
                    playBoogieLeftHand(boogieLhStyle, lhRoot, nextLhRoot, bar, s, tripletDur, remain);
                } else if (personality == 4 && !isOutro && isMainStep) {
                    playWurliFunkLeftHand(boogieLhStyle, lhBase, chordRoot, nextR, bar, s, tripletDur, remain);
                }

                false => int playNote;
                -1 => int midiNote;
                baseVel => int vel;
                tripletDur * 1.4 => dur ndur;
                false => int addDoubleStop;

                if (isDoubleTime && trillRemain > 0) {
                    true => playNote;
                    (trillStep % 2 == 0 ? trillPair[0] : trillPair[1]) => midiNote;
                    if (trillRemain == 1) {
                        baseVel - 6 + Math.random2(-3, 3) => vel;
                        tripletDur * 2.6 => ndur;
                        absTick + 4 => holdUntilTick;
                    } else {
                        (trillStep == 0 ? baseVel - 16 : baseVel - 20) + Math.random2(-3, 3) => vel;
                        tickDur * 0.90 => ndur;
                    }
                    trillStep++;
                    trillRemain--;
                } else if (isDoubleTime && isMainStep && pendingResolveMidi > 0) {
                    true => playNote;
                    pendingResolveMidi => midiNote;
                    -1 => pendingResolveMidi;
                    baseVel + 6 + Math.random2(-4, 4) => vel;
                    tripletDur * 2.2 => ndur;
                    if (Math.random2f(0.0, 1.0) < 0.20) {
                        true => addDoubleStop;
                    }
                } else if (isDoubleTime && isMainStep && holdNextPassingLanding) {
                    0 => holdNextPassingLanding;
                    true => playNote;
                    pickNextScaleIndex(bar, s, chordRoot) => int idx;
                    bluesScale[idx] => int semitone;
                    if (dir > 0 && (semitone % 12) == 3 && chordRoot == 0 && Math.random2f(0.0, 1.0) < 0.35) {
                        semitone + 1 => semitone;
                    }
                    soloBase + semitone => midiNote;
                    (s % 3 == 0 ? baseVel + 4 : baseVel - 4) + Math.random2(-5, 5) => vel;
                    (tick >= 20 ? tripletDur * 2.0 : tripletDur * 2.5) => ndur;
                    absTick + 3 => holdUntilTick;
                } else if (isMainStep) {
                    if (isDoubleTime && !(numberOfMeasures == 12 && bar >= 10) && trillCount < 2 && bar >= nextTrillBar &&
                        absTick >= holdUntilTick) {
                        (bar % 2 == 1 && s >= 4 && s <= 8) => int restNow;
                        if (!restNow && (tick == 0 || tick == 12)) {
                            0.0 => float trillProb;
                            if ((bar == 4 || bar == 8) && tick == 0) 0.38 => trillProb;
                            else if (bar % 2 == 0 && tick == 12) 0.22 => trillProb;
                            if (trillProb > 0.0 && Math.random2f(0.0, 1.0) < trillProb) {
                                pickTrillPair(soloBase, chordRoot, trillPair);
                                true => playNote;
                                trillPair[0] => midiNote;
                                baseVel - 16 + Math.random2(-3, 3) => vel;
                                tickDur * 0.90 => ndur;
                                1 => trillStep;
                                6 => trillRemain;
                                trillCount++;
                                bar + 4 => nextTrillBar;
                            }
                        }
                    }

                    if (!playNote) {
                        if (isOutro) {
                            // Outro tag: descending blues sigh in bar 1-2, final bend in bar 3-4
                            if (bar == 0 && (s == 0 || s == 3 || s == 6 || s == 9)) {
                                true => playNote;
                                soloBase + bluesScale[6 - (s / 3)] => midiNote;
                                tripletDur * 2.5 => ndur;
                            } else if (bar == 1 && (s == 0 || s == 5 || s == 9)) {
                                true => playNote;
                                soloBase + (s == 0 ? 5 : (s == 5 ? 3 : 4)) => midiNote;
                                tripletDur * 3.0 => ndur;
                            } else if (bar == 2 && s == 0) {
                                true => playNote;
                                soloBase + 12 => midiNote;
                                tripletDur * 8.0 => ndur;
                            }
                        } else if (numberOfMeasures == 12 && bar == 10 && (s == 0 || s == 3 || s == 6 || s == 9)) {
                            // Bar 11 turnaround melodic descent
                            true => playNote;
                            soloBase + turnaroundOffsets[s / 3] => midiNote;
                            baseVel + 4 => vel;
                            tripletDur * 2.6 => ndur;
                        } else if (numberOfMeasures == 12 && bar == 11 && (s == 0 || s == 5 || s == 9)) {
                            // Bar 12 turnaround resolve
                            true => playNote;
                            soloBase + (s == 0 ? 7 : (s == 5 ? 10 : 12)) => midiNote;
                            (s == 0 ? baseVel + 4 : baseVel - 4) => vel;
                            tripletDur * (s == 0 ? 4.2 : (isDoubleTime && s == 9 ? 3.0 : 2.4)) => ndur;
                        } else {
                            // 2-bar Call and Response structure:
                            // Even bars (bar % 2 == 0): Call phrase
                            // Odd bars (bar % 2 == 1): Resolve on beat 1-2, breathe beats 2.5-3, optional pickup on step 9..11
                            (bar % 2 == 1) => int isResponseBar;
                            false => int inBreathingRest;
                            if ((isResponseBar && s >= 4 && s <= 8) || (isDoubleTime && absTick < holdUntilTick)) {
                                true => inBreathingRest;
                            }

                            if (!inBreathingRest) {
                                0.0 => float p;
                                if (personality == 1) {
                                    // Harmonica: sustained wails & expressive pauses
                                    if (s == 0) 0.85 => p;
                                    else if (s == 2 || s == 5 || s == 8) 0.45 => p;
                                    else if (s == 3 || s == 6 || s == 9) 0.55 => p;
                                    else if (s == 11) 0.40 => p;
                                    else 0.15 => p;
                                } else if (personality == 3) {
                                    // B-3 Organ: Jimmy Smith triplet runs
                                    if (s % 3 == 0) 0.80 => p;
                                    else if (s % 3 == 2) 0.65 => p;
                                    else if (phraseActive == 1) 0.55 => p;
                                    else 0.15 => p;
                                } else if (personality == 5) {
                                    // CS-80 Synth: soaring lyrical lines
                                    if (s == 0 || s == 6) 0.85 => p;
                                    else if (s == 2 || s == 5 || s == 9) 0.50 => p;
                                    else 0.20 => p;
                                } else {
                                    // Lead Guitar / Piano / Wurli: swung blues licks
                                    if (s == 0 || s == 6) 0.82 => p;
                                    else if (s == 2 || s == 5 || s == 8 || s == 11) 0.68 => p;
                                    else if (s == 3 || s == 9) 0.58 => p;
                                    else if (phraseActive == 1) 0.48 => p;
                                    else 0.12 => p;
                                }

                                if (isResponseBar && s >= 1 && s <= 3) {
                                    p * 0.6 => p;
                                }

                                if (Math.random2f(0.0, 1.0) < p) {
                                    true => playNote;
                                    pickNextScaleIndex(bar, s, chordRoot) => int idx;
                                    bluesScale[idx] => int semitone;

                                    // Blues b3 -> maj3 sweetening on A7 or D7 when ascending
                                    if (dir > 0 && (semitone % 12) == 3 && chordRoot == 0 && Math.random2f(0.0, 1.0) < 0.35) {
                                        semitone + 1 => semitone;
                                    }
                                    soloBase + semitone => midiNote;

                                    // Dynamic phrasing
                                    (s % 3 == 0 ? baseVel + 6 : baseVel - 6) + Math.random2(-6, 6) => vel;

                                    // Duration by personality and phrasing
                                    if (personality == 1 || personality == 5) {
                                        // Harmonica / CS-80 hold long singing notes on downbeats
                                        (s == 0 || s == 6 ? tripletDur * 4.2 : tripletDur * 1.6) => ndur;
                                    } else if (isResponseBar && s == 0) {
                                        tripletDur * 3.8 => ndur;
                                    } else if (s % 3 == 0 && Math.random2f(0.0, 1.0) < 0.35) {
                                        tripletDur * 2.6 => ndur;
                                    } else {
                                        tripletDur * 0.92 => ndur;
                                    }

                                    // Guitar / Piano / Wurli double-stop peak accent
                                    if ((personality == 0 || personality == 2 || personality == 4) &&
                                        (s == 0 || s == 6) && Math.random2f(0.0, 1.0) < 0.25) {
                                        true => addDoubleStop;
                                    }
                                }
                            }
                        }
                    }
                } else {
                    if (numberOfMeasures == 12 && bar == 11 && tick == 17) {
                        if (Math.random2f(0.0, 1.0) < 0.50) {
                            true => playNote;
                            soloBase + 11 => midiNote;
                            baseVel - 20 => vel;
                            tickDur * 0.85 => ndur;
                        }
                    } else if (!(numberOfMeasures == 12 && bar >= 10)) {
                        ((bar % 2 == 1) && s >= 4 && s <= 8) => int inBreathingRest;
                        if (!inBreathingRest && absTick >= holdUntilTick &&
                            extraNotesThisBar < 2 && absTick >= lastExtraTick + 4) {
                            if ((tick == 11 || (tick == 23 && bar < 9)) && Math.random2f(0.0, 1.0) < 0.24) {
                                (tick == 23 ? nextR : chordRoot) => int targetR;
                                pickGracePair(soloBase, targetR, gracePair);
                                true => playNote;
                                gracePair[0] => midiNote;
                                gracePair[1] => pendingResolveMidi;
                                baseVel - 6 + Math.random2(-3, 3) => vel;
                                tickDur * 0.85 => ndur;
                                extraNotesThisBar++;
                                absTick => lastExtraTick;
                            } else if ((tick == 5 || tick == 17) && Math.random2f(0.0, 1.0) < 0.10) {
                                true => playNote;
                                pickPassingMidi(soloBase, chordRoot, lastPlayedMidi) => midiNote;
                                baseVel + 2 + Math.random2(-4, 4) => vel;
                                tickDur * 0.80 => ndur;
                                extraNotesThisBar++;
                                absTick => lastExtraTick;
                            } else if ((tick == 3 || tick == 7 || tick == 9 || tick == 15 || tick == 19 || tick == 21) &&
                                       Math.random2f(0.0, 1.0) < (phraseActive == 1 ? 0.18 : 0.11)) {
                                true => playNote;
                                pickPassingMidi(soloBase, chordRoot, lastPlayedMidi) => midiNote;
                                baseVel - 22 + Math.random2(-4, 4) => vel;
                                tickDur * 0.90 => ndur;
                                extraNotesThisBar++;
                                absTick => lastExtraTick;
                                1 => holdNextPassingLanding;
                            }
                        }
                    }
                }

                if (playNote && midiNote > 0) {
                    midiNote => lastPlayedMidi;
                    if (ndur > remain) remain => ndur;
                    if (ndur >= 15::ms) {
                        patch.noteOn(clampMidi(midiNote), clampVel(vel), ndur);
                        if (addDoubleStop) {
                            // Add a 4th or 5th below/above for bluesy double-stop bite
                            patch.noteOn(clampMidi(midiNote - 5), clampVel(vel - 14), ndur);
                        }
                    }
                }
                song.advance(tickDur);
            }
        }
    }
}

// ============================================================
// BluesDrumPart: SH-4d Blues Shuffle, Ride, Texas, Drum Solo, Outro
// ============================================================
class BluesDrumPart extends BluesPart
{
    int style; // 0=Chicago shuffle, 1=laid-back ride, 2=Texas shuffle, 3=4-bar Drum Break (24-step sextuplet grid), 4=outro

    fun BluesDrumPart(Patch p, int numBars, int st)
    {
        initPart(p);
        (st == 3 ? 24 : 12) => notesPerMeasure;
        numBars => numberOfMeasures;
        st => style;
    }

    fun void hit(int drumNote, int vel, dur d)
    {
        if (d < 15::ms) return;
        patch.noteOn(drumNote, clampVel(vel + Math.random2(-4, 4)), d);
    }

    fun void play(SongContext song)
    {
        song.whole() / notesPerMeasure => dur stepDur;
        numberOfMeasures * notesPerMeasure => int totalSteps;
        Math.random2(0, 2) => int breakStyle;

        for (0 => int bar; bar < numberOfMeasures; bar++) {
            (style != 3 && style != 4 && (bar == 3 || bar == 7 || bar == 11)) => int isFillBar;

            for (0 => int s; s < notesPerMeasure; s++) {
                if (song.restartRequested) return;
                bar * notesPerMeasure + s => int absStep;
                (totalSteps - absStep) * stepDur => dur remain;
                stepDur * 0.85 => dur d;
                if (d > remain) remain => d;

                if (style == 3) {
                    // ── 4-Bar Blues/Funk/Soul Drum Breaks (24-step sextuplet grid) ──
                    if (breakStyle == 0) {
                        // Break 0: Purdie Shuffle Pocket Break (Bernard Purdie / Texas Blues)
                        if (bar == 0) {
                            if (s == 0) {
                                hit(DrumMachine.Cymbal(), 116, d);
                                hit(DrumMachine.BassDrum(), 120, d);
                            } else if (s == 4) {
                                hit(DrumMachine.ClosedHat(), 74, d);
                                hit(DrumMachine.SnareDrum(), 40, d);
                            } else if (s == 5) {
                                hit(DrumMachine.SnareDrum(), 46, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 116, d);
                                hit(DrumMachine.Clap(), 72, d);
                                hit(DrumMachine.ClosedHat(), 86, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 40, d);
                            } else if (s == 10) {
                                hit(DrumMachine.OpenHat(), 92, d);
                                hit(DrumMachine.BassDrum(), 106, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 88, d);
                                hit(DrumMachine.BassDrum(), 110, d);
                            } else if (s == 14) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                            } else if (s == 16) {
                                hit(DrumMachine.ClosedHat(), 78, d);
                                hit(DrumMachine.BassDrum(), 96, d);
                            } else if (s == 17) {
                                hit(DrumMachine.SnareDrum(), 48, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 120, d);
                                hit(DrumMachine.Clap(), 76, d);
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 20) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                            } else if (s == 22) {
                                hit(DrumMachine.ClosedHat(), 74, d);
                                hit(DrumMachine.BassDrum(), 94, d);
                            }
                        } else if (bar == 1) {
                            if (s == 0) {
                                hit(DrumMachine.BassDrum(), 116, d);
                                hit(DrumMachine.ClosedHat(), 92, d);
                            } else if (s == 2) {
                                hit(DrumMachine.SnareDrum(), 40, d);
                            } else if (s == 4) {
                                hit(DrumMachine.ClosedHat(), 76, d);
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 116, d);
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                                hit(DrumMachine.BassDrum(), 96, d);
                            } else if (s == 10) {
                                hit(DrumMachine.OpenHat(), 94, d);
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 90, d);
                                hit(DrumMachine.BassDrum(), 112, d);
                            } else if (s == 14) {
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 16) {
                                hit(DrumMachine.SnareDrum(), 104, d);
                            } else if (s == 18) {
                                hit(DrumMachine.HiTom(), 104, d);
                            } else if (s == 20) {
                                hit(DrumMachine.LowTom(), 108, d);
                            } else if (s == 21) {
                                hit(DrumMachine.SnareDrum(), 56, d);
                            } else if (s == 22) {
                                hit(DrumMachine.BassDrum(), 112, d);
                                hit(DrumMachine.OpenHat(), 92, d);
                            } else if (s == 23) {
                                hit(DrumMachine.SnareDrum(), 98, d);
                            }
                        } else if (bar == 2) {
                            if (s == 0) {
                                hit(DrumMachine.Cymbal(), 118, d);
                                hit(DrumMachine.BassDrum(), 122, d);
                            } else if (s == 4) {
                                hit(DrumMachine.SnareDrum(), 46, d);
                            } else if (s == 5) {
                                hit(DrumMachine.SnareDrum(), 62, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 118, d);
                                hit(DrumMachine.Clap(), 80, d);
                            } else if (s == 8) {
                                hit(DrumMachine.HiTom(), 98, d);
                            } else if (s == 10) {
                                hit(DrumMachine.BassDrum(), 110, d);
                            } else if (s == 12) {
                                hit(DrumMachine.HiTom(), 102, d);
                            } else if (s == 14) {
                                hit(DrumMachine.LowTom(), 108, d);
                            } else if (s == 16) {
                                hit(DrumMachine.BassDrum(), 112, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 118, d);
                                hit(DrumMachine.OpenHat(), 96, d);
                            } else if (s == 20) {
                                hit(DrumMachine.SnareDrum(), 48, d);
                                hit(DrumMachine.ClosedHat(), 80, d);
                            } else if (s == 22) {
                                hit(DrumMachine.BassDrum(), 108, d);
                            } else if (s == 23) {
                                hit(DrumMachine.SnareDrum(), 64, d);
                            }
                        } else {
                            if (s == 0) {
                                hit(DrumMachine.BassDrum(), 114, d);
                                hit(DrumMachine.ClosedHat(), 92, d);
                            } else if (s == 2) {
                                hit(DrumMachine.SnareDrum(), 52, d);
                            } else if (s == 4) {
                                hit(DrumMachine.ClosedHat(), 82, d);
                                hit(DrumMachine.BassDrum(), 98, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 114, d);
                                hit(DrumMachine.ClosedHat(), 90, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 68, d);
                            } else if (s == 10) {
                                hit(DrumMachine.SnareDrum(), 84, d);
                                hit(DrumMachine.OpenHat(), 92, d);
                            } else if (s == 12) {
                                hit(DrumMachine.SnareDrum(), 108, d);
                            } else if (s == 13) {
                                hit(DrumMachine.SnareDrum(), 96, d);
                            } else if (s == 14) {
                                hit(DrumMachine.HiTom(), 110, d);
                            } else if (s == 15) {
                                hit(DrumMachine.HiTom(), 102, d);
                            } else if (s == 16) {
                                hit(DrumMachine.LowTom(), 116, d);
                            } else if (s == 17) {
                                hit(DrumMachine.BassDrum(), 114, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 124, d);
                                hit(DrumMachine.Clap(), 88, d);
                                hit(DrumMachine.Cymbal(), 110, d);
                            } else if (s == 22) {
                                hit(DrumMachine.LowTom(), 114, d);
                                hit(DrumMachine.BassDrum(), 114, d);
                            } else if (s == 23) {
                                hit(DrumMachine.SnareDrum(), 120, d);
                                hit(DrumMachine.OpenHat(), 100, d);
                            }
                        }
                    } else if (breakStyle == 1) {
                        // Break 1: Funky Drummer / Impeach Break (Clyde Stubblefield Soul-Funk Pocket)
                        if (bar == 0) {
                            if (s == 0) {
                                hit(DrumMachine.Cymbal(), 116, d);
                                hit(DrumMachine.BassDrum(), 120, d);
                            } else if (s == 3) {
                                hit(DrumMachine.ClosedHat(), 76, d);
                            } else if (s == 4) {
                                hit(DrumMachine.BassDrum(), 96, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 116, d);
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 40, d);
                            } else if (s == 9) {
                                hit(DrumMachine.ClosedHat(), 72, d);
                            } else if (s == 10) {
                                hit(DrumMachine.SnareDrum(), 44, d);
                                hit(DrumMachine.OpenHat(), 90, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 90, d);
                                hit(DrumMachine.BassDrum(), 108, d);
                            } else if (s == 14) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                            } else if (s == 15) {
                                hit(DrumMachine.BassDrum(), 102, d);
                                hit(DrumMachine.ClosedHat(), 76, d);
                            } else if (s == 16) {
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 118, d);
                                hit(DrumMachine.Clap(), 76, d);
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 20) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                            } else if (s == 21) {
                                hit(DrumMachine.ClosedHat(), 74, d);
                            } else if (s == 22) {
                                hit(DrumMachine.SnareDrum(), 46, d);
                                hit(DrumMachine.OpenHat(), 86, d);
                            }
                        } else if (bar == 1) {
                            if (s == 0) {
                                hit(DrumMachine.BassDrum(), 118, d);
                                hit(DrumMachine.ClosedHat(), 92, d);
                            } else if (s == 2) {
                                hit(DrumMachine.SnareDrum(), 38, d);
                            } else if (s == 3) {
                                hit(DrumMachine.ClosedHat(), 74, d);
                            } else if (s == 4) {
                                hit(DrumMachine.BassDrum(), 104, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 116, d);
                                hit(DrumMachine.ClosedHat(), 86, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                            } else if (s == 10) {
                                hit(DrumMachine.SnareDrum(), 108, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 86, d);
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 14) {
                                hit(DrumMachine.BassDrum(), 110, d);
                            } else if (s == 16) {
                                hit(DrumMachine.OpenHat(), 94, d);
                                hit(DrumMachine.SnareDrum(), 46, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 120, d);
                                hit(DrumMachine.Clap(), 80, d);
                                hit(DrumMachine.ClosedHat(), 90, d);
                            } else if (s == 20) {
                                hit(DrumMachine.HiTom(), 102, d);
                            } else if (s == 22) {
                                hit(DrumMachine.LowTom(), 106, d);
                                hit(DrumMachine.BassDrum(), 104, d);
                            }
                        } else if (bar == 2) {
                            if (s == 0) {
                                hit(DrumMachine.Cymbal(), 118, d);
                                hit(DrumMachine.BassDrum(), 122, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 116, d);
                                hit(DrumMachine.ClosedHat(), 90, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 10) {
                                hit(DrumMachine.BassDrum(), 108, d);
                                hit(DrumMachine.OpenHat(), 92, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 14) {
                                hit(DrumMachine.SnareDrum(), 106, d);
                            } else if (s == 15) {
                                hit(DrumMachine.SnareDrum(), 48, d);
                            } else if (s == 16) {
                                hit(DrumMachine.BassDrum(), 110, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 120, d);
                                hit(DrumMachine.Clap(), 82, d);
                            } else if (s == 20) {
                                hit(DrumMachine.SnareDrum(), 46, d);
                            } else if (s == 21) {
                                hit(DrumMachine.HiTom(), 100, d);
                            } else if (s == 22) {
                                hit(DrumMachine.LowTom(), 106, d);
                            } else if (s == 23) {
                                hit(DrumMachine.BassDrum(), 110, d);
                            }
                        } else {
                            if (s == 0) {
                                hit(DrumMachine.BassDrum(), 116, d);
                                hit(DrumMachine.Cymbal(), 110, d);
                            } else if (s == 2) {
                                hit(DrumMachine.SnareDrum(), 46, d);
                            } else if (s == 4) {
                                hit(DrumMachine.ClosedHat(), 82, d);
                                hit(DrumMachine.BassDrum(), 100, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 116, d);
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 48, d);
                            } else if (s == 10) {
                                hit(DrumMachine.SnareDrum(), 108, d);
                                hit(DrumMachine.OpenHat(), 94, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 88, d);
                                hit(DrumMachine.BassDrum(), 108, d);
                            } else if (s == 14) {
                                hit(DrumMachine.SnareDrum(), 96, d);
                            } else if (s == 15) {
                                hit(DrumMachine.SnareDrum(), 84, d);
                            } else if (s == 16) {
                                hit(DrumMachine.SnareDrum(), 112, d);
                            } else if (s == 18) {
                                hit(DrumMachine.HiTom(), 110, d);
                            } else if (s == 19) {
                                hit(DrumMachine.SnareDrum(), 88, d);
                            } else if (s == 20) {
                                hit(DrumMachine.LowTom(), 114, d);
                            } else if (s == 21) {
                                hit(DrumMachine.BassDrum(), 112, d);
                            } else if (s == 22) {
                                hit(DrumMachine.SnareDrum(), 122, d);
                                hit(DrumMachine.Clap(), 86, d);
                            } else if (s == 23) {
                                hit(DrumMachine.OpenHat(), 100, d);
                            }
                        }
                    } else {
                        // Break 2: Swamp Bonham / Dynamic Drop-Down Break ("When The Levee Breaks" + Bonham Triplets)
                        if (bar == 0) {
                            if (s == 0) {
                                hit(DrumMachine.Cymbal(), 118, d);
                                hit(DrumMachine.BassDrum(), 122, d);
                            } else if (s == 4) {
                                hit(DrumMachine.BassDrum(), 108, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 120, d);
                                hit(DrumMachine.Clap(), 78, d);
                                hit(DrumMachine.OpenHat(), 84, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 42, d);
                            } else if (s == 10) {
                                hit(DrumMachine.ClosedHat(), 86, d);
                                hit(DrumMachine.BassDrum(), 104, d);
                            } else if (s == 12) {
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 14) {
                                hit(DrumMachine.BassDrum(), 112, d);
                            } else if (s == 16) {
                                hit(DrumMachine.BassDrum(), 102, d);
                                hit(DrumMachine.ClosedHat(), 80, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 122, d);
                                hit(DrumMachine.Clap(), 82, d);
                                hit(DrumMachine.ClosedHat(), 88, d);
                            } else if (s == 20) {
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 22) {
                                hit(DrumMachine.OpenHat(), 92, d);
                            }
                        } else if (bar == 1) {
                            if (s == 0) {
                                hit(DrumMachine.BassDrum(), 120, d);
                                hit(DrumMachine.ClosedHat(), 90, d);
                            } else if (s == 4) {
                                hit(DrumMachine.BassDrum(), 106, d);
                            } else if (s == 6) {
                                hit(DrumMachine.SnareDrum(), 118, d);
                                hit(DrumMachine.Clap(), 76, d);
                            } else if (s == 8) {
                                hit(DrumMachine.LowTom(), 104, d);
                            } else if (s == 10) {
                                hit(DrumMachine.BassDrum(), 110, d);
                            } else if (s == 12) {
                                hit(DrumMachine.HiTom(), 108, d);
                            } else if (s == 14) {
                                hit(DrumMachine.LowTom(), 112, d);
                            } else if (s == 16) {
                                hit(DrumMachine.BassDrum(), 114, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 120, d);
                                hit(DrumMachine.OpenHat(), 94, d);
                            } else if (s == 20) {
                                hit(DrumMachine.SnareDrum(), 50, d);
                            } else if (s == 22) {
                                hit(DrumMachine.LowTom(), 112, d);
                                hit(DrumMachine.BassDrum(), 112, d);
                            }
                        } else if (bar == 2) {
                            if (s == 0) {
                                hit(DrumMachine.Cymbal(), 120, d);
                                hit(DrumMachine.BassDrum(), 124, d);
                            } else if (s == 6) {
                                hit(DrumMachine.HiTom(), 106, d);
                            } else if (s == 8) {
                                hit(DrumMachine.LowTom(), 110, d);
                            } else if (s == 10) {
                                hit(DrumMachine.BassDrum(), 116, d);
                            } else if (s == 12) {
                                hit(DrumMachine.SnareDrum(), 114, d);
                            } else if (s == 14) {
                                hit(DrumMachine.HiTom(), 112, d);
                            } else if (s == 16) {
                                hit(DrumMachine.BassDrum(), 118, d);
                            } else if (s == 18) {
                                hit(DrumMachine.HiTom(), 108, d);
                            } else if (s == 19) {
                                hit(DrumMachine.LowTom(), 110, d);
                            } else if (s == 20) {
                                hit(DrumMachine.BassDrum(), 114, d);
                            } else if (s == 21) {
                                hit(DrumMachine.SnareDrum(), 114, d);
                            } else if (s == 22) {
                                hit(DrumMachine.LowTom(), 118, d);
                            } else if (s == 23) {
                                hit(DrumMachine.BassDrum(), 118, d);
                            }
                        } else {
                            if (s == 0) {
                                hit(DrumMachine.ClosedHat(), 62, d);
                                hit(DrumMachine.BassDrum(), 68, d);
                            } else if (s == 2) {
                                hit(DrumMachine.SnareDrum(), 36, d);
                            } else if (s == 4) {
                                hit(DrumMachine.ClosedHat(), 56, d);
                            } else if (s == 6) {
                                hit(DrumMachine.ClosedHat(), 68, d);
                                hit(DrumMachine.SnareDrum(), 60, d);
                            } else if (s == 8) {
                                hit(DrumMachine.SnareDrum(), 44, d);
                            } else if (s == 10) {
                                hit(DrumMachine.ClosedHat(), 66, d);
                                hit(DrumMachine.SnareDrum(), 58, d);
                            } else if (s == 12) {
                                hit(DrumMachine.SnareDrum(), 76, d);
                                hit(DrumMachine.BassDrum(), 88, d);
                            } else if (s == 13) {
                                hit(DrumMachine.SnareDrum(), 80, d);
                            } else if (s == 14) {
                                hit(DrumMachine.SnareDrum(), 90, d);
                            } else if (s == 15) {
                                hit(DrumMachine.HiTom(), 96, d);
                            } else if (s == 16) {
                                hit(DrumMachine.HiTom(), 104, d);
                            } else if (s == 17) {
                                hit(DrumMachine.LowTom(), 110, d);
                            } else if (s == 18) {
                                hit(DrumMachine.SnareDrum(), 118, d);
                                hit(DrumMachine.Clap(), 82, d);
                                hit(DrumMachine.BassDrum(), 116, d);
                            } else if (s == 20) {
                                hit(DrumMachine.HiTom(), 114, d);
                            } else if (s == 21) {
                                hit(DrumMachine.LowTom(), 118, d);
                            } else if (s == 22) {
                                hit(DrumMachine.LowTom(), 122, d);
                                hit(DrumMachine.BassDrum(), 120, d);
                            } else if (s == 23) {
                                hit(DrumMachine.SnareDrum(), 124, d);
                                hit(DrumMachine.OpenHat(), 104, d);
                            }
                        }
                    }
                } else if (style == 4) {
                    // ── 5-Bar Outro ──
                    if (bar < 3) {
                        if (s == 0 || s == 6) hit(DrumMachine.BassDrum(), 104, d);
                        if (s == 3 || s == 9) hit(DrumMachine.SnareDrum(), 100, d);
                        if (s % 3 != 1) hit(DrumMachine.ClosedHat(), s % 3 == 0 ? 92 : 70, d);
                        if (bar == 2 && s >= 6) {
                            hit(s < 9 ? DrumMachine.HiTom() : DrumMachine.LowTom(), 102, d);
                        }
                    } else if (bar == 3 && s == 0) {
                        hit(DrumMachine.BassDrum(), 118, d);
                        hit(DrumMachine.Cymbal(), 118, d);
                    }
                } else {
                    // ── Standard Grooves (0=Chicago Shuffle, 1=Laid-Back Ride, 2=Texas Shuffle) ──
                    if ((bar == 0 || bar == 4 || bar == 8) && s == 0) {
                        hit(DrumMachine.Cymbal(), style == 1 ? 82 : 104, d);
                    }

                    // Fill on second half of bars 4, 8, 12
                    if (isFillBar && s >= 6) {
                        if (s == 6) {
                            hit(DrumMachine.SnareDrum(), 98, d);
                            hit(DrumMachine.BassDrum(), 100, d);
                        } else if (s == 8) {
                            hit(DrumMachine.HiTom(), 96, d);
                        } else if (s == 9) {
                            hit(DrumMachine.SnareDrum(), 106, d);
                        } else if (s == 10) {
                            hit(DrumMachine.HiTom(), 98, d);
                        } else if (s == 11) {
                            hit(DrumMachine.LowTom(), 104, d);
                            if (style == 2) hit(DrumMachine.OpenHat(), 88, d);
                        }
                    } else {
                        // Kick
                        if (s == 0 || s == 6) {
                            hit(DrumMachine.BassDrum(), style == 1 ? 94 : 108, d);
                        } else if (style == 2 && (s == 2 || s == 8) && Math.random2f(0.0, 1.0) < 0.6) {
                            hit(DrumMachine.BassDrum(), 90, d);
                        } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.35) {
                            hit(DrumMachine.BassDrum(), 84, d);
                        }

                        // Snare backbeat (+ occasional soft ghost note)
                        if (s == 3 || s == 9) {
                            hit(DrumMachine.SnareDrum(), style == 1 ? 88 : 104, d);
                            if (style == 2 && Math.random2f(0.0, 1.0) < 0.45) {
                                hit(DrumMachine.Clap(), 74, d);
                            }
                        } else if ((s == 5 || s == 8) && Math.random2f(0.0, 1.0) < 0.25) {
                            hit(DrumMachine.SnareDrum(), 56, d);
                        }

                        // Swung Shuffle Hat / Ride
                        if (s % 3 != 1) {
                            if (style == 1) {
                                hit(DrumMachine.Cymbal(), s % 3 == 0 ? 74 : 56, d);
                                if (s == 3 || s == 9) hit(DrumMachine.ClosedHat(), 66, d);
                            } else {
                                if (s == 11 && bar % 4 == 3 && Math.random2f(0.0, 1.0) < 0.5) {
                                    hit(DrumMachine.OpenHat(), 86, d);
                                } else {
                                    hit(DrumMachine.ClosedHat(), s % 3 == 0 ? 92 : 68, d);
                                }
                            }
                        }
                    }
                }

                song.advance(stepDur);
            }
        }
    }
}

// ============================================================
// Chord Progressions (12-Bar Blues in A)
// ============================================================
[0, 0, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7] @=> int stdRoots[];
[0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0] @=> int stdQuals[];

[0, 5, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7] @=> int qcRoots[];
[0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0] @=> int qcQuals[];

[0, 5, 0, 0, 5, 6, 0, 9, 2, 7, 0, 7] @=> int jazzRoots[];
[0, 0, 0, 0, 0, 2, 0, 0, 3, 1, 0, 0] @=> int jazzQuals[];

[0, 5, 0, 7] @=> int introRoots[];
[0, 0, 0, 1] @=> int introQuals[];

[0, 0, 5, 7] @=> int soloStopRoots[];
[0, 0, 0, 1] @=> int soloStopQuals[];

[0, 7, 0, 0, 0] @=> int outroRoots[];
[0, 1, 0, 1, 1] @=> int outroQuals[];

int allBars[0]; // empty mask = play all 12 bars
[1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1] @=> int maskLead[];
[0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1] @=> int maskHarp[];
[0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1] @=> int maskSynth[];

fun BluesBassPart mkBass(Patch p, int r[], int numBars, int st)
{
    BluesBassPart part(p, r, numBars, st);
    allP << part;
    return part;
}

fun BluesDrumPart mkDrum(Patch p, int numBars, int st)
{
    BluesDrumPart part(p, numBars, st);
    allP << part;
    return part;
}

fun BluesCompPart mkComp(Patch p, int r[], int q[], int numBars, int st, int oct, int vel)
{
    BluesCompPart part(p, r, q, numBars, st, oct, vel);
    allP << part;
    return part;
}

fun BluesImprovPart mkImprov(Patch p, int r[], int numBars, int pers, int oct, int vel, int mask[], int outro)
{
    BluesImprovPart part(p, r, numBars, pers, oct, vel, mask, outro);
    allP << part;
    return part;
}

// ============================================================
// Shared Rhythm Section Parts & Soloists
// ============================================================
mkBass(bassDev, introRoots, 4, 0) @=> BluesBassPart @ bassIntro;
mkBass(bassDev, stdRoots, 12, 0) @=> BluesBassPart @ bassWalkStd;
mkBass(bassDev, qcRoots, 12, 0) @=> BluesBassPart @ bassWalkQC;
mkBass(bassDev, jazzRoots, 12, 0) @=> BluesBassPart @ bassWalkJazz;
mkBass(bassDev, stdRoots, 12, 1) @=> BluesBassPart @ bassBoogieStd;
mkBass(bassDev, qcRoots, 12, 1) @=> BluesBassPart @ bassBoogieQC;
mkBass(bassDev, soloStopRoots, 4, 2) @=> BluesBassPart @ bassStop;
mkBass(bassDev, qcRoots, 12, 3) @=> BluesBassPart @ bassSparse;
mkBass(bassDev, outroRoots, 5, 4) @=> BluesBassPart @ bassOutro;

mkDrum(drumKit, 4, 0) @=> BluesDrumPart @ drumIntro;
mkDrum(drumKit, 12, 0) @=> BluesDrumPart @ drumChicago;
mkDrum(drumKit, 12, 1) @=> BluesDrumPart @ drumRide;
mkDrum(drumKit, 12, 2) @=> BluesDrumPart @ drumTexas;
mkDrum(drumKit, 4, 3) @=> BluesDrumPart @ drumSoloPart;
mkDrum(drumKit, 5, 4) @=> BluesDrumPart @ drumOutro;

mkComp(rhythmGtrDev, stdRoots, stdQuals, 12, 0, 0, 82) @=> BluesCompPart @ rgtrStd;
mkComp(rhythmGtrDev, qcRoots, qcQuals, 12, 0, 0, 82) @=> BluesCompPart @ rgtrQC;
mkComp(rhythmGtrDev, jazzRoots, jazzQuals, 12, 0, 0, 80) @=> BluesCompPart @ rgtrJazz;
mkComp(rhythmGtrDev, soloStopRoots, soloStopQuals, 4, 4, 0, 88) @=> BluesCompPart @ rgtrStop;
mkComp(rhythmGtrDev, outroRoots, outroQuals, 5, 5, 0, 84) @=> BluesCompPart @ rgtrOutro;

mkComp(pianoDev, stdRoots, stdQuals, 12, 1, 0, 82) @=> BluesCompPart @ pianoCompStd;
mkComp(pianoDev, qcRoots, qcQuals, 12, 1, 0, 82) @=> BluesCompPart @ pianoCompQC;
mkComp(pianoDev, qcRoots, qcQuals, 12, 1, 0, 68) @=> BluesCompPart @ pianoCompBreakdown;
mkComp(pianoDev, jazzRoots, jazzQuals, 12, 1, 0, 80) @=> BluesCompPart @ pianoCompJazz;
mkComp(pianoDev, soloStopRoots, soloStopQuals, 4, 4, 0, 90) @=> BluesCompPart @ pianoStop;
mkComp(pianoDev, outroRoots, outroQuals, 5, 5, 0, 86) @=> BluesCompPart @ pianoOutro;

mkComp(organDev, introRoots, introQuals, 4, 2, 0, 78) @=> BluesCompPart @ organIntro;
mkComp(organDev, stdRoots, stdQuals, 12, 2, 0, 74) @=> BluesCompPart @ organCompStd;
mkComp(organDev, qcRoots, qcQuals, 12, 2, 0, 74) @=> BluesCompPart @ organCompQC;
mkComp(organDev, soloStopRoots, soloStopQuals, 4, 4, 0, 84) @=> BluesCompPart @ organStop;
mkComp(organDev, outroRoots, outroQuals, 5, 5, 0, 78) @=> BluesCompPart @ organOutro;

mkComp(wurliDev, stdRoots, stdQuals, 12, 3, 0, 80) @=> BluesCompPart @ wurliCompStd;
mkComp(wurliDev, qcRoots, qcQuals, 12, 3, 0, 80) @=> BluesCompPart @ wurliCompQC;
mkComp(wurliDev, outroRoots, outroQuals, 5, 5, 0, 82) @=> BluesCompPart @ wurliOutro;

// Lead / Soloist Parts (blues scale improv)
mkImprov(leadGtrDev, qcRoots, 12, 0, 1, 108, maskLead, false) @=> BluesImprovPart @ headGtr;
mkImprov(harpDev, qcRoots, 12, 1, 1, 88, maskHarp, false) @=> BluesImprovPart @ headHarp;

mkImprov(leadGtrDev, qcRoots, 12, 0, 1, 114, allBars, false) @=> BluesImprovPart @ soloGtrClean;
mkImprov(leadGtrDev, stdRoots, 12, 0, 1, 120, allBars, false) @=> BluesImprovPart @ soloGtrFire;
mkImprov(harpDev, stdRoots, 12, 1, 1, 94, allBars, false) @=> BluesImprovPart @ soloHarpSlow;
mkImprov(harpDev, qcRoots, 12, 1, 1, 98, allBars, false) @=> BluesImprovPart @ soloHarpJuke;
mkImprov(pianoDev, qcRoots, 12, 2, 1, 116, allBars, false) @=> BluesImprovPart @ soloPianoBoogie;
mkImprov(synthLeadDev, jazzRoots, 12, 3, 1, 114, allBars, false) @=> BluesImprovPart @ soloClavSmoky;
mkImprov(wurliDev, stdRoots, 12, 4, 1, 116, allBars, false) @=> BluesImprovPart @ soloWurliFunk;
mkImprov(synthLeadDev, jazzRoots, 12, 5, 1, 114, allBars, false) @=> BluesImprovPart @ soloSynthRainy;

mkImprov(leadGtrDev, stdRoots, 12, 0, 1, 116, maskLead, false) @=> BluesImprovPart @ tradeGtr;
mkImprov(harpDev, stdRoots, 12, 1, 1, 94, maskHarp, false) @=> BluesImprovPart @ tradeHarp;
mkImprov(synthLeadDev, stdRoots, 12, 5, 1, 114, maskSynth, false) @=> BluesImprovPart @ tradeSynth;

mkImprov(harpDev, qcRoots, 12, 1, 1, 96, allBars, false) @=> BluesImprovPart @ breakdownHarp;

mkImprov(leadGtrDev, stdRoots, 12, 0, 1, 118, maskLead, false) @=> BluesImprovPart @ jamGtr;
mkImprov(organDev, stdRoots, 12, 3, 1, 114, maskHarp, false) @=> BluesImprovPart @ jamOrgan;
mkImprov(synthLeadDev, stdRoots, 12, 5, 1, 112, maskSynth, false) @=> BluesImprovPart @ jamSynth;

mkImprov(leadGtrDev, outroRoots, 5, 0, 1, 108, allBars, true) @=> BluesImprovPart @ outroGtr;
mkImprov(harpDev, outroRoots, 5, 1, 1, 86, allBars, true) @=> BluesImprovPart @ outroHarp;

// Silence Part (2 bars)
["0.0"] @=> string silProbs[];
Chord silChords[2];
NoteCollection.majorChordNotes() @=> NoteCollection @ silNC;
new Chord(silNC, 0) @=> silChords[0];
new Chord(silNC, 0) @=> silChords[1];
[0, 0] @=> int silOffs[];
[0] @=> int silVels[];
ChordProgression silPart(bassDev, silChords, silOffs, true, 4, 2, silProbs);
false => silPart.random;
0.0 => silPart.mutateProbabilityRange;
silVels @=> silPart.velocities;
allP << silPart;

// ============================================================
// Fragments
// ============================================================
Fragment fIntro(      "Intro",                   1, [bassIntro, drumIntro, organIntro]);
Fragment fGtrFire(    "SQ80 V — Fire",           1, [bassBoogieStd, drumTexas, rgtrStd, wurliCompStd, soloGtrFire]);
Fragment fGtrClean(   "SQ80 V — Clean",          1, [bassWalkQC, drumChicago, rgtrQC, organCompQC, soloGtrClean]);
Fragment fHarpSlow(   "Harmonica — Slow Burn",   1, [bassWalkStd, drumRide, rgtrStd, pianoCompStd, soloHarpSlow]);
Fragment fPianoSolo(  "Piano — Boogie",          1, [bassWalkQC, drumRide, rgtrQC, organCompQC, soloPianoBoogie]);
Fragment fClavSolo(   "Clavinet — Smoky",        1, [bassWalkJazz, drumRide, rgtrJazz, pianoCompJazz, soloClavSmoky]);
Fragment fHead(       "Head (Full Band)",        1, [bassWalkQC, drumChicago, rgtrQC, pianoCompQC, headGtr, headHarp]);
Fragment fWurliSolo(  "Wurli — Funky",           1, [bassBoogieStd, drumChicago, rgtrStd, organCompStd, soloWurliFunk]);
Fragment fSynthSolo(  "Synth — Rainy Blues",     1, [bassWalkJazz, drumRide, rgtrJazz, pianoCompJazz, organCompStd, soloSynthRainy]);
Fragment fHarpJuke(   "Harmonica — Juke Joint",  1, [bassBoogieQC, drumChicago, rgtrQC, organCompQC, soloHarpJuke]);
Fragment fTrading(    "Trading Licks",           1, [bassWalkStd, drumChicago, rgtrStd, wurliCompStd, tradeGtr, tradeHarp, tradeSynth]);
Fragment fBreakdown(  "Breakdown (Keys & Harp)", 1, [bassSparse, pianoCompBreakdown, wurliCompQC, breakdownHarp]);
Fragment fDrumSolo(   "Drum Solo",               1, [bassStop, drumSoloPart, rgtrStop, pianoStop, organStop]);
Fragment fAllOut(     "All-Out Jam",             1, [bassBoogieStd, drumTexas, rgtrStd, pianoCompStd, jamGtr, jamOrgan, jamSynth]);
Fragment fOutro(      "Outro",                   1, [bassOutro, drumOutro, rgtrOutro, pianoOutro, organOutro, wurliOutro, outroGtr, outroHarp]);
Fragment fSilence(    "Silence",                 1, [silPart]);

// ============================================================
// Randomized Fragment Transitions (Windham01.ck style)
// Note: tos[0] defines the deterministic Golden Mode tour.
// ============================================================
fun void link(Fragment from, Fragment tos[], float w[])
{
    0.0 => float sum;
    for (0 => int i; i < tos.cap(); i++) {
        w[i] +=> sum;
    }
    FragmentTransition @ fts[tos.cap()];
    for (0 => int i; i < tos.cap(); i++) {
        new FragmentTransition(tos[i], w[i] / sum) @=> fts[i];
    }
    fts @=> from.nextFragments;
}

link(fIntro,   [fGtrFire],    [1.0]);

link(fGtrFire,
     [fGtrClean, fHarpSlow, fPianoSolo, fClavSolo, fWurliSolo],
     [Math.random2f(1.5, 3.0), Math.random2f(1.2, 2.5), Math.random2f(1.0, 2.0), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);

link(fGtrClean,
     [fHarpSlow, fPianoSolo, fClavSolo, fTrading, fHead],
     [Math.random2f(1.5, 2.8), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.0), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);

link(fHarpSlow,
     [fPianoSolo, fClavSolo, fSynthSolo, fBreakdown, fTrading],
     [Math.random2f(1.4, 2.8), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.9), Math.random2f(0.9, 1.8)]);

link(fPianoSolo,
     [fClavSolo, fWurliSolo, fHead, fHarpJuke, fTrading],
     [Math.random2f(1.4, 2.8), Math.random2f(1.1, 2.3), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.9)]);

link(fClavSolo,
     [fHead, fSynthSolo, fWurliSolo, fTrading],
     [Math.random2f(1.4, 2.8), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.1), Math.random2f(0.9, 1.8)]);

link(fHead,
     [fWurliSolo, fHarpJuke, fAllOut, fTrading, fDrumSolo],
     [Math.random2f(1.4, 2.6), Math.random2f(1.1, 2.3), Math.random2f(1.0, 2.2), Math.random2f(0.9, 1.8), Math.random2f(0.15, 0.35)]);

link(fWurliSolo,
     [fSynthSolo, fHarpJuke, fBreakdown, fTrading],
     [Math.random2f(1.4, 2.6), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.0), Math.random2f(1.0, 2.0)]);

link(fSynthSolo,
     [fHarpJuke, fBreakdown, fTrading, fGtrClean, fAllOut],
     [Math.random2f(1.4, 2.7), Math.random2f(1.1, 2.2), Math.random2f(1.1, 2.2), Math.random2f(0.8, 1.8), Math.random2f(0.9, 1.9)]);

link(fHarpJuke,
     [fTrading, fAllOut, fHead, fBreakdown],
     [Math.random2f(1.5, 2.8), Math.random2f(1.1, 2.2), Math.random2f(0.9, 1.9), Math.random2f(0.8, 1.6)]);

link(fTrading,
     [fBreakdown, fAllOut, fGtrClean, fHarpSlow, fDrumSolo],
     [Math.random2f(1.4, 2.6), Math.random2f(1.2, 2.4), Math.random2f(0.8, 1.6), Math.random2f(0.8, 1.6), Math.random2f(0.15, 0.35)]);

link(fBreakdown,
     [fDrumSolo, fAllOut, fHarpSlow, fClavSolo, fSynthSolo],
     [Math.random2f(0.25, 0.55), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.8), Math.random2f(0.9, 1.8)]);

link(fDrumSolo,
     [fAllOut, fHead, fHarpJuke, fTrading],
     [Math.random2f(2.0, 3.5), Math.random2f(1.2, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.8)]);

link(fAllOut,
     [fOutro, fGtrFire, fTrading],
     [Math.random2f(1.8, 3.2), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);

link(fOutro,   [fSilence], [1.0]);
link(fSilence, [fIntro],   [1.0]);

Song song("NothingDoing", BPM, root, fIntro, allP);

song.play();
