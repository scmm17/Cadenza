// ScaleWalker
// Purpose: Stateful directional scale walker with range bounds, leaps, and ChordChart downbeat gravity.
// Imports: framework/composition/note-collection.ck, framework/composition/chord-chart.ck
// Imported by: framework/generators/improv-part.ck, framework/cadenza.ck

@import "note-collection.ck"
@import "chord-chart.ck"

public class ScaleWalker
{
    NoteCollection @ scale;
    int curIdx;
    int dir;
    int minIdx;
    int maxIdx;
    float repeatProb;
    float flipDirProb;
    float leap2Prob;
    float leap3Prob;

    fun ScaleWalker(NoteCollection s)
    {
        s @=> scale;
        1 => dir;
        0.14 => repeatProb;
        0.22 => flipDirProb;
        0.24 => leap2Prob;
        0.08 => leap3Prob;
        configureBounds();
    }

    fun void configureBounds()
    {
        if (scale == null || scale.numNotes() <= 0) {
            0 => curIdx;
            0 => minIdx;
            0 => maxIdx;
            return;
        }
        scale.numNotes() => int n;
        (n > 4 ? 4 : n / 2) => curIdx;
        (n > 2 ? 1 : 0) => minIdx;
        (n > 2 ? n - 2 : n - 1) => maxIdx;
    }

    fun void reset(int startIdx, int startDir)
    {
        startIdx => curIdx;
        if (scale != null && scale.numNotes() > 0) {
            if (curIdx < 0) 0 => curIdx;
            if (curIdx >= scale.numNotes()) scale.numNotes() - 1 => curIdx;
        } else {
            0 => curIdx;
        }
        (startDir < 0 ? -1 : 1) => dir;
    }

    fun int currentSemitone()
    {
        if (scale == null || scale.numNotes() == 0) return 0;
        return scale.notes[curIdx % scale.numNotes()];
    }

    fun int nextIndex(ChordChart @ chart, int bar, int nudgeToChordTone)
    {
        if (scale == null || scale.numNotes() == 0) return 0;
        scale.numNotes() => int n;
        if (Math.random2f(0.0, 1.0) < repeatProb) {
            return curIdx;
        }
        if (Math.random2f(0.0, 1.0) < flipDirProb) {
            -dir => dir;
        }
        if (curIdx <= minIdx) { 1 => dir; }
        if (curIdx >= maxIdx) { -1 => dir; }

        1 => int delta;
        Math.random2f(0.0, 1.0) => float leapR;
        if (leapR < leap2Prob) {
            2 => delta;
        } else if (leapR < leap2Prob + leap3Prob) {
            3 => delta;
        }

        curIdx + dir * delta => int nextIdx;
        if (nextIdx < 0) 0 => nextIdx;
        if (nextIdx >= n) n - 1 => nextIdx;

        if (nudgeToChordTone && chart != null) {
            if (!chart.isChordTone(bar, scale.notes[nextIdx])) {
                for (-1 => int off; off <= 1; 2 +=> off) {
                    nextIdx + off => int cand;
                    if (cand >= 0 && cand < n && chart.isChordTone(bar, scale.notes[cand])) {
                        cand => nextIdx;
                        break;
                    }
                }
            }
        }
        nextIdx => curIdx;
        return curIdx;
    }

    fun int nextPassingMidi(int baseMidi, int chordRoot, int lastMidi)
    {
        if (scale == null || scale.numNotes() == 0) return baseMidi;
        if (lastMidi < 0) return baseMidi + scale.notes[curIdx];
        ((lastMidi - baseMidi) % 12 + 12) % 12 => int pc;
        if (dir > 0 && pc == 3 && chordRoot == 0) return lastMidi + 1;
        if (dir > 0 && pc == 5) return lastMidi + 1;
        if (dir < 0 && pc == 7) return lastMidi - 1;

        curIdx + dir => int nextIdx;
        if (nextIdx < 0) 0 => nextIdx;
        if (nextIdx >= scale.numNotes()) scale.numNotes() - 1 => nextIdx;
        nextIdx => curIdx;
        return baseMidi + scale.notes[nextIdx];
    }
}
