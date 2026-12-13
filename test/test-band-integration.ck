@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class CountingPatch extends MockPatch {
    int count;

    fun void resetCount() {
        0 => count;
    }

    fun void noteOn(int note, int velocity, dur duration) {
        count++;
        note => lastNotePlayed;
        velocity => lastVelocityPlayed;
        duration => lastDurationPlayed;
    }
}

public class BandIntegrationTests {
    fun static void run() {
        <<< "--- Band Integration Tests ---" >>>;

        MockSong song;
        57 => song.rootNote; // A3

        CountingPatch bassDev;  "BassDev" => bassDev.deviceName;   0 => bassDev.midiChannel;
        CountingPatch drumDev;  "DrumDev" => drumDev.deviceName;   9 => drumDev.midiChannel;
        CountingPatch rgtrDev;  "RgtrDev" => rgtrDev.deviceName;   0 => rgtrDev.midiChannel;
        CountingPatch pianoDev; "PianoDev" => pianoDev.deviceName; 0 => pianoDev.midiChannel;
        CountingPatch leadDev;  "LeadDev" => leadDev.deviceName;   0 => leadDev.midiChannel;

        [0, 5, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7] @=> int qcRoots[];
        [ChordChart.DOM7(), ChordChart.DOM7(), ChordChart.DOM7(), ChordChart.DOM7(),
         ChordChart.DOM7(), ChordChart.DOM7(), ChordChart.DOM7(), ChordChart.DOM7(),
         ChordChart.DOM9(), ChordChart.DOM7(), ChordChart.DOM7(), ChordChart.DOM7()] @=> int qcQuals[];
        ChordChart qcChart(qcRoots, qcQuals);

        BassPart bass(bassDev, qcChart, 12, 12, BassPart.WALKING());
        bass.enable12BarTurnaround();

        DrumKitPart drums(drumDev, 12, 12);
        drums.addStepPattern(DrumMachine.BassDrum(), [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0], 108);
        drums.addStepPattern(DrumMachine.SnareDrum(), [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 104);
        drums.addStepPattern(DrumMachine.ClosedHat(), [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0], 88);

        CompPart.rhythmShuffle(rgtrDev, qcChart, 12, 0, 82) @=> CompPart @ rgtr;
        CompPart.pianoComp(pianoDev, qcChart, 12, 0, 82) @=> CompPart @ pianoRH;
        LeftHandGroovePart pianoLH(pianoDev, qcChart, 12, LeftHandGroovePart.PIANO_STRIDE(), 82);
        pianoLH.enable12BarTurnaround();

        ImprovPart solo(leadDev, qcChart, NoteCollection.bluesScale2Oct(), ImprovProfile.swungLicks(), 12, 12, 1, 114);
        solo.enable12BarBluesTurnaround();
        solo.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());

        RestPart sil(2);

        Fragment fHead("Head", 1, [bass, drums, rgtr, pianoLH, pianoRH, solo]);
        Fragment fSilence("Silence", 1, [sil]);
        fHead.linkTo(fSilence);
        fSilence.linkTo(fHead);

        // Verify auto-collection & explicit device order
        Song.collectReachableParts(fHead) @=> Part @ collected[];
        Assert.equalInt("testIntegration_collectedPartsCount", collected.cap(), 7);
        collected @=> song.parts;
        [bassDev, drumDev, rgtrDev, pianoDev, leadDev] @=> Patch @ order[];
        song.initDevices(order);
        Assert.equalInt("testIntegration_bassSlot", bassDev.devIndex, 1);
        Assert.equalInt("testIntegration_drumSlot", drumDev.devIndex, 2);
        Assert.equalInt("testIntegration_rgtrSlot", rgtrDev.devIndex, 3);
        Assert.equalInt("testIntegration_pianoSlot", pianoDev.devIndex, 4);
        Assert.equalInt("testIntegration_leadSlot", leadDev.devIndex, 5);

        // Play every part headlessly
        bass.play(song);
        drums.play(song);
        rgtr.play(song);
        pianoLH.play(song);
        pianoRH.play(song);
        solo.play(song);
        sil.play(song);

        Assert.isTrue("testIntegration_bassPlayed", bassDev.count >= 48);
        Assert.isTrue("testIntegration_drumsPlayed", drumDev.count >= 12 * 10);
        Assert.isTrue("testIntegration_rgtrPlayed", rgtrDev.count >= 48);
        Assert.isTrue("testIntegration_pianoPlayed", pianoDev.count > 20);
        Assert.isTrue("testIntegration_soloPlayed", leadDev.count > 10);

        // Verify ChordChart -> ChordProgression integration (Windham/darius/fanya pattern)
        CountingPatch padDev; "PadDev" => padDev.deviceName; 0 => padDev.midiChannel;
        ChordChart padChart([0, 5, -5, 0], [ChordChart.ADD9(), ChordChart.MAJ7(), ChordChart.SUS4(), ChordChart.ADD9()]);
        padChart.stretch(2) @=> ChordChart @ stretched;
        stretched.buildChords(0, ChordChart.VOICING_OPEN_SPREAD()) @=> Chord padChords[];
        int offs[padChords.cap()];
        ChordProgression padProg(padDev, padChords, offs, false, 1, padChords.cap(), [1.0]);
        [70, 60, 55, 50, 45] @=> padProg.velocities;
        padProg.play(song);
        Assert.equalInt("testIntegration_padStretchedChords", padDev.count, 8 * 5);

        bassDev.stopNoteOffScheduler();
        drumDev.stopNoteOffScheduler();
        rgtrDev.stopNoteOffScheduler();
        pianoDev.stopNoteOffScheduler();
        leadDev.stopNoteOffScheduler();
        padDev.stopNoteOffScheduler();
    }
}
