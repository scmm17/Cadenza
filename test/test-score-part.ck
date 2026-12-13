@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class TimingScoreSong extends MockSong {
    dur elapsed;

    fun TimingScoreSong() {
        0::ms => elapsed;
    }

    fun void advance(dur d) {
        elapsed + d => elapsed;
        0::ms => now;
    }
}

class RecordingScorePatch extends MockPatch {
    TimingScoreSong @ songRef;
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

public class ScorePartTests {
    fun static void run() {
        <<< "--- ScorePart Tests ---" >>>;

        // 1. parsePitch
        Assert.equalInt("testParsePitch_C4", ScorePart.parsePitch("C4"), 60);
        Assert.equalInt("testParsePitch_G4", ScorePart.parsePitch("G4"), 67);
        Assert.equalInt("testParsePitch_Bb4", ScorePart.parsePitch("Bb4"), 70);
        Assert.equalInt("testParsePitch_FSharp4", ScorePart.parsePitch("F#4"), 66);
        Assert.equalInt("testParsePitch_CSharp3", ScorePart.parsePitch("C#3"), 49);
        Assert.equalInt("testParsePitch_Eb5", ScorePart.parsePitch("Eb5"), 75);
        Assert.equalInt("testParsePitch_G2", ScorePart.parsePitch("G2"), 43);
        Assert.equalInt("testParsePitch_A0", ScorePart.parsePitch("A0"), 21);
        Assert.equalInt("testParsePitch_Cminus1", ScorePart.parsePitch("C-1"), 0);
        Assert.equalInt("testParsePitch_lowercaseBb4", ScorePart.parsePitch("bb4"), 70);
        Assert.equalInt("testParsePitch_doubleSharp", ScorePart.parsePitch("F##4"), 67);
        Assert.equalInt("testParsePitch_doubleFlat", ScorePart.parsePitch("Bbb4"), 69);
        Assert.equalInt("testParsePitch_invalid", ScorePart.parsePitch("H4"), -1);

        // 2. parseDurationTicks
        Assert.equalInt("testParseDur_w", ScorePart.parseDurationTicks("w"), 384);
        Assert.equalInt("testParseDur_h", ScorePart.parseDurationTicks("h"), 192);
        Assert.equalInt("testParseDur_hDot", ScorePart.parseDurationTicks("h."), 288);
        Assert.equalInt("testParseDur_q", ScorePart.parseDurationTicks("q"), 96);
        Assert.equalInt("testParseDur_qDot", ScorePart.parseDurationTicks("q."), 144);
        Assert.equalInt("testParseDur_qDotDot", ScorePart.parseDurationTicks("q.."), 168);
        Assert.equalInt("testParseDur_e", ScorePart.parseDurationTicks("e"), 48);
        Assert.equalInt("testParseDur_eDot", ScorePart.parseDurationTicks("e."), 72);
        Assert.equalInt("testParseDur_s", ScorePart.parseDurationTicks("s"), 24);
        Assert.equalInt("testParseDur_t", ScorePart.parseDurationTicks("t"), 12);
        Assert.equalInt("testParseDur_32", ScorePart.parseDurationTicks("32"), 12);
        Assert.equalInt("testParseDur_e3", ScorePart.parseDurationTicks("e3"), 32);
        Assert.equalInt("testParseDur_q3", ScorePart.parseDurationTicks("q3"), 64);
        Assert.equalInt("testParseDur_compoundHE", ScorePart.parseDurationTicks("h+e"), 240);
        Assert.equalInt("testParseDur_compoundQS", ScorePart.parseDurationTicks("q+s"), 120);

        // 3. Single-voice rhythm, rests, sticky duration, chords, autoMeasures
        TimingScoreSong song;
        120.0 => song.setBPM; // beat = 500ms, whole = 2000ms
        RecordingScorePatch patch;
        song @=> patch.songRef;

        ScorePart sp1(patch, "r:q G4 D5 Bb4 | A4:e G4 Bb4:q D2+D3:h");
        Assert.equalInt("testSingleVoice_barErrors", sp1.barErrors, 0);
        Assert.equalInt("testSingleVoice_autoMeasures", sp1.numberOfMeasures, 2);
        Assert.equalFloat("testSingleVoice_totalDur", sp1.totalDuration(song) / 1::ms, 4000.0, 0.01);

        sp1.play(song);
        Assert.equalInt("testSingleVoice_noteCount", patch.playedNotes.cap(), 8);
        Assert.arraysEqualInt("testSingleVoice_notes", patch.playedNotes, [67, 74, 70, 69, 67, 70, 38, 50]);
        Assert.arraysEqualFloat("testSingleVoice_times", patch.playedAtMs,
            [500.0, 1000.0, 1500.0, 2000.0, 2250.0, 2500.0, 3000.0, 3000.0], 0.01);
        Assert.equalFloat("testSingleVoice_songElapsed", song.elapsed / 1::ms, 4000.0, 0.01);

        // 4. Ties across barlines (D4:h~ | D4:e, ~:q, and 3-note tie chain)
        patch.reset();
        0::ms => song.elapsed;
        ScorePart spTie(patch);
        spTie.setGate(1.0);
        spTie.addVoice("r:h D4:h~ | D4:e r:e+q+h | r:h G4:h~ | G4:w~ | G4:q r:h.");
        Assert.equalInt("testTie_barErrors", spTie.barErrors, 0);
        Assert.equalInt("testTie_autoMeasures", spTie.numberOfMeasures, 5);
        spTie.play(song);
        Assert.equalInt("testTie_noteCount", patch.playedNotes.cap(), 2);
        Assert.arraysEqualInt("testTie_notes", patch.playedNotes, [62, 67]);
        Assert.arraysEqualFloat("testTie_durs", patch.playedDurMs, [1250.0, 3500.0], 0.01);

        // Also test '~:dur' pure tie continuation syntax
        patch.reset();
        0::ms => song.elapsed;
        ScorePart spTieTilde(patch);
        spTieTilde.setGate(1.0);
        spTieTilde.addVoice("r:h C4:h~ | ~:q r:h.");
        Assert.equalInt("testTieTilde_barErrors", spTieTilde.barErrors, 0);
        spTieTilde.play(song);
        Assert.equalInt("testTieTilde_noteCount", patch.playedNotes.cap(), 1);
        Assert.equalFloat("testTieTilde_dur", patch.playedDurMs[0], 1500.0, 0.01);

        // 5. Multi-voice merging & chronological sorting
        patch.reset();
        0::ms => song.elapsed;
        ScorePart spMulti(patch);
        spMulti.addVoice("G4:h A4:h");
        spMulti.addVoice("D4:q E4:q F4:q G4:q");
        Assert.equalInt("testMultiVoice_barErrors", spMulti.barErrors, 0);
        spMulti.play(song);
        Assert.arraysEqualInt("testMultiVoice_notes", patch.playedNotes, [67, 62, 64, 69, 65, 67]);
        Assert.arraysEqualFloat("testMultiVoice_times", patch.playedAtMs,
            [0.0, 0.0, 500.0, 1000.0, 1000.0, 1500.0], 0.01);

        // 6. Dynamics, gate, and transpose
        patch.reset();
        0::ms => song.elapsed;
        ScorePart spDyn(patch);
        spDyn.setTranspose(-12);
        spDyn.addVoice("@p C4:q @mf D4:q @f E4:q g=0.5 @105 F4:q");
        spDyn.play(song);
        Assert.arraysEqualInt("testDyn_notesTransposed", patch.playedNotes, [48, 50, 52, 53]);
        Assert.arraysEqualInt("testDyn_vels", patch.playedVels, [58, 86, 100, 105]);
        Assert.equalFloat("testDyn_gateDefault", patch.playedDurMs[0], 500.0 * 0.94, 0.01);
        Assert.equalFloat("testDyn_gateOverride", patch.playedDurMs[3], 250.0, 0.01);

        // 7. addVoiceBars validation (valid vs invalid bar length)
        ScorePart spBarsOk(patch);
        spBarsOk.addVoiceBars(["G4:q D5 Bb4 A4", "G4:w~", "G4:q r:h."]);
        Assert.equalInt("testVoiceBars_validErrors", spBarsOk.barErrors, 0);
        Assert.equalInt("testVoiceBars_validMeasures", spBarsOk.numberOfMeasures, 3);

        ScorePart spBarsBad(patch);
        spBarsBad.setStrictBars(0);
        spBarsBad.addVoiceBars(["G4:q D5 Bb4", "G4:w"]);
        Assert.equalInt("testVoiceBars_badErrors", spBarsBad.barErrors, 1);

        // 8. restartRequested stops play() immediately
        patch.reset();
        0::ms => song.elapsed;
        1 => song.restartRequested;
        spMulti.play(song);
        Assert.equalInt("testRestartRequested_noNotes", patch.playedNotes.cap(), 0);
        0 => song.restartRequested;

        // 9. Fragment + Song.collectReachableParts integration
        Part @ fragParts[];
        [sp1] @=> fragParts;
        Fragment frag("ScoreFrag", 1, fragParts);
        Song.collectReachableParts(frag) @=> Part @ collected[];
        Assert.equalInt("testCollectReachableParts_scorePart", collected.cap(), 1);
        Assert.isTrue("testCollectReachableParts_sameInstance", collected[0] == sp1);

        patch.stopNoteOffScheduler();
    }
}
