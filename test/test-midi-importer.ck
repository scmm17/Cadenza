@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class TimingMidiSong extends MockSong {
    dur elapsed;

    fun TimingMidiSong() {
        0::ms => elapsed;
    }

    fun void advance(dur d) {
        elapsed + d => elapsed;
        0::ms => now;
    }
}

class RecordingMidiPatch extends MockPatch {
    TimingMidiSong @ songRef;
    int playedNotes[0];
    int playedVels[0];
    float playedDurMs[0];
    float playedAtMs[0];

    fun void reset() {
        playedNotes.clear();
        playedVels.clear();
        playedDurMs.clear();
        playedAtMs.clear();
    }

    fun void noteOn(int note, int velocity, dur duration) {
        playedNotes << note;
        playedVels << velocity;
        playedDurMs << (duration / 1::ms);
        if (songRef != null) {
            playedAtMs << (songRef.elapsed / 1::ms);
        } else {
            playedAtMs << 0.0;
        }
    }
}

class SmfBuilder {
    fun static void pushU16(int buf[], int val) {
        buf << ((val >> 8) & 0xFF);
        buf << (val & 0xFF);
    }

    fun static void pushU32(int buf[], int val) {
        buf << ((val >> 24) & 0xFF);
        buf << ((val >> 16) & 0xFF);
        buf << ((val >> 8) & 0xFF);
        buf << (val & 0xFF);
    }

    fun static void pushAscii(int buf[], string s) {
        for (0 => int i; i < s.length(); i++) {
            buf << (s.charAt(i) & 0xFF);
        }
    }

    fun static void pushChunk(int buf[], string id, int payload[]) {
        pushAscii(buf, id);
        pushU32(buf, payload.cap());
        for (0 => int i; i < payload.cap(); i++) {
            buf << (payload[i] & 0xFF);
        }
    }

    fun static void pushHeader(int buf[], int fmt, int numTracks, int tpq, int extraBytes) {
        int payload[0];
        pushU16(payload, fmt);
        pushU16(payload, numTracks);
        pushU16(payload, tpq);
        for (0 => int i; i < extraBytes; i++) {
            payload << 0;
        }
        pushChunk(buf, "MThd", payload);
    }
}

public class MidiImporterTests {
    fun static void run() {
        <<< "--- MidiImporter Tests ---" >>>;

        // 1. Invalid / truncated SMF bytes
        int badShort[3];
        0x4D => badShort[0]; 0x54 => badShort[1]; 0x68 => badShort[2];
        MidiFile.parseBytes(badShort) @=> MidiFile @ mfBadShort;
        Assert.equalInt("testInvalid_short_notLoaded", mfBadShort.loaded, 0);

        int badMagic[14];
        for (0 => int i; i < 14; i++) { 0 => badMagic[i]; }
        MidiFile.parseBytes(badMagic) @=> MidiFile @ mfBadMagic;
        Assert.equalInt("testInvalid_magic_notLoaded", mfBadMagic.loaded, 0);

        MidiFile.load("music/midi/does-not-exist-999.mid") @=> MidiFile @ mfMissing;
        Assert.equalInt("testInvalid_missingFile_notLoaded", mfMissing.loaded, 0);

        // 2. Synthetic Format 0 SMF:
        //    - Tempo: 666667 us/q (~90 BPM)
        //    - Time sig: 3/4
        //    - Key sig: G minor (-2 flats, minor=1) -> rootNote = 67
        //    - Channels 0, 2, 5 (non-contiguous)
        //    - Running status on ch 0 (two note-ons, then note-on vel=0 as note-off)
        //    - Multi-byte VLQ delta: 0x83, 0x60 = (3 << 7) | 0x60 = 480 ticks
        //    - SysEx event skipped
        int f0[0];
        SmfBuilder.pushHeader(f0, 0, 1, 480, 0);
        int t0[0];
        // Delta 0, Meta Tempo (0x51, len 3, 0x0A 0x2C 0x2B = 666667)
        t0 << 0x00 << 0xFF << 0x51 << 0x03 << 0x0A << 0x2C << 0x2B;
        // Delta 0, Meta Time Sig 3/4 (den pow = 2)
        t0 << 0x00 << 0xFF << 0x58 << 0x04 << 0x03 << 0x02 << 0x18 << 0x08;
        // Delta 0, Meta Key Sig G minor (sf = -2 = 0xFE, mi = 1)
        t0 << 0x00 << 0xFF << 0x59 << 0x02 << 0xFE << 0x01;
        // Delta 0, SysEx F0 len 3 (7E 7F F7)
        t0 << 0x00 << 0xF0 << 0x03 << 0x7E << 0x7F << 0xF7;
        // Delta 0, Note On ch 0 C4 (60) vel 100 (explicit status after SysEx)
        t0 << 0x00 << 0x90 << 60 << 100;
        // Delta 0, running status Note On ch 0 G4 (67) vel 90
        t0 << 0x00 << 67 << 90;
        // Delta 480 (VLQ: 0x83 0x60), running status Note On vel=0 => Note Off C4
        t0 << 0x83 << 0x60 << 60 << 0;
        // Delta 0, running status Note On vel=0 => Note Off G4
        t0 << 0x00 << 67 << 0;
        // Delta 0, Program Change ch 2 -> prog 19 (Church Organ)
        t0 << 0x00 << 0xC2 << 19;
        // Delta 0, Note On ch 2 D4 (62) vel 80; Delta 240 (0x81 0x70), Note Off ch 2
        t0 << 0x00 << 0x92 << 62 << 80;
        t0 << 0x81 << 0x70 << 0x82 << 62 << 0;
        // Delta 0, Note On ch 5 A3 (57) vel 75; Delta 240 (0x81 0x70), Note Off ch 5
        t0 << 0x00 << 0x95 << 57 << 75;
        t0 << 0x81 << 0x70 << 0x85 << 57 << 0;
        // Delta 0, End of Track
        t0 << 0x00 << 0xFF << 0x2F << 0x00;
        SmfBuilder.pushChunk(f0, "MTrk", t0);

        MidiFile.parseBytes(f0) @=> MidiFile @ mf0;
        Assert.equalInt("testFmt0_loaded", mf0.loaded, 1);
        Assert.equalInt("testFmt0_format", mf0.format, 0);
        Assert.equalInt("testFmt0_tpq", mf0.ticksPerQuarter, 480);
        Assert.equalFloat("testFmt0_bpm", mf0.initialBpm, 90.0, 0.01);
        Assert.equalString("testFmt0_timeSig", mf0.timeSignatureString(), "3:4");
        Assert.equalInt("testFmt0_rootNote_Gminor", mf0.rootNote, 67);
        Assert.arraysEqualInt("testFmt0_usedChannels", mf0.usedChannels, [0, 2, 5]);
        Assert.equalInt("testFmt0_noteCount", mf0.notes.cap(), 4);
        Assert.equalInt("testFmt0_ch2_prog", mf0.channelPrograms[2], 19);
        Assert.equalInt("testFmt0_note0_midi", mf0.notes[0].midi, 60);
        Assert.equalInt("testFmt0_note0_dur", mf0.notes[0].durTicks, 480);
        Assert.equalInt("testFmt0_note1_midi", mf0.notes[1].midi, 67);
        Assert.equalInt("testFmt0_note2_ch", mf0.notes[2].channel, 2);
        Assert.equalInt("testFmt0_note2_start", mf0.notes[2].startTick, 480);
        Assert.equalInt("testFmt0_note2_dur", mf0.notes[2].durTicks, 240);
        Assert.equalInt("testFmt0_note3_ch", mf0.notes[3].channel, 5);
        Assert.equalInt("testFmt0_note3_start", mf0.notes[3].startTick, 720);
        Assert.equalInt("testFmt0_note3_dur", mf0.notes[3].durTicks, 240);

        // 3. Synthetic Format 1 SMF:
        //    - Extra header bytes (headerLen = 8)
        //    - Unknown chunk "XTRA" skipped
        //    - Track 0: markers ("Part A" at 0, "Part A" duplicate at 960)
        //    - Track 1: track name "Organ", overlapping retriggered C4 (FIFO pairing),
        //               plus unclosed E4 closed at EOT
        int f1[0];
        SmfBuilder.pushHeader(f1, 1, 2, 240, 2);
        int extraPayload[0];
        extraPayload << 1 << 2 << 3 << 4;
        SmfBuilder.pushChunk(f1, "XTRA", extraPayload);

        int m0[0];
        // Marker "Part A" at tick 0
        m0 << 0x00 << 0xFF << 0x06 << 6;
        SmfBuilder.pushAscii(m0, "Part A");
        // Marker "Part A" (duplicate!) at tick 960 (VLQ: 0x87 0x40 = 896+64 = 960)
        m0 << 0x87 << 0x40 << 0xFF << 0x06 << 6;
        SmfBuilder.pushAscii(m0, "Part A");
        // EOT at tick 1920 (delta 960)
        m0 << 0x87 << 0x40 << 0xFF << 0x2F << 0x00;
        SmfBuilder.pushChunk(f1, "MTrk", m0);

        int m1[0];
        // Track name "Organ"
        m1 << 0x00 << 0xFF << 0x03 << 5;
        SmfBuilder.pushAscii(m1, "Organ");
        // Tick 0: C4 on (first)
        m1 << 0x00 << 0x90 << 60 << 90;
        // Tick 120 (0x78): C4 on (second, overlapping!)
        m1 << 0x78 << 0x90 << 60 << 100;
        // Tick 240 (delta 120): C4 off -> closes FIRST (dur=240)
        m1 << 0x78 << 0x80 << 60 << 0;
        // Tick 480 (delta 240 = 0x81 0x70): C4 off -> closes SECOND (dur=360)
        m1 << 0x81 << 0x70 << 0x80 << 60 << 0;
        // Tick 480: E4 on (unclosed!)
        m1 << 0x00 << 0x90 << 64 << 85;
        // Tick 960 (delta 480 = 0x83 0x60): EOT closes E4 (dur=480)
        m1 << 0x83 << 0x60 << 0xFF << 0x2F << 0x00;
        SmfBuilder.pushChunk(f1, "MTrk", m1);

        MidiFile.parseBytes(f1) @=> MidiFile @ mf1;
        Assert.equalInt("testFmt1_loaded", mf1.loaded, 1);
        Assert.equalInt("testFmt1_markers", mf1.markers.cap(), 2);
        Assert.equalString("testFmt1_trackName", mf1.channelNames[0], "Organ");
        Assert.equalInt("testFmt1_noteCount", mf1.notes.cap(), 3);
        Assert.equalInt("testFmt1_fifo_firstStart", mf1.notes[0].startTick, 0);
        Assert.equalInt("testFmt1_fifo_firstDur", mf1.notes[0].durTicks, 240);
        Assert.equalInt("testFmt1_fifo_secondStart", mf1.notes[1].startTick, 120);
        Assert.equalInt("testFmt1_fifo_secondDur", mf1.notes[1].durTicks, 360);
        Assert.equalInt("testFmt1_unclosed_midi", mf1.notes[2].midi, 64);
        Assert.equalInt("testFmt1_unclosed_dur", mf1.notes[2].durTicks, 480);

        // 4. MidiPart playback timing, modifiers, and restartRequested
        TimingMidiSong song;
        120.0 => song.setBPM; // beat = 500ms, whole = 2000ms
        RecordingMidiPatch recPatch;
        song @=> recPatch.songRef;

        MidiNoteEvent @ partEvs[2];
        new MidiNoteEvent(0, 240, 0, 0, 60, 80) @=> partEvs[0];
        new MidiNoteEvent(480, 240, 0, 0, 64, 100) @=> partEvs[1];
        MidiPart mp(recPatch, partEvs, 480, 0, 1920, 0);
        Assert.equalInt("testMidiPart_measures", mp.numberOfMeasures, 1);
        Assert.equalFloat("testMidiPart_totalDur120", mp.totalDuration(song) / 1::ms, 2000.0, 0.01);

        mp.play(song);
        Assert.arraysEqualInt("testMidiPart_notes", recPatch.playedNotes, [60, 64]);
        Assert.arraysEqualInt("testMidiPart_vels", recPatch.playedVels, [80, 100]);
        Assert.arraysEqualFloat("testMidiPart_times120", recPatch.playedAtMs, [0.0, 500.0], 0.01);
        Assert.arraysEqualFloat("testMidiPart_durs120", recPatch.playedDurMs, [250.0, 250.0], 0.01);
        Assert.equalFloat("testMidiPart_elapsed120", song.elapsed / 1::ms, 2000.0, 0.01);

        // Modifiers + 60 BPM dynamic tempo
        recPatch.reset();
        0::ms => song.elapsed;
        60.0 => song.setBPM; // beat = 1000ms, whole = 4000ms
        mp.setGate(0.5);
        mp.setTranspose(12);
        mp.setVelocityScale(0.5);
        mp.play(song);
        Assert.arraysEqualInt("testMidiPart_transposed", recPatch.playedNotes, [72, 76]);
        Assert.arraysEqualInt("testMidiPart_velScaled", recPatch.playedVels, [40, 50]);
        Assert.arraysEqualFloat("testMidiPart_times60", recPatch.playedAtMs, [0.0, 1000.0], 0.01);
        Assert.arraysEqualFloat("testMidiPart_durs60_gate", recPatch.playedDurMs, [250.0, 250.0], 0.01);
        Assert.equalFloat("testMidiPart_elapsed60", song.elapsed / 1::ms, 4000.0, 0.01);

        // Velocity override
        recPatch.reset();
        0::ms => song.elapsed;
        mp.setVelocity(110);
        mp.play(song);
        Assert.arraysEqualInt("testMidiPart_velOverride", recPatch.playedVels, [110, 110]);

        // restartRequested stops immediately
        recPatch.reset();
        0::ms => song.elapsed;
        1 => song.restartRequested;
        mp.play(song);
        Assert.equalInt("testMidiPart_restartNoNotes", recPatch.playedNotes.cap(), 0);
        0 => song.restartRequested;

        // 5. MidiImporter with MockPatches: device assignment, marker dedup, RestPart, loop, buildByBars
        MockPatch mDev0;
        MockPatch mDev1;
        MockPatch mDev2;
        [mDev0, mDev1, mDev2] @=> Patch @ mockDevs[];

        MidiImporter imp0(mf0, mockDevs);
        imp0.devices() @=> Patch @ assigned[];
        Assert.equalInt("testImporter_deviceCount", assigned.cap(), 3);
        Assert.isTrue("testImporter_distinct_0_2", imp0.getChannelDevice(0) == mDev0);
        Assert.isTrue("testImporter_distinct_2", imp0.getChannelDevice(2) == mDev1);
        Assert.isTrue("testImporter_distinct_5", imp0.getChannelDevice(5) == mDev2);

        // Silent section produces RestPart
        imp0.addSection("Playing", 1, 1);
        imp0.addSection("Silent", 5, 6);
        imp0.build() @=> Fragment @ impStart;
        Assert.equalInt("testImporter_fragCount", imp0.fragments().cap(), 2);
        Assert.equalInt("testImporter_silentHasRest", imp0.fragments()[1].parts.cap(), 1);
        Assert.isTrue("testImporter_noLoopEnd", imp0.fragments()[1].nextFragments == null || imp0.fragments()[1].nextFragments.cap() == 0);

        // Loop enabled links last fragment back to start
        imp0.setLoop(1);
        imp0.build();
        Assert.equalInt("testImporter_loopEnd", imp0.fragments()[1].nextFragments.cap(), 1);
        Assert.isTrue("testImporter_loopTarget", imp0.fragments()[1].nextFragments[0].nextFragment == imp0.fragments()[0]);

        // buildByBars
        imp0.setLoop(0);
        imp0.buildByBars(1);
        Assert.equalInt("testImporter_buildByBars_count", imp0.fragments().cap(), mf0.totalBars());

        // Marker auto-sectioning with duplicate marker name disambiguation
        MidiImporter imp1(mf1, [mDev0]);
        imp1.build() @=> Fragment @ mf1Start;
        Assert.equalInt("testImporter_markerCount", imp1.fragments().cap(), 2);
        Assert.equalString("testImporter_markerName1", imp1.fragments()[0].name, "Part A");
        Assert.equalString("testImporter_markerName2_dedup", imp1.fragments()[1].name, "Part A (2)");
        Assert.equalInt("testImporter_markerReachable", Fragment.collectReachable(mf1Start).cap(), 2);

        // Verify all default V3 preset strings exist in V3PresetCollection
        V3PresetCollection v3Col;
        [0, 6, 7, 10, 16, 18, 19, 19, 19, 19, 19, 19, 24, 32, 40, 52, 56, 64, 80, 100] @=> int testProgs[];
        [0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 0, 0, 0, 0, 0, 0, 0, 0] @=> int testSlots[];
        [60.0, 60.0, 60.0, 60.0, 60.0, 60.0, 65.0, 60.0, 45.0, 65.0, 65.0, 65.0, 60.0, 40.0, 60.0, 60.0, 60.0, 60.0, 60.0, 60.0] @=> float testAvgs[];
        for (0 => int i; i < testProgs.cap(); i++) {
            MidiImporter.defaultPresetForChannel(0, testProgs[i], testSlots[i], testAvgs[i]) => string pName;
            Assert.isTrue("testV3PresetExists_" + pName, v3Col.getPreset(pName) != null);
        }
        MidiImporter.defaultPresetForChannel(9, 0, 0, 40.0) => string drumPreset;
        Assert.isTrue("testV3PresetExists_drums", v3Col.getPreset(drumPreset) != null);

        // 6. Integration test with Bach BWV 565 MIDI file
        MidiFile.load("music/midi/bwv565-toccata-and-fugue.mid") @=> MidiFile @ bwv;
        Assert.equalInt("testBWV565_loaded", bwv.loaded, 1);
        Assert.equalInt("testBWV565_format", bwv.format, 1);
        Assert.equalInt("testBWV565_tpq", bwv.ticksPerQuarter, 384);
        Assert.equalFloat("testBWV565_bpm", bwv.initialBpm, 60.0, 0.01);
        Assert.equalString("testBWV565_timeSig", bwv.timeSignatureString(), "4:4");
        Assert.equalInt("testBWV565_rootNote", bwv.rootNote, 62);
        Assert.equalInt("testBWV565_totalBars", bwv.totalBars(), 143);
        Assert.arraysEqualInt("testBWV565_usedChannels", bwv.usedChannels, [0, 1, 2]);
        Assert.equalInt("testBWV565_ch0_notes", bwv.channelNoteCounts[0], 1905);
        Assert.equalInt("testBWV565_ch1_notes", bwv.channelNoteCounts[1], 1417);
        Assert.equalInt("testBWV565_ch2_notes", bwv.channelNoteCounts[2], 329);
        Assert.equalInt("testBWV565_totalNotes", bwv.notes.cap(), 3651);

        // Build the 8 BWV 565 sections with 3 MockPatches
        TimingMidiSong bwvSong;
        bwv.initialBpm => bwvSong.setBPM;
        RecordingMidiPatch greatRec;
        bwvSong @=> greatRec.songRef;
        MockPatch posMock;
        MockPatch pedMock;
        [greatRec, posMock, pedMock] @=> Patch @ bwvDevs[];

        MidiImporter bwvImp(bwv, bwvDevs);
        bwvImp.setGate(0.96);
        bwvImp.addSection("Toccata I: Adagio",         1,  11);
        bwvImp.addSection("Toccata II: Prestissimo",  12,  30);
        bwvImp.addSection("Fugue: Exposition",        31,  52);
        bwvImp.addSection("Fugue: Pedal Entry",       53,  71);
        bwvImp.addSection("Fugue: Episode & Cadenza", 72,  85);
        bwvImp.addSection("Fugue: Development",       86, 102);
        bwvImp.addSection("Fugue: Stretto & Climax", 103, 126);
        bwvImp.addSection("Recitativo & Coda",       127, 143);
        bwvImp.build() @=> Fragment @ bwvStart;

        Assert.equalInt("testBWV565_reachableFrags", Fragment.collectReachable(bwvStart).cap(), 8);
        Song.collectReachableParts(bwvStart) @=> Part @ bwvParts[];
        Assert.isTrue("testBWV565_reachablePartsNonEmpty", bwvParts.cap() > 0);

        // Play Fragment 1 channel 0 part (Toccata I: Adagio, 11 bars @ 60 BPM = 44000ms)
        bwvStart.parts[0] @=> Part @ f1Great;
        f1Great.play(bwvSong);
        Assert.isTrue("testBWV565_f1_hasNotes", greatRec.playedNotes.cap() > 0);
        Assert.equalInt("testBWV565_f1_openNote0", greatRec.playedNotes[0], 69); // A4
        Assert.equalInt("testBWV565_f1_openNote1", greatRec.playedNotes[1], 81); // A5
        Assert.equalFloat("testBWV565_f1_openAt0", greatRec.playedAtMs[0], 0.0, 0.01);
        Assert.equalFloat("testBWV565_f1_openAt1", greatRec.playedAtMs[1], 0.0, 0.01);
        Assert.equalFloat("testBWV565_f1_elapsedMs", bwvSong.elapsed / 1::ms, 44000.0, 0.01);

        recPatch.stopNoteOffScheduler();
        greatRec.stopNoteOffScheduler();
        mDev0.stopNoteOffScheduler();
        mDev1.stopNoteOffScheduler();
        mDev2.stopNoteOffScheduler();
        posMock.stopNoteOffScheduler();
        pedMock.stopNoteOffScheduler();
    }
}
