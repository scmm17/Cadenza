@import "test-helpers.ck"
@import "mock-patch.ck"

public class RecordingLivePatch extends MockPatch
{
    int liveNoteOnCount;
    int lastLiveNoteOn;
    int lastLiveVelocity;
    int liveNoteOffCount;
    int lastLiveNoteOff;
    int liveCCCount;
    int lastLiveCC;
    int lastLiveCCVal;
    int pitchBendCount;
    int lastPitchBendLsb;
    int lastPitchBendMsb;
    int channelPressureCount;
    int lastChannelPressure;
    int polyPressureCount;
    int lastPolyPressureNote;
    int lastPolyPressureVal;

    fun RecordingLivePatch(string ui, int ch0)
    {
        MockPatch();
        ui => uiName;
        ch0 => midiChannel;
        resetCounts();
    }

    fun void resetCounts()
    {
        0 => liveNoteOnCount;
        -1 => lastLiveNoteOn;
        -1 => lastLiveVelocity;
        0 => liveNoteOffCount;
        -1 => lastLiveNoteOff;
        0 => liveCCCount;
        -1 => lastLiveCC;
        -1 => lastLiveCCVal;
        0 => pitchBendCount;
        -1 => lastPitchBendLsb;
        -1 => lastPitchBendMsb;
        0 => channelPressureCount;
        -1 => lastChannelPressure;
        0 => polyPressureCount;
        -1 => lastPolyPressureNote;
        -1 => lastPolyPressureVal;
    }

    fun void sendLiveNoteOn(int note, int velocity)
    {
        liveNoteOnCount++;
        note => lastLiveNoteOn;
        velocity => lastLiveVelocity;
    }

    fun void sendLiveNoteOff(int note)
    {
        liveNoteOffCount++;
        note => lastLiveNoteOff;
    }

    fun void sendLiveCC(int cc, int value)
    {
        liveCCCount++;
        cc => lastLiveCC;
        value => lastLiveCCVal;
    }

    fun void sendLivePitchBend(int lsb, int msb)
    {
        pitchBendCount++;
        lsb => lastPitchBendLsb;
        msb => lastPitchBendMsb;
    }

    fun void sendLiveChannelPressure(int pressure)
    {
        channelPressureCount++;
        pressure => lastChannelPressure;
    }

    fun void sendLivePolyPressure(int note, int pressure)
    {
        polyPressureCount++;
        note => lastPolyPressureNote;
        pressure => lastPolyPressureVal;
    }
}

public class KeyboardControllerTests
{
    fun static void run()
    {
        <<< "--- Running KeyboardControllerTests ---" >>>;
        testDefaultUnassigned();
        testRoutingAndPerformanceMessages();
        testIgnoresNonPerformanceCCs();
        testMoveKeyboardReleasesNotes();
        testSimultaneousKeyboards();
        testTurnOffReleasesNotes();
        testDeviceChangeReleasesNotes();
        testStateBroadcasterIncludesKeyboard();
    }

    fun static MockSong makeSong(RecordingLivePatch @ p0, RecordingLivePatch @ p1)
    {
        MockSong song;
        p0 @=> song.devices[0];
        p1 @=> song.devices[1];
        1 => p0.devIndex;
        2 => p1.devIndex;
        new KeyboardController(song) @=> song.keyboardController;
        0 => song.keyboardController.hardwareEnabled;
        return song;
    }

    fun static void testDefaultUnassigned()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        Assert.equalString("Device 0 has no keyboard by default", song.getDeviceKeyboard(0), "");
        Assert.equalString("Device 1 has no keyboard by default", song.getDeviceKeyboard(1), "");
    }

    fun static void testRoutingAndPerformanceMessages()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;
        1 => p0.muted; // Live keyboard should bypass muted state

        song.setDeviceKeyboard(1, "HYDRASYNTH EXPLORER");
        Assert.equalString("Hydrasynth assigned to device 0", song.getDeviceKeyboard(0), "HYDRASYNTH EXPLORER");

        song.keyboardController.findRouteByInput("HYDRASYNTH EXPLORER") @=> KeyboardRoute @ route;
        Assert.isTrue("Route exists for Hydrasynth", route != null);

        // Note On
        song.keyboardController.handleMidiMessage(route, 0x90, 60, 100);
        Assert.equalInt("Note On routed even when muted", p0.liveNoteOnCount, 1);
        Assert.equalInt("Note On pitch", p0.lastLiveNoteOn, 60);
        Assert.equalInt("Note On velocity", p0.lastLiveVelocity, 100);

        // Note Off
        song.keyboardController.handleMidiMessage(route, 0x80, 60, 0);
        Assert.equalInt("Note Off routed", p0.liveNoteOffCount, 1);
        Assert.equalInt("Note Off pitch", p0.lastLiveNoteOff, 60);

        // Note On vel 0 treated as Note Off
        song.keyboardController.handleMidiMessage(route, 0x90, 64, 90);
        song.keyboardController.handleMidiMessage(route, 0x90, 64, 0);
        Assert.equalInt("Note On vel 0 treated as Note Off", p0.liveNoteOffCount, 2);
        Assert.equalInt("Note On vel 0 pitch", p0.lastLiveNoteOff, 64);

        // Mod Wheel (CC 1)
        song.keyboardController.handleMidiMessage(route, 0xB0, 1, 77);
        Assert.equalInt("Mod wheel forwarded", p0.liveCCCount, 1);
        Assert.equalInt("Mod wheel CC number", p0.lastLiveCC, 1);
        Assert.equalInt("Mod wheel value", p0.lastLiveCCVal, 77);

        // Sustain (CC 64)
        song.keyboardController.handleMidiMessage(route, 0xB0, 64, 127);
        Assert.equalInt("Sustain forwarded", p0.liveCCCount, 2);
        Assert.equalInt("Sustain held tracked", route.sustainHeld, 1);

        // Pitch Bend
        song.keyboardController.handleMidiMessage(route, 0xE0, 10, 64);
        Assert.equalInt("Pitch bend forwarded", p0.pitchBendCount, 1);
        Assert.equalInt("Pitch bend LSB", p0.lastPitchBendLsb, 10);
        Assert.equalInt("Pitch bend MSB", p0.lastPitchBendMsb, 64);

        // Channel Pressure
        song.keyboardController.handleMidiMessage(route, 0xD0, 88, 0);
        Assert.equalInt("Channel pressure forwarded", p0.channelPressureCount, 1);
        Assert.equalInt("Channel pressure value", p0.lastChannelPressure, 88);

        // Poly Pressure
        song.keyboardController.handleMidiMessage(route, 0xA0, 60, 55);
        Assert.equalInt("Poly pressure forwarded", p0.polyPressureCount, 1);
        Assert.equalInt("Poly pressure note", p0.lastPolyPressureNote, 60);
        Assert.equalInt("Poly pressure value", p0.lastPolyPressureVal, 55);

        Assert.equalInt("Unassigned device received no notes", p1.liveNoteOnCount, 0);
    }

    fun static void testIgnoresNonPerformanceCCs()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        song.setDeviceKeyboard(1, "HYDRASYNTH EXPLORER");
        song.keyboardController.findRouteByInput("HYDRASYNTH EXPLORER") @=> KeyboardRoute @ route;

        song.keyboardController.handleMidiMessage(route, 0xB0, 7, 50);  // Volume
        song.keyboardController.handleMidiMessage(route, 0xB0, 10, 20); // Pan
        song.keyboardController.handleMidiMessage(route, 0xB0, 0, 1);   // Bank MSB
        song.keyboardController.handleMidiMessage(route, 0xB0, 32, 2);  // Bank LSB
        Assert.equalInt("Volume, Pan, and Bank CCs ignored", p0.liveCCCount, 0);
    }

    fun static void testMoveKeyboardReleasesNotes()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        song.setDeviceKeyboard(1, "HYDRASYNTH EXPLORER");
        song.keyboardController.findRouteByInput("HYDRASYNTH EXPLORER") @=> KeyboardRoute @ route;

        song.keyboardController.handleMidiMessage(route, 0x90, 62, 100);
        song.keyboardController.handleMidiMessage(route, 0xB0, 64, 127);

        // Move Hydrasynth to device 2 (0-based 1)
        song.setDeviceKeyboard(2, "HYDRASYNTH EXPLORER");
        Assert.equalString("Device 0 cleared after move", song.getDeviceKeyboard(0), "");
        Assert.equalString("Device 1 owns Hydrasynth", song.getDeviceKeyboard(1), "HYDRASYNTH EXPLORER");
        Assert.equalInt("Held note released on old device", p0.liveNoteOffCount, 1);
        Assert.equalInt("Released note matches held pitch", p0.lastLiveNoteOff, 62);
        Assert.equalInt("Sustain CC sent on old device", p0.lastLiveCC, 64);
        Assert.equalInt("Sustain released to 0 on old device", p0.lastLiveCCVal, 0);

        song.keyboardController.handleMidiMessage(route, 0x90, 67, 110);
        Assert.equalInt("New notes route to device 1", p1.liveNoteOnCount, 1);
        Assert.equalInt("New note pitch on device 1", p1.lastLiveNoteOn, 67);
    }

    fun static void testSimultaneousKeyboards()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        song.setDeviceKeyboard(1, "Moog Messenger");
        song.setDeviceKeyboard(2, "HYDRASYNTH EXPLORER");
        Assert.equalString("Moog controls device 0", song.getDeviceKeyboard(0), "Moog Messenger");
        Assert.equalString("Hydrasynth controls device 1", song.getDeviceKeyboard(1), "HYDRASYNTH EXPLORER");

        song.keyboardController.findRouteByInput("Moog Messenger") @=> KeyboardRoute @ moogRoute;
        song.keyboardController.findRouteByInput("HYDRASYNTH EXPLORER") @=> KeyboardRoute @ hydraRoute;

        song.keyboardController.handleMidiMessage(moogRoute, 0x90, 48, 100);
        song.keyboardController.handleMidiMessage(hydraRoute, 0x90, 72, 95);
        Assert.equalInt("Moog routed to device 0", p0.lastLiveNoteOn, 48);
        Assert.equalInt("Hydrasynth routed to device 1", p1.lastLiveNoteOn, 72);
    }

    fun static void testTurnOffReleasesNotes()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        song.setDeviceKeyboard(1, "HYDRASYNTH EXPLORER");
        song.keyboardController.findRouteByInput("HYDRASYNTH EXPLORER") @=> KeyboardRoute @ route;
        song.keyboardController.handleMidiMessage(route, 0x90, 65, 100);
        song.keyboardController.handleMidiMessage(route, 0xB0, 64, 127);

        song.setDeviceKeyboard(1, "");
        Assert.equalString("Keyboard turned off", song.getDeviceKeyboard(0), "");
        Assert.equalInt("Held note released on turn off", p0.liveNoteOffCount, 1);
        Assert.equalInt("Sustain CC sent on turn off", p0.lastLiveCC, 64);
        Assert.equalInt("Sustain released on turn off", p0.lastLiveCCVal, 0);

        song.keyboardController.handleMidiMessage(route, 0x90, 69, 100);
        Assert.equalInt("No further notes routed after turn off", p0.liveNoteOnCount, 1);
    }

    fun static void testDeviceChangeReleasesNotes()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        song.setDeviceKeyboard(1, "HYDRASYNTH EXPLORER");
        song.keyboardController.findRouteByInput("HYDRASYNTH EXPLORER") @=> KeyboardRoute @ route;
        song.keyboardController.handleMidiMessage(route, 0x90, 60, 100);

        new RecordingLivePatch("Moog", 0) @=> RecordingLivePatch @ replacement;
        1 => replacement.devIndex;
        song.keyboardController.onBeforeDeviceChange(0);
        replacement @=> song.devices[0];
        song.keyboardController.onAfterDeviceChange(0);

        Assert.equalInt("Old patch received note off before swap", p0.liveNoteOffCount, 1);
        song.keyboardController.handleMidiMessage(route, 0x90, 64, 100);
        Assert.equalInt("New patch receives subsequent notes", replacement.liveNoteOnCount, 1);
        Assert.equalInt("New patch note pitch", replacement.lastLiveNoteOn, 64);
    }

    fun static void testStateBroadcasterIncludesKeyboard()
    {
        new RecordingLivePatch("V3", 0) @=> RecordingLivePatch @ p0;
        new RecordingLivePatch("SH-4d", 1) @=> RecordingLivePatch @ p1;
        makeSong(p0, p1) @=> MockSong @ song;

        song.setDeviceKeyboard(1, "HYDRASYNTH EXPLORER");
        StateBroadcaster sb;
        sb.buildStateJson(song) => string json;
        Assert.isTrue("JSON includes active keyboard", json.find("\"keyboard\":\"HYDRASYNTH EXPLORER\"") >= 0);
        Assert.isTrue("JSON includes empty keyboard for unassigned device", json.find("\"keyboard\":\"\"") >= 0);
    }
}
