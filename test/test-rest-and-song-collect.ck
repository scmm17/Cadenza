@import "test-helpers.ck"
@import "mock-patch.ck"
@import "../framework/cadenza.ck"

class TimingMockSong extends MockSong {
    dur elapsed;

    fun TimingMockSong() {
        0::ms => elapsed;
    }

    fun void advance(dur d) {
        elapsed + d => elapsed;
        0::ms => now;
    }
}

public class RestAndSongCollectTests {
    fun static void run() {
        <<< "--- RestPart & Song Collect Tests ---" >>>;

        // testRestPart_durationAndPlay
        TimingMockSong tSong;
        RestPart rest2(2);
        Assert.equalFloat("testRestPart_totalDuration", rest2.totalDuration(tSong) / 1::ms, (tSong.whole() * 2) / 1::ms, 0.001);
        rest2.play(tSong);
        Assert.equalFloat("testRestPart_advancesFullDuration", tSong.elapsed / 1::ms, (tSong.whole() * 2) / 1::ms, 0.001);

        // testRestPart_stopsOnRestartRequested
        TimingMockSong rSong;
        1 => rSong.restartRequested;
        rest2.play(rSong);
        Assert.equalFloat("testRestPart_stopsImmediatelyOnRestart", rSong.elapsed / 1::ms, 0.0, 0.001);

        // testSong_collectReachablePartsAndDeviceOrder
        MockPatch p1; "MockDev1" => p1.deviceName; 0 => p1.midiChannel;
        MockPatch p2; "MockDev2" => p2.deviceName; 1 => p2.midiChannel;
        MockPatch p3; "MockDev3" => p3.deviceName; 2 => p3.midiChannel;

        Melody part1(p2, NoteCollection.majorScale(), 4, 1, [1.0]);
        Melody part2(p1, NoteCollection.minorScale(), 4, 1, [1.0]);
        RestPart restPart(1);
        Part @ fragAParts[]; [part1, restPart] @=> fragAParts;
        Part @ fragBParts[]; [part2, part1] @=> fragBParts;
        Fragment fragA("FragA", 1, fragAParts);
        Fragment fragB("FragB", 1, fragBParts);
        fragA.linkTo(fragB);
        fragB.linkTo(fragA);

        Song.collectReachableParts(fragA) @=> Part @ collected[];
        Assert.equalInt("testCollectReachableParts_uniqueCount", collected.cap(), 3);

        // Verify initDevices preserves explicit deviceOrder[] even when parts use p2 before p1 and include RestPart (null patch)
        TimingMockSong devSong;
        collected @=> devSong.parts;
        [p3, p1, p2] @=> Patch @ order[];
        devSong.initDevices(order);
        Assert.isTrue("testDeviceOrder_slot0IsP3", devSong.devices[0] == p3);
        Assert.isTrue("testDeviceOrder_slot1IsP1", devSong.devices[1] == p1);
        Assert.isTrue("testDeviceOrder_slot2IsP2", devSong.devices[2] == p2);
        Assert.equalInt("testDeviceOrder_p3DevIndex", p3.devIndex, 1);
        Assert.equalInt("testDeviceOrder_p1DevIndex", p1.devIndex, 2);
        Assert.equalInt("testDeviceOrder_p2DevIndex", p2.devIndex, 3);
        Assert.isTrue("testDeviceOrder_currentDeviceIsSlot0", devSong.currentDevice == p3);
        p1.stopNoteOffScheduler();
        p2.stopNoteOffScheduler();
        p3.stopNoteOffScheduler();
    }
}
