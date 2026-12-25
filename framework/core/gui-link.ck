// GuiLink
// Purpose: Single shared OSC sender to the GUI bridge (localhost:9450).
// Imports: framework/core/constants.ck, framework/core/musical-clock.ck
// Imported by: framework/devices/patch.ck, framework/composition/fragment.ck, framework/control/state-broadcaster.ck

@import "constants.ck"
@import "musical-clock.ck"

public class GuiLink
{
    static OscOut @ xmit;
    static int disabled;
    static MusicalClock @ externalClock;
    static int clockActive;
    static int clockPaused;
    static int songEndedCount;
    static float lastNoteOnDurBeats;
    static float clockBaseBeat;
    static time clockBaseTime;
    static time clockPauseTime;
    static dur clockBeatDur;

    fun static void bindClock(MusicalClock @ c)
    {
        c @=> GuiLink.externalClock;
    }

    fun static void unbindClock()
    {
        null @=> GuiLink.externalClock;
    }

    fun static void resetClock()
    {
        0 => GuiLink.clockActive;
        0 => GuiLink.clockPaused;
        0.0 => GuiLink.clockBaseBeat;
        now => GuiLink.clockBaseTime;
        now => GuiLink.clockPauseTime;
        0::samp => GuiLink.clockBeatDur;
    }

    fun static float currentBeat()
    {
        if (GuiLink.externalClock != null && GuiLink.externalClock.isClockActive()) {
            return GuiLink.externalClock.songBeat;
        }
        if (!GuiLink.clockActive || GuiLink.clockBeatDur <= 0::samp) {
            return -1.0;
        }
        now => time refTime;
        if (GuiLink.clockPaused) {
            GuiLink.clockPauseTime => refTime;
        }
        (refTime - GuiLink.clockBaseTime) / GuiLink.clockBeatDur => float elapsed;
        if (elapsed < 0.0) {
            0.0 => elapsed;
        }
        return GuiLink.clockBaseBeat + elapsed;
    }

    fun static void pauseClock()
    {
        if (!GuiLink.clockActive || GuiLink.clockPaused) return;
        1 => GuiLink.clockPaused;
        now => GuiLink.clockPauseTime;
    }

    fun static void resumeClock()
    {
        if (!GuiLink.clockActive || !GuiLink.clockPaused) return;
        now - GuiLink.clockPauseTime => dur pausedFor;
        if (pausedFor > 0::samp) {
            GuiLink.clockBaseTime + pausedFor => GuiLink.clockBaseTime;
        }
        0 => GuiLink.clockPaused;
    }

    fun static void onBpmChanged(dur newBeatDur)
    {
        if (!GuiLink.clockActive || newBeatDur <= 0::samp) return;
        currentBeat() => float cur;
        if (cur >= 0.0) {
            cur => GuiLink.clockBaseBeat;
        }
        if (GuiLink.clockPaused) {
            GuiLink.clockPauseTime => GuiLink.clockBaseTime;
        } else {
            now => GuiLink.clockBaseTime;
        }
        newBeatDur => GuiLink.clockBeatDur;
    }

    fun static void sendBeat(int bar, int beatInBar, float totalBeat, dur beatDur, float bpm)
    {
        1 => GuiLink.clockActive;
        0 => GuiLink.clockPaused;
        totalBeat => GuiLink.clockBaseBeat;
        now => GuiLink.clockBaseTime;
        beatDur => GuiLink.clockBeatDur;
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/beat");
        bar => GuiLink.xmit.add;
        beatInBar => GuiLink.xmit.add;
        totalBeat => GuiLink.xmit.add;
        bpm => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendBeat(int bar, int beatInBar, dur beatDur, float bpm)
    {
        sendBeat(bar, beatInBar, (bar * 4 + beatInBar) * 1.0, beatDur, bpm);
    }

    fun static void setEnabled(int on)
    {
        if (on) {
            0 => GuiLink.disabled;
        } else {
            1 => GuiLink.disabled;
        }
    }

    fun static void init()
    {
        if (GuiLink.xmit == null) {
            new OscOut @=> GuiLink.xmit;
            GuiLink.xmit.dest("localhost", CadenzaConstants.OSC_GUI_PORT());
        }
    }

    fun static void sendNoteOn(int devIndex, int note, int velocity, float durBeats)
    {
        if (devIndex <= 0) return;
        durBeats => GuiLink.lastNoteOnDurBeats;
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/noteOn");
        devIndex => GuiLink.xmit.add;
        note => GuiLink.xmit.add;
        velocity => GuiLink.xmit.add;
        currentBeat() => GuiLink.xmit.add;
        durBeats => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendNoteOn(int devIndex, int note, int velocity)
    {
        sendNoteOn(devIndex, note, velocity, -1.0);
    }

    fun static void sendNoteOff(int devIndex, int note)
    {
        if (GuiLink.disabled || devIndex <= 0) return;
        init();
        GuiLink.xmit.start("/cadenza/noteOff");
        devIndex => GuiLink.xmit.add;
        note => GuiLink.xmit.add;
        currentBeat() => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendAllNotesOff(int devIndex)
    {
        if (GuiLink.disabled || devIndex <= 0) return;
        init();
        GuiLink.xmit.start("/cadenza/allNotesOff");
        devIndex => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendTransition(string fromName, string toName)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/transition");
        fromName => GuiLink.xmit.add;
        toName => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendState(string json)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/state");
        json => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendGraphNode(int index, int total, string json)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/graphNode");
        index => GuiLink.xmit.add;
        total => GuiLink.xmit.add;
        json => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendActivateSynth(string synthUiName)
    {
        if (GuiLink.disabled || synthUiName == "") return;
        init();
        GuiLink.xmit.start("/cadenza/activateSynth");
        synthUiName => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendSongEnded()
    {
        GuiLink.songEndedCount++;
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/songEnded");
        1 => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendTempoUpdate(float effectiveBpm, float baseBpm, float userScale)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/tempoUpdate");
        effectiveBpm => GuiLink.xmit.add;
        baseBpm => GuiLink.xmit.add;
        userScale => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }
}

public class ClockTelemetryListener extends ClockTickListener
{
    MusicalClock @ clockRef;
    time lastSentTime;
    float lastEffectiveBpm;
    float lastBaseBpm;
    float lastScale;
    int hasSent;

    fun ClockTelemetryListener(MusicalClock @ c)
    {
        c @=> clockRef;
        0 => hasSent;
        -1.0 => lastEffectiveBpm;
        -1.0 => lastBaseBpm;
        -1.0 => lastScale;
    }

    fun void onClockTick(float curBeat, time curTime)
    {
        if (GuiLink.disabled || clockRef == null) return;
        if (hasSent && (curTime - lastSentTime) < 50::ms) return;
        clockRef.bpm => float eff;
        clockRef.refBpm => float base;
        clockRef.userTempoScale => float sc;
        if (!hasSent
            || Math.fabs(eff - lastEffectiveBpm) >= 0.1
            || Math.fabs(base - lastBaseBpm) >= 0.1
            || Math.fabs(sc - lastScale) >= 0.002) {
            curTime => lastSentTime;
            eff => lastEffectiveBpm;
            base => lastBaseBpm;
            sc => lastScale;
            1 => hasSent;
            GuiLink.sendTempoUpdate(eff, base, sc);
        }
    }
}
