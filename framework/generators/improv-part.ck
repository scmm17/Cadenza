// ImprovPart, ImprovProfile, OrnamentConfig, ImprovMotifStep
// Purpose: ScaleWalker-driven live improvising soloist with call-and-response phrasing, double-time ornaments, and motif overrides.
// Imports: framework/composition/grid-part.ck, framework/composition/chord-chart.ck, framework/composition/scale-walker.ck, framework/composition/note-collection.ck, framework/composition/song-context.ck, framework/devices/patch.ck
// Imported by: framework/cadenza.ck

@import "../composition/grid-part.ck"
@import "../composition/chord-chart.ck"
@import "../composition/scale-walker.ck"
@import "../composition/note-collection.ck"
@import "../composition/song-context.ck"
@import "../devices/patch.ck"

public class ImprovProfile
{
    float stepProbs[];
    float flurryStepProbs[];
    float downbeatDur;
    float offbeatDur;
    float responseBeat1Dur;
    float sustainDur;
    float sustainChance;
    int sustainedStyle;
    int startScaleIdx;
    int callResponseBars;
    int breathStartStep;
    int breathEndStep;
    float responseEarlyScale;
    float doubleStopProb;
    int doubleStopInterval;
    int doubleStopVelOffset;
    float sweetenB3Prob;

    fun ImprovProfile()
    {
        [0.82, 0.12, 0.68, 0.58, 0.12, 0.68, 0.82, 0.12, 0.68, 0.58, 0.12, 0.68] @=> stepProbs;
        [0.82, 0.48, 0.68, 0.58, 0.48, 0.68, 0.82, 0.48, 0.68, 0.58, 0.48, 0.68] @=> flurryStepProbs;
        2.6 => downbeatDur;
        0.92 => offbeatDur;
        3.8 => responseBeat1Dur;
        4.2 => sustainDur;
        0.35 => sustainChance;
        false => sustainedStyle;
        4 => startScaleIdx;
        2 => callResponseBars;
        4 => breathStartStep;
        8 => breathEndStep;
        0.6 => responseEarlyScale;
        0.0 => doubleStopProb;
        -5 => doubleStopInterval;
        -14 => doubleStopVelOffset;
        0.0 => sweetenB3Prob;
    }

    fun static ImprovProfile swungLicks()
    {
        ImprovProfile p;
        0.25 => p.doubleStopProb;
        0.35 => p.sweetenB3Prob;
        return p;
    }

    fun static ImprovProfile sustained()
    {
        ImprovProfile p;
        [0.85, 0.15, 0.45, 0.55, 0.15, 0.45, 0.55, 0.15, 0.45, 0.55, 0.15, 0.40] @=> p.stepProbs;
        [0.85, 0.15, 0.45, 0.55, 0.15, 0.45, 0.55, 0.15, 0.45, 0.55, 0.15, 0.40] @=> p.flurryStepProbs;
        true => p.sustainedStyle;
        4.2 => p.sustainDur;
        1.6 => p.offbeatDur;
        5 => p.startScaleIdx;
        0.35 => p.sweetenB3Prob;
        return p;
    }

    fun static ImprovProfile tripletRuns()
    {
        ImprovProfile p;
        [0.80, 0.15, 0.65, 0.80, 0.15, 0.65, 0.80, 0.15, 0.65, 0.80, 0.15, 0.65] @=> p.stepProbs;
        [0.80, 0.55, 0.65, 0.80, 0.55, 0.65, 0.80, 0.55, 0.65, 0.80, 0.55, 0.65] @=> p.flurryStepProbs;
        0.35 => p.sweetenB3Prob;
        return p;
    }

    fun static ImprovProfile lyrical()
    {
        ImprovProfile p;
        [0.85, 0.20, 0.50, 0.20, 0.20, 0.50, 0.85, 0.20, 0.20, 0.50, 0.20, 0.20] @=> p.stepProbs;
        [0.85, 0.20, 0.50, 0.20, 0.20, 0.50, 0.85, 0.20, 0.20, 0.50, 0.20, 0.20] @=> p.flurryStepProbs;
        true => p.sustainedStyle;
        4.2 => p.sustainDur;
        1.6 => p.offbeatDur;
        0.35 => p.sweetenB3Prob;
        return p;
    }
}

public class OrnamentConfig
{
    int enabled;
    int maxExtraPerBar;
    int minExtraGapTicks;
    float graceProb;
    float accentPassingProb;
    float softPassingProb;
    float flurryPassingProb;
    float trillBar48Prob;
    float trillMidBarProb;
    int maxTrillsPerChorus;
    int trillCooldownBars;
    int trillLength;
    float graceResolveDoubleStopProb;

    fun OrnamentConfig()
    {
        false => enabled;
        2 => maxExtraPerBar;
        4 => minExtraGapTicks;
        0.24 => graceProb;
        0.10 => accentPassingProb;
        0.11 => softPassingProb;
        0.18 => flurryPassingProb;
        0.38 => trillBar48Prob;
        0.22 => trillMidBarProb;
        2 => maxTrillsPerChorus;
        4 => trillCooldownBars;
        6 => trillLength;
        0.20 => graceResolveDoubleStopProb;
    }

    fun static OrnamentConfig doubleTimeBlues()
    {
        OrnamentConfig cfg;
        true => cfg.enabled;
        return cfg;
    }
}

public class ImprovMotifStep
{
    int bar;
    int step;
    int semitone;
    int velOffset;
    float durSteps;

    fun ImprovMotifStep(int b, int s, int semi, int vOff, float ds)
    {
        b => bar;
        s => step;
        semi => semitone;
        vOff => velOffset;
        ds => durSteps;
    }
}

public class ImprovPart extends GridPart
{
    ChordChart @ chart;
    ScaleWalker @ walker;
    ImprovProfile @ profile;
    OrnamentConfig @ ornaments;

    int octOffset;
    int baseVel;
    int velJitter;
    int minMidi;
    int maxMidi;

    ImprovMotifStep @ motifOverrides[0];
    int motifOverrideBars[];
    int subTurnaroundBar;

    // Per-chorus runtime state
    int phraseActive;
    int trillRemain;
    int trillStep;
    int trillCount;
    int nextTrillBar;
    int trillPair[2];
    int gracePair[2];
    int pendingResolveMidi;
    int lastPlayedMidi;
    int lastExtraTick;
    int holdNextPassingLanding;
    int holdUntilTick;
    int extraNotesThisBar;

    fun void initImprov(Patch p, ChordChart c, NoteCollection scale, ImprovProfile prof, int npm, int numBars, int oct, int vel)
    {
        initGrid(p, npm, numBars, 1);
        c @=> chart;
        new ScaleWalker(scale) @=> walker;
        (prof != null ? prof : new ImprovProfile) @=> profile;
        new OrnamentConfig @=> ornaments;
        oct => octOffset;
        vel => baseVel;
        6 => velJitter;
        12 => minMidi;
        115 => maxMidi;
        int emptyBars[0];
        emptyBars @=> motifOverrideBars;
        -1 => subTurnaroundBar;
    }

    fun ImprovPart(Patch p, ChordChart c, NoteCollection scale, ImprovProfile prof, int npm, int numBars, int oct, int vel)
    {
        initImprov(p, c, scale, prof, npm, numBars, oct, vel);
    }

    fun ImprovPart(Patch p, ChordChart c, NoteCollection scale, ImprovProfile prof, int oct, int vel)
    {
        initImprov(p, c, scale, prof, 12, (c != null ? c.numBars() : 4), oct, vel);
    }

    fun ImprovPart enableDoubleTimeOrnaments(OrnamentConfig cfg)
    {
        2 => subdivision;
        (cfg != null ? cfg : OrnamentConfig.doubleTimeBlues()) @=> ornaments;
        true => ornaments.enabled;
        return this;
    }

    fun void addMotifStep(int bar, int step, int semitone, int velOffset, float durSteps)
    {
        motifOverrides << new ImprovMotifStep(bar, step, semitone, velOffset, durSteps);
        markMotifBar(bar);
    }

    fun void markMotifBar(int bar)
    {
        for (0 => int i; i < motifOverrideBars.cap(); i++) {
            if (motifOverrideBars[i] == bar) return;
        }
        motifOverrideBars << bar;
    }

    fun int isMotifOverrideBar(int bar)
    {
        for (0 => int i; i < motifOverrideBars.cap(); i++) {
            if (motifOverrideBars[i] == bar) return true;
        }
        return false;
    }

    fun ImprovPart enable12BarBluesTurnaround()
    {
        // Bar 10 (bar 11): descending blues turnaround
        addMotifStep(10, 0, 12, 4, 2.6);
        addMotifStep(10, 3, 10, 4, 2.6);
        addMotifStep(10, 6, 9,  4, 2.6);
        addMotifStep(10, 9, 8,  4, 2.6);
        // Bar 11 (bar 12): resolve
        addMotifStep(11, 0, 7,   4, 4.2);
        addMotifStep(11, 5, 10, -4, 2.4);
        addMotifStep(11, 9, 12, -4, 2.4);
        11 => subTurnaroundBar;
        return this;
    }

    fun ImprovPart enableBluesOutroTag()
    {
        // Bar 0: descending blues sigh
        addMotifStep(0, 0, 12, 0, 2.5);
        addMotifStep(0, 3, 10, 0, 2.5);
        addMotifStep(0, 6, 7,  0, 2.5);
        addMotifStep(0, 9, 6,  0, 2.5);
        // Bar 1: approach
        addMotifStep(1, 0, 5,  0, 3.0);
        addMotifStep(1, 5, 3,  0, 3.0);
        addMotifStep(1, 9, 4,  0, 3.0);
        // Bar 2: held tonic
        addMotifStep(2, 0, 12, 0, 8.0);
        // Bars 3..4 silent hold
        markMotifBar(3);
        markMotifBar(4);
        return this;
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

    fun void emitSoloNote(int midi, int vel, dur d, dur remain, int withDoubleStop, int jitter)
    {
        clampRange(midi, minMidi, maxMidi) => int clamped;
        clamped => lastPlayedMidi;
        playNote(clamped, vel, d, remain, jitter);
        if (withDoubleStop) {
            clampRange(clamped + profile.doubleStopInterval, minMidi, maxMidi) => int dsNote;
            playNote(dsNote, vel + profile.doubleStopVelOffset, d, remain, jitter);
        }
    }

    fun int isResponseBar(int bar)
    {
        if (profile.callResponseBars <= 1) return false;
        return (bar % profile.callResponseBars) == (profile.callResponseBars - 1);
    }

    fun int inBreathingRest(int bar, int step)
    {
        if (!isResponseBar(bar)) return false;
        return (step >= profile.breathStartStep && step <= profile.breathEndStep);
    }

    fun void onPlayStart(SongContext song)
    {
        if (walker != null) {
            walker.reset(profile.startScaleIdx, 1);
        }
        1 => phraseActive;
        0 => trillRemain;
        0 => trillStep;
        0 => trillCount;
        0 => nextTrillBar;
        -1 => pendingResolveMidi;
        -1 => lastPlayedMidi;
        -10 => lastExtraTick;
        0 => holdNextPassingLanding;
        -1 => holdUntilTick;
        0 => extraNotesThisBar;
    }

    fun void onBarStart(SongContext song, int bar)
    {
        if (profile.callResponseBars > 0 && bar % profile.callResponseBars == 0) {
            Math.random2(0, 2) => phraseActive;
        }
        0 => extraNotesThisBar;
    }

    fun void onBarDisabled(SongContext song, int bar)
    {
        0 => trillRemain;
        -1 => pendingResolveMidi;
        0 => holdNextPassingLanding;
        -1 => holdUntilTick;
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (chart == null || walker == null) return;
        song.rootNote + octOffset * 12 => int soloBase;
        chart.rootAt(bar) => int chordRoot;
        (subdivision > 1 ? 1 : 0) => int isDoubleTime;
        bar * (notesPerMeasure * (subdivision < 1 ? 1 : subdivision)) + step * (subdivision < 1 ? 1 : subdivision) => int absTick;
        stepDur / (subdivision < 1 ? 1 : subdivision) => dur tickDur;

        // 1. Active trill continuation on main step
        if (isDoubleTime && ornaments.enabled && trillRemain > 0) {
            (trillStep % 2 == 0 ? trillPair[0] : trillPair[1]) => int tNote;
            if (trillRemain == 1) {
                emitSoloNote(tNote, baseVel - 6, stepDur * 2.6, remain, false, 3);
                absTick + 4 => holdUntilTick;
            } else {
                (trillStep == 0 ? baseVel - 16 : baseVel - 20) => int tv;
                emitSoloNote(tNote, tv, tickDur * 0.90, remain, false, 3);
            }
            trillStep++;
            trillRemain--;
            return;
        }

        // 2. Grace-note resolution
        if (isDoubleTime && ornaments.enabled && pendingResolveMidi > 0) {
            pendingResolveMidi => int resMidi;
            -1 => pendingResolveMidi;
            (Math.random2f(0.0, 1.0) < ornaments.graceResolveDoubleStopProb) => int ds;
            emitSoloNote(resMidi, baseVel + 6, stepDur * 2.2, remain, ds, 4);
            return;
        }

        // 3. Soft passing-note landing
        if (isDoubleTime && ornaments.enabled && holdNextPassingLanding) {
            0 => holdNextPassingLanding;
            walker.nextIndex(chart, bar, true) => int idx;
            walker.scale.notes[idx] => int semitone;
            if (profile.sweetenB3Prob > 0.0 && walker.dir > 0 && (semitone % 12) == 3 &&
                chordRoot == 0 && Math.random2f(0.0, 1.0) < profile.sweetenB3Prob) {
                semitone + 1 => semitone;
            }
            (step % 3 == 0 ? baseVel + 4 : baseVel - 4) => int pv;
            (step >= 10 ? stepDur * 2.0 : stepDur * 2.5) => dur pDur;
            emitSoloNote(soloBase + semitone, pv, pDur, remain, false, 5);
            absTick + 3 => holdUntilTick;
            return;
        }

        // 4. Optional trill start (double-time)
        if (isDoubleTime && ornaments.enabled && !isMotifOverrideBar(bar) &&
            trillCount < ornaments.maxTrillsPerChorus && bar >= nextTrillBar && absTick >= holdUntilTick) {
            if (!inBreathingRest(bar, step) && (step == 0 || step == 6)) {
                0.0 => float trillProb;
                if ((bar == 4 || bar == 8) && step == 0) ornaments.trillBar48Prob => trillProb;
                else if (bar % 2 == 0 && step == 6) ornaments.trillMidBarProb => trillProb;
                if (trillProb > 0.0 && Math.random2f(0.0, 1.0) < trillProb) {
                    pickTrillPair(soloBase, chordRoot, trillPair);
                    emitSoloNote(trillPair[0], baseVel - 16, tickDur * 0.90, remain, false, 3);
                    1 => trillStep;
                    ornaments.trillLength => trillRemain;
                    trillCount++;
                    bar + ornaments.trillCooldownBars => nextTrillBar;
                    return;
                }
            }
        }

        // 5. Motif override bars (turnarounds / outro tags)
        if (isMotifOverrideBar(bar)) {
            for (0 => int i; i < motifOverrides.cap(); i++) {
                motifOverrides[i] @=> ImprovMotifStep @ motif;
                if (motif.bar == bar && motif.step == step) {
                    motif.durSteps => float dMult;
                    if (isDoubleTime && bar == subTurnaroundBar && step == 9 && dMult < 3.0) {
                        3.0 => dMult;
                    }
                    emitSoloNote(soloBase + motif.semitone, baseVel + motif.velOffset, stepDur * dMult, remain, false, 0);
                }
            }
            return;
        }

        // 6. Standard call-and-response improv step
        if (inBreathingRest(bar, step)) return;
        if (isDoubleTime && absTick < holdUntilTick) return;

        0.5 => float p;
        if (phraseActive == 1 && profile.flurryStepProbs != null && profile.flurryStepProbs.cap() > 0) {
            profile.flurryStepProbs[step % profile.flurryStepProbs.cap()] => p;
        } else if (profile.stepProbs != null && profile.stepProbs.cap() > 0) {
            profile.stepProbs[step % profile.stepProbs.cap()] => p;
        }

        if (isResponseBar(bar) && step >= 1 && step <= 3) {
            p * profile.responseEarlyScale => p;
        }

        if (Math.random2f(0.0, 1.0) < p) {
            (step == 0 || step == 6) => int nudge;
            walker.nextIndex(chart, bar, nudge) => int idx;
            walker.scale.notes[idx] => int semitone;

            if (profile.sweetenB3Prob > 0.0 && walker.dir > 0 && (semitone % 12) == 3 &&
                chordRoot == 0 && Math.random2f(0.0, 1.0) < profile.sweetenB3Prob) {
                semitone + 1 => semitone;
            }

            (step % 3 == 0 ? baseVel + 6 : baseVel - 6) => int vel;
            stepDur * profile.offbeatDur => dur ndur;
            if (profile.sustainedStyle) {
                ((step == 0 || step == 6) ? stepDur * profile.sustainDur : stepDur * profile.offbeatDur) => ndur;
            } else if (isResponseBar(bar) && step == 0) {
                stepDur * profile.responseBeat1Dur => ndur;
            } else if (step % 3 == 0 && Math.random2f(0.0, 1.0) < profile.sustainChance) {
                stepDur * profile.downbeatDur => ndur;
            }

            false => int addDS;
            if (profile.doubleStopProb > 0.0 && (step == 0 || step == 6) &&
                Math.random2f(0.0, 1.0) < profile.doubleStopProb) {
                true => addDS;
            }
            emitSoloNote(soloBase + semitone, vel, ndur, remain, addDS, velJitter);
        }
    }

    fun void onSubStep(SongContext song, int bar, int tick, dur tickDur, dur remain)
    {
        if (!ornaments.enabled || chart == null || walker == null) return;
        song.rootNote + octOffset * 12 => int soloBase;
        chart.rootAt(bar) => int chordRoot;
        chart.nextRootAt(bar) => int nextR;
        notesPerMeasure * subdivision => int ticksPerBar;
        bar * ticksPerBar + tick => int absTick;

        if (trillRemain > 0) {
            (trillStep % 2 == 0 ? trillPair[0] : trillPair[1]) => int tNote;
            if (trillRemain == 1) {
                (tickDur * 2.0) * 2.6 => dur endDur;
                emitSoloNote(tNote, baseVel - 6, endDur, remain, false, 3);
                absTick + 4 => holdUntilTick;
            } else {
                emitSoloNote(tNote, baseVel - 20, tickDur * 0.90, remain, false, 3);
            }
            trillStep++;
            trillRemain--;
            return;
        }

        if (bar == subTurnaroundBar && tick == 17) {
            if (Math.random2f(0.0, 1.0) < 0.50) {
                emitSoloNote(soloBase + 11, baseVel - 20, tickDur * 0.85, remain, false, 0);
            }
            return;
        }

        if (isMotifOverrideBar(bar)) return;
        tick / subdivision => int s;
        if (inBreathingRest(bar, s) || absTick < holdUntilTick) return;
        if (extraNotesThisBar >= ornaments.maxExtraPerBar || absTick < lastExtraTick + ornaments.minExtraGapTicks) return;

        if ((tick == 11 || (tick == 23 && bar < numberOfMeasures - 3)) && Math.random2f(0.0, 1.0) < ornaments.graceProb) {
            (tick == 23 ? nextR : chordRoot) => int targetR;
            pickGracePair(soloBase, targetR, gracePair);
            gracePair[1] => pendingResolveMidi;
            emitSoloNote(gracePair[0], baseVel - 6, tickDur * 0.85, remain, false, 3);
            extraNotesThisBar++;
            absTick => lastExtraTick;
        } else if ((tick == 5 || tick == 17) && Math.random2f(0.0, 1.0) < ornaments.accentPassingProb) {
            walker.nextPassingMidi(soloBase, chordRoot, lastPlayedMidi) => int pMidi;
            emitSoloNote(pMidi, baseVel + 2, tickDur * 0.80, remain, false, 4);
            extraNotesThisBar++;
            absTick => lastExtraTick;
        } else if (tick == 3 || tick == 7 || tick == 9 || tick == 15 || tick == 19 || tick == 21) {
            (phraseActive == 1 ? ornaments.flurryPassingProb : ornaments.softPassingProb) => float passP;
            if (Math.random2f(0.0, 1.0) < passP) {
                walker.nextPassingMidi(soloBase, chordRoot, lastPlayedMidi) => int pMidi;
                emitSoloNote(pMidi, baseVel - 22, tickDur * 0.90, remain, false, 4);
                extraNotesThisBar++;
                absTick => lastExtraTick;
                1 => holdNextPassingLanding;
            }
        }
    }
}
