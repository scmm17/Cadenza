// ChordChart
// Purpose: Harmonic progression table mapping bars to root offsets, chord qualities, and Chord[] voicings.
// Imports: framework/composition/note-collection.ck, framework/composition/chords.ck
// Imported by: framework/composition/scale-walker.ck, framework/generators/*.ck, framework/cadenza.ck

@import "note-collection.ck"
@import "chords.ck"

public class ChordChart
{
    int roots[];
    int quals[];

    // Quality constants (static accessors avoid @import initialization pitfalls)
    fun static int DOM7()     { return 0; }
    fun static int DOM9()     { return 1; }
    fun static int DIM7()     { return 2; }
    fun static int MIN7()     { return 3; }
    fun static int MAJ7()     { return 4; }
    fun static int ADD9()     { return 5; }
    fun static int SUS2()     { return 6; }
    fun static int SUS4()     { return 7; }
    fun static int MIN9()     { return 8; }
    fun static int MAJ7S11()  { return 9; }
    fun static int MAJ6()     { return 10; }
    fun static int MAJ9()     { return 11; }
    fun static int DOM7B9()   { return 12; }
    fun static int DOM7S9()   { return 13; }
    fun static int MIN11()    { return 14; }
    fun static int MIN7B5()   { return 15; }
    fun static int SUS9()     { return 16; }
    fun static int SUS4_MAJ() { return 17; }

    // Voicing modes for buildChords()
    fun static int VOICING_POOL_9()      { return 0; } // R 3 5 7 9 | R+12 3+12 5+12 7+12
    fun static int VOICING_OPEN_SPREAD() { return 1; } // R 5 9 | 3+12 7+12
    fun static int VOICING_OPEN_SHELL()  { return 2; } // R 7 | 3+12 5+12 9+12
    fun static int VOICING_OPEN_BOW()    { return 3; } // R 5 | R+12 3+12 5+12

    fun ChordChart(int r[], int q[])
    {
        r @=> roots;
        q @=> quals;
    }

    fun ChordChart(int r[])
    {
        r @=> roots;
        int defaultQuals[r.cap()];
        for (0 => int i; i < r.cap(); i++) {
            DOM7() => defaultQuals[i];
        }
        defaultQuals @=> quals;
    }

    fun int numBars()
    {
        if (roots == null) return 0;
        return roots.cap();
    }

    fun int rootAt(int bar)
    {
        if (roots == null || roots.cap() == 0) return 0;
        return roots[bar % roots.cap()];
    }

    fun int nextRootAt(int bar)
    {
        if (roots == null || roots.cap() == 0) return 0;
        return roots[(bar + 1) % roots.cap()];
    }

    fun int qualityAt(int bar)
    {
        if (quals == null || quals.cap() == 0) return DOM7();
        return quals[bar % quals.cap()];
    }

    // Returns 4 intervals above root: [3rd/sus, 5th, 7th/8ve, color(9th/11th)]
    fun static int[] qualityIntervals(int q)
    {
        if (q == DOM7())     { [4, 7, 10, 12] @=> int res[]; return res; }
        if (q == DOM9())     { [4, 7, 10, 14] @=> int res[]; return res; }
        if (q == DIM7())     { [3, 6,  9, 12] @=> int res[]; return res; }
        if (q == MIN7())     { [3, 7, 10, 14] @=> int res[]; return res; }
        if (q == MAJ7())     { [4, 7, 11, 14] @=> int res[]; return res; }
        if (q == ADD9())     { [4, 7, 12, 14] @=> int res[]; return res; }
        if (q == SUS2())     { [2, 7, 12, 14] @=> int res[]; return res; }
        if (q == SUS4())     { [5, 7, 10, 14] @=> int res[]; return res; }
        if (q == MIN9())     { [3, 7, 10, 14] @=> int res[]; return res; }
        if (q == MAJ7S11())  { [4, 7, 11, 18] @=> int res[]; return res; }
        if (q == MAJ6())     { [4, 7,  9, 12] @=> int res[]; return res; }
        if (q == MAJ9())     { [4, 7, 11, 14] @=> int res[]; return res; }
        if (q == DOM7B9())   { [4, 7, 10, 13] @=> int res[]; return res; }
        if (q == DOM7S9())   { [4, 7, 10, 15] @=> int res[]; return res; }
        if (q == MIN11())    { [3, 7, 10, 17] @=> int res[]; return res; }
        if (q == MIN7B5())   { [3, 6, 10, 14] @=> int res[]; return res; }
        if (q == SUS9())     { [5, 7, 10, 14] @=> int res[]; return res; }
        if (q == SUS4_MAJ()) { [5, 7, 12, 14] @=> int res[]; return res; }
        [4, 7, 10, 12] @=> int fallback[];
        return fallback;
    }

    fun int[] intervalsAt(int bar)
    {
        return qualityIntervals(qualityAt(bar));
    }

    fun int thirdAt(int bar)
    {
        return intervalsAt(bar)[0];
    }

    fun int fifthAt(int bar)
    {
        return intervalsAt(bar)[1];
    }

    fun int seventhAt(int bar)
    {
        return intervalsAt(bar)[2];
    }

    fun int colorAt(int bar)
    {
        return intervalsAt(bar)[3];
    }

    fun int isChordTone(int bar, int semitone)
    {
        rootAt(bar) => int r;
        intervalsAt(bar) @=> int iv[];
        (semitone - r + 120) % 12 => int rel;
        return (rel == 0 || rel == (iv[0] % 12) || rel == (iv[1] % 12) || rel == (iv[2] % 12));
    }

    fun ChordChart stretch(int barsPerChord)
    {
        if (barsPerChord <= 1) return new ChordChart(roots, quals);
        roots.cap() => int n;
        int outRoots[n * barsPerChord];
        int outQuals[n * barsPerChord];
        for (0 => int i; i < n; i++) {
            qualityAt(i) => int q;
            for (0 => int k; k < barsPerChord; k++) {
                roots[i] => outRoots[i * barsPerChord + k];
                q => outQuals[i * barsPerChord + k];
            }
        }
        return new ChordChart(outRoots, outQuals);
    }

    fun Chord[] buildChords(int octave, int voicingMode)
    {
        numBars() => int n;
        Chord @ out[n];
        for (0 => int i; i < n; i++) {
            rootAt(i) => int r;
            intervalsAt(i) @=> int q[];
            int notes[];
            if (voicingMode == VOICING_OPEN_SPREAD()) {
                new int[5] @=> notes;
                r => notes[0];
                r + q[1] => notes[1];
                r + q[3] => notes[2];
                r + 12 + q[0] => notes[3];
                r + 12 + q[2] => notes[4];
            } else if (voicingMode == VOICING_OPEN_SHELL()) {
                new int[5] @=> notes;
                r => notes[0];
                r + q[2] => notes[1];
                r + 12 + q[0] => notes[2];
                r + 12 + q[1] => notes[3];
                r + 12 + q[3] => notes[4];
            } else if (voicingMode == VOICING_OPEN_BOW()) {
                new int[5] @=> notes;
                r => notes[0];
                r + q[1] => notes[1];
                r + 12 => notes[2];
                r + 12 + q[0] => notes[3];
                r + 12 + q[1] => notes[4];
            } else {
                new int[9] @=> notes;
                r => notes[0];
                r + q[0] => notes[1];
                r + q[1] => notes[2];
                r + q[2] => notes[3];
                r + q[3] => notes[4];
                r + 12 => notes[5];
                r + q[0] + 12 => notes[6];
                r + q[1] + 12 => notes[7];
                r + q[2] + 12 => notes[8];
            }
            NoteCollection nc(notes);
            Chord c(nc, octave);
            c @=> out[i];
        }
        return out;
    }
}
