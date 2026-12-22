@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class TempoMapTestSong extends MockSong
{
    fun TempoMapTestSong()
    {
        MockSong();
        0 => SongContext.isPaused;
        0 => restartRequested;
        0 => forever;
        1 => allMode;
        120.0 => authoredBaseBpm;
        1.0 => userTempoScale;
        clock.setSlewMs(0.0);
        clock.setImmediateBpm(120.0);
        1 => clock.beatSchedulingEnabled;
        clock.resume();
    }

    fun void setBPM(float b)
    {
        MusicalClock.clampBpm(b) => float clamped;
        clamped => BPM;
        60::second / clamped => beat;
        (authoredBaseBpm > 0.0 ? MusicalClock.clampScale(clamped / authoredBaseBpm) : 1.0) => userTempoScale;
        if (clock != null) {
            clock.setUserTempoScale(userTempoScale, clamped);
        }
    }

    fun void setTempoScale(float scale)
    {
        MusicalClock.clampScale(scale) => float sc;
        (authoredBaseBpm > 0.0 ? authoredBaseBpm : 120.0) * sc => float targetBase;
        setBPM(targetBase);
    }

    fun void applyFragmentTempo(Fragment @ frag, int isFinalRepeat)
    {
        if (clock == null) return;
        (authoredBaseBpm > 0.0 ? authoredBaseBpm : BPM) => float songBase;
        currentSongBeat() => float fragBaseBeat;
        null @=> TempoMap @ activeMap;
        songBase => float staticBpm;
        1.0 => float fScale;
        if (frag != null) {
            if (frag.tempoScale > 0.0) {
                frag.tempoScale => fScale;
            }
            if (frag.tempoMap != null && !frag.tempoMap.isEmpty()) {
                if (frag.tempoMap.scope == TempoScope.FINAL_PASS_ONLY() && !isFinalRepeat) {
                    frag.tempoMap.bpmAt(0.0, songBase) => staticBpm;
                } else {
                    frag.tempoMap @=> activeMap;
                }
            }
        }
        clock.setFragmentTempo(activeMap, fragBaseBeat, staticBpm, fScale);
    }

    fun int hasDynamicTempo()
    {
        if (startFragment == null) return 0;
        Fragment.collectReachable(startFragment) @=> Fragment @ reachable[];
        for (0 => int i; i < reachable.cap(); i++) {
            if (reachable[i] != null && reachable[i].hasTempoOverride()) {
                return 1;
            }
        }
        return 0;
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

class TempoProbeGridPart extends GridPart
{
    fun TempoProbeGridPart(Patch p, int npm, int numBars)
    {
        initGrid(p, npm, numBars, 1);
    }

    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain)
    {
        if (patch != null) {
            playNote(60 + step, 90, stepDur * 0.5, remain);
        }
    }
}

class TempoLogPatch extends Patch
{
    fun TempoLogPatch()
    {
        GuiLink.setEnabled(false);
        Patch();
        "" => deviceName;
    }
}

class MockMidiClockOut extends MidiClockOut
{
    int sentBytes[0];

    fun MockMidiClockOut()
    {
        MidiClockOut();
        open("");
    }

    fun void sendRealtimeByte(int statusByte)
    {
        sentBytes << statusByte;
    }

    fun int countByte(int target)
    {
        0 => int c;
        for (0 => int i; i < sentBytes.cap(); i++) {
            if (sentBytes[i] == target) c++;
        }
        return c;
    }
}

class MiniSmfBuilder
{
    fun static void pushU16(int buf[], int val)
    {
        buf << ((val >> 8) & 0xFF);
        buf << (val & 0xFF);
    }

    fun static void pushU32(int buf[], int val)
    {
        buf << ((val >> 24) & 0xFF);
        buf << ((val >> 16) & 0xFF);
        buf << ((val >> 8) & 0xFF);
        buf << (val & 0xFF);
    }

    fun static void pushVlq(int buf[], int val)
    {
        int bytes[0];
        bytes << (val & 0x7F);
        val >> 7 => val;
        while (val > 0) {
            bytes << ((val & 0x7F) | 0x80);
            val >> 7 => val;
        }
        for (bytes.cap() - 1 => int i; i >= 0; i--) {
            buf << bytes[i];
        }
    }

    fun static void pushAscii(int buf[], string s)
    {
        for (0 => int i; i < s.length(); i++) {
            buf << (s.charAt(i) & 0xFF);
        }
    }

    fun static void pushChunk(int buf[], string id, int payload[])
    {
        pushAscii(buf, id);
        pushU32(buf, payload.cap());
        for (0 => int i; i < payload.cap(); i++) {
            buf << (payload[i] & 0xFF);
        }
    }

    fun static void pushTempo(int trk[], int delta, float bpm)
    {
        Math.round(60000000.0 / bpm) $ int => int us;
        pushVlq(trk, delta);
        trk << 0xFF;
        trk << 0x51;
        trk << 0x03;
        trk << ((us >> 16) & 0xFF);
        trk << ((us >> 8) & 0xFF);
        trk << (us & 0xFF);
    }

    fun static void pushNoteOn(int trk[], int delta, int ch, int note, int vel)
    {
        pushVlq(trk, delta);
        trk << (0x90 | ch);
        trk << note;
        trk << vel;
    }

    fun static void pushNoteOff(int trk[], int delta, int ch, int note)
    {
        pushVlq(trk, delta);
        trk << (0x80 | ch);
        trk << note;
        trk << 0;
    }

    fun static void pushEot(int trk[], int delta)
    {
        pushVlq(trk, delta);
        trk << 0xFF;
        trk << 0x2F;
        trk << 0x00;
    }
}

public class TempoMapTests
{
    fun static void runPartAndStamp(Part @ p, SongContext @ song, time out[], int idx, int done[])
    {
        p.play(song);
        now => out[idx];
        1 => done[idx];
    }

    fun static void run()
    {
        <<< "--- TempoMap & Dynamic Tempo Tests ---" >>>;

        // 1. TempoSegment curves, sorting, inheritance, and bar helpers
        Assert.equalFloat("curve_step", TempoSegment.evalCurve(60.0, 120.0, 0.5, TempoCurve.STEP()), 120.0, 0.001);
        Assert.equalFloat("curve_linear_mid", TempoSegment.evalCurve(60.0, 120.0, 0.5, TempoCurve.LINEAR()), 90.0, 0.001);
        Assert.equalFloat("curve_exp_mid", TempoSegment.evalCurve(60.0, 240.0, 0.5, TempoCurve.EXPONENTIAL()), 120.0, 0.001);
        Assert.equalFloat("curve_easeIn_mid", TempoSegment.evalCurve(100.0, 60.0, 0.5, TempoCurve.EASE_IN()), 90.0, 0.001);
        Assert.equalFloat("curve_easeOut_mid", TempoSegment.evalCurve(100.0, 60.0, 0.5, TempoCurve.EASE_OUT()), 70.0, 0.001);
        Assert.equalFloat("curve_easeInOut_mid", TempoSegment.evalCurve(100.0, 60.0, 0.5, TempoCurve.EASE_IN_OUT()), 80.0, 0.001);

        TempoMap tm;
        // Intentionally insert out of order
        tm.atBar(3, 80.0);
        tm.atBar(1, 120.0);
        Assert.equalFloat("tm_bar1", tm.bpmAt(0.0, 99.0), 120.0, 0.001);
        Assert.equalFloat("tm_bar2", tm.bpmAt(4.0, 99.0), 120.0, 0.001);
        Assert.equalFloat("tm_bar3", tm.bpmAt(8.0, 99.0), 80.0, 0.001);
        Assert.isTrue("tm_isDynamic", tm.isDynamic());

        // Inheritance when startBpm <= 0
        TempoMap tmRamp;
        tmRamp.ritardando(2, 2, 60.0, TempoCurve.LINEAR()); // bar 2 (beat 4) to bar 4 (beat 12)
        Assert.equalFloat("tmRamp_beforeStart", tmRamp.bpmAt(2.0, 120.0), 120.0, 0.001);
        Assert.equalFloat("tmRamp_mid", tmRamp.bpmAt(8.0, 120.0), 90.0, 0.001);
        Assert.equalFloat("tmRamp_afterEnd", tmRamp.bpmAt(16.0, 120.0), 60.0, 0.001);

        // 2. Scoped per-fragment tempo & FINAL_PASS_ONLY
        TempoMapTestSong scopeSong;
        Part @ emptyParts[0];
        new Fragment("A", 1, emptyParts) @=> Fragment @ fragA;
        new Fragment("B", 1, emptyParts) @=> Fragment @ fragB;
        new Fragment("C", 1, emptyParts) @=> Fragment @ fragC;
        fragA.setTempo(100.0);
        fragB.setTempo(150.0);
        // fragC intentionally has no tempo override -> restores authoredBaseBpm (120.0)
        fragA.linkTo(fragB);
        fragB.linkTo(fragC);
        fragA @=> scopeSong.startFragment;

        scopeSong.applyFragmentTempo(fragA, 1);
        Assert.equalFloat("scoped_fragA", scopeSong.currentEffectiveBpm(), 100.0, 0.001);
        scopeSong.applyFragmentTempo(fragB, 1);
        Assert.equalFloat("scoped_fragB", scopeSong.currentEffectiveBpm(), 150.0, 0.001);
        scopeSong.applyFragmentTempo(fragC, 1);
        Assert.equalFloat("scoped_fragC_restoresBase", scopeSong.currentEffectiveBpm(), 120.0, 0.001);
        Assert.isTrue("scoped_hasDynamicTempo", scopeSong.hasDynamicTempo());

        // FINAL_PASS_ONLY: non-final pass stays flat at start BPM; final pass ramps
        new Fragment("Outro", 2, emptyParts) @=> Fragment @ outro;
        TempoMap outroMap;
        outroMap.atBar(1, 120.0);
        outroMap.ritardando(1, 1, 60.0, TempoCurve.LINEAR());
        outroMap.setScope(TempoScope.FINAL_PASS_ONLY());
        outro.setTempoMap(outroMap);

        scopeSong.applyFragmentTempo(outro, 0);
        scopeSong.clock.songBeat + 2.0 => scopeSong.clock.songBeat;
        scopeSong.clock.evaluateScoreBpm();
        scopeSong.clock.syncEffectiveBpm();
        Assert.equalFloat("scope_nonFinalFlat", scopeSong.currentEffectiveBpm(), 120.0, 0.001);

        scopeSong.clock.resetBeat();
        scopeSong.applyFragmentTempo(outro, 1);
        scopeSong.clock.songBeat + 2.0 => scopeSong.clock.songBeat;
        scopeSong.clock.evaluateScoreBpm();
        scopeSong.clock.syncEffectiveBpm();
        Assert.equalFloat("scope_finalRamps", scopeSong.currentEffectiveBpm(), 90.0, 0.001);

        // 3. userTempoScale multiplication + slew + StateBroadcaster JSON
        TempoMapTestSong scaleSong;
        TempoMap stepMap;
        stepMap.atBeat(0.0, 100.0);
        stepMap.atBeat(2.0, 50.0);
        new Fragment("Scaled", 1, emptyParts) @=> Fragment @ scaledFrag;
        scaledFrag.setTempoMap(stepMap);
        scaledFrag @=> scaleSong.startFragment;
        scaleSong.applyFragmentTempo(scaledFrag, 1);

        scaleSong.setTempoScale(1.2);
        Assert.equalFloat("scale_refBpm", scaleSong.BPM, 144.0, 0.001); // 120 * 1.2
        Assert.equalFloat("scale_beat0_eff", scaleSong.currentEffectiveBpm(), 120.0, 0.001); // 100 * 1.2
        scaleSong.clock.songBeat + 2.0 => scaleSong.clock.songBeat;
        scaleSong.clock.evaluateScoreBpm();
        scaleSong.clock.syncEffectiveBpm();
        Assert.equalFloat("scale_beat2_eff", scaleSong.currentEffectiveBpm(), 60.0, 0.001); // 50 * 1.2

        // StateBroadcaster JSON fields
        scaleSong.stateBroadcaster.buildStateJson(scaleSong) => string json;
        Assert.isTrue("json_authoredBpm", json.find("\"authoredBpm\":120") >= 0);
        Assert.isTrue("json_effectiveBpm", json.find("\"effectiveBpm\":60") >= 0);
        Assert.isTrue("json_tempoScale", json.find("\"tempoScale\":1.2") >= 0);
        Assert.isTrue("json_hasTempoMap", json.find("\"hasTempoMap\":1") >= 0);

        // User scale slews smoothly while authored TempoMap step is immediate
        MusicalClock slewClock;
        slewClock.setSlewMs(40.0);
        slewClock.setImmediateBpm(100.0);
        1 => slewClock.running;
        0 => slewClock.paused;
        TempoMap stepOnly;
        stepOnly.atBeat(0.0, 100.0);
        stepOnly.atBeat(0.5, 50.0);
        slewClock.setFragmentTempo(stepOnly, 0.0, 100.0, 1.0);
        slewClock.setUserTempoScale(1.5, 150.0);
        Assert.equalFloat("slewMap_userScaleNoJump", slewClock.smoothedUserScale, 1.0, 0.001);
        slewClock.songBeat + 0.5 => slewClock.songBeat;
        slewClock.evaluateScoreBpm();
        slewClock.syncEffectiveBpm();
        // Score BPM stepped immediately to 50.0 while user scale stayed near 1.0
        Assert.equalFloat("slewMap_scoreStepImmediate", slewClock.scoreBpm, 50.0, 0.001);
        Assert.equalFloat("slewMap_effFollowsStep", slewClock.bpm, 50.0, 0.001);
        0 => slewClock.running;

        // 4. Live continuous ritardando (120 -> 60 BPM LINEAR over 4 beats)
        // Integral of 60 / (120 - 15*b) db from 0..4 = 4 * ln(2) ~= 2.7726 seconds
        TempoMapTestSong ritSong;
        TempoLogPatch ritGridPatch;
        TempoLogPatch ritMidiPatch;
        ritGridPatch.attachClock(ritSong.clock);
        ritMidiPatch.attachClock(ritSong.clock);

        TempoMap liveRit;
        liveRit.atBeat(0.0, 120.0);
        liveRit.ritardando(1, 1, 60.0, TempoCurve.LINEAR());
        TempoProbeGridPart gPart(ritGridPatch, 4, 1);
        MidiNoteEvent @ mEvs[2];
        new MidiNoteEvent(0, 480, 0, 0, 72, 90) @=> mEvs[0];
        new MidiNoteEvent(960, 480, 0, 0, 76, 90) @=> mEvs[1];
        MidiPart mPart(ritMidiPatch, mEvs, 480, 0, 1920, 0);
        new Fragment("Rit", 1, [gPart, mPart]) @=> Fragment @ ritFrag;
        ritFrag.setTempoMap(liveRit);

        time finishes[2];
        int dones[2];
        0 => dones[0]; 0 => dones[1];
        ritSong.applyFragmentTempo(ritFrag, 1);
        now => time ritStart;
        ritSong.clock.start();
        spork ~ runPartAndStamp(gPart, ritSong, finishes, 0, dones);
        spork ~ runPartAndStamp(mPart, ritSong, finishes, 1, dones);
        ritSong.waitUntilBeat(4.0);

        0 => int guard;
        while ((!dones[0] || !dones[1]) && guard < 20) {
            1::ms => now;
            guard++;
        }
        ritSong.waitUntilBeat(4.05);
        ritSong.clock.stop();

        Assert.isTrue("liveRit_bothFinished", dones[0] && dones[1]);
        Math.fabs((finishes[0] - finishes[1]) / 1::ms) => float spreadMs;
        Assert.isTrue("liveRit_spreadWithin4ms", spreadMs <= 4.0);
        (finishes[0] - ritStart) / 1::ms => float ritElapsedMs;
        Assert.equalFloat("liveRit_integralMs", ritElapsedMs, 2772.6, 35.0);
        0 => int ritStuck;
        for (0 => int n; n < 128; n++) {
            ritStuck + ritGridPatch.activeNotes[n] + ritMidiPatch.activeNotes[n] => ritStuck;
        }
        Assert.equalInt("liveRit_noStuckNotes", ritStuck, 0);
        ritGridPatch.detachClock();
        ritMidiPatch.detachClock();

        // 5. Synthetic SMF tempo normalization (out-of-order, same-tick dup, consecutive dup)
        int smf[0];
        int hdr[0];
        MiniSmfBuilder.pushU16(hdr, 1);
        MiniSmfBuilder.pushU16(hdr, 2);
        MiniSmfBuilder.pushU16(hdr, 480);
        MiniSmfBuilder.pushChunk(smf, "MThd", hdr);

        // Track 0: tempo at tick 0 = 100, tick 0 = 120 (overwrite), tick 480 = 120 (dup), tick 1920 = 90
        int t0[0];
        MiniSmfBuilder.pushTempo(t0, 0, 100.0);
        MiniSmfBuilder.pushTempo(t0, 0, 120.0);
        MiniSmfBuilder.pushTempo(t0, 480, 120.0);
        MiniSmfBuilder.pushTempo(t0, 1440, 90.0);
        MiniSmfBuilder.pushEot(t0, 0);
        MiniSmfBuilder.pushChunk(smf, "MTrk", t0);

        // Track 1: notes spanning 2 bars (0..3840) + earlier tempo at tick 960 = 150
        int t1[0];
        MiniSmfBuilder.pushNoteOn(t1, 0, 0, 60, 100);
        MiniSmfBuilder.pushNoteOff(t1, 480, 0, 60);
        MiniSmfBuilder.pushTempo(t1, 480, 150.0); // tick 960
        MiniSmfBuilder.pushNoteOn(t1, 2400, 0, 64, 100);
        MiniSmfBuilder.pushNoteOff(t1, 480, 0, 64);
        MiniSmfBuilder.pushEot(t1, 0);
        MiniSmfBuilder.pushChunk(smf, "MTrk", t1);

        MidiFile.parseBytes(smf) @=> MidiFile @ synthMf;
        Assert.equalInt("synthTempo_count", synthMf.tempos.cap(), 3);
        Assert.equalFloat("synthTempo_initial", synthMf.initialBpm, 120.0, 0.2);
        Assert.equalInt("synthTempo_0_tick", synthMf.tempos[0].tick, 0);
        Assert.equalInt("synthTempo_1_tick", synthMf.tempos[1].tick, 960);
        Assert.equalFloat("synthTempo_1_bpm", synthMf.tempos[1].bpm, 150.0, 0.2);
        Assert.equalInt("synthTempo_2_tick", synthMf.tempos[2].tick, 1920);
        Assert.equalFloat("synthTempo_2_bpm", synthMf.tempos[2].bpm, 90.0, 0.2);

        MockPatch dev0;
        MidiImporter synthImp(synthMf, [dev0]);
        synthImp.addSection("Bar1", 1, 1);
        synthImp.addSection("Bar2", 2, 2);
        synthImp.build();
        synthImp.fragments() @=> Fragment @ sFrags[];
        Assert.equalInt("synthImp_fragCount", sFrags.cap(), 2);
        Assert.isTrue("synthImp_bar1HasMap", sFrags[0].tempoMap != null && !sFrags[0].tempoMap.isEmpty());
        Assert.equalFloat("synthImp_bar1_beat0", sFrags[0].tempoMap.bpmAt(0.0, 0.0), 120.0, 0.2);
        Assert.equalFloat("synthImp_bar1_beat2", sFrags[0].tempoMap.bpmAt(2.0, 0.0), 150.0, 0.2);
        Assert.equalFloat("synthImp_bar2_beat0", sFrags[1].tempoMap.bpmAt(0.0, 0.0), 90.0, 0.2);

        // Opt-out via setUseTempoMap(0)
        synthImp.setUseTempoMap(0);
        synthImp.build();
        Assert.isTrue("synthImp_optOutNull", synthImp.fragments()[0].tempoMap == null);

        // 6. Real repo MIDI files
        // bwv1048-brandenburg-3.mid
        MidiFile.load("music/midi/bwv1048-brandenburg-3.mid") @=> MidiFile @ b3;
        if (b3.loaded) {
            Assert.isTrue("b3_hasTempoChanges", b3.hasTempoChanges());
            Assert.equalFloat("b3_initialBpm", b3.initialBpm, 105.0, 0.2);
            Assert.equalFloat("b3_mvt2_bpm", b3.getBpmAtTick(65520), 50.0, 0.2);
            Assert.equalFloat("b3_mvt3_bpm", b3.getBpmAtTick(66240), 115.0, 0.2);
            Assert.equalFloat("b3_end_bpm", b3.getBpmAtTick(135300), 20.0, 0.2);
        }

        // bwv787-sinfonia-01.mid
        MidiFile.load("music/midi/bwv787-sinfonia-01.mid") @=> MidiFile @ sinf1;
        if (sinf1.loaded) {
            Assert.isTrue("sinf1_hasTempoChanges", sinf1.hasTempoChanges());
            Assert.equalFloat("sinf1_initialBpm", sinf1.initialBpm, 88.0, 0.2);
            Assert.equalFloat("sinf1_ritMin", sinf1.getBpmAtTick(19096), 57.0, 0.2);
        }

        // bwv1050-brandenburg-5-mvt1.mid (deduplicates consecutive 86.0 BPM events)
        MidiFile.load("music/midi/bwv1050-brandenburg-5-mvt1.mid") @=> MidiFile @ b5;
        if (b5.loaded) {
            Assert.isTrue("b5_dedupedBelow274", b5.tempos.cap() < 274);
            1 => int noConsecDup;
            for (1 => int i; i < b5.tempos.cap(); i++) {
                if (Math.fabs(b5.tempos[i].bpm - b5.tempos[i - 1].bpm) < 0.01) {
                    0 => noConsecDup;
                }
            }
            Assert.isTrue("b5_noConsecutiveDuplicates", noConsecDup);
        }

        // 7. Fragment fluent authoring helpers & summary labels
        new Fragment("RitFrag", 1, emptyParts) @=> Fragment @ fRit;
        fRit.ritardando(2, 2, 60.0);
        Assert.equalString("frag_ritLabel", fRit.tempoLabel(120.0), "120→60 BPM");
        Assert.equalFloat("frag_ritMin", fRit.minTempoBpm(120.0), 60.0, 0.001);
        Assert.equalFloat("frag_ritMax", fRit.maxTempoBpm(120.0), 120.0, 0.001);

        new Fragment("AccFrag", 1, emptyParts) @=> Fragment @ fAcc;
        fAcc.accelerando(1, 2, 160.0);
        Assert.equalString("frag_accLabel", fAcc.tempoLabel(100.0), "100→160 BPM");

        new Fragment("FinFrag", 2, emptyParts) @=> Fragment @ fFin;
        fFin.ritardandoFinalPass(1, 1, 70.0);
        Assert.equalString("frag_finScope", fFin.tempoScopeLabel(), "final");
        Assert.equalString("frag_finLabel", fFin.tempoLabel(120.0), "120→70 BPM");

        new Fragment("FermFrag", 1, emptyParts) @=> Fragment @ fFerm;
        fFerm.fermata(2.0, 40.0, 1.0, 120.0);
        Assert.equalFloat("frag_fermHold", fFerm.tempoMap.bpmAt(2.5, 120.0), 40.0, 0.001);
        Assert.equalFloat("frag_fermResume", fFerm.tempoMap.bpmAt(3.0, 120.0), 120.0, 0.001);
        Assert.equalString("frag_fermLabel", fFerm.tempoLabel(120.0), "40–120 BPM");

        // 8. StateBroadcaster.buildGraphNodeJson tempo metadata
        new Fragment("Plain", 1, emptyParts) @=> Fragment @ fPlain;
        TempoMapTestSong graphSong;
        graphSong.stateBroadcaster.buildGraphNodeJson(graphSong, fPlain) => string plainJson;
        Assert.isTrue("graphJson_plainOmitsTempo", plainJson.find("\"tempo\"") < 0);

        graphSong.stateBroadcaster.buildGraphNodeJson(graphSong, fFin) => string finJson;
        Assert.isTrue("graphJson_hasTempoLabel", finJson.find("\"tempo\":\"120→70 BPM\"") >= 0);
        Assert.isTrue("graphJson_hasTempoMin", finJson.find("\"tempoMin\":70") >= 0);
        Assert.isTrue("graphJson_hasTempoMax", finJson.find("\"tempoMax\":120") >= 0);
        Assert.isTrue("graphJson_hasTempoScope", finJson.find("\"tempoScope\":\"final\"") >= 0);

        // 9. MidiClockOut 24-PPQN realtime byte stream
        MusicalClock clkOut;
        clkOut.setSlewMs(0.0);
        clkOut.setImmediateBpm(120.0);
        clkOut.resume();
        MockMidiClockOut mc;
        clkOut.addNoteOffListener(mc);

        mc.onPlay(clkOut.songBeat);
        Assert.equalInt("mco_startByte", mc.sentBytes[0], 0xFA);
        Assert.equalInt("mco_downbeatPulse", mc.sentBytes[1], 0xF8);
        Assert.equalInt("mco_startsSent", mc.startsSent, 1);

        // Advance 1.0 beat (500 ms at 120 BPM) -> 24 additional 0xF8 pulses (total 25)
        clkOut.stepMs(500.0, now);
        Assert.equalInt("mco_pulsesAfter1Beat", mc.pulsesSent, 25);

        // Stop -> emits 0xFC; stepping while stopped emits no pulses
        mc.onStop();
        Assert.equalInt("mco_stopsSent", mc.stopsSent, 1);
        Assert.equalInt("mco_lastIsStop", mc.sentBytes[mc.sentBytes.cap() - 1], 0xFC);
        clkOut.stepMs(500.0, now);
        Assert.equalInt("mco_noPulsesWhileStopped", mc.pulsesSent, 25);

        // Resume at beat 2.0 -> emits 0xFB (Continue), NOT 0xFA
        mc.onPlay(clkOut.songBeat);
        Assert.equalInt("mco_continuesSent", mc.continuesSent, 1);
        Assert.equalInt("mco_startsStillOne", mc.startsSent, 1);
        Assert.equalInt("mco_lastIsContinue", mc.sentBytes[mc.sentBytes.cap() - 1], 0xFB);

        // Live 4-beat LINEAR ritardando (120 -> 60 BPM) emits exactly 96 clock pulses (4 * 24)
        clkOut.removeNoteOffListener(mc);
        TempoMapTestSong mcoSong;
        MockMidiClockOut mcRit;
        mcoSong.attachMidiClockOutput(mcRit);
        TempoMap ritClockMap;
        ritClockMap.atBeat(0.0, 120.0);
        ritClockMap.ritardando(1, 1, 60.0, TempoCurve.LINEAR());
        new Fragment("ClockRit", 1, emptyParts) @=> Fragment @ fClockRit;
        fClockRit.setTempoMap(ritClockMap);
        mcoSong.applyFragmentTempo(fClockRit, 1);
        mcRit.onPlay(0.0); // 1 downbeat pulse (0) + 0xFA
        mcoSong.clock.start();
        mcoSong.waitUntilBeat(4.0);
        mcoSong.clock.stop();
        // Wait briefly? No, onClockTick ran synchronously before waitUntilBeat woke!
        // Downbeat pulse index 0 + indices 1..96 = 97 pulses (96 intervals over 4 beats).
        Assert.equalInt("mco_rit96Intervals", mcRit.pulsesSent - 1, 96);
        mcoSong.clock.removeNoteOffListener(mcRit);
    }
}
