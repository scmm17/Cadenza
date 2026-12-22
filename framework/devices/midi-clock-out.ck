// MidiClockOut
// Purpose: Opt-in 24-PPQN MIDI System Realtime Clock (0xF8/0xFA/0xFB/0xFC) listener driven by MusicalClock.
// Imports: framework/core/musical-clock.ck
// Imported by: framework/song/song.ck, framework/cadenza.ck

@import "../core/musical-clock.ck"

public class MidiClockOut extends ClockTickListener
{
    string deviceName;
    string openedDeviceName;
    MidiOut mout;
    int enabled;
    int running;
    int lastPulseIndex;
    int pulsesSent;
    int startsSent;
    int continuesSent;
    int stopsSent;

    fun MidiClockOut()
    {
        "" => deviceName;
        "" => openedDeviceName;
        0 => enabled;
        0 => running;
        -1 => lastPulseIndex;
        0 => pulsesSent;
        0 => startsSent;
        0 => continuesSent;
        0 => stopsSent;
    }

    fun int open(string midiDevName)
    {
        midiDevName => deviceName;
        if (midiDevName == "") {
            1 => enabled;
            return 1;
        }
        mout.open(midiDevName) => int ok;
        if (ok) {
            midiDevName => openedDeviceName;
            1 => enabled;
        } else {
            <<< "MidiClockOut: failed to open", midiDevName >>>;
        }
        return ok;
    }

    fun void sendRealtimeByte(int statusByte)
    {
        if (openedDeviceName == "") return;
        MidiMsg msg;
        statusByte => msg.data1;
        0 => msg.data2;
        0 => msg.data3;
        mout.send(msg);
    }

    fun void onPlay(float curBeat)
    {
        if (!enabled) return;
        if (curBeat <= 0.001) {
            0 => lastPulseIndex;
            1 => running;
            startsSent++;
            sendRealtimeByte(0xFA); // Start
            pulsesSent++;
            sendRealtimeByte(0xF8); // Downbeat clock pulse
        } else {
            Math.floor(curBeat * 24.0 + 1e-6) $ int => lastPulseIndex;
            1 => running;
            continuesSent++;
            sendRealtimeByte(0xFB); // Continue
        }
    }

    fun void onStop()
    {
        if (!enabled || !running) return;
        0 => running;
        stopsSent++;
        sendRealtimeByte(0xFC); // Stop
    }

    fun void onReset()
    {
        onStop();
        -1 => lastPulseIndex;
    }

    fun void onClockTick(float curBeat, time curTime)
    {
        if (!enabled || !running) return;
        Math.floor(curBeat * 24.0 + 1e-6) $ int => int pulseIdx;
        if (pulseIdx <= lastPulseIndex) return;
        pulseIdx - lastPulseIndex => int count;
        if (count > 24) 24 => count;
        for (0 => int i; i < count; i++) {
            pulsesSent++;
            sendRealtimeByte(0xF8); // Timing Clock (24 PPQN)
        }
        pulseIdx => lastPulseIndex;
    }
}
