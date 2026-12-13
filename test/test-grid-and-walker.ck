@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class ProbeGridPart extends GridPart {
    int mainCalls;
    int subCalls;
    int disabledCalls;
    int lastBar;
    int lastStep;
    dur lastRemain;

    fun ProbeGridPart(Patch p, int npm, int numBars, int sub) {
        initGrid(p, npm, numBars, sub);
        0 => mainCalls;
        0 => subCalls;
        0 => disabledCalls;
        -1 => lastBar;
        -1 => lastStep;
    }

    fun void onBarDisabled(SongContext song, int bar) {
        disabledCalls++;
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain) {
        mainCalls++;
        bar => lastBar;
        step => lastStep;
        remain => lastRemain;
    }

    fun void onSubStep(SongContext song, int bar, int tick, dur tickDur, dur remain) {
        subCalls++;
    }
}

public class GridAndWalkerTests {
    fun static void run() {
        <<< "--- GridPart & ScaleWalker Tests ---" >>>;

        MockSong song;
        MockPatch patch;

        // 2 bars, 12 main steps/bar, subdivision=2 -> 24 main + 24 sub ticks
        ProbeGridPart gp(patch, 12, 2, 2);
        gp.play(song);
        Assert.equalInt("testGridPart_mainCalls", gp.mainCalls, 24);
        Assert.equalInt("testGridPart_subCalls", gp.subCalls, 24);
        Assert.equalInt("testGridPart_disabledCalls0", gp.disabledCalls, 0);
        Assert.equalInt("testGridPart_lastBar", gp.lastBar, 1);
        Assert.equalInt("testGridPart_lastStep", gp.lastStep, 11);
        // At bar=1, tick=22 (of 48 total ticks), remain is 2 ticks = 1 mainStep = song.whole() / 12
        Assert.equalFloat("testGridPart_lastRemain", gp.lastRemain / 1::ms, (song.whole() / 12) / 1::ms, 0.01);

        // barMask disables bar 0
        ProbeGridPart gpMask(patch, 4, 2, 1);
        [0, 1] @=> gpMask.barMask;
        gpMask.play(song);
        Assert.equalInt("testGridPart_maskDisabledCalls", gpMask.disabledCalls, 1);
        Assert.equalInt("testGridPart_maskMainCalls", gpMask.mainCalls, 4);
        Assert.equalInt("testGridPart_maskLastBar", gpMask.lastBar, 1);

        // ScaleWalker tests
        NoteCollection.bluesScale2Oct() @=> NoteCollection @ bs;
        [0, 5, 7] @=> int roots[];
        ChordChart chart(roots);
        ScaleWalker walker(bs);
        walker.reset(4, 1);
        Assert.equalInt("testScaleWalker_startSemi", walker.currentSemitone(), 7);

        1 => int inRange;
        1 => int alignedOk;
        for (0 => int i; i < 60; i++) {
            walker.nextIndex(chart, 0, true) => int idx;
            if (idx < 0 || idx >= bs.numNotes()) 0 => inRange;
            // On bar 0 (I7), note 6 (b5) has neighbors 5 and 7 (chord tone); verify repeat/bounds stay valid
        }
        Assert.isTrue("testScaleWalker_inRange", inRange);

        // Test chord-tone nudge when repeatProb == 0 and curIdx lands on non-chord tone
        ScaleWalker nudgeWalker(bs);
        0.0 => nudgeWalker.repeatProb;
        0.0 => nudgeWalker.flipDirProb;
        0.0 => nudgeWalker.leap2Prob;
        0.0 => nudgeWalker.leap3Prob;
        nudgeWalker.reset(2, 1); // idx 2 -> semitone 5, +1 -> idx 3 (semitone 6, not chord tone on bar 0), should nudge to idx 2 or 4 (semitone 7)
        nudgeWalker.nextIndex(chart, 0, true) => int nudged;
        Assert.isTrue("testScaleWalker_nudgedToChordTone", chart.isChordTone(0, bs.notes[nudged]));
    }
}
