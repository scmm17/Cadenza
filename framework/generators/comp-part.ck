// CompPart & LeftHandGroovePart
// Purpose: ChordChart-driven harmonic comping and two-handed keyboard groove generators.
// Imports: framework/composition/grid-part.ck, framework/composition/chord-chart.ck, framework/composition/song-context.ck, framework/devices/patch.ck
// Imported by: framework/cadenza.ck

@import "../composition/grid-part.ck"
@import "../composition/chord-chart.ck"
@import "../composition/song-context.ck"
@import "../devices/patch.ck"

public class CompPart extends GridPart
{
    fun static int VOICING_CHORD()         { return 0; }
    fun static int VOICING_POWER_SHUFFLE() { return 1; }
    fun static int VOICING_SHELL_3_7()     { return 2; }
    fun static int VOICING_OPEN_SPREAD()   { return 3; }

    ChordChart @ chart;
    int voicingMode;
    int octOffset;
    int maxRootOffset;
    int baseVel;
    int velJitter;

    float stepProbs[];
    float stepDurs[];
    int stepVelOffsets[];
    int stepOffbeatModes[];

    int pushBars[];
    int pushStep;
    float pushDur;
    int pushVelOffset;

    int hitBars[];
    int holdBar;
    int holdMaxBar;
    float holdSteps;
    int holdVelOffset;

    fun void initComp(Patch p, ChordChart c, int npm, int numBars, int oct, int vel, int vMode)
    {
        initGrid(p, npm, numBars, 1);
        c @=> chart;
        vMode => voicingMode;
        oct => octOffset;
        7 => maxRootOffset;
        vel => baseVel;
        5 => velJitter;

        float emptyF[0];
        int emptyI[0];
        emptyF @=> stepProbs;
        emptyF @=> stepDurs;
        emptyI @=> stepVelOffsets;
        emptyI @=> stepOffbeatModes;
        emptyI @=> pushBars;
        -1 => pushStep;
        0.95 => pushDur;
        -6 => pushVelOffset;
        emptyI @=> hitBars;
        -1 => holdBar;
        -1 => holdMaxBar;
        23.0 => holdSteps;
        6 => holdVelOffset;
    }

    fun CompPart(Patch p, ChordChart c, int npm, int numBars, int oct, int vel, int vMode)
    {
        initComp(p, c, npm, numBars, oct, vel, vMode);
    }

    // ── Preset factories ─────────────────────────────────────────────────────
    fun static CompPart rhythmShuffle(Patch p, ChordChart c, int numBars, int oct, int vel)
    {
        CompPart cp(p, c, 12, numBars, oct, vel, VOICING_POWER_SHUFFLE());
        [1.0, 0.0, 0.85, 1.0, 0.0, 0.85, 1.0, 0.0, 0.85, 1.0, 0.0, 0.85] @=> cp.stepProbs;
        [1.65, 0.0, 0.85, 1.65, 0.0, 0.85, 1.65, 0.0, 0.85, 1.65, 0.0, 0.85] @=> cp.stepDurs;
        [4, 0, -8, -4, 0, -8, 4, 0, -8, -4, 0, -8] @=> cp.stepVelOffsets;
        [0, 0, 1, 0, 0, 1, 0, 0, 2, 0, 0, 1] @=> cp.stepOffbeatModes;
        return cp;
    }

    fun static CompPart pianoComp(Patch p, ChordChart c, int numBars, int oct, int vel)
    {
        CompPart cp(p, c, 12, numBars, oct, vel, VOICING_CHORD());
        [1.0, 0.0, 0.0, 0.0, 0.0, 0.70, 0.0, 0.0, 0.55, 0.0, 0.0, 0.45] @=> cp.stepProbs;
        [3.5, 0.0, 0.0, 0.0, 0.0, 2.20, 0.0, 0.0, 2.00, 0.0, 0.0, 1.00] @=> cp.stepDurs;
        [2, 0, 0, 0, 0, -6, 0, 0, -8, 0, 0, -4] @=> cp.stepVelOffsets;
        return cp;
    }

    fun static CompPart organSwell(Patch p, ChordChart c, int numBars, int oct, int vel)
    {
        CompPart cp(p, c, 12, numBars, oct, vel, VOICING_CHORD());
        [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> cp.stepProbs;
        [10.8] @=> cp.stepDurs;
        [0] @=> cp.stepVelOffsets;
        [3, 7, 11] @=> cp.pushBars;
        11 => cp.pushStep;
        0.95 => cp.pushDur;
        -6 => cp.pushVelOffset;
        return cp;
    }

    fun static CompPart wurliComp(Patch p, ChordChart c, int numBars, int oct, int vel)
    {
        CompPart cp(p, c, 12, numBars, oct, vel, VOICING_CHORD());
        [0.85, 0.0, 0.65, 0.0, 0.0, 0.0, 0.75, 0.0, 0.0, 0.0, 0.0, 0.60] @=> cp.stepProbs;
        [1.8, 0.0, 0.85, 0.0, 0.0, 0.0, 2.2, 0.0, 0.0, 0.0, 0.0, 0.95] @=> cp.stepDurs;
        [0, 0, -10, 0, 0, 0, -2, 0, 0, 0, 0, -6] @=> cp.stepVelOffsets;
        return cp;
    }

    fun static CompPart stopTime(Patch p, ChordChart c, int numBars, int oct, int vel, int hits[])
    {
        CompPart cp(p, c, 12, numBars, oct, vel, VOICING_CHORD());
        [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> cp.stepProbs;
        [2.2] @=> cp.stepDurs;
        [10] @=> cp.stepVelOffsets;
        hits @=> cp.hitBars;
        return cp;
    }

    fun static CompPart outroHold(Patch p, ChordChart c, int numBars, int oct, int vel, int hBar, float hSteps)
    {
        CompPart cp(p, c, 12, numBars, oct, vel, VOICING_CHORD());
        [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> cp.stepProbs;
        [5.0] @=> cp.stepDurs;
        [0] @=> cp.stepVelOffsets;
        hBar => cp.holdMaxBar;
        hBar => cp.holdBar;
        hSteps => cp.holdSteps;
        6 => cp.holdVelOffset;
        return cp;
    }

    fun int inIntList(int list[], int val)
    {
        if (list == null) return false;
        for (0 => int i; i < list.cap(); i++) {
            if (list[i] == val) return true;
        }
        return false;
    }

    fun void playVoicing(int chordRoot, int bar, int offbeatMode, int vel, dur d, dur remain)
    {
        if (d < 15::ms || chart == null) return;
        int notes[0];
        chart.intervalsAt(bar) @=> int iv[];

        if (voicingMode == VOICING_POWER_SHUFFLE()) {
            notes << chordRoot;
            if (offbeatMode == 0) notes << (chordRoot + iv[1]);
            else if (offbeatMode == 1) notes << (chordRoot + 9);
            else notes << (chordRoot + 10);
        } else if (voicingMode == VOICING_SHELL_3_7()) {
            notes << (chordRoot + iv[0]) << (chordRoot + iv[2]);
        } else if (voicingMode == VOICING_OPEN_SPREAD()) {
            notes << chordRoot << (chordRoot + iv[1]) << (chordRoot + iv[3])
                  << (chordRoot + 12 + iv[0]) << (chordRoot + 12 + iv[2]);
        } else {
            // VOICING_CHORD
            notes << (chordRoot + iv[0]) << (chordRoot + iv[1])
                  << (chordRoot + iv[2]) << (chordRoot + iv[3]);
        }

        for (0 => int i; i < notes.cap(); i++) {
            playNote(notes[i], vel, d, remain, velJitter);
        }
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (chart == null) return;
        song.rootNote + octOffset * 12 => int base;
        foldToRange(base + chart.rootAt(bar), base, base + maxRootOffset) => int chordRoot;

        if (hitBars != null && hitBars.cap() > 0 && !inIntList(hitBars, bar)) {
            return;
        }

        if (holdBar >= 0) {
            if (bar < holdMaxBar && (step == 0 || step == 6)) {
                playVoicing(chordRoot, bar, 0, baseVel, stepDur * 5.0, remain);
            } else if (bar == holdBar && step == 0) {
                playVoicing(chordRoot, bar, 0, baseVel + holdVelOffset, stepDur * holdSteps, remain);
            }
            return;
        }

        false => int hit;
        0 => int offbeatMode;
        baseVel => int vel;
        stepDur => dur d;

        if (stepProbs != null && stepProbs.cap() > 0) {
            stepProbs[step % stepProbs.cap()] => float p;
            if (p > 0.0 && (p >= 1.0 || Math.random2f(0.0, 1.0) < p)) {
                true => hit;
                if (stepDurs != null && stepDurs.cap() > 0) {
                    stepDur * stepDurs[step % stepDurs.cap()] => d;
                }
                if (stepVelOffsets != null && stepVelOffsets.cap() > 0) {
                    baseVel + stepVelOffsets[step % stepVelOffsets.cap()] => vel;
                }
                if (stepOffbeatModes != null && stepOffbeatModes.cap() > 0) {
                    stepOffbeatModes[step % stepOffbeatModes.cap()] => offbeatMode;
                }
            }
        }

        if (!hit && step == pushStep && inIntList(pushBars, bar)) {
            true => hit;
            stepDur * pushDur => d;
            baseVel + pushVelOffset => vel;
        }

        if (hit) {
            playVoicing(chordRoot, bar, offbeatMode, vel, d, remain);
        }
    }
}

public class LeftHandGroovePart extends GridPart
{
    fun static int PIANO_STRIDE()   { return 0; }
    fun static int BOOGIE_SHUFFLE() { return 1; }
    fun static int BOOGIE_WALKING() { return 2; }
    fun static int BOOGIE_ROLLING() { return 3; }
    fun static int WURLI_RAY()      { return 4; }
    fun static int WURLI_SHELL()    { return 5; }
    fun static int WURLI_SLIDE()    { return 6; }

    ChordChart @ chart;
    int style;
    int stylePool[];
    int activeStyle;
    int octOffset;
    int baseVel;
    int velJitter;
    int walkdownBar;
    int vTurnaroundBar;

    fun LeftHandGroovePart(Patch p, ChordChart c, int numBars, int st, int vel)
    {
        initGrid(p, 12, numBars, 1);
        c @=> chart;
        st => style;
        st => activeStyle;
        int emptyPool[0];
        emptyPool @=> stylePool;
        -1 => octOffset;
        vel => baseVel;
        4 => velJitter;
        -1 => walkdownBar;
        -1 => vTurnaroundBar;
    }

    fun LeftHandGroovePart randomizeFrom(int pool[])
    {
        pool @=> stylePool;
        return this;
    }

    fun LeftHandGroovePart enable12BarTurnaround()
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

    fun void playPianoStride(int lhRoot, int nextLhRoot, int bar, int s, dur stepDur, dur remain)
    {
        chart.thirdAt(bar) => int third;
        chart.fifthAt(bar) => int fifth;
        chart.qualityAt(bar) => int qual;
        (qual == ChordChart.DIM7() ? 9 : (qual == ChordChart.MIN7() ? fifth : 9)) => int sixth;
        chart.seventhAt(bar) => int b7;

        if (bar == walkdownBar) {
            if (s == 0 || s == 3 || s == 6 || s == 9) {
                stepDur * 2.4 => dur d;
                (s == 0 ? 12 : (s == 3 ? 10 : (s == 6 ? 9 : 8))) => int stepInt;
                playNote(lhRoot + stepInt, baseVel - 8, d, remain, velJitter);
                if (s == 0 || s == 6) {
                    playNote(lhRoot, baseVel - 12, d, remain, velJitter);
                }
            }
            return;
        }
        if (bar == vTurnaroundBar) {
            if (s == 0 || s == 3 || s == 6 || s == 9) {
                (s == 0 ? lhRoot : (s == 3 ? lhRoot + third : (s == 6 ? lhRoot + fifth : nextLhRoot - 1))) => int n;
                playNote(n, baseVel - 8, stepDur * 2.2, remain, velJitter);
            } else if (s == 11) {
                playNote(nextLhRoot - 1, baseVel - 14, stepDur * 0.9, remain, velJitter);
            }
            return;
        }

        if (s == 0) {
            playNote(lhRoot, baseVel - 6, stepDur * 2.2, remain, velJitter);
            playNote(lhRoot + fifth, baseVel - 12, stepDur * 2.2, remain, velJitter);
        } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.80) {
            playNote(lhRoot, baseVel - 16, stepDur * 0.85, remain, velJitter);
            playNote(lhRoot + sixth, baseVel - 18, stepDur * 0.85, remain, velJitter);
        } else if (s == 3) {
            playNote(lhRoot + third, baseVel - 10, stepDur * 1.9, remain, velJitter);
        } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.70) {
            playNote(lhRoot + sixth, baseVel - 16, stepDur * 0.85, remain, velJitter);
        } else if (s == 6) {
            playNote(lhRoot, baseVel - 8, stepDur * 2.1, remain, velJitter);
            playNote(lhRoot + fifth, baseVel - 14, stepDur * 2.1, remain, velJitter);
        } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.75) {
            playNote(lhRoot, baseVel - 16, stepDur * 0.85, remain, velJitter);
            playNote(lhRoot + b7, baseVel - 18, stepDur * 0.85, remain, velJitter);
        } else if (s == 9) {
            playNote(lhRoot + sixth, baseVel - 10, stepDur * 1.8, remain, velJitter);
        } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.65) {
            playNote(nextLhRoot - 1, baseVel - 12, stepDur * 0.9, remain, velJitter);
        }
    }

    fun void playBoogie(int lhRoot, int nextLhRoot, int bar, int s, dur stepDur, dur remain)
    {
        if (s % 3 == 1) return;
        (s / 3) * 2 + (s % 3 == 2 ? 1 : 0) => int bi;
        (s % 3 == 0) => int isDown;
        (isDown ? stepDur * 1.65 : stepDur * 0.85) => dur d;
        (isDown ? baseVel : baseVel - 10) => int v;

        if (bar == walkdownBar) {
            [12, 12, 10, 10, 9, 9, 8, 8] @=> int walkDown[];
            playNote(lhRoot + walkDown[bi], v, d, remain, velJitter);
            if (isDown) playNote(lhRoot, v - 6, d, remain, velJitter);
            return;
        }
        if (bar == vTurnaroundBar) {
            [0, 0, 4, 4, 7, 7, 10, 10] @=> int vWalk[];
            (bi == 7 ? nextLhRoot - 1 : lhRoot + vWalk[bi]) => int n;
            playNote(n, v, d, remain, velJitter);
            if (bi == 0) playNote(lhRoot + 7, v - 8, d, remain, velJitter);
            return;
        }

        if (activeStyle == BOOGIE_SHUFFLE()) {
            [7, 7, 9, 9, 10, 10, 9, 9] @=> int upper[];
            playNote(lhRoot, v, d, remain, velJitter);
            playNote(lhRoot + upper[bi], v - 4, d, remain, velJitter);
        } else if (activeStyle == BOOGIE_WALKING()) {
            [0, 0, 4, 4, 7, 7, 9, 10] @=> int walk[];
            playNote(lhRoot + walk[bi], v + 2, d, remain, velJitter);
            if (bi == 0) playNote(lhRoot + 12, v - 10, d, remain, velJitter);
        } else {
            [0, 4, 7, 9, 10, 9, 7, 4] @=> int roll[];
            playNote(lhRoot + roll[bi], v + 2, d, remain, velJitter);
            if (bi == 0) playNote(lhRoot + 7, v - 8, d, remain, velJitter);
        }
    }

    fun void playWurliFunk(int lhBase, int chordRoot, int nextChordRoot, int bar, int s, dur stepDur, dur remain)
    {
        lhBase + chordRoot => int wRoot;
        foldToRange(lhBase + chordRoot + 4, lhBase, lhBase + 13) => int g3;
        foldToRange(lhBase + chordRoot + 10, lhBase, lhBase + 13) => int g7;
        lhBase + nextChordRoot - 1 => int approach;
        baseVel => int v;

        if (bar == walkdownBar) {
            if (s == 0 || s == 3 || s == 6 || s == 9) {
                [12, 10, 9, 8] @=> int walkDown[];
                stepDur * 1.9 => dur d;
                playNote(wRoot + walkDown[s / 3], v, d, remain, velJitter);
                playNote(wRoot, v - 6, d, remain, velJitter);
            }
            return;
        }
        if (bar == vTurnaroundBar) {
            if (s == 0) {
                playNote(wRoot, v, stepDur * 2.2, remain, velJitter);
                playNote(g3, v - 4, stepDur * 2.2, remain, velJitter);
                playNote(g7, v - 6, stepDur * 2.2, remain, velJitter);
            } else if (s == 5) {
                playNote(g3, v - 4, stepDur * 0.90, remain, velJitter);
                playNote(g7, v - 4, stepDur * 0.90, remain, velJitter);
            } else if (s == 8) {
                playNote(g3, v - 2, stepDur * 1.0, remain, velJitter);
                playNote(g7, v - 2, stepDur * 1.0, remain, velJitter);
            } else if (s == 11) {
                playNote(approach, v - 6, stepDur * 0.85, remain, velJitter);
            }
            return;
        }

        if (activeStyle == WURLI_RAY()) {
            if (s == 0) {
                playNote(wRoot, v, stepDur * 1.6, remain, velJitter);
                playNote(g3, v - 4, stepDur * 1.6, remain, velJitter);
            } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.75) {
                playNote(g7, v - 10, stepDur * 0.80, remain, velJitter);
            } else if (s == 3 && Math.random2f(0.0, 1.0) < 0.85) {
                playNote(g3, v - 4, stepDur * 0.95, remain, velJitter);
                playNote(g7, v - 4, stepDur * 0.95, remain, velJitter);
            } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.80) {
                playNote(g3, v - 2, stepDur * 1.35, remain, velJitter);
                playNote(g7, v - 2, stepDur * 1.35, remain, velJitter);
            } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.70) {
                playNote(wRoot, v - 8, stepDur * 0.85, remain, velJitter);
            } else if (s == 9 && Math.random2f(0.0, 1.0) < 0.75) {
                playNote(g3, v - 4, stepDur * 1.1, remain, velJitter);
                playNote(g7, v - 4, stepDur * 1.1, remain, velJitter);
            } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.65) {
                playNote((nextChordRoot != chordRoot ? approach : wRoot + 10), v - 8, stepDur * 0.85, remain, velJitter);
            }
        } else if (activeStyle == WURLI_SHELL()) {
            if (s == 0) {
                playNote(wRoot, v + 2, stepDur * 1.5, remain, velJitter);
            } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.80) {
                playNote(g3, v - 8, stepDur * 0.75, remain, velJitter);
                playNote(g7, v - 8, stepDur * 0.75, remain, velJitter);
            } else if (s == 6 && Math.random2f(0.0, 1.0) < 0.85) {
                playNote(wRoot, v, stepDur * 1.4, remain, velJitter);
                playNote(g3, v - 4, stepDur * 1.4, remain, velJitter);
                playNote(g7, v - 6, stepDur * 1.4, remain, velJitter);
            } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.70) {
                playNote(g3, v - 10, stepDur * 0.80, remain, velJitter);
                playNote(g7, v - 10, stepDur * 0.80, remain, velJitter);
            } else if (s == 10 && Math.random2f(0.0, 1.0) < 0.40) {
                playNote(g3, v - 8, stepDur * 0.75, remain, velJitter);
                playNote(g7, v - 8, stepDur * 0.75, remain, velJitter);
            } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.65) {
                if (nextChordRoot != chordRoot) {
                    playNote(approach, v - 6, stepDur * 0.90, remain, velJitter);
                } else {
                    playNote(g3, v - 6, stepDur * 0.90, remain, velJitter);
                    playNote(g7, v - 6, stepDur * 0.90, remain, velJitter);
                }
            }
        } else {
            if (s == 0) {
                playNote(wRoot, v + 2, stepDur * 1.7, remain, velJitter);
                playNote(wRoot + 7, v - 4, stepDur * 1.7, remain, velJitter);
            } else if (s == 2 && Math.random2f(0.0, 1.0) < 0.80) {
                playNote(wRoot + 3, v - 10, stepDur * 0.80, remain, velJitter);
            } else if (s == 3) {
                playNote(wRoot + 4, v - 2, stepDur * 1.5, remain, velJitter);
                playNote(wRoot + 7, v - 6, stepDur * 1.5, remain, velJitter);
            } else if (s == 5 && Math.random2f(0.0, 1.0) < 0.75) {
                playNote(wRoot + 9, v - 8, stepDur * 0.85, remain, velJitter);
            } else if (s == 6) {
                playNote(wRoot + 10, v, stepDur * 1.6, remain, velJitter);
                playNote(g3, v - 6, stepDur * 1.6, remain, velJitter);
            } else if (s == 8 && Math.random2f(0.0, 1.0) < 0.70) {
                playNote(wRoot + 9, v - 10, stepDur * 0.80, remain, velJitter);
            } else if (s == 9) {
                playNote(wRoot + 7, v - 4, stepDur * 1.4, remain, velJitter);
                playNote(g7, v - 8, stepDur * 1.4, remain, velJitter);
            } else if (s == 11 && Math.random2f(0.0, 1.0) < 0.70) {
                playNote((nextChordRoot != chordRoot ? approach : wRoot + 10), v - 8, stepDur * 0.85, remain, velJitter);
            }
        }
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (chart == null) return;
        song.rootNote + octOffset * 12 => int lhBase;
        chart.rootAt(bar) => int chordRoot;
        chart.nextRootAt(bar) => int nextR;
        foldToRange(lhBase + chordRoot, lhBase - 8, lhBase + 3) => int lhRoot;
        foldToRange(lhBase + nextR, lhBase - 8, lhBase + 3) => int nextLhRoot;

        if (activeStyle == PIANO_STRIDE()) {
            playPianoStride(lhRoot, nextLhRoot, bar, step, stepDur, remain);
        } else if (activeStyle >= BOOGIE_SHUFFLE() && activeStyle <= BOOGIE_ROLLING()) {
            playBoogie(lhRoot, nextLhRoot, bar, step, stepDur, remain);
        } else {
            playWurliFunk(lhBase, chordRoot, nextR, bar, step, stepDur, remain);
        }
    }
}
