@import "../framework/cadenza.ck"

public class MockPatch extends Patch {
    // Override deviceName to prevent gma.open()
    "" => deviceName;
    
    // Record last played note for assertions
    int lastNotePlayed;
    int lastVelocityPlayed;
    dur lastDurationPlayed;
    int lastPitchBend;
    int mockPitchBendCount;

    fun MockPatch() {
        GuiLink.setEnabled(false);
        Patch(); // Call our new no-arg constructor
        8192 => lastPitchBend;
        0 => mockPitchBendCount;
    }

    fun void noteOn(int note, int velocity, dur duration) {
        note => lastNotePlayed;
        velocity => lastVelocityPlayed;
        duration => lastDurationPlayed;
    }
    
    fun void noteOff(int note) {
        // No-op for testing
    }

    fun void sendPitchBend(int value14) {
        if (value14 < 0) 0 => value14;
        if (value14 > 16383) 16383 => value14;
        if (muted) return;
        value14 => pitchBendValue;
        value14 => lastPitchBend;
        mockPitchBendCount++;
    }

    fun void resetPitchBend() {
        if (pitchBendValue == 8192) return;
        8192 => pitchBendValue;
        8192 => lastPitchBend;
        mockPitchBendCount++;
    }
}

public class MockSong extends Song {
    fun MockSong() {
        GuiLink.setEnabled(false);
        // Minimal setup to avoid event loops and live MIDI
        // We override initialization fields without starting LaunchControl or timers
        60 => rootNote; // Middle C
        120 => BPM;
        120.0 => authoredBaseBpm;
        1.0 => userTempoScale;
        60::second / BPM => beat;
        new MusicalClock() @=> clock;
        clock.setImmediateBpm(BPM);
        MidiClockOut @ emptyClockOuts[0];
        emptyClockOuts @=> midiClockOuts;
        "4:4" => timeSignature;
        0 => muteMode;
        1 => soloMode;
        0 => liveUiEnabled;
        "Random" => currentSequence;
        "Random" => defaultSequence;
        string emptySeq[0];
        emptySeq @=> sequenceFragments;
        0 => sequenceIndex;
        0 => inPlaybackLoop;
        // Don't call LaunchControl or anything else
    }

    fun void addPart(Part part) {
        // No-op or minimal
    }
    
    fun void advance(dur d) {
        // Mock advancing time
        // E.g., skip doing actual `d => now;` to keep tests instantaneous if possible
        // but if methods depend on time advancing, we could allow it.
        // For testing logic, advancing is often not strictly needed to block.
        // `d => now;` might be okay if it's small, but let's just do a tiny fast-forward if needed, 
        // or actually `d => now;` if tests run sequentially and we want them to pass instantly, we can just do 0::ms => now;
        0::ms => now;
    }
}
