@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class RecordingDrumPatch extends MockPatch {
    int notes[0];
    int vels[0];
    dur durs[0];

    fun void resetLog() {
        notes.clear();
        vels.clear();
        durs.clear();
    }

    fun void noteOn(int note, int velocity, dur duration) {
        notes << note;
        vels << velocity;
        durs << duration;
        note => lastNotePlayed;
        velocity => lastVelocityPlayed;
        duration => lastDurationPlayed;
    }
}

public class DrumKitPartTests {
    fun static void run() {
        <<< "--- DrumKitPart Tests ---" >>>;

        MockSong song;
        RecordingDrumPatch patch;

        // 1. Simultaneous polyphonic lanes + string pattern parser
        DrumKitPart dk(patch, 4, 2);
        0 => dk.velJitter;
        dk.addStringLane(DrumMachine.BassDrum(), "X..x", 110, 80);
        dk.addStringLane(DrumMachine.ClosedHat(), "X.X.", 90, 70);
        dk.addStepPattern(DrumMachine.Cymbal(), [1.0, 0.0, 0.0, 0.0], 115).setBars([0]);
        dk.play(song);

        // Bar 0 step 0: BassDrum(110), ClosedHat(90), Cymbal(115) = 3 hits
        // Bar 0 step 2: ClosedHat(90) = 1 hit
        // Bar 0 step 3: BassDrum(80) = 1 hit
        // Bar 1 step 0: BassDrum(110), ClosedHat(90) = 2 hits
        // Bar 1 step 2: ClosedHat(90) = 1 hit
        // Bar 1 step 3: BassDrum(80) = 1 hit
        // Total = 9 hits
        Assert.equalInt("testDrumKit_polyphonicCount", patch.notes.cap(), 9);
        Assert.equalInt("testDrumKit_step0Kick", patch.notes[0], DrumMachine.BassDrum());
        Assert.equalInt("testDrumKit_step0Hat", patch.notes[1], DrumMachine.ClosedHat());
        Assert.equalInt("testDrumKit_step0Crash", patch.notes[2], DrumMachine.Cymbal());
        Assert.equalInt("testDrumKit_step0KickVel", patch.vels[0], 110);
        Assert.equalInt("testDrumKit_step3GhostKickVel", patch.vels[4], 80);

        // 2. Fill bars replace main lanes on fillStartStep..npm-1
        patch.resetLog();
        DrumKitPart dkFill(patch, 4, 2);
        0 => dkFill.velJitter;
        dkFill.addStringLane(DrumMachine.BassDrum(), "X...", 100, 80);
        dkFill.addFillLane(new DrumLane(DrumMachine.HiTom(), [0.0, 0.0, 1.0, 1.0], 95));
        dkFill.setFillLastBar(2);
        dkFill.play(song);
        // Bar 0 step 0: Kick; Bar 1 step 0: Kick; Bar 1 steps 2,3: HiTom, HiTom
        Assert.equalInt("testDrumKit_fillCount", patch.notes.cap(), 4);
        Assert.equalInt("testDrumKit_fillTom1", patch.notes[2], DrumMachine.HiTom());
        Assert.equalInt("testDrumKit_fillTom2", patch.notes[3], DrumMachine.HiTom());

        // 3. Randomized DrumBreaks
        patch.resetLog();
        DrumKitPart dkBreak(patch, 24, 2);
        0 => dkBreak.velJitter;
        DrumBreak b0;
        b0.hit(0, 0, DrumMachine.Cymbal(), 118);
        b0.hit(0, 0, DrumMachine.BassDrum(), 120);
        b0.hit(1, 23, DrumMachine.SnareDrum(), 115);
        DrumBreak b1;
        b1.hit(0, 0, DrumMachine.Cymbal(), 118);
        b1.hit(0, 0, DrumMachine.BassDrum(), 120);
        b1.hit(1, 23, DrumMachine.SnareDrum(), 115);
        dkBreak.addBreak(b0);
        dkBreak.addBreak(b1);
        dkBreak.play(song);

        Assert.equalInt("testDrumKit_breakCount", patch.notes.cap(), 3);
        Assert.equalInt("testDrumKit_breakFinalSnare", patch.notes[2], DrumMachine.SnareDrum());
        Assert.equalFloat("testDrumKit_breakClampsFinalStep", patch.durs[2] / 1::ms, ((song.whole() / 24) * 0.85) / 1::ms, 0.01);
    }
}
