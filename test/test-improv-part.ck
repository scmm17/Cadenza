@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class RecordingSoloPatch extends MockPatch {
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

public class ImprovPartTests {
    fun static void run() {
        <<< "--- ImprovPart Tests ---" >>>;

        MockSong song;
        57 => song.rootNote; // A3
        RecordingSoloPatch patch;

        [0, 0, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7] @=> int stdRoots[];
        ChordChart bluesChart(stdRoots);
        NoteCollection.bluesScale2Oct() @=> NoteCollection @ bs;

        // 1. barMask disables masked bars (only bar 0 enabled out of 2 bars)
        ImprovPart masked(patch, bluesChart, bs, ImprovProfile.swungLicks(), 12, 2, 1, 100);
        0 => masked.velJitter;
        [0, 0] @=> masked.barMask;
        masked.play(song);
        Assert.equalInt("testImprov_allMaskedEmitsZero", patch.notes.cap(), 0);

        // 2. Motif override bars emit exact deterministic notes
        patch.resetLog();
        ImprovPart outroSolo(patch, bluesChart, bs, ImprovProfile.sustained(), 12, 5, 1, 100);
        0 => outroSolo.velJitter;
        outroSolo.enableBluesOutroTag();
        outroSolo.play(song);
        // Bar 0: 4 notes, Bar 1: 3 notes, Bar 2: 1 note, Bars 3-4: 0 notes -> 8 notes total
        Assert.equalInt("testImprov_outroTagCount", patch.notes.cap(), 8);
        Assert.equalInt("testImprov_outroTagFirst", patch.notes[0], 57 + 12 + 12); // A5
        Assert.equalInt("testImprov_outroTagLast", patch.notes[7], 57 + 12 + 12);

        // 3. Double-time ornaments run cleanly and respect limits & duration bounds
        patch.resetLog();
        ImprovPart boogieSolo(patch, bluesChart, bs, ImprovProfile.swungLicks(), 12, 12, 1, 110);
        boogieSolo.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());
        boogieSolo.enable12BarBluesTurnaround();
        boogieSolo.play(song);

        Assert.isTrue("testImprov_boogieEmitsNotes", patch.notes.cap() > 10);
        Assert.isTrue("testImprov_trillsRespectMax", boogieSolo.trillCount <= boogieSolo.ornaments.maxTrillsPerChorus);
        1 => int inMidiRange;
        1 => int validDurs;
        for (0 => int i; i < patch.notes.cap(); i++) {
            if (patch.notes[i] < boogieSolo.minMidi || patch.notes[i] > boogieSolo.maxMidi) 0 => inMidiRange;
            if (patch.durs[i] < 15::ms) 0 => validDurs;
        }
        Assert.isTrue("testImprov_notesInRange", inMidiRange);
        Assert.isTrue("testImprov_dursAboveMin", validDurs);

        // 4. Breathing rest window on odd bars suppresses main steps 4..8 when ornaments disabled
        patch.resetLog();
        ImprovProfile restProf;
        [0.0, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 1.0, 1.0, 0.0, 0.0, 0.0] @=> restProf.stepProbs;
        restProf.stepProbs @=> restProf.flurryStepProbs;
        ImprovPart restSolo(patch, bluesChart, bs, restProf, 12, 2, 1, 100);
        0.0 => restProf.doubleStopProb;
        restSolo.play(song);
        // Bar 0 (even): steps 4..8 fire = 5 notes; Bar 1 (odd): steps 4..8 are in breathing rest = 0 notes!
        Assert.equalInt("testImprov_breathingRestOddBar", patch.notes.cap(), 5);
    }
}
