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
    int playedBendVals[0];
    float playedBendAtMs[0];
    string eventOrder[0];

    fun void reset() {
        playedNotes.clear();
        playedVels.clear();
        playedDurMs.clear();
        playedAtMs.clear();
        playedBendVals.clear();
        playedBendAtMs.clear();
        eventOrder.clear();
    }

    fun void noteOn(int note, int velocity, dur duration) {
        playedNotes << note;
        playedVels << velocity;
        playedDurMs << (duration / 1::ms);
        eventOrder << ("N:" + Std.itoa(note));
        if (songRef != null) {
            playedAtMs << (songRef.elapsed / 1::ms);
        } else {
            playedAtMs << 0.0;
        }
    }

    fun void sendPitchBend(int value14) {
        if (value14 < 0) 0 => value14;
        if (value14 > 16383) 16383 => value14;
        if (muted) return;
        value14 => pitchBendValue;
        value14 => lastPitchBend;
        mockPitchBendCount++;
        playedBendVals << value14;
        eventOrder << ("B:" + Std.itoa(value14));
        if (songRef != null) {
            playedBendAtMs << (songRef.elapsed / 1::ms);
        } else {
            playedBendAtMs << 0.0;
        }
    }

    fun void resetPitchBend() {
        if (pitchBendValue == 8192) return;
        8192 => pitchBendValue;
        8192 => lastPitchBend;
        mockPitchBendCount++;
        playedBendVals << 8192;
        eventOrder << "B:8192";
        if (songRef != null) {
            playedBendAtMs << (songRef.elapsed / 1::ms);
        } else {
            playedBendAtMs << 0.0;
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

        // 7. Integration test with Frank Zappa "Peaches en Regalia" MIDI file
        MidiFile.load("music/midi/peaches-en-regalia.mid") @=> MidiFile @ peaches;
        Assert.equalInt("testPeaches_loaded", peaches.loaded, 1);
        Assert.equalInt("testPeaches_format", peaches.format, 1);
        Assert.equalInt("testPeaches_tpq", peaches.ticksPerQuarter, 480);
        Assert.equalFloat("testPeaches_bpm", peaches.initialBpm, 104.0, 0.01);
        Assert.equalString("testPeaches_timeSig", peaches.timeSignatureString(), "4:4");
        Assert.equalInt("testPeaches_totalBars", peaches.totalBars(), 91);
        Assert.arraysEqualInt("testPeaches_usedChannels", peaches.usedChannels, [0, 1, 2, 3, 4, 5, 6, 9]);
        Assert.equalInt("testPeaches_totalNotes", peaches.notes.cap(), 4985);

        // Verify all 7 V3 preset names used in music/Zappa/peaches-en-regalia.ck exist
        [
            "E-Piano Wurl. A200 - velocity splits 2",
            "E-Bass Pick",
            "Brass Section Pop 4",
            "Tenor Saxophone - Jazz 2",
            "Jazz Guitar 2",
            "Clarinet 2",
            "Square Lead 4"
        ] @=> string peachesPresets[];
        for (0 => int i; i < peachesPresets.cap(); i++) {
            Assert.isTrue("testPeachesPresetExists_" + peachesPresets[i], v3Col.getPreset(peachesPresets[i]) != null);
        }

        // Build the 11 Peaches sections with 8 MockPatches
        MockPatch pDevs[8];
        Patch @ pDevRefs[8];
        for (0 => int i; i < 8; i++) {
            pDevs[i] @=> pDevRefs[i];
        }
        MidiImporter pImp(peaches, pDevRefs);
        pImp.addSection("Intro",                     2,  3);
        pImp.addSection("Main Theme A",              4, 11);
        pImp.addSection("Theme B: Clarinet",        12, 19);
        pImp.addSection("Bridge I: Tenor Sax",      20, 29);
        pImp.addSection("Bridge II: Brass & Guitar",30, 41);
        pImp.addSection("Synth Fanfare I",          42, 46);
        pImp.addSection("Saxophone Interlude",      47, 54);
        pImp.addSection("Synth Fanfare II",         55, 59);
        pImp.addSection("Main Theme Reprise",       60, 67);
        pImp.addSection("Full Band Finale",         68, 83);
        pImp.addSection("Bass Outro",               84, 91);
        pImp.build() @=> Fragment @ peachesStart;

        Assert.equalInt("testPeaches_deviceCount", pImp.devices().cap(), 8);
        Assert.equalInt("testPeaches_reachableFrags", Fragment.collectReachable(peachesStart).cap(), 11);

        // 8. Integration test with Frank Zappa "Night School" MIDI file
        MidiFile.load("music/midi/night-school.mid") @=> MidiFile @ nightSchool;
        Assert.equalInt("testNightSchool_loaded", nightSchool.loaded, 1);
        Assert.equalInt("testNightSchool_format", nightSchool.format, 1);
        Assert.equalInt("testNightSchool_tpq", nightSchool.ticksPerQuarter, 240);
        Assert.equalFloat("testNightSchool_bpm", nightSchool.initialBpm, 119.0, 0.1);
        Assert.equalString("testNightSchool_timeSig", nightSchool.timeSignatureString(), "4:4");
        Assert.equalInt("testNightSchool_totalBars", nightSchool.totalBars(), 148);
        Assert.arraysEqualInt("testNightSchool_usedChannels", nightSchool.usedChannels, [0, 1, 2, 3, 4, 5, 6, 7, 9]);
        Assert.equalInt("testNightSchool_totalNotes", nightSchool.notes.cap(), 8054);

        // Verify all 8 V3 preset names used in music/Zappa/night-school.ck exist
        [
            "Grand Piano Hamburg - Rock",
            "Grand Piano Vienna",
            "BellPad 4",
            "Square Lead 4",
            "Electric Grand - - - 3",
            "E-Bass Pick",
            "Upright Bass finger attack",
            "Clarinet 2"
        ] @=> string nsPresets[];
        for (0 => int i; i < nsPresets.cap(); i++) {
            Assert.isTrue("testNightSchoolPresetExists_" + nsPresets[i], v3Col.getPreset(nsPresets[i]) != null);
        }

        // Build the 10 Night School sections with 9 MockPatches
        MockPatch nsDevs[9];
        Patch @ nsDevRefs[9];
        for (0 => int i; i < 9; i++) {
            nsDevs[i] @=> nsDevRefs[i];
        }
        MidiImporter nsImp(nightSchool, nsDevRefs);
        nsImp.addSection("Drum Intro",             2,   5);
        nsImp.addSection("Groove I: Piano & Pad",  6,  24);
        nsImp.addSection("Groove II: Build",      25,  41);
        nsImp.addSection("Synclavier Solo I",     42,  58);
        nsImp.addSection("Synclavier Solo II",    59,  72);
        nsImp.addSection("Synclavier Solo III",   73,  86);
        nsImp.addSection("Synclavier Solo IV",    87, 104);
        nsImp.addSection("Synclavier Solo V",    105, 121);
        nsImp.addSection("Climax & Breakdown",   122, 139);
        nsImp.addSection("Arpeggio Coda",        140, 148);
        nsImp.build() @=> Fragment @ nsStart;

        Assert.equalInt("testNightSchool_deviceCount", nsImp.devices().cap(), 9);
        Assert.equalInt("testNightSchool_reachableFrags", Fragment.collectReachable(nsStart).cap(), 10);

        // 9. Integration test with Frank Zappa "Let's Make the Water Turn Black" MIDI file
        MidiFile.load("music/midi/lets-make-the-water-turn-black.mid") @=> MidiFile @ water;
        Assert.equalInt("testWater_loaded", water.loaded, 1);
        Assert.equalInt("testWater_format", water.format, 1);
        Assert.equalInt("testWater_tpq", water.ticksPerQuarter, 384);
        Assert.equalFloat("testWater_bpm", water.initialBpm, 120.0, 0.01);
        Assert.equalString("testWater_timeSig", water.timeSignatureString(), "4:4");
        Assert.equalInt("testWater_totalBars", water.totalBars(), 64);
        Assert.arraysEqualInt("testWater_usedChannels", water.usedChannels, [0, 1, 2]);
        Assert.equalInt("testWater_totalNotes", water.notes.cap(), 1481);

        // Verify all 3 V3 preset names used in music/Zappa/lets-make-the-water-turn-black.ck exist
        [
            "Overdrive Guitar 2",
            "Grand Piano Vienna",
            "Grand Piano Hamburg - Rock"
        ] @=> string waterPresets[];
        for (0 => int i; i < waterPresets.cap(); i++) {
            Assert.isTrue("testWaterPresetExists_" + waterPresets[i], v3Col.getPreset(waterPresets[i]) != null);
        }

        // Build the 8 Water Turn Black sections with 3 MockPatches
        MockPatch wDevs[3];
        Patch @ wDevRefs[3];
        for (0 => int i; i < 3; i++) {
            wDevs[i] @=> wDevRefs[i];
        }
        MidiImporter wImp(water, wDevRefs);
        wImp.addSection("Intro",               1,  4);
        wImp.addSection("Verse I",             5, 12);
        wImp.addSection("Verse II",           13, 20);
        wImp.addSection("Chorus I",           21, 28);
        wImp.addSection("Verse III",          29, 36);
        wImp.addSection("Bridge",             37, 44);
        wImp.addSection("Chorus II",          45, 52);
        wImp.addSection("Final Verse & Coda", 53, 64);
        wImp.build() @=> Fragment @ waterStart;

        Assert.equalInt("testWater_deviceCount", wImp.devices().cap(), 3);
        Assert.equalInt("testWater_reachableFrags", Fragment.collectReachable(waterStart).cap(), 8);

        // 10. Integration test with Frank Zappa "The Black Page #2" MIDI file
        MidiFile.load("music/midi/the-black-page-2.mid") @=> MidiFile @ bp2;
        Assert.equalInt("testBP2_loaded", bp2.loaded, 1);
        Assert.equalInt("testBP2_format", bp2.format, 1);
        Assert.equalInt("testBP2_tpq", bp2.ticksPerQuarter, 192);
        Assert.equalFloat("testBP2_bpm", bp2.initialBpm, 60.0, 0.01);
        Assert.equalString("testBP2_timeSig", bp2.timeSignatureString(), "4:4");
        Assert.equalInt("testBP2_totalBars", bp2.totalBars(), 60);
        Assert.arraysEqualInt("testBP2_usedChannels", bp2.usedChannels, [1, 2, 3, 9]);
        Assert.equalInt("testBP2_totalNotes", bp2.notes.cap(), 2783);

        // Verify all 3 V3 preset names used in music/Zappa/the-black-page-2.ck exist
        [
            "SawLead 4",
            "Marimba 1",
            "E-Bass Pick"
        ] @=> string bpPresets[];
        for (0 => int i; i < bpPresets.cap(); i++) {
            Assert.isTrue("testBP2PresetExists_" + bpPresets[i], v3Col.getPreset(bpPresets[i]) != null);
        }

        // Build the 6 Black Page #2 sections with 4 MockPatches
        MockPatch bpDevs[4];
        Patch @ bpDevRefs[4];
        for (0 => int i; i < 4; i++) {
            bpDevs[i] @=> bpDevRefs[i];
        }
        MidiImporter bpImp(bp2, bpDevRefs);
        bpImp.addSection("Black Page #1: Mallets I",      1, 15);
        bpImp.addSection("Black Page #1: Mallets II",    16, 30);
        bpImp.addSection("Black Page #2: Theme",         31, 40);
        bpImp.addSection("Black Page #2: Bar From Hell", 41, 45);
        bpImp.addSection("Black Page #2: Recap",         46, 56);
        bpImp.addSection("Black Page #2: Finale",        57, 60);
        bpImp.build() @=> Fragment @ bpStart;

        Assert.equalInt("testBP2_deviceCount", bpImp.devices().cap(), 4);
        Assert.equalInt("testBP2_reachableFrags", Fragment.collectReachable(bpStart).cap(), 6);

        // 11. Integration tests for Bach 15 Two-Part Inventions (BWV 772-786)
        Assert.isTrue("testInventions_presetExists_Harpsichord2", v3Col.getPreset("Harpsichord - 2") != null);

        [
            "music/midi/bwv772-invention-01.mid",
            "music/midi/bwv773-invention-02.mid",
            "music/midi/bwv774-invention-03.mid",
            "music/midi/bwv775-invention-04.mid",
            "music/midi/bwv776-invention-05.mid",
            "music/midi/bwv777-invention-06.mid",
            "music/midi/bwv778-invention-07.mid",
            "music/midi/bwv779-invention-08.mid",
            "music/midi/bwv780-invention-09.mid",
            "music/midi/bwv781-invention-10.mid",
            "music/midi/bwv782-invention-11.mid",
            "music/midi/bwv783-invention-12.mid",
            "music/midi/bwv784-invention-13.mid",
            "music/midi/bwv785-invention-14.mid",
            "music/midi/bwv786-invention-15.mid"
        ] @=> string invPaths[];
        [80.0, 64.0, 80.0, 90.0, 105.0, 40.0, 90.0, 90.0, 94.0, 172.0, 85.0, 108.0, 100.0, 65.0, 105.0] @=> float invBpms[];
        ["4:4", "4:4", "3:8", "3:8", "4:4", "3:8", "4:4", "3:4", "3:4", "9:8", "4:4", "12:8", "4:4", "4:4", "4:4"] @=> string invTimeSigs[];
        [22, 27, 60, 52, 32, 62, 23, 34, 34, 32, 23, 21, 25, 20, 22] @=> int invBars[];
        [458, 634, 495, 443, 734, 547, 473, 598, 558, 439, 568, 685, 564, 592, 477] @=> int invNotes[];

        MidiFile @ invFiles[15];
        for (0 => int i; i < 15; i++) {
            "Inv" + Std.itoa(i + 1) => string tag;
            MidiFile.load(invPaths[i]) @=> invFiles[i];
            Assert.equalInt("test" + tag + "_loaded", invFiles[i].loaded, 1);
            Assert.equalInt("test" + tag + "_format", invFiles[i].format, 1);
            Assert.equalInt("test" + tag + "_tpq", invFiles[i].ticksPerQuarter, 384);
            Assert.equalFloat("test" + tag + "_bpm", invFiles[i].initialBpm, invBpms[i], 0.01);
            Assert.equalString("test" + tag + "_timeSig", invFiles[i].timeSignatureString(), invTimeSigs[i]);
            Assert.equalInt("test" + tag + "_totalBars", invFiles[i].totalBars(), invBars[i]);
            Assert.equalInt("test" + tag + "_totalNotes", invFiles[i].notes.cap(), invNotes[i]);
            Assert.arraysEqualInt("test" + tag + "_usedChannels", invFiles[i].usedChannels, [1, 2]);
        }

        // Build fragments for Invention No. 1 (4/4, 3 fragments) and No. 3 (3/8, 4 fragments)
        MockPatch invRh;
        MockPatch invLh;
        [invRh, invLh] @=> Patch @ invDevs[];

        MidiImporter inv1Imp(invFiles[0], invDevs);
        inv1Imp.setGate(0.92);
        inv1Imp.addSection("Exposition",               1,  6);
        inv1Imp.addSection("Development I: Dominant",  7, 14);
        inv1Imp.addSection("Development II & Coda",   15, 22);
        inv1Imp.build() @=> Fragment @ inv1Start;
        Assert.equalInt("testInv1_deviceCount", inv1Imp.devices().cap(), 2);
        Assert.equalInt("testInv1_reachableFrags", Fragment.collectReachable(inv1Start).cap(), 3);

        MidiImporter inv3Imp(invFiles[2], invDevs);
        inv3Imp.setGate(0.92);
        inv3Imp.addSection("Exposition",               1, 16);
        inv3Imp.addSection("Development I: Dominant", 17, 32);
        inv3Imp.addSection("Development II & Return", 33, 48);
        inv3Imp.addSection("Coda",                    49, 60);
        inv3Imp.build() @=> Fragment @ inv3Start;
        Assert.equalInt("testInv3_deviceCount", inv3Imp.devices().cap(), 2);
        Assert.equalInt("testInv3_reachableFrags", Fragment.collectReachable(inv3Start).cap(), 4);
        Assert.equalInt("testInv3_sec1_measures", inv3Imp.fragments()[0].parts[0].numberOfMeasures, 16);
        Assert.equalInt("testInv3_sec2_measures", inv3Imp.fragments()[1].parts[0].numberOfMeasures, 16);
        Assert.equalInt("testInv3_sec3_measures", inv3Imp.fragments()[2].parts[0].numberOfMeasures, 16);
        Assert.equalFloat("testInv3_sec1_beats", inv3Imp.fragments()[0].parts[0].totalBeats(song), 24.0, 0.001);

        // 12. Integration tests for Bach 15 Three-Part Inventions / Sinfonias (BWV 787-801)
        [
            "music/midi/bwv787-sinfonia-01.mid",
            "music/midi/bwv788-sinfonia-02.mid",
            "music/midi/bwv789-sinfonia-03.mid",
            "music/midi/bwv790-sinfonia-04.mid",
            "music/midi/bwv791-sinfonia-05.mid",
            "music/midi/bwv792-sinfonia-06.mid",
            "music/midi/bwv793-sinfonia-07.mid",
            "music/midi/bwv794-sinfonia-08.mid",
            "music/midi/bwv795-sinfonia-09.mid",
            "music/midi/bwv796-sinfonia-10.mid",
            "music/midi/bwv797-sinfonia-11.mid",
            "music/midi/bwv798-sinfonia-12.mid",
            "music/midi/bwv799-sinfonia-13.mid",
            "music/midi/bwv800-sinfonia-14.mid",
            "music/midi/bwv801-sinfonia-15.mid"
        ] @=> string sinfPaths[];
        [88.0, 144.0, 92.0, 88.0, 66.0, 180.0, 94.0, 98.0, 84.0, 100.0, 80.0, 96.0, 80.0, 96.0, 90.0] @=> float sinfBpms[];
        ["4:4", "12:8", "4:4", "4:4", "3:4", "9:8", "3:4", "4:4", "4:4", "3:4", "3:8", "4:4", "3:8", "4:4", "9:16"] @=> string sinfTimeSigs[];
        [22, 33, 26, 24, 39, 42, 45, 24, 36, 34, 73, 32, 65, 25, 39] @=> int sinfBars[];
        [574, 877, 668, 554, 657, 527, 725, 579, 655, 624, 532, 771, 652, 637, 693] @=> int sinfNotes[];

        MidiFile @ sinfFiles[15];
        for (0 => int i; i < 15; i++) {
            "Sinf" + Std.itoa(i + 1) => string tag;
            MidiFile.load(sinfPaths[i]) @=> sinfFiles[i];
            Assert.equalInt("test" + tag + "_loaded", sinfFiles[i].loaded, 1);
            Assert.equalInt("test" + tag + "_format", sinfFiles[i].format, 1);
            Assert.equalInt("test" + tag + "_tpq", sinfFiles[i].ticksPerQuarter, 240);
            Assert.equalFloat("test" + tag + "_bpm", sinfFiles[i].initialBpm, sinfBpms[i], 0.01);
            Assert.equalString("test" + tag + "_timeSig", sinfFiles[i].timeSignatureString(), sinfTimeSigs[i]);
            Assert.equalInt("test" + tag + "_totalBars", sinfFiles[i].totalBars(), sinfBars[i]);
            Assert.equalInt("test" + tag + "_totalNotes", sinfFiles[i].notes.cap(), sinfNotes[i]);
            Assert.arraysEqualInt("test" + tag + "_usedChannels", sinfFiles[i].usedChannels, [0, 1, 2]);
        }

        // Build fragments for Sinfonia No. 1 (4/4, 3 fragments, 3 devices) and No. 15 (9/16, 3 fragments, 3 devices)
        MockPatch sinfSop;
        MockPatch sinfAlt;
        MockPatch sinfBas;
        [sinfSop, sinfAlt, sinfBas] @=> Patch @ sinfDevs[];

        MidiImporter sinf1Imp(sinfFiles[0], sinfDevs);
        sinf1Imp.setGate(0.92);
        sinf1Imp.addSection("Exposition",                1,  6);
        sinf1Imp.addSection("Development: G & A Minor",  7, 15);
        sinf1Imp.addSection("Recapitulation & Coda",    16, 22);
        sinf1Imp.build() @=> Fragment @ sinf1Start;
        Assert.equalInt("testSinf1_deviceCount", sinf1Imp.devices().cap(), 3);
        Assert.equalInt("testSinf1_reachableFrags", Fragment.collectReachable(sinf1Start).cap(), 3);

        MidiImporter sinf15Imp(sinfFiles[14], sinfDevs);
        sinf15Imp.setGate(0.92);
        sinf15Imp.addSection("Exposition",                 1, 16);
        sinf15Imp.addSection("Development: D & F# Minor", 17, 32);
        sinf15Imp.addSection("Recapitulation & Coda",     33, 39);
        sinf15Imp.build() @=> Fragment @ sinf15Start;
        Assert.equalInt("testSinf15_deviceCount", sinf15Imp.devices().cap(), 3);
        Assert.equalInt("testSinf15_reachableFrags", Fragment.collectReachable(sinf15Start).cap(), 3);
        Assert.equalInt("testSinf15_sec1_measures", sinf15Imp.fragments()[0].parts[0].numberOfMeasures, 16);
        Assert.equalInt("testSinf15_sec2_measures", sinf15Imp.fragments()[1].parts[0].numberOfMeasures, 16);
        Assert.equalFloat("testSinf15_sec1_beats", sinf15Imp.fragments()[0].parts[0].totalBeats(song), 36.0, 0.001);

        // 13. Integration test with Bach Brandenburg Concerto No. 3 (BWV 1048)
        ["Violin", "Viola", "Cello", "Contrabass"] @=> string b3Presets[];
        for (0 => int i; i < b3Presets.cap(); i++) {
            Assert.isTrue("testBrandenburg3PresetExists_" + b3Presets[i], v3Col.getPreset(b3Presets[i]) != null);
        }

        MidiFile.load("music/midi/bwv1048-brandenburg-3.mid") @=> MidiFile @ b3;
        Assert.equalInt("testBrandenburg3_loaded", b3.loaded, 1);
        Assert.equalInt("testBrandenburg3_format", b3.format, 1);
        Assert.equalInt("testBrandenburg3_tpq", b3.ticksPerQuarter, 120);
        Assert.equalFloat("testBrandenburg3_bpm", b3.initialBpm, 105.0, 0.01);
        Assert.equalString("testBrandenburg3_timeSig", b3.timeSignatureString(), "4:4");
        Assert.equalInt("testBrandenburg3_totalBars", b3.totalBars(), 282);
        Assert.equalInt("testBrandenburg3_totalNotes", b3.notes.cap(), 25151);
        Assert.arraysEqualInt("testBrandenburg3_usedChannels", b3.usedChannels, [0, 1, 2, 3, 4, 5, 6, 7, 8, 10]);

        MockPatch b3Devs[10];
        Patch @ b3DevRefs[10];
        for (0 => int i; i < 10; i++) {
            b3Devs[i] @=> b3DevRefs[i];
        }
        MidiImporter b3Imp(b3, b3DevRefs);
        b3Imp.setGate(0.94);
        b3Imp.addSection("I. Allegro: Ritornello I",        1,  16);
        b3Imp.addSection("I. Allegro: Episode I & D Major",17,  47);
        b3Imp.addSection("I. Allegro: G Major & E Minor",  48,  78);
        b3Imp.addSection("I. Allegro: Development",        79,  97);
        b3Imp.addSection("I. Allegro: Pedal & Climax",     98, 126);
        b3Imp.addSection("I. Allegro: Final Ritornello",  127, 137);
        b3Imp.addSection("II. Adagio (Phrygian Cadence)", 138, 138);
        b3Imp.addSection("III. Allegro: Part A",          139, 156);
        b3Imp.addSection("III. Allegro: Part A (Repeat)", 157, 174);
        b3Imp.addSection("III. Allegro: Part B",          175, 228);
        b3Imp.addSection("III. Allegro: Part B (Repeat)", 229, 282);
        b3Imp.build() @=> Fragment @ b3Start;

        Assert.equalInt("testBrandenburg3_deviceCount", b3Imp.devices().cap(), 10);
        Assert.equalInt("testBrandenburg3_reachableFrags", Fragment.collectReachable(b3Start).cap(), 11);

        // 14. Integration tests for 9 additional Bach masterpieces
        [
            "Flute 2",
            "Oboe 2",
            "Solo Violin Vibrato 2",
            "Classic Organ Pipe Combi Funds 8",
            "Classic Organ Pipe 4",
            "Classic Organ Pipe Pos Nazard",
            "Classic Organ Tutti 1",
            "Classic Organ Tutti 2",
            "Classic Organ Pedal Flute 16"
        ] @=> string bachExtraPresets[];
        for (0 => int i; i < bachExtraPresets.cap(); i++) {
            Assert.isTrue("testBachExtraPresetExists_" + bachExtraPresets[i], v3Col.getPreset(bachExtraPresets[i]) != null);
        }

        [
            "music/midi/bwv1050-brandenburg-5-mvt1.mid",
            "music/midi/bwv582-passacaglia-and-fugue.mid",
            "music/midi/bwv1079-ricercar-a-6.mid",
            "music/midi/bwv1080-contrapunctus-1.mid",
            "music/midi/bwv849-wtc1-fugue-04.mid",
            "music/midi/bwv847-wtc1-fugue-02.mid",
            "music/midi/bwv1068-air-on-the-g-string.mid",
            "music/midi/bwv645-wachet-auf.mid",
            "music/midi/bwv988-goldberg-aria.mid"
        ] @=> string bePaths[];
        ["B5", "Pass", "Ric6", "AoF1", "Wtc4", "Wtc2", "Air", "Wach", "Gold"] @=> string beTags[];
        [48, 384, 384, 384, 240, 240, 192, 384, 384] @=> int beTpqs[];
        [86.000052, 72.000029, 120.0, 120.0, 143.999885, 65.869355, 35.000015, 60.0, 60.0] @=> float beBpms[];
        ["4:4", "3:4", "2:2", "2:2", "2:2", "4:4", "4:4", "4:4", "3:4"] @=> string beTimeSigs[];
        [228, 293, 206, 78, 116, 32, 37, 56, 32] @=> int beBars[];
        [11011, 11687, 2693, 898, 1316, 754, 1016, 865, 418] @=> int beNotes[];

        MidiFile @ beFiles[9];
        for (0 => int i; i < 9; i++) {
            MidiFile.load(bePaths[i]) @=> beFiles[i];
            Assert.equalInt("test" + beTags[i] + "_loaded", beFiles[i].loaded, 1);
            Assert.equalInt("test" + beTags[i] + "_format", beFiles[i].format, 1);
            Assert.equalInt("test" + beTags[i] + "_tpq", beFiles[i].ticksPerQuarter, beTpqs[i]);
            Assert.equalFloat("test" + beTags[i] + "_bpm", beFiles[i].initialBpm, beBpms[i], 0.01);
            Assert.equalString("test" + beTags[i] + "_timeSig", beFiles[i].timeSignatureString(), beTimeSigs[i]);
            Assert.equalInt("test" + beTags[i] + "_totalBars", beFiles[i].totalBars(), beBars[i]);
            Assert.equalInt("test" + beTags[i] + "_totalNotes", beFiles[i].notes.cap(), beNotes[i]);
        }
        Assert.arraysEqualInt("testB5_usedChannels", beFiles[0].usedChannels, [1, 2, 3, 4, 5, 6, 7, 8]);
        Assert.arraysEqualInt("testPass_usedChannels", beFiles[1].usedChannels, [0, 1, 2, 3, 4, 5, 6]);
        Assert.arraysEqualInt("testRic6_usedChannels", beFiles[2].usedChannels, [0, 1, 2, 3, 4, 5]);
        Assert.arraysEqualInt("testAoF1_usedChannels", beFiles[3].usedChannels, [0, 1, 2, 3]);
        Assert.arraysEqualInt("testWtc4_usedChannels", beFiles[4].usedChannels, [0, 1, 2, 3, 4]);
        Assert.arraysEqualInt("testWtc2_usedChannels", beFiles[5].usedChannels, [0, 1, 2]);
        Assert.arraysEqualInt("testAir_usedChannels", beFiles[6].usedChannels, [0, 1, 2, 3]);
        Assert.arraysEqualInt("testWach_usedChannels", beFiles[7].usedChannels, [0, 1, 2]);
        Assert.arraysEqualInt("testGold_usedChannels", beFiles[8].usedChannels, [0, 1]);

        // Build fragments for Passacaglia (3/4, 8 frags, 7 devices) and WTC I Fugue 4 (2/2, 3 frags, 5 devices)
        MockPatch passDevs[7];
        Patch @ passDevRefs[7];
        for (0 => int i; i < 7; i++) { passDevs[i] @=> passDevRefs[i]; }
        MidiImporter passImp(beFiles[1], passDevRefs);
        passImp.setGate(0.96);
        passImp.addSection("Theme & Variations 1-4",   1,  40);
        passImp.addSection("Variations 5-8",          41,  72);
        passImp.addSection("Variations 9-12",         73, 104);
        passImp.addSection("Variations 13-16",       105, 140);
        passImp.addSection("Variations 17-20",       141, 172);
        passImp.addSection("Fugue: Exposition",      173, 212);
        passImp.addSection("Fugue: Development",     213, 252);
        passImp.addSection("Fugue: Climax & Coda",   253, 293);
        passImp.build() @=> Fragment @ passStart;
        Assert.equalInt("testPass_deviceCount", passImp.devices().cap(), 7);
        Assert.equalInt("testPass_reachableFrags", Fragment.collectReachable(passStart).cap(), 8);

        MockPatch wtc4Devs[5];
        Patch @ wtc4DevRefs[5];
        for (0 => int i; i < 5; i++) { wtc4Devs[i] @=> wtc4DevRefs[i]; }
        MidiImporter wtc4Imp(beFiles[4], wtc4DevRefs);
        wtc4Imp.setGate(0.96);
        wtc4Imp.addSection("Exposition: Subject I",     1,  35);
        wtc4Imp.addSection("Triple Fugue: Subject II", 36,  52);
        wtc4Imp.addSection("Development & Coda",       53, 116);
        wtc4Imp.build() @=> Fragment @ wtc4Start;
        Assert.equalInt("testWtc4_deviceCount", wtc4Imp.devices().cap(), 5);
        Assert.equalInt("testWtc4_reachableFrags", Fragment.collectReachable(wtc4Start).cap(), 3);

        // 15. Integration tests for Christmas MIDI songs
        [
            "Choir Classic Aah 2",
            "E-Bass US 1",
            "E-Piano MK1 Classic - velocity splits 2",
            "Full Strings Orchestra 2 6",
            "Mute Guitar",
            "Tubular Bell",
            "BellPad 4",
            "DXBell",
            "Grand Piano Hamburg",
            "Timpani",
            "Brass Section Classic 4",
            "Classic Horn Ensemble",
            "Trumpet 2",
            "Tuba",
            "Bariton horn vibrato",
            "Trombone 2",
            "Tuba soft"
        ] @=> string xmasPresets[];
        for (0 => int i; i < xmasPresets.cap(); i++) {
            Assert.isTrue("testXmasPresetExists_" + xmasPresets[i], v3Col.getPreset(xmasPresets[i]) != null);
        }

        MidiFile.load("music/midi/deck-the-halls.mid") @=> MidiFile @ dth;
        Assert.equalInt("testDth_loaded", dth.loaded, 1);
        Assert.equalInt("testDth_format", dth.format, 1);
        Assert.equalInt("testDth_tpq", dth.ticksPerQuarter, 384);
        Assert.equalFloat("testDth_bpm", dth.initialBpm, 126.000126, 0.01);
        Assert.equalString("testDth_timeSig", dth.timeSignatureString(), "4:4");
        Assert.equalInt("testDth_totalBars", dth.totalBars(), 91);
        Assert.equalInt("testDth_totalNotes", dth.notes.cap(), 4316);
        Assert.arraysEqualInt("testDth_usedChannels", dth.usedChannels, [0, 1, 2, 3, 5, 7, 9]);

        MockPatch dthDevs[7];
        Patch @ dthDevRefs[7];
        for (0 => int i; i < 7; i++) { dthDevs[i] @=> dthDevRefs[i]; }
        MidiImporter dthImp(dth, dthDevRefs);
        dthImp.setGate(0.95);
        dthImp.addSection("Intro & Verse I (D Major)",        2, 20);
        dthImp.addSection("Verse II: Full Band (D Major)",   21, 38);
        dthImp.addSection("Verse III: Full Band (D Major)",  39, 56);
        dthImp.addSection("Verse IV: Key Change (Eb Major)", 57, 75);
        dthImp.addSection("Finale & Coda (Eb Major)",        76, 87);
        dthImp.build() @=> Fragment @ dthStart;
        Assert.equalInt("testDth_deviceCount", dthImp.devices().cap(), 7);
        Assert.equalInt("testDth_reachableFrags", Fragment.collectReachable(dthStart).cap(), 5);

        MidiFile.load("music/midi/joy-to-the-world.mid") @=> MidiFile @ jttw;
        Assert.equalInt("testJttw_loaded", jttw.loaded, 1);
        Assert.equalInt("testJttw_format", jttw.format, 1);
        Assert.equalInt("testJttw_tpq", jttw.ticksPerQuarter, 240);
        Assert.equalFloat("testJttw_bpm", jttw.initialBpm, 160.0, 0.01);
        Assert.equalString("testJttw_timeSig", jttw.timeSignatureString(), "4:4");
        Assert.equalInt("testJttw_totalBars", jttw.totalBars(), 134);
        Assert.equalInt("testJttw_totalNotes", jttw.notes.cap(), 10453);
        Assert.arraysEqualInt("testJttw_usedChannels", jttw.usedChannels, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]);

        MockPatch jttwDevs[11];
        Patch @ jttwDevRefs[11];
        for (0 => int i; i < 11; i++) { jttwDevs[i] @=> jttwDevRefs[i]; }
        MidiImporter jttwImp(jttw, jttwDevRefs);
        jttwImp.setGate(0.95);
        jttwImp.addSection("Intro: Harpsichord & Bells",                 1,   8);
        jttwImp.addSection("Theme I: Brass Fanfare (F Major)",           9,  24);
        jttwImp.addSection("Interlude I: Strings & Choir (Ab Major)",   25,  40);
        jttwImp.addSection("Theme II: Full Baroque Ensemble",           41,  59);
        jttwImp.addSection("Bridge: Synth Lead & Counterpoint",         60,  78);
        jttwImp.addSection("Theme III: Brass Reprise (F Major)",        79,  94);
        jttwImp.addSection("Interlude II: Strings & Choir (Ab Major)",  95, 110);
        jttwImp.addSection("Grand Finale & Coda",                      111, 133);
        jttwImp.build() @=> Fragment @ jttwStart;
        Assert.equalInt("testJttw_deviceCount", jttwImp.devices().cap(), 11);
        Assert.equalInt("testJttw_reachableFrags", Fragment.collectReachable(jttwStart).cap(), 8);

        MidiFile.load("music/midi/jingle-bells.mid") @=> MidiFile @ jb;
        Assert.equalInt("testJb_loaded", jb.loaded, 1);
        Assert.equalInt("testJb_format", jb.format, 1);
        Assert.equalInt("testJb_tpq", jb.ticksPerQuarter, 384);
        Assert.equalFloat("testJb_bpm", jb.initialBpm, 110.000917, 0.01);
        Assert.equalString("testJb_timeSig", jb.timeSignatureString(), "4:4");
        Assert.equalInt("testJb_totalBars", jb.totalBars(), 61);
        Assert.equalInt("testJb_totalNotes", jb.notes.cap(), 4348);
        Assert.arraysEqualInt("testJb_usedChannels", jb.usedChannels, [0, 1, 2, 3, 4, 5, 6, 9]);

        MockPatch jbDevs[8];
        Patch @ jbDevRefs[8];
        for (0 => int i; i < 8; i++) { jbDevs[i] @=> jbDevRefs[i]; }
        MidiImporter jbImp(jb, jbDevRefs);
        jbImp.setGate(0.95);
        jbImp.addSection("Intro",                              1,  3);
        jbImp.addSection("Chorus I: French Horns",             4, 11);
        jbImp.addSection("Chorus II: Full Brass",             12, 19);
        jbImp.addSection("Verse I: Dashing Through the Snow", 20, 27);
        jbImp.addSection("Verse II: Full Band",               28, 35);
        jbImp.addSection("Chorus III: Full Brass",            36, 43);
        jbImp.addSection("Verse III & Modulating Turnaround", 44, 53);
        jbImp.addSection("Final Chorus & Finale",             54, 61);
        jbImp.build() @=> Fragment @ jbStart;
        Assert.equalInt("testJb_deviceCount", jbImp.devices().cap(), 8);
        Assert.equalInt("testJb_reachableFrags", Fragment.collectReachable(jbStart).cap(), 8);

        // 12. Integration test with Frank Zappa "Watermelon in Easter Hay" MIDI file (9/4)
        MidiFile.load("music/midi/watermelon-in-easter-hay.mid") @=> MidiFile @ wieh;
        Assert.equalInt("testWieh_loaded", wieh.loaded, 1);
        Assert.equalInt("testWieh_format", wieh.format, 1);
        Assert.equalInt("testWieh_tpq", wieh.ticksPerQuarter, 480);
        Assert.equalFloat("testWieh_bpm", wieh.initialBpm, 52.0, 0.01);
        Assert.equalString("testWieh_timeSig", wieh.timeSignatureString(), "9:4");
        Assert.equalInt("testWieh_ticksPerBar", wieh.ticksPerBar(), 4320);
        Assert.equalInt("testWieh_totalBars", wieh.totalBars(), 28);
        Assert.arraysEqualInt("testWieh_usedChannels", wieh.usedChannels, [0, 2, 4, 6, 9, 10, 12, 14]);
        Assert.equalInt("testWieh_totalNotes", wieh.notes.cap(), 2565);
        Assert.equalInt("testWieh_totalPitchBends", wieh.pitchBends.cap(), 396);
        wieh.getPitchBendsForChannelInRange(0, 0, 28 * 4320) @=> MidiPitchBendEvent @ wiehCh0Bends[];
        wieh.getPitchBendsForChannelInRange(2, 0, 28 * 4320) @=> MidiPitchBendEvent @ wiehCh2Bends[];
        Assert.equalInt("testWieh_ch0BendCount", wiehCh0Bends.cap(), 306);
        Assert.equalInt("testWieh_ch2BendCount", wiehCh2Bends.cap(), 90);
        // Bar 5 (ticks 17280..21600) has the opening C#5 -> D#5 bend reaching 16383 and returning to 8192
        wieh.getPitchBendsForChannelInRange(0, 4 * 4320, 5 * 4320) @=> MidiPitchBendEvent @ bar5Bends[];
        Assert.isTrue("testWieh_bar5HasBends", bar5Bends.cap() >= 3);
        0 => int bar5SawMax;
        for (0 => int bi; bi < bar5Bends.cap(); bi++) {
            if (bar5Bends[bi].value == 16383) 1 => bar5SawMax;
        }
        Assert.equalInt("testWieh_bar5ReachesMaxBend", bar5SawMax, 1);
        Assert.equalInt("testWieh_bar5EndsCentered", bar5Bends[bar5Bends.cap() - 1].value, 8192);

        // Synthetic SMF pitch-bend parsing, queries, interleaved playback order, and reset on sendAllNotesOff
        int pbSmf[0];
        SmfBuilder.pushHeader(pbSmf, 0, 1, 480, 0);
        int pbTrk[0];
        // Tick 0: PB ch 0 = 0 (lsb=0, msb=0)
        pbTrk << 0x00 << 0xE0 << 0x00 << 0x00;
        // Tick 0: Note On C4 vel 90
        pbTrk << 0x00 << 0x90 << 60 << 90;
        // Tick 240 (0x81 0x70): PB ch 0 = 16383 (lsb=127, msb=127)
        pbTrk << 0x81 << 0x70 << 0xE0 << 0x7F << 0x7F;
        // Tick 480 (delta 240): Note Off C4
        pbTrk << 0x81 << 0x70 << 0x80 << 60 << 0;
        // Tick 480: PB ch 0 = 8192 (lsb=0, msb=64)
        pbTrk << 0x00 << 0xE0 << 0x00 << 0x40;
        // Tick 960 (delta 480 = 0x83 0x60): PB ch 0 = 12288 (lsb=0, msb=96)
        pbTrk << 0x83 << 0x60 << 0xE0 << 0x00 << 0x60;
        // Tick 1920 (delta 960 = 0x87 0x40): EOT
        pbTrk << 0x87 << 0x40 << 0xFF << 0x2F << 0x00;
        SmfBuilder.pushChunk(pbSmf, "MTrk", pbTrk);

        MidiFile.parseBytes(pbSmf) @=> MidiFile @ pbMf;
        Assert.equalInt("testPB_parsedCount", pbMf.pitchBends.cap(), 4);
        Assert.equalInt("testPB_ev0_val", pbMf.pitchBends[0].value, 0);
        Assert.equalInt("testPB_ev1_tick", pbMf.pitchBends[1].tick, 240);
        Assert.equalInt("testPB_ev1_val", pbMf.pitchBends[1].value, 16383);
        Assert.equalInt("testPB_ev2_val", pbMf.pitchBends[2].value, 8192);
        Assert.equalInt("testPB_ev3_val", pbMf.pitchBends[3].value, 12288);
        Assert.equalInt("testPB_atTick_0", pbMf.getPitchBendAtTick(0, 0), 0);
        Assert.equalInt("testPB_atTick_300", pbMf.getPitchBendAtTick(0, 300), 16383);
        Assert.equalInt("testPB_atTick_otherCh", pbMf.getPitchBendAtTick(1, 300), 8192);
        Assert.equalInt("testPB_rangeCount", pbMf.getPitchBendsForChannelInRange(0, 0, 500).cap(), 3);

        TimingMidiSong pbSong;
        120.0 => pbSong.setBPM; // beat = 500ms
        RecordingMidiPatch pbRec;
        pbSong @=> pbRec.songRef;
        MidiPart pbPart(pbRec, pbMf.notes, 480, 0, 1920, 0);
        pbPart.setPitchBendEvents(pbMf.getPitchBendsForChannelInRange(0, 0, 1920), 8192);
        0::ms => pbSong.elapsed;
        pbRec.reset();
        pbPart.play(pbSong);
        // Same-tick bend at tick 0 must fire strictly before noteOn C4
        Assert.isTrue("testPB_sameTickOrder_bendBeforeNote", pbRec.eventOrder.cap() >= 3 && pbRec.eventOrder[1] == "B:0" && pbRec.eventOrder[2] == "N:60");
        Assert.arraysEqualInt("testPB_playedVals", pbRec.playedBendVals, [8192, 0, 16383, 8192, 12288]);
        Assert.arraysEqualFloat("testPB_playedTimesMs", pbRec.playedBendAtMs, [0.0, 0.0, 250.0, 500.0, 1000.0], 0.01);
        Assert.equalInt("testPB_beforeAllNotesOff", pbRec.pitchBendValue, 12288);
        pbRec.sendAllNotesOff();
        Assert.equalInt("testPB_afterAllNotesOff_reset", pbRec.pitchBendValue, 8192);
        Assert.equalInt("testPB_afterAllNotesOff_last", pbRec.lastPitchBend, 8192);

        [
            "E-Guitar Distortion",
            "Overdrive Guitar 2",
            "Atmosguitar",
            "Sitar",
            "Tubular Bell",
            "Glockenspiel",
            "EBass Fretless"
        ] @=> string wiehPresets[];
        for (0 => int i; i < wiehPresets.cap(); i++) {
            Assert.isTrue("testWiehPresetExists_" + wiehPresets[i], v3Col.getPreset(wiehPresets[i]) != null);
        }

        MockPatch wiehDevs[8];
        Patch @ wiehDevRefs[8];
        for (0 => int i; i < 8; i++) { wiehDevs[i] @=> wiehDevRefs[i]; }
        MidiImporter wiehImp(wieh, wiehDevRefs);
        wiehImp.addSection("Intro Vamp",              1,  4);
        wiehImp.addSection("Theme A",                 5,  8);
        wiehImp.addSection("Theme A (Repeat)",        9, 12);
        wiehImp.addSection("Bridge: Sitar & Bells",  13, 16);
        wiehImp.addSection("Climax A: Full Ensemble",17, 20);
        wiehImp.addSection("Climax B: Reprise",      21, 24);
        wiehImp.addSection("Outro Vamp",             25, 28);
        wiehImp.build() @=> Fragment @ wiehStart;
        Assert.equalInt("testWieh_deviceCount", wiehImp.devices().cap(), 8);
        Assert.equalInt("testWieh_reachableFrags", Fragment.collectReachable(wiehStart).cap(), 7);

        // Verify shared-patch deduplication in ensureDevices()
        MockPatch sharedGtr;
        MockPatch sharedOther[6];
        [sharedGtr, sharedGtr, sharedOther[0], sharedOther[1], sharedOther[2], sharedOther[3], sharedOther[4], sharedOther[5]] @=> Patch @ dedupRefs[];
        MidiImporter dedupImp(wieh, dedupRefs);
        Assert.equalInt("testImporter_dedupSharedPatch", dedupImp.devices().cap(), 7);

        // Verify exact 9/4 bar timing (non-multiple-of-4 bar counts, no 4/4 silence padding)
        TimingMidiSong w94Song;
        w94Song.setBPM(60.0); // 1 beat = 1000ms
        w94Song.setTimeSignature("9:4");
        Assert.equalFloat("test94_beatsPerBar", w94Song.beatsPerBar(), 9.0, 0.001);

        MockPatch w94Devs[8];
        Patch @ w94DevRefs[8];
        for (0 => int i; i < 8; i++) { w94Devs[i] @=> w94DevRefs[i]; }
        MidiImporter w94Imp(wieh, w94DevRefs);
        w94Imp.addSection("OneBar94", 1, 1);
        w94Imp.addSection("TwoBars94", 1, 2);
        w94Imp.addSection("SilentBar94", 30, 30);
        w94Imp.build();

        w94Imp.fragments()[0].parts[0] @=> Part @ oneBarPart;
        Assert.equalInt("test94_oneBar_measures", oneBarPart.numberOfMeasures, 1);
        Assert.equalFloat("test94_oneBar_totalBeats", oneBarPart.totalBeats(w94Song), 9.0, 0.001);
        Assert.equalFloat("test94_oneBar_totalDurMs", oneBarPart.totalDuration(w94Song) / 1::ms, 9000.0, 0.01);
        0::ms => w94Song.elapsed;
        oneBarPart.play(w94Song);
        Assert.equalFloat("test94_oneBar_elapsedMs", w94Song.elapsed / 1::ms, 9000.0, 0.01);

        w94Imp.fragments()[1].parts[0] @=> Part @ twoBarPart;
        Assert.equalInt("test94_twoBar_measures", twoBarPart.numberOfMeasures, 2);
        Assert.equalFloat("test94_twoBar_totalBeats", twoBarPart.totalBeats(w94Song), 18.0, 0.001);
        Assert.equalFloat("test94_twoBar_totalDurMs", twoBarPart.totalDuration(w94Song) / 1::ms, 18000.0, 0.01);
        0::ms => w94Song.elapsed;
        twoBarPart.play(w94Song);
        Assert.equalFloat("test94_twoBar_elapsedMs", w94Song.elapsed / 1::ms, 18000.0, 0.01);

        w94Imp.fragments()[2].parts[0] @=> Part @ silentBarPart;
        Assert.equalInt("test94_silentBar_measures", silentBarPart.numberOfMeasures, 1);
        Assert.equalFloat("test94_silentBar_totalBeats", silentBarPart.totalBeats(w94Song), 9.0, 0.001);
        Assert.equalFloat("test94_silentBar_totalDurMs", silentBarPart.totalDuration(w94Song) / 1::ms, 9000.0, 0.01);
        0::ms => w94Song.elapsed;
        silentBarPart.play(w94Song);
        Assert.equalFloat("test94_silentBar_elapsedMs", w94Song.elapsed / 1::ms, 9000.0, 0.01);

        recPatch.stopNoteOffScheduler();
        greatRec.stopNoteOffScheduler();
        mDev0.stopNoteOffScheduler();
        mDev1.stopNoteOffScheduler();
        mDev2.stopNoteOffScheduler();
        posMock.stopNoteOffScheduler();
        pedMock.stopNoteOffScheduler();
        invRh.stopNoteOffScheduler();
        invLh.stopNoteOffScheduler();
        sinfSop.stopNoteOffScheduler();
        sinfAlt.stopNoteOffScheduler();
        sinfBas.stopNoteOffScheduler();
        for (0 => int i; i < 10; i++) {
            b3Devs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 7; i++) {
            passDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 5; i++) {
            wtc4Devs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 8; i++) {
            pDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 9; i++) {
            nsDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 3; i++) {
            wDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 4; i++) {
            bpDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 7; i++) {
            dthDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 11; i++) {
            jttwDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 8; i++) {
            jbDevs[i].stopNoteOffScheduler();
        }
        for (0 => int i; i < 8; i++) {
            wiehDevs[i].stopNoteOffScheduler();
            w94Devs[i].stopNoteOffScheduler();
        }
        sharedGtr.stopNoteOffScheduler();
        for (0 => int i; i < 6; i++) {
            sharedOther[i].stopNoteOffScheduler();
        }
        pbRec.stopNoteOffScheduler();
    }
}
