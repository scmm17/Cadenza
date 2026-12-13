@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class RecordingNotePatch extends MockPatch {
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

public class BassAndCompTests {
    fun static void run() {
        <<< "--- BassPart & CompPart Tests ---" >>>;

        MockSong song;
        57 => song.rootNote; // A3 -> bassBase = A1 (33)
        RecordingNotePatch patch;

        // 1. BassPart WALKING with 12-bar turnaround and root anchoring
        [0, 0, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7] @=> int stdRoots[];
        ChordChart bluesChart(stdRoots);

        BassPart walkBass(patch, bluesChart, 12, 12, BassPart.WALKING());
        walkBass.enable12BarTurnaround();
        0 => walkBass.velJitter;
        0.0 => walkBass.pickupProb;
        walkBass.play(song);

        // 12 bars * 4 walking beats = 48 notes
        Assert.equalInt("testBass_walkCount", patch.notes.cap(), 48);
        // Bar 0 beat 0: A1 (33), beat 1: C#2 (37), beat 2: E2 (40)
        Assert.equalInt("testBass_bar0Beat0", patch.notes[0], 33);
        Assert.equalInt("testBass_bar0Beat1", patch.notes[1], 37);
        Assert.equalInt("testBass_bar0Beat2", patch.notes[2], 40);
        // Bar 4 (root 5 -> 38): D2 (38)
        Assert.equalInt("testBass_bar4Beat0", patch.notes[16], 38);
        // Bar 8 (root 7 -> 40): E2 (40)
        Assert.equalInt("testBass_bar8Beat0", patch.notes[32], 40);
        // Bar 10 walkdown: 45, 43, 42, 41
        Assert.equalInt("testBass_walkdown0", patch.notes[40], 45);
        Assert.equalInt("testBass_walkdown1", patch.notes[41], 43);
        Assert.equalInt("testBass_walkdown2", patch.notes[42], 42);
        Assert.equalInt("testBass_walkdown3", patch.notes[43], 41);

        // 2. BassPart RIFF (boogie 8 notes/bar)
        patch.resetLog();
        BassPart boogieBass(patch, bluesChart, 12, 2, BassPart.RIFF());
        0 => boogieBass.velJitter;
        boogieBass.play(song);
        Assert.equalInt("testBass_riffCount", patch.notes.cap(), 16);
        Assert.equalInt("testBass_riffStep0", patch.notes[0], 33);
        Assert.equalInt("testBass_riffStep2", patch.notes[2], 37);
        Assert.equalInt("testBass_riffStep4", patch.notes[4], 40);
        Assert.equalInt("testBass_riffStep6", patch.notes[6], 42);

        // 3. BassPart STOP_TIME
        patch.resetLog();
        BassPart stopBass(patch, bluesChart, 12, 4, BassPart.STOP_TIME());
        0 => stopBass.velJitter;
        stopBass.play(song);
        Assert.equalInt("testBass_stopTimeCount", patch.notes.cap(), 2);

        // 4. CompPart voicings (dom7, dim7, min7, power shuffle)
        patch.resetLog();
        [0, 6, 2] @=> int compRoots[];
        [ChordChart.DOM7(), ChordChart.DIM7(), ChordChart.MIN7()] @=> int compQuals[];
        ChordChart compChart(compRoots, compQuals);
        CompPart stopComp(patch, compChart, 12, 3, 0, 88, CompPart.VOICING_CHORD());
        [0, 1, 2] @=> stopComp.hitBars;
        [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> stopComp.stepProbs;
        0 => stopComp.velJitter;
        stopComp.play(song);

        // 3 bars * 4 chord tones = 12 notes
        Assert.equalInt("testComp_voicingCount", patch.notes.cap(), 12);
        // Bar 0: root 57 -> dom7 [61, 64, 67, 69]
        Assert.equalInt("testComp_dom7_0", patch.notes[0], 61);
        Assert.equalInt("testComp_dom7_3", patch.notes[3], 69);
        // Bar 1: root 57+6=63 -> dim7 [66, 69, 72, 75]
        Assert.equalInt("testComp_dim7_0", patch.notes[4], 66);
        Assert.equalInt("testComp_dim7_2", patch.notes[6], 72);
        // Bar 2: root 57+2=59 -> min7 [62, 66, 69, 73]
        Assert.equalInt("testComp_min7_0", patch.notes[8], 62);
        Assert.equalInt("testComp_min7_1", patch.notes[9], 66);

        // 5. CompPart outroHold clamps final hold to remaining duration
        patch.resetLog();
        CompPart.outroHold(patch, bluesChart, 5, 0, 84, 3, 23.0) @=> CompPart @ outroComp;
        0 => outroComp.velJitter;
        outroComp.play(song);
        // bars 0,1,2: 2 hits/bar * 4 notes = 24; bar 3: 1 hit * 4 notes = 4 -> 28 notes
        Assert.equalInt("testComp_outroCount", patch.notes.cap(), 28);
        Assert.equalFloat("testComp_outroHoldDur", patch.durs[24] / 1::ms, (song.whole() / 12 * 23.0) / 1::ms, 0.1);

        // 6. LeftHandGroovePart with barMask gating
        patch.resetLog();
        LeftHandGroovePart boogieLH(patch, bluesChart, 2, LeftHandGroovePart.BOOGIE_SHUFFLE(), 90);
        0 => boogieLH.velJitter;
        [0, 1] @=> boogieLH.barMask;
        boogieLH.play(song);
        // Bar 0 masked (0 notes), bar 1: 8 steps * 2 notes = 16 notes
        Assert.equalInt("testLeftHand_boogieMaskCount", patch.notes.cap(), 16);
    }
}
