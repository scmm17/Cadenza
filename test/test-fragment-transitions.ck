@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

public class FragmentTransitionsTests {
    fun static void run() {
        <<< "--- Fragment Transitions Tests ---" >>>;

        MockSong song;

        Part emptyParts[0];
        Fragment f1("Frag1", 4, emptyParts);
        FragmentTransition emptyTrans1[0]; emptyTrans1 @=> f1.nextFragments;
        Fragment f2("Frag2", 4, emptyParts);
        Fragment f3("Frag3", 4, emptyParts);

        // testSingleTransition_alwaysPicked
        FragmentTransition t1(f2, 1.0);
        f1.nextFragments << t1;
        
        f1.getNextSongFragment() @=> Fragment next1;
        Assert.equalString("testSingleTransition_alwaysPicked", next1.name, "Frag2");

        // testGoldenMode_picksFirst
        1 => SongContext.golden;
        FragmentTransition t2(f3, 0.9); // even with high prob, golden should pick first
        
        Fragment f_golden("FragGolden", 4, emptyParts);
        FragmentTransition emptyTransG[0]; emptyTransG @=> f_golden.nextFragments;
        FragmentTransition t_g1(f2, 0.1);
        FragmentTransition t_g2(f3, 0.9);
        f_golden.nextFragments << t_g1;
        f_golden.nextFragments << t_g2;

        f_golden.getNextSongFragment() @=> Fragment next2;
        Assert.equalString("testGoldenMode_picksFirst", next2.name, "Frag2");
        0 => SongContext.golden; // reset

        // testTwoTransitions_sumToOne
        Fragment f_dist("FragDist", 4, emptyParts);
        FragmentTransition emptyTransD[0]; emptyTransD @=> f_dist.nextFragments;
        FragmentTransition t_d1(f2, 0.3);
        FragmentTransition t_d2(f3, 0.7);
        f_dist.nextFragments << t_d1;
        f_dist.nextFragments << t_d2;

        0 => int count2;
        0 => int count3;
        for (0 => int i; i < 1000; i++) {
            f_dist.getNextSongFragment() @=> Fragment n;
            if (n.name == "Frag2") count2++;
            else if (n.name == "Frag3") count3++;
        }

        // 0.3 * 1000 = 300. Allow +/- 10% tolerance = 300 +/- 100 (200 to 400)
        Assert.isTrue("testTwoTransitions_sumToOne Frag2 approx 30%", count2 > 200 && count2 < 400);

        // testQueuedFragment_overridesNormalTransitionsOnce
        f1 @=> song.startFragment;
        Fragment f4("Frag4", 1, emptyParts);
        FragmentTransition emptyTrans2[0]; emptyTrans2 @=> f2.nextFragments;
        FragmentTransition t_2to4(f4, 1.0);
        f2.nextFragments << t_2to4;

        song.queueFragmentByName("Frag4");
        Assert.isTrue("testQueuedFragment_setByName", song.queuedFragment == f4);

        song.queueFragmentByName("");
        Assert.isTrue("testQueuedFragment_clearedByEmptyName", song.queuedFragment == null);

        song.queueFragmentByName("Frag4");
        Assert.isTrue("testQueuedFragment_reSetByName", song.queuedFragment == f4);

        f1.resolveNextFragment(song) @=> Fragment nextQueued;
        Assert.equalString("testQueuedFragment_pickedInsteadOfTransitions", nextQueued.name, "Frag4");
        Assert.isTrue("testQueuedFragment_clearedAfterUse", song.queuedFragment == null);

        f1.resolveNextFragment(song) @=> Fragment nextNormal;
        Assert.equalString("testQueuedFragment_resumesNormalTransitions", nextNormal.name, "Frag2");

        // testLoopFragment_repeatsUntilToggledOff
        song.queueFragmentByName("Frag2");
        song.loopFragmentByName("Frag4");
        Assert.isTrue("testLoopFragment_setByName", song.loopFragment == f4);
        Assert.isTrue("testLoopFragment_clearsQueuedFragment", song.queuedFragment == null);

        f1.resolveNextFragment(song) @=> Fragment nextLoop1;
        Assert.equalString("testLoopFragment_firstIteration", nextLoop1.name, "Frag4");
        Assert.isTrue("testLoopFragment_persistsAfterUse", song.loopFragment == f4);

        f4.resolveNextFragment(song) @=> Fragment nextLoop2;
        Assert.equalString("testLoopFragment_secondIteration", nextLoop2.name, "Frag4");

        // Toggling the same fragment again clears loopFragment
        song.loopFragmentByName("Frag4");
        Assert.isTrue("testLoopFragment_toggledOff", song.loopFragment == null);

        // Passing empty string (as sent by the GUI when double-clicking the active loop fragment) clears loopFragment
        song.loopFragmentByName("Frag4");
        Assert.isTrue("testLoopFragment_reEnabledBeforeEmptyClear", song.loopFragment == f4);
        song.loopFragmentByName("");
        Assert.isTrue("testLoopFragment_clearedByEmptyName", song.loopFragment == null);

        f1.resolveNextFragment(song) @=> Fragment nextAfterLoop;
        Assert.equalString("testLoopFragment_resumesNormalAfterToggleOff", nextAfterLoop.name, "Frag2");

        // testZeroProbabilityTransitions_fallsBackToFirstTransition
        Fragment f_zero("FragZero", 4, emptyParts);
        FragmentTransition emptyTransZ[0]; emptyTransZ @=> f_zero.nextFragments;
        FragmentTransition t_zero1(f2, 0.0);
        FragmentTransition t_zero2(f3, 0.0);
        f_zero.nextFragments << t_zero1;
        f_zero.nextFragments << t_zero2;
        f_zero.getNextSongFragment() @=> Fragment nextFallback;
        Assert.equalString("testZeroProbabilityTransitions_fallsBackToFirst", nextFallback.name, "Frag2");

        // testEmptyTransitions_returnsNull
        Fragment f_empty("FragEmpty", 4, emptyParts);
        FragmentTransition emptyTransE[0]; emptyTransE @=> f_empty.nextFragments;
        f_empty.getNextSongFragment() @=> Fragment nextEmpty;
        Assert.isTrue("testEmptyTransitions_returnsNull", nextEmpty == null);

        // ── Song Sequencer tests ─────────────────────────────────────────────
        // Build clean connected graph: f1 -> f2 -> f4 -> f1, plus f_colon reachable
        Fragment f_colon("Part 1: Intro", 1, emptyParts);
        FragmentTransition emptyTransF1[0]; emptyTransF1 @=> f1.nextFragments;
        f1.nextFragments << new FragmentTransition(f2, 1.0);
        FragmentTransition emptyTransF4[0]; emptyTransF4 @=> f4.nextFragments;
        f4.nextFragments << new FragmentTransition(f_colon, 1.0);
        f1 @=> song.startFragment;

        // testSequenceOrderedPlayback_repeatsAndEndsNull
        ["Frag2", "Frag4", "Frag2", "Frag1"] @=> string seqA[];
        song.setSequenceFragments("SeqA", seqA);
        Assert.isTrue("testSequence_hasActiveSequence", song.hasActiveSequence() == 1);
        Assert.equalString("testSequence_currentSequence", song.currentSequence, "SeqA");

        song.getInitialFragment() @=> Fragment cur;
        Assert.isTrue("testSequence_step0_notNull", cur != null);
        Assert.equalString("testSequence_step0", cur.name, "Frag2");
        Assert.equalInt("testSequence_idx0", song.sequenceIndex, 0);

        cur.resolveNextFragment(song) @=> cur;
        Assert.equalString("testSequence_step1", cur.name, "Frag4");
        Assert.equalInt("testSequence_idx1", song.sequenceIndex, 1);

        cur.resolveNextFragment(song) @=> cur;
        Assert.equalString("testSequence_step2_repeat", cur.name, "Frag2");
        Assert.equalInt("testSequence_idx2", song.sequenceIndex, 2);

        cur.resolveNextFragment(song) @=> cur;
        Assert.equalString("testSequence_step3", cur.name, "Frag1");
        Assert.equalInt("testSequence_idx3", song.sequenceIndex, 3);

        cur.resolveNextFragment(song) @=> cur;
        Assert.isTrue("testSequence_endsNull", cur == null);

        // testSequence_queuedAndLoopOverrideWithoutAdvancing
        song.setSequenceFragments("SeqA", seqA);
        song.getInitialFragment() @=> cur; // idx 0 (Frag2)
        song.queueFragmentByName("Frag1");
        cur.resolveNextFragment(song) @=> Fragment qRes;
        Assert.equalString("testSequence_queuedOverride", qRes.name, "Frag1");
        Assert.equalInt("testSequence_queuedDoesNotAdvanceIdx", song.sequenceIndex, 0);

        song.loopFragmentByName("Frag4");
        qRes.resolveNextFragment(song) @=> Fragment lRes;
        Assert.equalString("testSequence_loopOverride", lRes.name, "Frag4");
        Assert.equalInt("testSequence_loopDoesNotAdvanceIdx", song.sequenceIndex, 0);

        song.loopFragmentByName("");
        lRes.resolveNextFragment(song) @=> Fragment afterLoop;
        Assert.equalString("testSequence_resumesSequenceAtStep1", afterLoop.name, "Frag4");
        Assert.equalInt("testSequence_resumedIdx1", song.sequenceIndex, 1);

        // testSequence_skipsUnknownFragmentNames
        ["MissingFrag", "Frag4", "AlsoMissing", "Frag1", "TrailingMissing"] @=> string seqSkip[];
        song.setSequenceFragments("SeqSkip", seqSkip);
        song.getInitialFragment() @=> cur;
        Assert.equalString("testSequence_skipUnknownInitial", cur.name, "Frag4");
        Assert.equalInt("testSequence_skipUnknownInitialIdx", song.sequenceIndex, 1);
        cur.resolveNextFragment(song) @=> cur;
        Assert.equalString("testSequence_skipUnknownNext", cur.name, "Frag1");
        Assert.equalInt("testSequence_skipUnknownNextIdx", song.sequenceIndex, 3);
        cur.resolveNextFragment(song) @=> cur;
        Assert.isTrue("testSequence_skipTrailingUnknownEndsNull", cur == null);

        // testSequence_midPlaybackSetsIndexMinusOne
        1 => song.inPlaybackLoop;
        ["Frag4", "Frag2"] @=> string seqMid[];
        song.setSequenceFragments("SeqMid", seqMid);
        Assert.equalInt("testSequence_midPlaybackIdx", song.sequenceIndex, -1);
        f1.resolveNextFragment(song) @=> Fragment midNext;
        Assert.equalString("testSequence_midPlaybackStartsAtZero", midNext.name, "Frag4");
        Assert.equalInt("testSequence_midPlaybackNowZero", song.sequenceIndex, 0);
        0 => song.inPlaybackLoop;

        // testSequence_switchBackToRandom
        string emptyArr[0];
        song.setSequenceFragments("Random", emptyArr);
        Assert.isTrue("testSequence_randomInactive", song.hasActiveSequence() == 0);
        Assert.equalString("testSequence_randomInitialIsStartFrag", song.getInitialFragment().name, "Frag1");
        f1.resolveNextFragment(song) @=> Fragment randNext;
        Assert.equalString("testSequence_randomRestoresTransitions", randNext.name, "Frag2");

        // testSequenceStore_loadsYamlWithQuotedColon
        SequenceStore store(song);
        string loadedFrags[0];
        store.loadSequenceFromPath("test/test-sequence.yaml", loadedFrags) => int ok;
        if (!ok) {
            store.loadSequenceFromPath("test-sequence.yaml", loadedFrags) => ok;
        }
        Assert.isTrue("testSequenceStore_loadedOk", ok == 1);
        Assert.equalInt("testSequenceStore_loadedCount", loadedFrags.cap(), 3);
        if (loadedFrags.cap() == 3) {
            Assert.equalString("testSequenceStore_item0", loadedFrags[0], "Frag1");
            Assert.equalString("testSequenceStore_item1_colon", loadedFrags[1], "Part 1: Intro");
            Assert.equalString("testSequenceStore_item2", loadedFrags[2], "Frag2");
        }

        // testFragment_linkNormalizesWeightsAndLinkTo
        Fragment fLinkSrc("LinkSrc", 1, emptyParts);
        Fragment fLinkA("LinkA", 1, emptyParts);
        Fragment fLinkB("LinkB", 1, emptyParts);
        fLinkSrc.link([fLinkA, fLinkB], [1.0, 3.0]);
        Assert.equalInt("testLink_count", fLinkSrc.nextFragments.cap(), 2);
        Assert.equalFloat("testLink_w0", fLinkSrc.nextFragments[0].probability, 0.25, 1e-6);
        Assert.equalFloat("testLink_w1", fLinkSrc.nextFragments[1].probability, 0.75, 1e-6);

        fLinkSrc.linkTo(fLinkB);
        Assert.equalInt("testLinkTo_count", fLinkSrc.nextFragments.cap(), 1);
        Assert.equalFloat("testLinkTo_prob", fLinkSrc.nextFragments[0].probability, 1.0, 1e-6);
        Assert.equalString("testLinkTo_target", fLinkSrc.nextFragments[0].nextFragment.name, "LinkB");
    }
}
