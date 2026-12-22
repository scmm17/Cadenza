@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class ClockLogPatch extends Patch
{
    string eventLog[0];
    int noteOffCounts[128];
    float noteOffBeats[0];
    time noteOffTimes[0];

    fun ClockLogPatch()
    {
        GuiLink.setEnabled(false);
        Patch();
        "" => deviceName;
    }

    fun void resetLog()
    {
        eventLog.clear();
        noteOffBeats.clear();
        noteOffTimes.clear();
        for (0 => int i; i < 128; i++) {
            0 => noteOffCounts[i];
        }
    }

    fun int triggerNoteOn(int note, int velocity)
    {
        if (muted) {
            return 0;
        }
        beforeNoteOn();
        if (activeNotes[note] > 0) {
            noteOff(note);
        }
        noteGen[note]++;
        noteGen[note] => int gen;
        1 => activeNotes[note];
        eventLog << ("ON:" + Std.itoa(note));
        return gen;
    }

    fun void noteOff(int note)
    {
        if (note >= 0 && note < 128) {
            noteGen[note]++;
            if (activeNotes[note] > 0) {
                activeNotes[note]--;
            }
            noteOffCounts[note]++;
        }
        eventLog << ("OFF:" + Std.itoa(note));
        if (clock != null) {
            noteOffBeats << clock.songBeat;
        } else {
            noteOffBeats << -1.0;
        }
        noteOffTimes << now;
    }
}

class ClockTestSong extends MockSong
{
    fun ClockTestSong()
    {
        MockSong();
        0 => SongContext.isPaused;
        0 => restartRequested;
        0 => forever;
        1 => allMode;
        clock.setSlewMs(0.0);
        clock.setImmediateBpm(120.0);
        clock.resume();
    }

    fun void setBPM(float b)
    {
        b => BPM;
        60::second / b => beat;
        if (clock != null) {
            clock.setTargetBpm(b);
        }
    }

    fun void advanceBeats(float beats)
    {
        if (beats <= 0.0) return;
        if (isBeatClockActive()) {
            waitUntilBeat(clock.songBeat + beats);
        } else {
            advance(beats * beat);
        }
    }

    fun void waitUntilBeat(float targetBeat)
    {
        if (!isBeatClockActive()) return;
        while (clock.songBeat < targetBeat - 1e-6) {
            if (restartRequested || !clock.running) break;
            if (SongContext.isPaused) {
                resumeEvent => now;
                if (restartRequested || !clock.running) break;
                continue;
            }
            clock.tickEvent => now;
        }
    }
}

class SyncProbeGridPart extends GridPart
{
    time finishTime;
    int done;

    fun SyncProbeGridPart(Patch p, int npm, int numBars)
    {
        initGrid(p, npm, numBars, 1);
        0 => done;
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (patch != null) {
            playNote(60 + step, 90, stepDur * 0.5, remain);
        }
    }
}

public class MusicalClockTests
{
    fun static void runPartAndStamp(Part @ p, SongContext @ song, time out[], int idx, int done[])
    {
        p.play(song);
        now => out[idx];
        1 => done[idx];
    }

    fun static void waitAndPlay(ClockTestSong @ s, ClockLogPatch @ p, float targetBeat, int note, float durBeats)
    {
        s.waitUntilBeat(targetBeat);
        p.noteOnBeats(note, 100, durBeats);
    }

    fun static void waitForRestart(ClockTestSong @ s, float targetBeat, int wokeFlag[])
    {
        s.waitUntilBeat(targetBeat);
        1 => wokeFlag[0];
    }

    fun static void run()
    {
        <<< "--- MusicalClock & Beat Scheduling Tests ---" >>>;

        // 1. Clock beat integration across tempos
        MusicalClock c1;
        c1.setSlewMs(0.0);
        c1.resume();
        c1.setImmediateBpm(120.0);
        c1.stepMs(500.0, now);
        Assert.equalFloat("clock_120bpm_500ms", c1.songBeat, 1.0, 0.001);

        c1.setImmediateBpm(60.0);
        c1.stepMs(1000.0, now);
        Assert.equalFloat("clock_60bpm_1000ms", c1.songBeat, 2.0, 0.001);

        c1.setImmediateBpm(240.0);
        c1.stepMs(250.0, now);
        Assert.equalFloat("clock_240bpm_250ms", c1.songBeat, 3.0, 0.001);

        // 2. Slew-rate smoothing (~40 ms)
        MusicalClock cSlew;
        cSlew.setSlewMs(40.0);
        cSlew.setImmediateBpm(120.0);
        // Paused/stopped snaps immediately
        cSlew.setTargetBpm(180.0);
        Assert.equalFloat("slew_pausedSnaps", cSlew.bpm, 180.0, 0.001);

        // Running & unpaused slews smoothly
        cSlew.setImmediateBpm(120.0);
        1 => cSlew.running;
        0 => cSlew.paused;
        cSlew.setTargetBpm(180.0);
        Assert.equalFloat("slew_noImmediateJump", cSlew.bpm, 120.0, 0.001);
        for (0 => int i; i < 40; i++) {
            cSlew.stepMs(1.0, now);
        }
        // After 1 tau (40 ms): 120 + 60 * (1 - 1/e) ~= 157.93
        Assert.equalFloat("slew_afterOneTau", cSlew.bpm, 157.93, 1.5);
        for (0 => int i; i < 250; i++) {
            cSlew.stepMs(1.0, now);
        }
        Assert.equalFloat("slew_converged", cSlew.bpm, 180.0, 0.001);
        0 => cSlew.running;

        // 3. Beat-scheduled note-offs under accelerando & ritardando
        MusicalClock cNote;
        cNote.setSlewMs(0.0);
        1 => cNote.beatSchedulingEnabled;
        0 => cNote.paused;
        cNote.setImmediateBpm(120.0);

        ClockLogPatch pNote;
        pNote.attachClock(cNote);

        // Accelerando: 120 -> 240 BPM halfway through a 1.0-beat note (~375 ms total)
        now => time tAcc;
        pNote.noteOnBeats(60, 100, 1.0);
        250::ms => now;
        cNote.stepMs(250.0, now);
        Assert.equalInt("accel_activeAtHalfBeat", pNote.activeNotes[60], 1);
        cNote.setTargetBpm(240.0);
        124::ms => now;
        cNote.stepMs(124.0, now);
        Assert.equalInt("accel_stillActiveBeforeBeat1", pNote.activeNotes[60], 1);
        2::ms => now;
        cNote.stepMs(2.0, now);
        Assert.equalInt("accel_releasedAtBeat1", pNote.activeNotes[60], 0);
        Assert.equalFloat("accel_releaseElapsedMs", (now - tAcc) / 1::ms, 376.0, 1.0);
        Assert.equalFloat("accel_releaseBeat", pNote.noteOffBeats[0], 1.0, 0.01);

        // Ritardando: 120 -> 60 BPM halfway through a 1.0-beat note (~750 ms total)
        cNote.resetBeat();
        cNote.setImmediateBpm(120.0);
        pNote.resetLog();
        now => time tRit;
        pNote.noteOnBeats(62, 100, 1.0);
        250::ms => now;
        cNote.stepMs(250.0, now);
        Assert.equalInt("rit_activeAtHalfBeat", pNote.activeNotes[62], 1);
        cNote.setTargetBpm(60.0);
        498::ms => now;
        cNote.stepMs(498.0, now);
        Assert.equalInt("rit_stillActiveBeforeBeat1", pNote.activeNotes[62], 1);
        3::ms => now;
        cNote.stepMs(3.0, now);
        Assert.equalInt("rit_releasedAtBeat1", pNote.activeNotes[62], 0);
        Assert.equalFloat("rit_releaseElapsedMs", (now - tRit) / 1::ms, 751.0, 1.0);
        Assert.equalFloat("rit_releaseBeat", pNote.noteOffBeats[0], 1.0, 0.01);

        // 4. 15 ms minimum wall-clock hold floor
        cNote.resetBeat();
        cNote.setImmediateBpm(60.0);
        pNote.resetLog();
        // 0.04 beats = 40 ms at 60 BPM; jump to 400 BPM -> 6 ms musically, must hold >= 15 ms
        pNote.noteOnBeats(64, 100, 0.04);
        cNote.setTargetBpm(400.0);
        10::ms => now;
        cNote.stepMs(10.0, now);
        Assert.equalInt("floor_stillActiveAt10ms", pNote.activeNotes[64], 1);
        6::ms => now;
        cNote.stepMs(6.0, now);
        Assert.equalInt("floor_releasedAt16ms", pNote.activeNotes[64], 0);
        pNote.detachClock();

        // 5. Deterministic phase ordering: OFF strictly before ON at same beat
        ClockTestSong phaseSong;
        ClockLogPatch phasePatch;
        phasePatch.attachClock(phaseSong.clock);
        phaseSong.clock.start();

        phasePatch.noteOnBeats(60, 100, 1.0);
        spork ~ waitAndPlay(phaseSong, phasePatch, 1.0, 64, 0.5);
        phaseSong.waitUntilBeat(1.1);
        phaseSong.clock.stop();

        Assert.isTrue("phase_hasThreeEvents", phasePatch.eventLog.cap() >= 3);
        if (phasePatch.eventLog.cap() >= 3) {
            Assert.equalString("phase_evt0_on60", phasePatch.eventLog[0], "ON:60");
            Assert.equalString("phase_evt1_off60", phasePatch.eventLog[1], "OFF:60");
            Assert.equalString("phase_evt2_on64", phasePatch.eventLog[2], "ON:64");
        }
        phasePatch.detachClock();

        // 6. Zero inter-shred phase drift across GridPart + ChordProgression + MidiPart under live BPM changes
        ClockTestSong driftSong;
        ClockLogPatch driftGridPatch;
        ClockLogPatch driftChordPatch;
        ClockLogPatch driftMidiPatch;
        driftGridPatch.attachClock(driftSong.clock);
        driftChordPatch.attachClock(driftSong.clock);
        driftMidiPatch.attachClock(driftSong.clock);

        SyncProbeGridPart gPart(driftGridPatch, 4, 2);

        Chord chords[2];
        [60, 64] @=> chords[0].notes;
        [65, 69] @=> chords[1].notes;
        [0, 0] @=> int offsets[];
        ChordProgression cPart(driftChordPatch, chords, offsets, false, 1, 2, [1.0]);
        [90] @=> cPart.velocities;

        MidiNoteEvent @ mEvs[4];
        new MidiNoteEvent(0, 480, 0, 0, 72, 90) @=> mEvs[0];
        new MidiNoteEvent(960, 480, 0, 0, 74, 90) @=> mEvs[1];
        new MidiNoteEvent(1920, 480, 0, 0, 76, 90) @=> mEvs[2];
        new MidiNoteEvent(2880, 480, 0, 0, 77, 90) @=> mEvs[3];
        MidiPart mPart(driftMidiPatch, mEvs, 480, 0, 3840, 0);

        time finishTimes[3];
        int doneFlags[3];
        0 => doneFlags[0]; 0 => doneFlags[1]; 0 => doneFlags[2];

        now => time startAll;
        driftSong.clock.start();
        spork ~ runPartAndStamp(gPart, driftSong, finishTimes, 0, doneFlags);
        spork ~ runPartAndStamp(cPart, driftSong, finishTimes, 1, doneFlags);
        spork ~ runPartAndStamp(mPart, driftSong, finishTimes, 2, doneFlags);

        // Beats 0..2 at 120 BPM (1000 ms), 2..6 at 200 BPM (1200 ms), 6..8 at 80 BPM (1500 ms) => ~3700 ms total
        driftSong.waitUntilBeat(2.0);
        driftSong.setBPM(200.0);
        driftSong.waitUntilBeat(6.0);
        driftSong.setBPM(80.0);
        driftSong.waitUntilBeat(8.0);

        0 => int waitGuard;
        while ((!doneFlags[0] || !doneFlags[1] || !doneFlags[2]) && waitGuard < 20) {
            1::ms => now;
            waitGuard++;
        }
        // Let any final note-off flush cleanly
        driftSong.waitUntilBeat(8.05);
        driftSong.clock.stop();

        Assert.isTrue("drift_allFinished", doneFlags[0] && doneFlags[1] && doneFlags[2]);
        finishTimes[0] => time minT;
        finishTimes[0] => time maxT;
        for (1 => int i; i < 3; i++) {
            if (finishTimes[i] < minT) finishTimes[i] => minT;
            if (finishTimes[i] > maxT) finishTimes[i] => maxT;
        }
        Assert.isTrue("drift_spreadWithin4ms", (maxT - minT) <= 4::ms);
        Assert.equalFloat("drift_integratedElapsedMs", (maxT - startAll) / 1::ms, 3700.0, 30.0);

        0 => int stuckCount;
        for (0 => int n; n < 128; n++) {
            stuckCount + driftGridPatch.activeNotes[n] + driftChordPatch.activeNotes[n] + driftMidiPatch.activeNotes[n] => stuckCount;
        }
        Assert.equalInt("drift_noStuckNotes", stuckCount, 0);
        driftGridPatch.detachClock();
        driftChordPatch.detachClock();
        driftMidiPatch.detachClock();

        // 7. Pause/Resume, retrigger, sendAllNotesOff, and restartRequested wake
        ClockTestSong ctrlSong;
        ClockLogPatch ctrlPatch;
        ctrlPatch.attachClock(ctrlSong.clock);
        GuiLink.bindClock(ctrlSong.clock);
        ctrlSong.clock.start();

        ctrlSong.waitUntilBeat(0.5);
        ctrlSong.clock.pause();
        ctrlSong.clock.songBeat => float pausedBeat;
        100::ms => now;
        Assert.equalFloat("pause_clockFrozen", ctrlSong.clock.songBeat, pausedBeat, 0.001);
        Assert.equalFloat("pause_guiLinkFrozen", GuiLink.currentBeat(), pausedBeat, 0.001);
        ctrlSong.clock.resume();
        50::ms => now;
        Assert.isTrue("resume_clockAdvances", ctrlSong.clock.songBeat > pausedBeat + 0.05);

        // Overlapping same-pitch retrigger suppresses stale beat-off
        ctrlPatch.resetLog();
        ctrlSong.clock.resetBeat();
        ctrlPatch.noteOnBeats(60, 100, 2.0);
        ctrlSong.waitUntilBeat(0.5);
        ctrlPatch.noteOnBeats(60, 90, 2.5);
        Assert.equalInt("retrigger_immediateOff", ctrlPatch.noteOffCounts[60], 1);
        ctrlSong.waitUntilBeat(2.2); // Past first note's 2.0 deadline
        Assert.equalInt("retrigger_staleSuppressed", ctrlPatch.activeNotes[60], 1);
        Assert.equalInt("retrigger_stillOneOff", ctrlPatch.noteOffCounts[60], 1);

        // sendAllNotesOff clears pending beat note-offs
        ctrlPatch.sendAllNotesOff();
        Assert.equalInt("allOff_clearsQueue", ctrlPatch.beatOffNotes.cap(), 0);
        ctrlPatch.noteOnBeats(60, 100, 5.0);
        ctrlSong.waitUntilBeat(3.2); // Past previous note's 3.0 deadline
        Assert.equalInt("allOff_noStaleOff", ctrlPatch.activeNotes[60], 1);
        ctrlPatch.sendAllNotesOff();

        // restartRequested + resetBeat wakes waitUntilBeat immediately
        int woke[1];
        0 => woke[0];
        spork ~ waitForRestart(ctrlSong, 100.0, woke);
        5::ms => now;
        Assert.equalInt("restart_stillWaiting", woke[0], 0);
        1 => ctrlSong.restartRequested;
        ctrlSong.clock.resetBeat();
        5::ms => now;
        Assert.equalInt("restart_wokeImmediately", woke[0], 1);

        // 8. GuiLink.bindClock / unbindClock
        Assert.isTrue("guiLink_boundActive", GuiLink.currentBeat() >= 0.0);
        ctrlSong.clock.stop();
        GuiLink.unbindClock();
        GuiLink.resetClock();
        Assert.equalFloat("guiLink_unboundResets", GuiLink.currentBeat(), -1.0, 0.001);
        ctrlPatch.detachClock();
    }
}
