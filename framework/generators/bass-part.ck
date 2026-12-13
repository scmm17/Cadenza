// BassPart
// Purpose: ChordChart-driven bass generator supporting walking, ostinato riff, sparse, stop-time, and bar overrides.
// Imports: framework/composition/grid-part.ck, framework/composition/chord-chart.ck, framework/composition/song-context.ck, framework/devices/patch.ck
// Imported by: framework/cadenza.ck

@import "../composition/grid-part.ck"
@import "../composition/chord-chart.ck"
@import "../composition/song-context.ck"
@import "../devices/patch.ck"

public class BassStepOverride
{
    int bar;
    int step;
    int intervalFromRoot;
    int vel;
    float durSteps;

    fun BassStepOverride(int b, int s, int iv, int v, float ds)
    {
        b => bar;
        s => step;
        iv => intervalFromRoot;
        v => vel;
        ds => durSteps;
    }
}

public class BassPart extends GridPart
{
    fun static int WALKING()   { return 0; }
    fun static int RIFF()      { return 1; }
    fun static int SPARSE()    { return 2; }
    fun static int STOP_TIME() { return 3; }

    ChordChart @ chart;
    int mode;
    int octOffset;
    int maxRootAboveBase;
    int riffIntervals[];
    int stopHitBars[];
    int baseVel;
    int velJitter;
    float pickupProb;
    int walkdownBar;
    int walkdownIntervals[];
    int vTurnaroundBar;

    BassStepOverride @ stepOverrides[0];
    int overrideBars[];

    // Per-bar working state
    int curRNote;
    int nextRNote;
    int qNotes[4];

    fun void initBass(Patch p, ChordChart c, int npm, int numBars, int st)
    {
        initGrid(p, npm, numBars, 1);
        c @=> chart;
        st => mode;
        -2 => octOffset;
        10 => maxRootAboveBase;
        [0, 0, 4, 4, 7, 7, 9, 10] @=> riffIntervals;
        [0, 2] @=> stopHitBars;
        104 => baseVel;
        4 => velJitter;
        (st == SPARSE() ? 0.30 : 0.35) => pickupProb;
        -1 => walkdownBar;
        [12, 10, 9, 8] @=> walkdownIntervals;
        -1 => vTurnaroundBar;
        int emptyOv[0];
        emptyOv @=> overrideBars;
    }

    fun BassPart(Patch p, ChordChart c, int npm, int numBars, int st)
    {
        initBass(p, c, npm, numBars, st);
    }

    fun BassPart(Patch p, ChordChart c, int st)
    {
        initBass(p, c, 12, (c != null ? c.numBars() : 4), st);
    }

    fun BassPart enable12BarTurnaround()
    {
        10 => walkdownBar;
        11 => vTurnaroundBar;
        return this;
    }

    fun void addBarStep(int bar, int step, int intervalFromRoot, int vel, float durSteps)
    {
        stepOverrides << new BassStepOverride(bar, step, intervalFromRoot, vel, durSteps);
        false => int seen;
        for (0 => int i; i < overrideBars.cap(); i++) {
            if (overrideBars[i] == bar) {
                true => seen;
                break;
            }
        }
        if (!seen) {
            overrideBars << bar;
        }
    }

    fun BassPart enableBluesOutro()
    {
        // Bar 0: chromatic walkdown from octave (12 -> 10 -> 9 -> 8)
        addBarStep(0, 0, 12, 102, 2.7);
        addBarStep(0, 3, 10, 102, 2.7);
        addBarStep(0, 6, 9,  102, 2.7);
        addBarStep(0, 9, 8,  102, 2.7);
        // Bar 1: root -> 5th
        addBarStep(1, 0, 0, 100, 5.5);
        addBarStep(1, 6, 7, 100, 5.5);
        // Bar 2: root -> b6 -> 5
        addBarStep(2, 0, 0, 98, 2.8);
        addBarStep(2, 6, 8, 98, 2.8);
        addBarStep(2, 9, 7, 98, 2.8);
        // Bar 3: 2-bar final hold
        addBarStep(3, 0, 0, 110, 23.0);
        // Mark bar 4 empty override so bar 4 sustains silently
        overrideBars << 4;
        return this;
    }

    fun int hasBarOverride(int bar)
    {
        for (0 => int i; i < overrideBars.cap(); i++) {
            if (overrideBars[i] == bar) return true;
        }
        return false;
    }

    fun int isStopHitBar(int bar)
    {
        if (stopHitBars == null) return false;
        for (0 => int i; i < stopHitBars.cap(); i++) {
            if (stopHitBars[i] == bar) return true;
        }
        return false;
    }

    fun void onBarStart(SongContext song, int bar)
    {
        if (chart == null) return;
        song.rootNote + octOffset * 12 => int bassBase;
        bassBase + maxRootAboveBase => int bassCeil;

        foldToRange(bassBase + chart.rootAt(bar), bassBase, bassCeil) => curRNote;
        foldToRange(bassBase + chart.nextRootAt(bar), bassBase, bassCeil) => nextRNote;

        if (bar == walkdownBar && mode != STOP_TIME()) {
            for (0 => int i; i < 4; i++) {
                curRNote + walkdownIntervals[i % walkdownIntervals.cap()] => qNotes[i];
            }
        } else if (bar == vTurnaroundBar && mode != STOP_TIME()) {
            curRNote => qNotes[0];
            curRNote + chart.fifthAt(bar) => qNotes[1];
            curRNote + chart.seventhAt(bar) => qNotes[2];
            nextRNote - 1 => qNotes[3];
        } else {
            curRNote => qNotes[0];
            curRNote + chart.thirdAt(bar) => qNotes[1];
            curRNote + chart.fifthAt(bar) => qNotes[2];
            if (Math.random2f(0.0, 1.0) < 0.5) {
                nextRNote - 1 => qNotes[3];
            } else {
                curRNote + chart.seventhAt(bar) => qNotes[3];
                if (qNotes[3] == nextRNote) {
                    curRNote + 9 => qNotes[3];
                }
            }
        }
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (chart == null) return;
        if (hasBarOverride(bar)) {
            for (0 => int i; i < stepOverrides.cap(); i++) {
                stepOverrides[i] @=> BassStepOverride @ ov;
                if (ov.bar == bar && ov.step == step) {
                    playNote(curRNote + ov.intervalFromRoot, ov.vel, stepDur * ov.durSteps, remain, velJitter);
                }
            }
            return;
        }

        -1 => int noteToPlay;
        0 => int vel;
        stepDur => dur noteDur;

        if (mode == WALKING()) {
            if (step == 0 || step == 3 || step == 6 || step == 9) {
                qNotes[step / 3] => noteToPlay;
                (step == 0 ? baseVel + 4 : (step == 6 ? baseVel - 4 : baseVel - 10)) => vel;
                stepDur * 2.75 => noteDur;
            } else if (step == 11 && Math.random2f(0.0, 1.0) < pickupProb) {
                nextRNote - 1 => noteToPlay;
                baseVel - 22 => vel;
                stepDur * 0.9 => noteDur;
            }
        } else if (mode == RIFF()) {
            if (step % 3 != 1) {
                (step / 3) * 2 + (step % 3 == 2 ? 1 : 0) => int bi;
                if (bar == walkdownBar || bar == vTurnaroundBar) {
                    qNotes[(step / 3) % 4] => noteToPlay;
                    (step % 3 == 0 ? baseVel : baseVel - 20) => vel;
                } else {
                    curRNote + riffIntervals[bi % riffIntervals.cap()] => noteToPlay;
                    (step % 3 == 0 ? baseVel + 2 : baseVel - 18) => vel;
                }
                (step % 3 == 0 ? stepDur * 1.85 : stepDur * 0.85) => noteDur;
            }
        } else if (mode == SPARSE()) {
            if (step == 0) {
                curRNote => noteToPlay;
                baseVel - 8 => vel;
                stepDur * 5.6 => noteDur;
            } else if (step == 6 && Math.random2f(0.0, 1.0) < 0.75) {
                curRNote + chart.fifthAt(bar) => noteToPlay;
                baseVel - 18 => vel;
                stepDur * 5.2 => noteDur;
            } else if (step == 11 && Math.random2f(0.0, 1.0) < pickupProb) {
                nextRNote - 1 => noteToPlay;
                baseVel - 28 => vel;
                stepDur * 0.9 => noteDur;
            }
        } else if (mode == STOP_TIME()) {
            if (isStopHitBar(bar) && step == 0) {
                curRNote => noteToPlay;
                baseVel + 10 => vel;
                stepDur * 2.5 => noteDur;
            }
        }

        if (noteToPlay > 0) {
            playNote(noteToPlay, vel, noteDur, remain, velJitter);
        }
    }
}
