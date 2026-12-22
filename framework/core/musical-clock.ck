// MusicalClock & ClockTickListener
// Purpose: Authoritative monotonic musical-beat clock with slew smoothing and synchronous note-off dispatch.
// Imports: framework/core/tempo-map.ck
// Imported by: framework/core/gui-link.ck, framework/devices/patch.ck, framework/composition/song-context.ck, framework/cadenza.ck

@import "tempo-map.ck"

public class ClockTickListener
{
    fun void onClockTick(float curBeat, time curTime) {}
}

public class MusicalClock
{
    float songBeat;
    float fragmentStartBeat;
    float baseBpm;              // Authored baseline BPM
    float refBpm;               // Mirrors SongContext.BPM so refBeatDur() == song.beat
    float scoreBpm;             // Evaluated authored BPM from active TempoMap * fragmentTempoScale
    float fragmentStaticBpm;    // Fallback BPM when no TempoMap is active (or before beat 0)
    float fragmentTempoScale;   // Per-fragment relative multiplier
    float userTempoScale;       // Target global user multiplier (live slider)
    float smoothedUserScale;    // Slewed user multiplier
    float bpm;                  // Instantaneous effective BPM (scoreBpm * smoothedUserScale)
    float targetBpm;            // Target effective BPM (scoreBpm * userTempoScale)
    float slewTauMs;            // Exponential smoothing time constant (ms)
    int running;
    int paused;
    int beatSchedulingEnabled;  // True when running OR explicitly enabled for sync unit tests
    int tickMs;                 // Control quantum in ms (default 1 ms)

    TempoMap @ activeTempoMap;
    Event tickEvent;
    Event pauseResumeEvent;
    Shred @ loopShred;
    ClockTickListener @ noteOffListeners[];

    fun MusicalClock()
    {
        0.0 => songBeat;
        0.0 => fragmentStartBeat;
        120.0 => baseBpm;
        120.0 => refBpm;
        120.0 => scoreBpm;
        120.0 => fragmentStaticBpm;
        1.0 => fragmentTempoScale;
        1.0 => userTempoScale;
        1.0 => smoothedUserScale;
        120.0 => bpm;
        120.0 => targetBpm;
        40.0 => slewTauMs;
        0 => running;
        1 => paused;
        0 => beatSchedulingEnabled;
        1 => tickMs;
        null @=> activeTempoMap;
        ClockTickListener @ empty[0];
        empty @=> noteOffListeners;
    }

    fun static float clampBpm(float b)
    {
        if (b <= 0.0) return 120.0;
        if (b < 5.0) return 5.0;
        if (b > 400.0) return 400.0;
        return b;
    }

    fun static float clampScale(float s)
    {
        if (s <= 0.0) return 1.0;
        if (s < 0.2) return 0.2;
        if (s > 5.0) return 5.0;
        return s;
    }

    fun void setSlewMs(float tauMs)
    {
        (tauMs < 0.0 ? 0.0 : tauMs) => slewTauMs;
    }

    fun void evaluateScoreBpm()
    {
        songBeat - fragmentStartBeat => float localBeat;
        if (localBeat < 0.0) 0.0 => localBeat;
        (fragmentTempoScale > 0.0 ? fragmentTempoScale : 1.0) => float fScale;
        if (activeTempoMap != null && !activeTempoMap.isEmpty()) {
            clampBpm(activeTempoMap.bpmAt(localBeat, fragmentStaticBpm) * fScale) => scoreBpm;
        } else {
            clampBpm(fragmentStaticBpm * fScale) => scoreBpm;
        }
    }

    fun void syncEffectiveBpm()
    {
        clampBpm(scoreBpm * smoothedUserScale) => bpm;
        clampBpm(scoreBpm * userTempoScale) => targetBpm;
    }

    fun void setImmediateBpm(float b)
    {
        clampBpm(b) => float c;
        c => baseBpm;
        c => refBpm;
        c => fragmentStaticBpm;
        c => scoreBpm;
        1.0 => fragmentTempoScale;
        1.0 => userTempoScale;
        1.0 => smoothedUserScale;
        null @=> activeTempoMap;
        c => bpm;
        c => targetBpm;
    }

    fun void setTargetBpm(float b)
    {
        clampBpm(b) => float c;
        c => refBpm;
        (scoreBpm > 0.0 ? clampScale(c / scoreBpm) : 1.0) => userTempoScale;
        if (!running || paused || slewTauMs <= 0.0) {
            userTempoScale => smoothedUserScale;
        }
        syncEffectiveBpm();
    }

    fun void setUserTempoScale(float scale, float newRefBpm)
    {
        clampScale(scale) => userTempoScale;
        clampBpm(newRefBpm) => refBpm;
        if (!running || paused || slewTauMs <= 0.0) {
            userTempoScale => smoothedUserScale;
        }
        syncEffectiveBpm();
    }

    fun void setFragmentTempo(TempoMap @ tm, float fragStartBeat, float staticBpm, float fScale)
    {
        tm @=> activeTempoMap;
        fragStartBeat => fragmentStartBeat;
        clampBpm(staticBpm) => fragmentStaticBpm;
        (fScale > 0.0 ? fScale : 1.0) => fragmentTempoScale;
        evaluateScoreBpm();
        syncEffectiveBpm();
    }

    fun dur currentBeatDur()
    {
        return 60::second / (bpm > 0.0 ? bpm : 120.0);
    }

    fun dur targetBeatDur()
    {
        return 60::second / (targetBpm > 0.0 ? targetBpm : 120.0);
    }

    fun dur refBeatDur()
    {
        return 60::second / (refBpm > 0.0 ? refBpm : 120.0);
    }

    fun int isClockActive()
    {
        return running || beatSchedulingEnabled;
    }

    fun int useBeatScheduling()
    {
        return running || beatSchedulingEnabled;
    }

    fun void addNoteOffListener(ClockTickListener @ listener)
    {
        if (listener == null) return;
        for (0 => int i; i < noteOffListeners.cap(); i++) {
            if (noteOffListeners[i] == listener) return;
        }
        noteOffListeners << listener;
    }

    fun void removeNoteOffListener(ClockTickListener @ listener)
    {
        if (listener == null) return;
        for (noteOffListeners.cap() - 1 => int i; i >= 0; i--) {
            if (noteOffListeners[i] == listener) {
                noteOffListeners.erase(i);
            }
        }
    }

    fun void stepSlew(float dtMs)
    {
        if (smoothedUserScale == userTempoScale) return;
        if (slewTauMs <= 0.0) {
            userTempoScale => smoothedUserScale;
            return;
        }
        1.0 - Math.exp(-dtMs / slewTauMs) => float alpha;
        smoothedUserScale + (userTempoScale - smoothedUserScale) * alpha => smoothedUserScale;
        if (Math.fabs(userTempoScale - smoothedUserScale) < 0.0005) {
            userTempoScale => smoothedUserScale;
        }
    }

    fun void flushNoteOffListeners(time curTime)
    {
        for (0 => int i; i < noteOffListeners.cap(); i++) {
            noteOffListeners[i] @=> ClockTickListener @ listener;
            if (listener != null) {
                listener.onClockTick(songBeat, curTime);
            }
        }
    }

    fun void stepMs(float dtMs, time curTime)
    {
        if (dtMs <= 0.0 || paused) return;
        evaluateScoreBpm();
        stepSlew(dtMs);
        syncEffectiveBpm();
        songBeat + (dtMs / 60000.0) * bpm => songBeat;
        evaluateScoreBpm();
        syncEffectiveBpm();
        // Dispatch due note-offs strictly before waking waiting part shreds
        flushNoteOffListeners(curTime);
        tickEvent.broadcast();
    }

    fun void start()
    {
        if (running) return;
        1 => running;
        1 => beatSchedulingEnabled;
        spork ~ clockLoop() @=> loopShred;
    }

    fun void stop()
    {
        0 => running;
        0 => beatSchedulingEnabled;
        pauseResumeEvent.broadcast();
        tickEvent.broadcast();
        if (loopShred != null) {
            loopShred.exit();
            null @=> loopShred;
        }
    }

    fun void pause()
    {
        1 => paused;
    }

    fun void resume()
    {
        0 => paused;
        pauseResumeEvent.broadcast();
    }

    fun void resetBeat()
    {
        0.0 => songBeat;
        0.0 => fragmentStartBeat;
        userTempoScale => smoothedUserScale;
        evaluateScoreBpm();
        syncEffectiveBpm();
        tickEvent.broadcast();
    }

    fun void clockLoop()
    {
        now => time lastTime;
        while (running) {
            if (paused) {
                pauseResumeEvent => now;
                if (!running) break;
                now => lastTime;
                continue;
            }
            (tickMs > 0 ? tickMs : 1)::ms => now;
            if (!running) break;
            now => time curTime;
            (curTime - lastTime) / 1::ms => float dtMs;
            curTime => lastTime;
            if (!paused && dtMs > 0.0) {
                stepMs(dtMs, curTime);
            }
        }
    }
}
