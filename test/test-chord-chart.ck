@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

public class ChordChartTests {
    fun static void run() {
        <<< "--- ChordChart & Scale Factory Tests ---" >>>;

        // New NoteCollection scales/chords
        NoteCollection.bluesScale() @=> NoteCollection @ bs;
        Assert.equalInt("testBluesScale_len", bs.numNotes(), 7);
        Assert.equalInt("testBluesScale_b5", bs.notes[3], 6);

        NoteCollection.bluesScale2Oct() @=> NoteCollection @ bs2;
        Assert.equalInt("testBluesScale2Oct_len", bs2.numNotes(), 13);
        Assert.equalInt("testBluesScale2Oct_top", bs2.notes[12], 24);

        NoteCollection.dom7() @=> NoteCollection @ d7;
        Assert.arraysEqualInt("testDom7", d7.notes, [0, 4, 7, 10]);

        // ChordChart basics
        [0, 5, 7, 6] @=> int roots[];
        [ChordChart.DOM7(), ChordChart.DOM9(), ChordChart.MIN7(), ChordChart.DIM7()] @=> int quals[];
        ChordChart chart(roots, quals);

        Assert.equalInt("testChordChart_numBars", chart.numBars(), 4);
        Assert.equalInt("testChordChart_rootAt1", chart.rootAt(1), 5);
        Assert.equalInt("testChordChart_nextRootAt3Wraps", chart.nextRootAt(3), 0);
        Assert.equalInt("testChordChart_thirdAt2Min7", chart.thirdAt(2), 3);
        Assert.equalInt("testChordChart_seventhAt3Dim7", chart.seventhAt(3), 9);

        // isChordTone checks (modulo 12)
        // bar 0: root 0, DOM7 -> 0, 4, 7, 10
        Assert.isTrue("testIsChordTone_root", chart.isChordTone(0, 12));
        Assert.isTrue("testIsChordTone_b7", chart.isChordTone(0, 10));
        Assert.isFalse("testIsChordTone_b3OnDom7", chart.isChordTone(0, 3));
        // bar 1: root 5, DOM9 -> 5, 9, 0, 3
        Assert.isTrue("testIsChordTone_IV7_3rd", chart.isChordTone(1, 9));
        Assert.isTrue("testIsChordTone_IV7_b7", chart.isChordTone(1, 3));

        // stretch()
        chart.stretch(2) @=> ChordChart @ stretched;
        Assert.equalInt("testStretch_numBars", stretched.numBars(), 8);
        Assert.equalInt("testStretch_root0", stretched.rootAt(0), 0);
        Assert.equalInt("testStretch_root1", stretched.rootAt(1), 0);
        Assert.equalInt("testStretch_root2", stretched.rootAt(2), 5);
        Assert.equalInt("testStretch_qual4", stretched.qualityAt(4), ChordChart.MIN7());

        // buildChords() modes
        chart.buildChords(0, ChordChart.VOICING_POOL_9()) @=> Chord pool[];
        Assert.equalInt("testBuildChords_poolLen", pool.cap(), 4);
        Assert.equalInt("testBuildChords_poolNotesLen", pool[0].numNotes(), 9);
        Assert.arraysEqualInt("testBuildChords_poolBar0", pool[0].notes, [0, 4, 7, 10, 12, 12, 16, 19, 22]);

        chart.buildChords(1, ChordChart.VOICING_OPEN_SPREAD()) @=> Chord spread[];
        Assert.equalInt("testBuildChords_spreadOctave", spread[0].octave, 1);
        Assert.arraysEqualInt("testBuildChords_spreadBar1", spread[1].notes, [5, 12, 19, 21, 27]);

        chart.buildChords(0, ChordChart.VOICING_OPEN_SHELL()) @=> Chord shell[];
        Assert.arraysEqualInt("testBuildChords_shellBar0", shell[0].notes, [0, 10, 16, 19, 24]);

        chart.buildChords(0, ChordChart.VOICING_OPEN_BOW()) @=> Chord bow[];
        Assert.arraysEqualInt("testBuildChords_bowBar0", bow[0].notes, [0, 7, 12, 16, 19]);
    }
}
