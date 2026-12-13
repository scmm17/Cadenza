// DrumKitPart, DrumLane, DrumBarEvent, DrumBreak
// Purpose: Polyphonic step-grid drum machine supporting simultaneous lanes, fill bars, and randomized multi-bar breaks.
// Imports: framework/composition/grid-part.ck, framework/composition/drum-machine.ck, framework/composition/song-context.ck, framework/devices/patch.ck
// Imported by: framework/cadenza.ck

@import "../composition/grid-part.ck"
@import "../composition/drum-machine.ck"
@import "../composition/song-context.ck"
@import "../devices/patch.ck"

public class DrumLane
{
    int note;
    float probs[];
    int vels[];
    int barFilter[];
    int barPeriod;
    int barOffset;
    int onlyLastBar;

    fun void initDefaults(int drumNote)
    {
        drumNote => note;
        int emptyBars[0];
        emptyBars @=> barFilter;
        0 => barPeriod;
        0 => barOffset;
        false => onlyLastBar;
    }

    fun DrumLane(int drumNote, float p[], int v[])
    {
        initDefaults(drumNote);
        p @=> probs;
        v @=> vels;
    }

    fun DrumLane(int drumNote, float p[], int baseVel)
    {
        initDefaults(drumNote);
        p @=> probs;
        [baseVel] @=> vels;
    }

    // Step-string pattern: 'X' = 1.0 accentVel, 'x' = 1.0 ghostVel,
    // 'o' = 0.75 ghostVel, 'g' = 0.35 ghostVel, '.' / ' ' = 0.0
    fun DrumLane(int drumNote, string pattern, int accentVel, int ghostVel)
    {
        initDefaults(drumNote);
        parsePattern(pattern, accentVel, ghostVel);
    }

    fun void parsePattern(string pattern, int accentVel, int ghostVel)
    {
        string tokens[0];
        for (0 => int i; i < pattern.length(); i++) {
            pattern.substring(i, 1) => string ch;
            if (ch == " " || ch == "|") continue;
            tokens << ch;
        }
        float p[tokens.cap()];
        int v[tokens.cap()];
        for (0 => int i; i < tokens.cap(); i++) {
            tokens[i] => string ch;
            if (ch == "X") {
                1.0 => p[i];
                accentVel => v[i];
            } else if (ch == "x") {
                1.0 => p[i];
                ghostVel => v[i];
            } else if (ch == "o") {
                0.75 => p[i];
                ghostVel => v[i];
            } else if (ch == "g") {
                0.35 => p[i];
                ghostVel => v[i];
            } else {
                0.0 => p[i];
                ghostVel => v[i];
            }
        }
        p @=> probs;
        v @=> vels;
    }

    fun DrumLane setBars(int bars[])
    {
        bars @=> barFilter;
        return this;
    }

    fun DrumLane setBarModulo(int period, int rem)
    {
        period => barPeriod;
        rem => barOffset;
        return this;
    }

    fun DrumLane setOnlyLastBar(int flag)
    {
        flag => onlyLastBar;
        return this;
    }

    fun int matchesBar(int bar, int totalBars)
    {
        if (onlyLastBar && bar != totalBars - 1) return false;
        if (barPeriod > 0 && (bar % barPeriod) != barOffset) return false;
        if (barFilter != null && barFilter.cap() > 0) {
            false => int found;
            for (0 => int i; i < barFilter.cap(); i++) {
                if (barFilter[i] == bar) {
                    true => found;
                    break;
                }
            }
            if (!found) return false;
        }
        return true;
    }

    fun float probAt(int step)
    {
        if (probs == null || probs.cap() == 0) return 0.0;
        return probs[step % probs.cap()];
    }

    fun int velAt(int step)
    {
        if (vels == null || vels.cap() == 0) return 100;
        return vels[step % vels.cap()];
    }
}

public class DrumBarEvent
{
    int bar;
    int step;
    int note;
    int vel;
    float prob;

    fun DrumBarEvent(int b, int s, int n, int v, float p)
    {
        b => bar;
        s => step;
        n => note;
        v => vel;
        p => prob;
    }

    fun DrumBarEvent(int b, int s, int n, int v)
    {
        b => bar;
        s => step;
        n => note;
        v => vel;
        1.0 => prob;
    }
}

public class DrumBreak
{
    DrumBarEvent @ events[0];

    fun void hit(int bar, int step, int note, int vel)
    {
        events << new DrumBarEvent(bar, step, note, vel, 1.0);
    }

    fun void hitProb(int bar, int step, int note, int vel, float prob)
    {
        events << new DrumBarEvent(bar, step, note, vel, prob);
    }
}

public class DrumKitPart extends GridPart
{
    DrumLane @ lanes[0];
    DrumLane @ fillLanes[0];
    DrumBreak @ breaks[0];
    DrumBreak @ fixedEvents;

    int fillBars[];
    int fillLastBar;
    int fillStartStep;
    int activeBreakIdx;
    int useOnlyFixedEvents;
    int velJitter;
    float noteDurFactor;

    fun DrumKitPart(Patch p, int npm, int numBars)
    {
        initGrid(p, npm, numBars, 1);
        int emptyFill[0];
        emptyFill @=> fillBars;
        false => fillLastBar;
        0 => fillStartStep;
        -1 => activeBreakIdx;
        false => useOnlyFixedEvents;
        4 => velJitter;
        0.85 => noteDurFactor;
        null @=> fixedEvents;
    }

    fun DrumLane addLane(DrumLane lane)
    {
        lanes << lane;
        return lane;
    }

    fun DrumLane addStepPattern(int drumNote, float probs[], int vels[])
    {
        DrumLane lane(drumNote, probs, vels);
        lanes << lane;
        return lane;
    }

    fun DrumLane addStepPattern(int drumNote, float probs[], int baseVel)
    {
        DrumLane lane(drumNote, probs, baseVel);
        lanes << lane;
        return lane;
    }

    fun DrumLane addStringLane(int drumNote, string pattern, int accentVel, int ghostVel)
    {
        DrumLane lane(drumNote, pattern, accentVel, ghostVel);
        lanes << lane;
        return lane;
    }

    fun DrumLane addFillLane(DrumLane lane)
    {
        fillLanes << lane;
        return lane;
    }

    fun void setFillBars(int bars[], int startStep)
    {
        bars @=> fillBars;
        startStep => fillStartStep;
    }

    fun void setFillLastBar(int startStep)
    {
        true => fillLastBar;
        startStep => fillStartStep;
    }

    fun void addBreak(DrumBreak brk)
    {
        breaks << brk;
    }

    fun void addFixedHit(int bar, int step, int note, int vel, float prob)
    {
        if (fixedEvents == null) {
            new DrumBreak @=> fixedEvents;
        }
        fixedEvents.hitProb(bar, step, note, vel, prob);
    }

    fun void addFixedHit(int bar, int step, int note, int vel)
    {
        addFixedHit(bar, step, note, vel, 1.0);
    }

    fun int isFillBar(int bar)
    {
        if (fillLastBar && bar == numberOfMeasures - 1) return true;
        if (fillBars == null) return false;
        for (0 => int i; i < fillBars.cap(); i++) {
            if (fillBars[i] == bar) return true;
        }
        return false;
    }

    fun void fireBreakEvents(DrumBreak brk, int bar, int step, dur d, dur remain)
    {
        if (brk == null) return;
        for (0 => int i; i < brk.events.cap(); i++) {
            brk.events[i] @=> DrumBarEvent @ ev;
            if (ev.bar == bar && ev.step == step) {
                if (ev.prob >= 1.0 || Math.random2f(0.0, 1.0) < ev.prob) {
                    playNote(ev.note, ev.vel, d, remain, velJitter);
                }
            }
        }
    }

    fun void fireLanes(DrumLane @ list[], int bar, int step, dur d, dur remain)
    {
        if (list == null) return;
        for (0 => int i; i < list.cap(); i++) {
            list[i] @=> DrumLane @ lane;
            if (lane == null || !lane.matchesBar(bar, numberOfMeasures)) continue;
            lane.probAt(step) => float p;
            if (p <= 0.0) continue;
            if (p >= 1.0 || Math.random2f(0.0, 1.0) < p) {
                playNote(lane.note, lane.velAt(step), d, remain, velJitter);
            }
        }
    }

    fun void onPlayStart(SongContext song)
    {
        if (breaks.cap() > 0) {
            Math.random2(0, breaks.cap() - 1) => activeBreakIdx;
        } else {
            -1 => activeBreakIdx;
        }
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        stepDur * noteDurFactor => dur d;
        if (breaks.cap() > 0 && activeBreakIdx >= 0) {
            fireBreakEvents(breaks[activeBreakIdx], bar, step, d, remain);
        } else if (!useOnlyFixedEvents) {
            if (fillLanes.cap() > 0 && isFillBar(bar) && step >= fillStartStep) {
                fireLanes(fillLanes, bar, step, d, remain);
            } else {
                fireLanes(lanes, bar, step, d, remain);
            }
        }
        if (fixedEvents != null) {
            fireBreakEvents(fixedEvents, bar, step, d, remain);
        }
    }
}
