@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

public class SongTempoTests {
    fun static void run() {
        <<< "--- Song Tempo & Reset Tests ---" >>>;

        // 1. Restart on empty/new Song does not crash (shreds null-safety)
        MockSong song;
        song.restart();
        Assert.isTrue("testRestart_nullShreds_noCrash", true);

        // 2. setBPM updates BPM and beat
        song.setBPM(150.0);
        Assert.equalFloat("testSetBPM_150_BPM", song.BPM, 150.0, 0.001);
        Assert.equalFloat("testSetBPM_150_beat_ms", (song.beat / 1::ms), (60000.0 / 150.0), 0.001);

        song.setBPM(85.0);
        Assert.equalFloat("testSetBPM_85_BPM", song.BPM, 85.0, 0.001);
        Assert.equalFloat("testSetBPM_85_beat_ms", (song.beat / 1::ms), (60000.0 / 85.0), 0.001);

        // 3. Part totalDuration reflects BPM dynamically
        MockPatch patch;
        Chord chords[1];
        NoteCollection nc;
        [60] @=> nc.notes;
        nc.notes @=> chords[0].notes;
        [0] @=> int prog[];
        ["1.0"] @=> string probStrings[];
        ChordProgression part(patch, chords, prog, true, 4, 2, probStrings);

        song.setBPM(120.0);
        // At 120 BPM: whole note = 2.0s, 2 measures of 4/4 = 4.0s
        Assert.equalFloat("testPartDuration_120BPM", (part.totalDuration(song) / 1::ms), 4000.0, 0.001);

        song.setBPM(60.0);
        // At 60 BPM: whole note = 4.0s, 2 measures of 4/4 = 8.0s
        Assert.equalFloat("testPartDuration_60BPM", (part.totalDuration(song) / 1::ms), 8000.0, 0.001);

        // 4. Paused state at init
        Assert.equalInt("testSong_init_isPaused", SongContext.isPaused, 1);

        // 5. resolveMidiChannelForSynth channel rules
        MockSong chanSong;
        MockPatch d0; "V3" => d0.uiName; 5 => d0.midiChannel;
        MockPatch d1; "SH-4d" => d1.uiName; 0 => d1.midiChannel;
        MockPatch d2; "SH-4d" => d2.uiName; 2 => d2.midiChannel;
        MockPatch d3; "Moog" => d3.uiName; 7 => d3.midiChannel;
        d0 @=> chanSong.devices[0];
        d1 @=> chanSong.devices[1];
        d2 @=> chanSong.devices[2];
        d3 @=> chanSong.devices[3];

        Assert.equalInt("testResolveChannel_Moog", chanSong.resolveMidiChannelForSynth(0, "Moog"), 0);
        Assert.equalInt("testResolveChannel_Hydrasynth", chanSong.resolveMidiChannelForSynth(0, "Hydrasynth"), 0);
        Assert.equalInt("testResolveChannel_S1", chanSong.resolveMidiChannelForSynth(0, "S-1"), 2);
        Assert.equalInt("testResolveChannel_SH4d_firstUnused", chanSong.resolveMidiChannelForSynth(3, "SH-4d"), 1);

        // Fill remaining SH-4d channels (0..3) and verify fallback to lowest channel (0) when exhausted
        MockPatch d4; "SH-4d" => d4.uiName; 1 => d4.midiChannel;
        MockPatch d5; "SH-4d" => d5.uiName; 3 => d5.midiChannel;
        d4 @=> chanSong.devices[4];
        d5 @=> chanSong.devices[5];
        Assert.equalInt("testResolveChannel_SH4d_allUsed", chanSong.resolveMidiChannelForSynth(3, "SH-4d"), 0);

        // Monotimbral virtual synth already in use falls back to its lowest/fixed channel (0)
        MockPatch acidDev; "Acid V" => acidDev.uiName; 0 => acidDev.midiChannel;
        acidDev @=> chanSong.devices[6];
        Assert.equalInt("testResolveChannel_AcidV_alreadyUsed", chanSong.resolveMidiChannelForSynth(3, "Acid V"), 0);

        // Test V3 picks first unused channel in 0..15
        MockSong v3Song;
        for (0 => int ch; ch < 15; ch++) {
            MockPatch vp;
            "V3" => vp.uiName;
            ch => vp.midiChannel;
            vp @=> v3Song.devices[ch];
        }
        MockPatch otherDev; "Moog" => otherDev.uiName; 0 => otherDev.midiChannel;
        otherDev @=> v3Song.devices[15];
        Assert.equalInt("testResolveChannel_V3_firstUnused15", v3Song.resolveMidiChannelForSynth(15, "V3"), 15);

        // If channel 3 is freed on V3, it picks 3 before 15
        "Hydrasynth" => v3Song.devices[3].uiName;
        Assert.equalInt("testResolveChannel_V3_firstUnusedGap", v3Song.resolveMidiChannelForSynth(15, "V3"), 3);

        // Fill all 16 channels 0..15 with V3 and verify fallback to lowest channel (0) when all 16 are used
        "V3" => v3Song.devices[3].uiName;
        MockPatch vp15; "V3" => vp15.uiName; 15 => vp15.midiChannel;
        vp15 @=> v3Song.devices[15];
        Assert.equalInt("testResolveChannel_V3_allUsed", v3Song.resolveMidiChannelForSynth(-1, "V3"), 0);

        // 6. MoogMessenger.formatPatchName omits "Program"
        Assert.equalString("testMoogFormatPatchName_0_0", MoogMessenger.formatPatchName(0, 0), "Messenger: 1");
        Assert.equalString("testMoogFormatPatchName_4_11", MoogMessenger.formatPatchName(4, 11), "Hard Lead: 12");

        // 7. GuiLink musical clock advances, freezes on pause, and stays continuous across BPM change
        GuiLink.setEnabled(false);
        GuiLink.resetClock();
        Assert.equalFloat("testGuiLinkClock_inactive", GuiLink.currentBeat(), -1.0, 0.001);

        // 120 BPM => 500ms per beat => 250ms = 0.5 beats
        GuiLink.sendBeat(1, 0, 500::ms, 120.0);
        Assert.equalFloat("testGuiLinkClock_bar1Beat0", GuiLink.currentBeat(), 4.0, 0.001);
        250::ms => now;
        Assert.equalFloat("testGuiLinkClock_after250ms", GuiLink.currentBeat(), 4.5, 0.001);

        // Pause freezes clock across 500ms virtual wait; resume preserves beat 4.5
        GuiLink.pauseClock();
        500::ms => now;
        Assert.equalFloat("testGuiLinkClock_whilePaused", GuiLink.currentBeat(), 4.5, 0.001);
        GuiLink.resumeClock();
        Assert.equalFloat("testGuiLinkClock_onResume", GuiLink.currentBeat(), 4.5, 0.001);
        250::ms => now;
        Assert.equalFloat("testGuiLinkClock_afterResume250ms", GuiLink.currentBeat(), 5.0, 0.001);

        // BPM change to 60 BPM (1000ms per beat) keeps continuity at 5.0 and advances at half rate
        GuiLink.onBpmChanged(1000::ms);
        Assert.equalFloat("testGuiLinkClock_onBpmChange", GuiLink.currentBeat(), 5.0, 0.001);
        500::ms => now;
        Assert.equalFloat("testGuiLinkClock_afterBpmChange500ms", GuiLink.currentBeat(), 5.5, 0.001);
        GuiLink.resetClock();

        // 8. Time signature defaults, validation, and StateBroadcaster serialization
        MockSong tsSong;
        tsSong.setBPM(120.0);
        Assert.equalString("testTimeSig_default", tsSong.timeSignature, "4:4");
        tsSong.stateBroadcaster.buildStateJson(tsSong) => string tsJsonDefault;
        Assert.isTrue("testTimeSig_jsonDefault", tsJsonDefault.find("\"timeSignature\":\"4:4\"") >= 0);

        (tsSong.whole() / 1::ms) => float baseWholeMs;
        (tsSong.beat / 1::ms) => float baseBeatMs;

        tsSong.setTimeSignature("3:4");
        Assert.equalString("testTimeSig_3_4", tsSong.timeSignature, "3:4");
        Assert.equalFloat("testTimeSig_3_4_wholeUnchanged", tsSong.whole() / 1::ms, baseWholeMs, 0.001);
        Assert.equalFloat("testTimeSig_3_4_beatUnchanged", tsSong.beat / 1::ms, baseBeatMs, 0.001);

        tsSong.setTimeSignature("6:8");
        Assert.equalString("testTimeSig_6_8", tsSong.timeSignature, "6:8");
        Assert.equalFloat("testTimeSig_6_8_wholeUnchanged", tsSong.whole() / 1::ms, baseWholeMs, 0.001);
        Assert.equalFloat("testTimeSig_6_8_beatUnchanged", tsSong.beat / 1::ms, baseBeatMs, 0.001);
        tsSong.stateBroadcaster.buildStateJson(tsSong) => string tsJson68;
        Assert.isTrue("testTimeSig_json6_8", tsJson68.find("\"timeSignature\":\"6:8\"") >= 0);

        tsSong.setTimeSignature("5:4");
        Assert.equalString("testTimeSig_5_4", tsSong.timeSignature, "5:4");
        Assert.equalFloat("testTimeSig_5_4_wholeUnchanged", tsSong.whole() / 1::ms, baseWholeMs, 0.001);
        Assert.equalFloat("testTimeSig_5_4_beatUnchanged", tsSong.beat / 1::ms, baseBeatMs, 0.001);

        tsSong.setTimeSignature("9:4");
        Assert.equalString("testTimeSig_9_4", tsSong.timeSignature, "9:4");
        Assert.equalFloat("testTimeSig_9_4_beatsPerBar", tsSong.beatsPerBar(), 9.0, 0.001);
        Assert.equalFloat("testTimeSig_9_4_wholeUnchanged", tsSong.whole() / 1::ms, baseWholeMs, 0.001);
        Assert.equalFloat("testTimeSig_9_4_beatUnchanged", tsSong.beat / 1::ms, baseBeatMs, 0.001);
        tsSong.stateBroadcaster.buildStateJson(tsSong) => string tsJson94;
        Assert.isTrue("testTimeSig_json9_4", tsJson94.find("\"timeSignature\":\"9:4\"") >= 0);

        tsSong.setTimeSignature("2:4");
        Assert.equalString("testTimeSig_2_4", tsSong.timeSignature, "2:4");
        tsSong.setTimeSignature("2:2");
        Assert.equalString("testTimeSig_2_2", tsSong.timeSignature, "2:2");
        tsSong.setTimeSignature("3:8");
        Assert.equalString("testTimeSig_3_8", tsSong.timeSignature, "3:8");
        tsSong.setTimeSignature("9:8");
        Assert.equalString("testTimeSig_9_8", tsSong.timeSignature, "9:8");
        tsSong.setTimeSignature("12:8");
        Assert.equalString("testTimeSig_12_8", tsSong.timeSignature, "12:8");
        tsSong.stateBroadcaster.buildStateJson(tsSong) => string tsJson128;
        Assert.isTrue("testTimeSig_json12_8", tsJson128.find("\"timeSignature\":\"12:8\"") >= 0);
        tsSong.setTimeSignature("9:16");
        Assert.equalString("testTimeSig_9_16", tsSong.timeSignature, "9:16");
        tsSong.stateBroadcaster.buildStateJson(tsSong) => string tsJson916;
        Assert.isTrue("testTimeSig_json9_16", tsJson916.find("\"timeSignature\":\"9:16\"") >= 0);

        tsSong.setTimeSignature("7:8");
        Assert.equalString("testTimeSig_invalid_7_8_defaults", tsSong.timeSignature, "4:4");
        tsSong.setTimeSignature("");
        Assert.equalString("testTimeSig_invalid_empty_defaults", tsSong.timeSignature, "4:4");

        // 9. Patch forwards planned durBeats to GuiLink.sendNoteOn
        GuiLink.setEnabled(false);
        GuiLink.resetClock();
        Patch durPatch;
        "" => durPatch.deviceName;
        1 => durPatch.devIndex;
        MusicalClock durClock;
        durClock.setSlewMs(0.0);
        durClock.setImmediateBpm(120.0);
        1 => durClock.beatSchedulingEnabled;
        durPatch.attachClock(durClock);

        Assert.equalFloat("testDurBeats_resolveQuarter", durPatch.resolveDurationBeats(500::ms), 1.0, 0.001);
        Assert.equalFloat("testDurBeats_resolveHalf", durPatch.resolveDurationBeats(1000::ms), 2.0, 0.001);
        Assert.equalFloat("testDurBeats_resolveZero", durPatch.resolveDurationBeats(0::ms), -1.0, 0.001);

        -99.0 => GuiLink.lastNoteOnDurBeats;
        durPatch.noteOnBeats(60, 100, 1.5);
        Assert.equalFloat("testDurBeats_noteOnBeats", GuiLink.lastNoteOnDurBeats, 1.5, 0.001);

        -99.0 => GuiLink.lastNoteOnDurBeats;
        durPatch.noteOnBeats(62, 100, 0.0);
        Assert.equalFloat("testDurBeats_noteOnBeats_zeroLegato", GuiLink.lastNoteOnDurBeats, -1.0, 0.001);

        -99.0 => GuiLink.lastNoteOnDurBeats;
        durPatch.noteOn(64, 100, 250::ms);
        Assert.equalFloat("testDurBeats_noteOn_dur", GuiLink.lastNoteOnDurBeats, 0.5, 0.001);

        -99.0 => GuiLink.lastNoteOnDurBeats;
        durPatch.noteOn(65, 100, 0::ms);
        Assert.equalFloat("testDurBeats_noteOn_zeroDur", GuiLink.lastNoteOnDurBeats, -1.0, 0.001);

        -99.0 => GuiLink.lastNoteOnDurBeats;
        durPatch.sendLiveNoteOn(67, 100);
        Assert.equalFloat("testDurBeats_sendLiveNoteOn", GuiLink.lastNoteOnDurBeats, -1.0, 0.001);

        durPatch.sendAllNotesOff();
        durPatch.detachClock();

        // 10. GuiLink.sendSongEnded increments counter in headless mode
        GuiLink.setEnabled(false);
        GuiLink.songEndedCount => int prevEnded;
        GuiLink.sendSongEnded();
        Assert.equalInt("testSongEnded_incrementsCount", GuiLink.songEndedCount, prevEnded + 1);
    }
}
