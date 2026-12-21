@import "test-helpers.ck"
@import "mock-patch.ck"

public class SustainTestPatch extends Patch
{
    int ccList[0];
    int valList[0];
    time timeList[0];

    fun SustainTestPatch(string ui, string pName, string devName, int ch0)
    {
        GuiLink.setEnabled(false);
        Patch();
        "" => deviceName;
        ui => uiName;
        pName => patchName;
        ch0 => midiChannel;
        // Record bus identity via devName override helper below if needed
        devName => _busName;
    }

    string _busName;

    fun string sustainBusKey()
    {
        if (_busName != "") {
            return _busName + ":" + Std.itoa(midiChannel);
        }
        return "mock:" + Std.itoa(devIndex) + ":" + Std.itoa(midiChannel);
    }

    fun PresetCollection presets()
    {
        if (uiName == "V3") {
            if (presetCollection == null) {
                new V3PresetCollection @=> presetCollection;
            }
            return presetCollection;
        }
        return presetCollection;
    }

    fun void sendControllerChange(int controller, int value)
    {
        ccList << controller;
        valList << value;
        timeList << now;
    }

    fun void resetLog()
    {
        ccList.clear();
        valList.clear();
        timeList.clear();
    }

    fun int countSustain(int targetVal)
    {
        0 => int c;
        for (0 => int i; i < ccList.cap(); i++) {
            if (ccList[i] == CadenzaConstants.CC_SUSTAIN() && valList[i] == targetVal) {
                c++;
            }
        }
        return c;
    }

    fun int lastSustainVal()
    {
        for (ccList.cap() - 1 => int i; i >= 0; i--) {
            if (ccList[i] == CadenzaConstants.CC_SUSTAIN()) {
                return valList[i];
            }
        }
        return -1;
    }

    fun time firstSustainTime(int targetVal)
    {
        for (0 => int i; i < ccList.cap(); i++) {
            if (ccList[i] == CadenzaConstants.CC_SUSTAIN() && valList[i] == targetVal) {
                return timeList[i];
            }
        }
        time zeroT;
        return zeroT;
    }

    fun time lastSustainTime(int targetVal)
    {
        for (ccList.cap() - 1 => int i; i >= 0; i--) {
            if (ccList[i] == CadenzaConstants.CC_SUSTAIN() && valList[i] == targetVal) {
                return timeList[i];
            }
        }
        time zeroT;
        return zeroT;
    }
}

public class TimedTestSong extends MockSong
{
    fun TimedTestSong()
    {
        MockSong();
        0 => SongContext.isPaused;
        0 => restartRequested;
        0 => forever;
        1 => allMode;
    }

    fun void advance(dur d)
    {
        if (d > 0::samp) {
            d => now;
        }
    }

    fun void pause()
    {
        1 => SongContext.isPaused;
    }
}

public class EndingSustainTests
{
    fun static void testIsPiano()
    {
        // Positive cases: Arturia pianos
        SustainTestPatch aug("Augmented Grand Piano", "Abdict", "augBus", 0);
        SustainTestPatch pv3("Piano V3", "American Home Clean", "pv3Bus", 0);
        SustainTestPatch cp70("CP-70 V", "Default", "cp70Bus", 0);
        SustainTestPatch stage("Stage-73 V2", "Default", "stageBus", 0);
        SustainTestPatch wurli("Wurli V3", "Default", "wurliBus", 0);
        Assert.isTrue("isPiano_AugmentedGrandPiano", aug.isPiano());
        Assert.isTrue("isPiano_PianoV3", pv3.isPiano());
        Assert.isTrue("isPiano_CP70V", cp70.isPiano());
        Assert.isTrue("isPiano_Stage73V2", stage.isPiano());
        Assert.isTrue("isPiano_WurliV3", wurli.isPiano());

        // Positive cases: V3 piano presets
        SustainTestPatch v3Vienna("V3", "Grand Piano Vienna", "v3Bus", 0);
        SustainTestPatch v3Honky("V3", "Honky Tonk", "v3Bus", 1);
        SustainTestPatch v3ElecGrand("V3", "Electric Grand - - - 3", "v3Bus", 2);
        SustainTestPatch v3Ep("V3", "E-Piano MK1 Classic - velocity splits 2", "v3Bus", 3);
        Assert.isTrue("isPiano_V3_GrandPianoVienna", v3Vienna.isPiano());
        Assert.isTrue("isPiano_V3_HonkyTonk", v3Honky.isPiano());
        Assert.isTrue("isPiano_V3_ElectricGrand", v3ElecGrand.isPiano());
        Assert.isTrue("isPiano_V3_EPianoMK1", v3Ep.isPiano());

        // Negative cases: non-piano synths & V3 false-positive names
        SustainTestPatch hydra("Hydrasynth", "Sawpressive GD", "hBus", 0);
        SustainTestPatch moog("Moog", "Messenger: 1", "mBus", 0);
        SustainTestPatch sh4d("SH-4d", "Brilliant", "shBus", 0);
        SustainTestPatch s1("S-1", "Bank: 1 Program: 1", "s1Bus", 2);
        SustainTestPatch rd6("RD-6", "RHYTHM DESIGNER RD-6", "rdBus", 9);
        SustainTestPatch acid("Acid V", "Acid Mouth", "aBus", 0);
        SustainTestPatch v3Harp("V3", "Harpsichord - 2", "v3Bus", 4);
        SustainTestPatch v3Trp("V3", "Trumpet piano", "v3Bus", 5);
        SustainTestPatch v3Str("V3", "Full Strings 2 piano piano only", "v3Bus", 6);
        Assert.isFalse("isPiano_Hydrasynth", hydra.isPiano());
        Assert.isFalse("isPiano_Moog", moog.isPiano());
        Assert.isFalse("isPiano_SH4d", sh4d.isPiano());
        Assert.isFalse("isPiano_S1", s1.isPiano());
        Assert.isFalse("isPiano_RD6", rd6.isPiano());
        Assert.isFalse("isPiano_AcidV", acid.isPiano());
        Assert.isFalse("isPiano_V3_Harpsichord", v3Harp.isPiano());
        Assert.isFalse("isPiano_V3_TrumpetPiano", v3Trp.isPiano());
        Assert.isFalse("isPiano_V3_StringsPianoOnly", v3Str.isPiano());
    }

    fun static void testRepedalAndSharedBus()
    {
        SustainBusState.clearAll();
        SustainTestPatch rh("Augmented Grand Piano", "Abdict", "sharedPiano", 0);
        SustainTestPatch lh("Augmented Grand Piano", "Abdict", "sharedPiano", 0);
        1 => rh.devIndex;
        2 => lh.devIndex;

        rh.armEndingSustain();
        lh.armEndingSustain();

        // First note engages sustain once
        rh.noteOn(60, 90, 200::ms);
        Assert.equalInt("repadal_firstOnCount", rh.countSustain(127), 1);
        Assert.equalInt("repadal_firstOffCount", rh.countSustain(0), 0);
        Assert.equalInt("repadal_rhActive", rh.sustainActive, 1);

        // Simultaneous chord note on LH (within 25ms) does NOT emit duplicate CC
        10::ms => now;
        lh.noteOn(48, 85, 200::ms);
        Assert.equalInt("chord_lhNoExtraOn", lh.countSustain(127), 0);
        Assert.equalInt("chord_lhNoExtraOff", lh.countSustain(0), 0);
        Assert.equalInt("chord_lhActive", lh.sustainActive, 1);

        // Later note (>25ms) lifts damper then re-engages
        100::ms => now;
        rh.noteOn(64, 92, 200::ms);
        Assert.equalInt("repedal_offCount", rh.countSustain(0), 1);
        Assert.equalInt("repedal_onCount", rh.countSustain(127), 2);
        Assert.equalInt("repedal_lastIsOn", rh.lastSustainVal(), 127);

        // Disarming both emits only ONE CC 64 = 0
        rh.disarmEndingSustain();
        lh.disarmEndingSustain();
        Assert.equalInt("disarm_totalOff", rh.countSustain(0) + lh.countSustain(0), 2); // 1 repedal off + 1 final off
        Assert.equalInt("disarm_rhCleared", rh.sustainActive, 0);
        Assert.equalInt("disarm_lhCleared", lh.sustainActive, 0);
        Assert.equalInt("disarm_busCleared", SustainBusState.isHeld("sharedPiano:0"), 0);

        // Tied note active at arming immediately engages sustain
        SustainBusState.clearAll();
        SustainTestPatch tied("Piano V3", "American Home Clean", "tiedPiano", 0);
        tied.noteOn(60, 80, 0::ms);
        tied.resetLog();
        tied.armEndingSustain();
        Assert.equalInt("tied_armEngages", tied.countSustain(127), 1);
        Assert.equalInt("tied_sustainActive", tied.sustainActive, 1);

        // sendAllNotesOff sends CC 64 = 0 and clears flags
        tied.resetLog();
        tied.sendAllNotesOff();
        Assert.equalInt("allOff_sendsSustain0", tied.countSustain(0), 1);
        Assert.equalInt("allOff_clearsActive", tied.sustainActive, 0);
        Assert.equalInt("allOff_clearsArmed", tied.endingSustainArmed, 0);
        Assert.equalInt("allOff_clearsBus", SustainBusState.isHeld("tiedPiano:0"), 0);

        // Muted piano is never armed by Song.armEndingSustainForFinalBar
        SustainBusState.clearAll();
        TimedTestSong s;
        SustainTestPatch mutedPiano("Piano V3", "American Home Clean", "mutedPiano", 0);
        1 => mutedPiano.muted;
        mutedPiano @=> s.devices[0];
        Part @ emptyParts[0];
        emptyParts @=> s.parts;
        s.armEndingSustainForFinalBar();
        Assert.equalInt("muted_notArmed", mutedPiano.endingSustainArmed, 0);
        Assert.equalInt("muted_noCC", mutedPiano.countSustain(127), 0);
    }

    fun static void testIsFinalPassOfSong()
    {
        TimedTestSong s;
        Part @ emptyParts[0];
        new Fragment("A", 1, emptyParts) @=> Fragment @ fragA;
        new Fragment("B", 2, emptyParts) @=> Fragment @ fragB;
        fragA.linkTo(fragB);
        fragA @=> s.startFragment;

        // Linear chain A -> B (repeat 2)
        fragA @=> s.currentFragment;
        1 => fragA.currentRepeat;
        Assert.isFalse("isFinal_linearA", s.isFinalPassOfSong());

        fragB @=> s.currentFragment;
        1 => fragB.currentRepeat;
        Assert.isFalse("isFinal_linearB_rep1", s.isFinalPassOfSong());
        2 => fragB.currentRepeat;
        Assert.isTrue("isFinal_linearB_rep2", s.isFinalPassOfSong());

        // Cyclic fragment A -> A
        new Fragment("Loop", 1, emptyParts) @=> Fragment @ fragLoop;
        fragLoop.linkTo(fragLoop);
        fragLoop @=> s.currentFragment;
        1 => fragLoop.currentRepeat;
        Assert.isFalse("isFinal_cyclic", s.isFinalPassOfSong());

        // Sequence [A, B, A] must not mutate sequenceIndex
        fragB @=> s.currentFragment;
        2 => fragB.currentRepeat;
        "Seq1" => s.currentSequence;
        ["A", "B", "A"] @=> s.sequenceFragments;
        0 => s.sequenceIndex;
        Assert.isFalse("isFinal_seq0", s.isFinalPassOfSong());
        Assert.equalInt("isFinal_seq0_idxUnchanged", s.sequenceIndex, 0);
        1 => s.sequenceIndex;
        Assert.isFalse("isFinal_seq1", s.isFinalPassOfSong());
        Assert.equalInt("isFinal_seq1_idxUnchanged", s.sequenceIndex, 1);
        2 => s.sequenceIndex;
        Assert.isTrue("isFinal_seq2", s.isFinalPassOfSong());
        Assert.equalInt("isFinal_seq2_idxUnchanged", s.sequenceIndex, 2);

        // queuedFragment / loopFragment / forever force false
        fragA @=> s.queuedFragment;
        Assert.isFalse("isFinal_queued", s.isFinalPassOfSong());
        null @=> s.queuedFragment;

        fragA @=> s.loopFragment;
        Assert.isFalse("isFinal_loopFrag", s.isFinalPassOfSong());
        null @=> s.loopFragment;

        1 => s.forever;
        Assert.isFalse("isFinal_forever", s.isFinalPassOfSong());
        0 => s.forever;

        // Fragment-less parts song
        null @=> s.startFragment;
        emptyParts @=> s.parts;
        Assert.isTrue("isFinal_fragmentlessParts", s.isFinalPassOfSong());
    }

    fun static void testEndToEndTimedTail()
    {
        // 1. 2-bar Piano ScorePart song
        SustainBusState.clearAll();
        TimedTestSong s;
        s.setBPM(120.0); // quarter = 500ms, whole = 2000ms
        SustainTestPatch piano("Augmented Grand Piano", "Abdict", "e2ePiano", 0);
        1 => piano.devIndex;
        piano @=> s.devices[0];
        piano.startNoteOffScheduler();

        ScorePart sp(piano, 2);
        sp.addVoiceBars(["C4 q D4 q E4 q F4 q", "G4 h C4 h"]);
        [sp] @=> Part @ partArr[];
        new Fragment("End", 1, partArr) @=> Fragment @ endFrag;
        1 => endFrag.currentRepeat;
        endFrag @=> s.startFragment;
        endFrag @=> s.currentFragment;
        partArr @=> s.parts;
        partArr @=> s.currentParts;

        now => time startT;
        s.playParts();
        now - startT => dur afterParts;
        // Wait should not have fired in bar 1 (first CC 64=127 must be at >= 1 whole = 2000ms)
        piano.firstSustainTime(127) - startT => dur firstOnRel;
        piano.lastSustainTime(127) - startT => dur lastOnRel;
        Assert.isTrue("e2e_noSustainInBar1", firstOnRel >= 1990::ms);
        Assert.isTrue("e2e_repedalAtBar2Beat3", lastOnRel >= 2990::ms);
        Assert.equalInt("e2e_sustainActiveAfterFrag", s.hasActiveEndingSustain(), 1);
        Assert.equalInt("e2e_twoOnEvents", piano.countSustain(127), 2);
        Assert.equalInt("e2e_oneRepedalOff", piano.countSustain(0), 1);

        // Hold 2-bar tail (4000ms) + 200ms decay
        now => time tailStart;
        s.holdEndingSustainTail();
        now - tailStart => dur tailDur;
        piano.lastSustainTime(0) - tailStart => dur releaseOffset;
        Assert.isTrue("e2e_heldTwoBarsBeforeRelease", releaseOffset >= 3990::ms && releaseOffset <= 4050::ms);
        Assert.isTrue("e2e_decayAfterRelease", tailDur >= 4190::ms);
        Assert.equalInt("e2e_clearedAfterTail", s.hasActiveEndingSustain(), 0);
        piano.stopNoteOffScheduler();

        // 2. 2-bar non-piano (Harpsichord) song
        SustainBusState.clearAll();
        TimedTestSong s2;
        s2.setBPM(120.0);
        SustainTestPatch harp("V3", "Harpsichord - 2", "e2eHarp", 0);
        1 => harp.devIndex;
        harp @=> s2.devices[0];
        ScorePart sp2(harp, 2);
        sp2.addVoiceBars(["C4 q D4 q E4 q F4 q", "G4 h C4 h"]);
        [sp2] @=> Part @ p2[];
        new Fragment("End2", 1, p2) @=> Fragment @ end2;
        1 => end2.currentRepeat;
        end2 @=> s2.startFragment;
        end2 @=> s2.currentFragment;
        p2 @=> s2.parts;
        p2 @=> s2.currentParts;
        s2.playParts();
        Assert.equalInt("e2e_harpNoSustainOn", harp.countSustain(127), 0);
        Assert.equalInt("e2e_harpInactive", s2.hasActiveEndingSustain(), 0);

        // 3. Mid-bar queued fragment causes playFragment() to disarm sustain immediately
        SustainBusState.clearAll();
        TimedTestSong s3;
        s3.setBPM(120.0);
        SustainTestPatch p3("Piano V3", "American Home Clean", "e2eQueued", 0);
        1 => p3.devIndex;
        p3 @=> s3.devices[0];
        ScorePart sp3(p3, 1);
        sp3.addVoiceBars(["C4 w"]);
        [sp3] @=> Part @ p3Arr[];
        new Fragment("F1", 1, p3Arr) @=> Fragment @ f1;
        new Fragment("F2", 1, p3Arr) @=> Fragment @ f2;
        f1 @=> s3.startFragment;
        f1 @=> s3.currentFragment;
        p3Arr @=> s3.parts;
        p3Arr @=> s3.currentParts;
        // Simulate arming and sustaining, then queuing F2 before fragment returns
        f2 @=> s3.queuedFragment;
        p3.armEndingSustain();
        p3.noteOn(60, 90, 500::ms);
        Assert.equalInt("e2e_queuedBefore", p3.sustainActive, 1);
        s3.playFragment(f1) @=> Fragment @ nextFrag;
        Assert.isTrue("e2e_queuedNextIsF2", nextFrag == f2);
        Assert.equalInt("e2e_queuedDisarmed", p3.sustainActive, 0);
        Assert.equalInt("e2e_queuedSentOff", p3.countSustain(0), 1);
    }

    fun static void run()
    {
        <<< "--- Ending Sustain Pedal Tests ---" >>>;
        testIsPiano();
        testRepedalAndSharedBus();
        testIsFinalPassOfSong();
        testEndToEndTimedTail();
    }
}
