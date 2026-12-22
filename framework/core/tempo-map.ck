// TempoCurve, TempoScope, TempoSegment, and TempoMap
// Purpose: Piecewise tempo curve model evaluated in fragment-local musical beats.
// Imports: none
// Imported by: framework/core/musical-clock.ck, framework/composition/fragment.ck, framework/composition/midi-importer.ck, framework/cadenza.ck

public class TempoCurve
{
    fun static int STEP()        { return 0; }
    fun static int LINEAR()      { return 1; }
    fun static int EXPONENTIAL() { return 2; }
    fun static int EASE_IN()     { return 3; }
    fun static int EASE_OUT()    { return 4; }
    fun static int EASE_IN_OUT() { return 5; }
}

public class TempoScope
{
    fun static int EVERY_PASS()      { return 0; }
    fun static int FINAL_PASS_ONLY() { return 1; }
}

public class TempoSegment
{
    float startBeat;
    float durationBeats;
    float startBpm;   // <= 0.0 means inherit previous BPM / song baseline
    float endBpm;
    int curveType;

    fun TempoSegment(float sb, float durB, float sBpm, float eBpm, int curve)
    {
        (sb < 0.0 ? 0.0 : sb) => startBeat;
        (durB < 0.0 ? 0.0 : durB) => durationBeats;
        sBpm => startBpm;
        eBpm => endBpm;
        curve => curveType;
    }

    fun static float evalCurve(float t0, float t1, float u, int curveType)
    {
        if (u < 0.0) 0.0 => u;
        if (u > 1.0) 1.0 => u;

        if (curveType == TempoCurve.STEP()) {
            return t1;
        } else if (curveType == TempoCurve.LINEAR()) {
            return t0 + (t1 - t0) * u;
        } else if (curveType == TempoCurve.EXPONENTIAL()) {
            if (t0 > 0.0 && t1 > 0.0) {
                return t0 * Math.pow(t1 / t0, u);
            }
            return t0 + (t1 - t0) * u;
        } else if (curveType == TempoCurve.EASE_IN()) {
            return t0 + (t1 - t0) * (u * u);
        } else if (curveType == TempoCurve.EASE_OUT()) {
            1.0 - u => float inv;
            return t0 + (t1 - t0) * (1.0 - inv * inv);
        } else if (curveType == TempoCurve.EASE_IN_OUT()) {
            return t0 + (t1 - t0) * (u * u * (3.0 - 2.0 * u));
        }
        return t1;
    }
}

public class TempoMap
{
    TempoSegment @ segments[];
    int sorted;
    int scope;

    fun TempoMap()
    {
        TempoSegment @ empty[0];
        empty @=> segments;
        1 => sorted;
        TempoScope.EVERY_PASS() => scope;
    }

    fun TempoMap clear()
    {
        TempoSegment @ empty[0];
        empty @=> segments;
        1 => sorted;
        return this;
    }

    fun TempoMap addSegment(float startBeat, float durBeats, float startBpm, float endBpm, int curveType)
    {
        if (startBeat < 0.0) 0.0 => startBeat;
        if (durBeats < 0.0) 0.0 => durBeats;
        segments << new TempoSegment(startBeat, durBeats, startBpm, endBpm, curveType);
        0 => sorted;
        return this;
    }

    fun TempoMap atBeat(float beat, float bpm)
    {
        return addSegment(beat, 0.0, bpm, bpm, TempoCurve.STEP());
    }

    fun TempoMap atBar(int bar1Based, float bpm)
    {
        (bar1Based < 1 ? 1 : bar1Based) => bar1Based;
        return atBeat((bar1Based - 1) * 4.0, bpm);
    }

    fun TempoMap rampBeats(float startBeat, float durBeats, float targetBpm, int curveType)
    {
        return addSegment(startBeat, durBeats, 0.0, targetBpm, curveType);
    }

    fun TempoMap rampFromToBeats(float startBeat, float durBeats, float fromBpm, float toBpm, int curveType)
    {
        return addSegment(startBeat, durBeats, fromBpm, toBpm, curveType);
    }

    fun TempoMap ritardando(int startBar1Based, int numBars, float targetBpm, int curveType)
    {
        (startBar1Based < 1 ? 1 : startBar1Based) => startBar1Based;
        (numBars < 0 ? 0 : numBars) => numBars;
        return rampBeats((startBar1Based - 1) * 4.0, numBars * 4.0, targetBpm, curveType);
    }

    fun TempoMap ritardando(int startBar1Based, int numBars, float targetBpm)
    {
        return ritardando(startBar1Based, numBars, targetBpm, TempoCurve.EASE_IN());
    }

    fun TempoMap accelerando(int startBar1Based, int numBars, float targetBpm, int curveType)
    {
        (startBar1Based < 1 ? 1 : startBar1Based) => startBar1Based;
        (numBars < 0 ? 0 : numBars) => numBars;
        return rampBeats((startBar1Based - 1) * 4.0, numBars * 4.0, targetBpm, curveType);
    }

    fun TempoMap accelerando(int startBar1Based, int numBars, float targetBpm)
    {
        return accelerando(startBar1Based, numBars, targetBpm, TempoCurve.EXPONENTIAL());
    }

    fun TempoMap fermata(float beat, float holdBpm, float durBeats, float resumeBpm)
    {
        atBeat(beat, holdBpm);
        if (durBeats > 0.0 && resumeBpm > 0.0) {
            atBeat(beat + durBeats, resumeBpm);
        }
        return this;
    }

    fun TempoMap setScope(int s)
    {
        s => scope;
        return this;
    }

    fun float endBpm(float fallbackBpm)
    {
        ensureSorted();
        fallbackBpm => float curBpm;
        if (segments == null || segments.cap() == 0) {
            return curBpm;
        }
        for (0 => int i; i < segments.cap(); i++) {
            segments[i] @=> TempoSegment @ seg;
            if (seg == null) continue;
            seg.endBpm => curBpm;
        }
        return curBpm;
    }

    fun float minBpm(float fallbackBpm)
    {
        ensureSorted();
        if (segments == null || segments.cap() == 0) {
            return fallbackBpm;
        }
        fallbackBpm => float curBpm;
        999999.0 => float minVal;
        0 => int seen;
        if (segments[0] != null && segments[0].startBeat > 0.0) {
            fallbackBpm => minVal;
            1 => seen;
        }
        for (0 => int i; i < segments.cap(); i++) {
            segments[i] @=> TempoSegment @ seg;
            if (seg == null) continue;
            (seg.startBpm > 0.0 ? seg.startBpm : curBpm) => float effStart;
            if (!seen || effStart < minVal) { effStart => minVal; 1 => seen; }
            if (seg.endBpm < minVal) { seg.endBpm => minVal; }
            seg.endBpm => curBpm;
        }
        return seen ? minVal : fallbackBpm;
    }

    fun float maxBpm(float fallbackBpm)
    {
        ensureSorted();
        if (segments == null || segments.cap() == 0) {
            return fallbackBpm;
        }
        fallbackBpm => float curBpm;
        -1.0 => float maxVal;
        0 => int seen;
        if (segments[0] != null && segments[0].startBeat > 0.0) {
            fallbackBpm => maxVal;
            1 => seen;
        }
        for (0 => int i; i < segments.cap(); i++) {
            segments[i] @=> TempoSegment @ seg;
            if (seg == null) continue;
            (seg.startBpm > 0.0 ? seg.startBpm : curBpm) => float effStart;
            if (!seen || effStart > maxVal) { effStart => maxVal; 1 => seen; }
            if (seg.endBpm > maxVal) { seg.endBpm => maxVal; }
            seg.endBpm => curBpm;
        }
        return seen ? maxVal : fallbackBpm;
    }

    // Stable insertion sort by ascending startBeat (preserves insertion order for ties)
    fun void ensureSorted()
    {
        if (sorted) return;
        if (segments == null || segments.cap() <= 1) {
            1 => sorted;
            return;
        }
        for (1 => int i; i < segments.cap(); i++) {
            segments[i] @=> TempoSegment @ key;
            if (key == null) continue;
            i - 1 => int j;
            while (j >= 0 && segments[j] != null && segments[j].startBeat > key.startBeat) {
                segments[j] @=> segments[j + 1];
                j--;
            }
            key @=> segments[j + 1];
        }
        1 => sorted;
    }

    fun int isEmpty()
    {
        return segments == null || segments.cap() == 0;
    }

    fun int isDynamic()
    {
        if (segments == null) return 0;
        if (segments.cap() > 1) return 1;
        if (segments.cap() == 1 && segments[0] != null && segments[0].durationBeats > 0.0) return 1;
        return 0;
    }

    fun float bpmAt(float localBeat, float fallbackBpm)
    {
        ensureSorted();
        fallbackBpm => float curBpm;
        if (segments == null || segments.cap() == 0) {
            return curBpm;
        }
        for (0 => int i; i < segments.cap(); i++) {
            segments[i] @=> TempoSegment @ seg;
            if (seg == null) continue;
            if (localBeat < seg.startBeat) break;
            (seg.startBpm > 0.0 ? seg.startBpm : curBpm) => float effStart;
            if (seg.durationBeats <= 0.0 || seg.curveType == TempoCurve.STEP()) {
                seg.endBpm => curBpm;
            } else if (localBeat >= seg.startBeat + seg.durationBeats) {
                seg.endBpm => curBpm;
            } else {
                (localBeat - seg.startBeat) / seg.durationBeats => float u;
                return TempoSegment.evalCurve(effStart, seg.endBpm, u, seg.curveType);
            }
        }
        return curBpm;
    }
}
