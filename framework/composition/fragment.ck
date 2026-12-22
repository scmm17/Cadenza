// FragmentTransition, Fragment, and SongState
// Purpose: Song sections, weighted fragment transitions, and the fragment-aware SongState base class.
// Imports: framework/core/gui-link.ck, framework/core/tempo-map.ck, framework/composition/song-context.ck, framework/composition/part.ck
// Imported by: framework/song/*.ck, framework/control/*.ck

@import "../core/gui-link.ck"
@import "../core/tempo-map.ck"
@import "song-context.ck"
@import "part.ck"

public class FragmentTransition
{
    Fragment nextFragment;
    float probability;

    fun FragmentTransition(Fragment frag, float p)
    {
        frag @=> nextFragment;
        p => probability;
    }
}

public class Fragment
{
    int repeatCount;
    int currentRepeat;   // 1-based repeat iteration currently playing (for the GUI)
    FragmentTransition nextFragments[];
    Part @ parts[];
    string name;
    TempoMap @ tempoMap;
    float tempoScale;

    fun Fragment(string n, int r, Part p[])
    {
        n => name;
        r => repeatCount;
        p @=> parts;
        null @=> tempoMap;
        1.0 => tempoScale;
    }

    fun Fragment setTempo(float bpm)
    {
        new TempoMap() @=> TempoMap @ tm;
        tm.atBeat(0.0, bpm);
        tm @=> tempoMap;
        return this;
    }

    fun Fragment setTempoScale(float s)
    {
        (s > 0.0 ? s : 1.0) => tempoScale;
        return this;
    }

    fun Fragment setTempoMap(TempoMap @ tm)
    {
        tm @=> tempoMap;
        return this;
    }

    fun TempoMap ensureTempoMap()
    {
        if (tempoMap == null) {
            new TempoMap() @=> tempoMap;
        }
        return tempoMap;
    }

    fun Fragment setTempoScope(int s)
    {
        ensureTempoMap().setScope(s);
        return this;
    }

    fun Fragment ritardando(int startBar1Based, int numBars, float targetBpm)
    {
        ensureTempoMap().ritardando(startBar1Based, numBars, targetBpm);
        return this;
    }

    fun Fragment ritardando(int startBar1Based, int numBars, float targetBpm, int curveType)
    {
        ensureTempoMap().ritardando(startBar1Based, numBars, targetBpm, curveType);
        return this;
    }

    fun Fragment ritardandoFinalPass(int startBar1Based, int numBars, float targetBpm)
    {
        ritardando(startBar1Based, numBars, targetBpm);
        setTempoScope(TempoScope.FINAL_PASS_ONLY());
        return this;
    }

    fun Fragment accelerando(int startBar1Based, int numBars, float targetBpm)
    {
        ensureTempoMap().accelerando(startBar1Based, numBars, targetBpm);
        return this;
    }

    fun Fragment accelerando(int startBar1Based, int numBars, float targetBpm, int curveType)
    {
        ensureTempoMap().accelerando(startBar1Based, numBars, targetBpm, curveType);
        return this;
    }

    fun Fragment fermata(float beat, float holdBpm, float durBeats, float resumeBpm)
    {
        ensureTempoMap().fermata(beat, holdBpm, durBeats, resumeBpm);
        return this;
    }

    fun int hasTempoOverride()
    {
        return (tempoMap != null && !tempoMap.isEmpty()) || Math.fabs(tempoScale - 1.0) > 1e-4;
    }

    fun float initialTempoBpm(float fallbackBpm)
    {
        (tempoMap != null && !tempoMap.isEmpty() ? tempoMap.bpmAt(0.0, fallbackBpm) : fallbackBpm) => float base;
        return base * (tempoScale > 0.0 ? tempoScale : 1.0);
    }

    fun float minTempoBpm(float fallbackBpm)
    {
        (tempoMap != null && !tempoMap.isEmpty() ? tempoMap.minBpm(fallbackBpm) : fallbackBpm) => float base;
        return base * (tempoScale > 0.0 ? tempoScale : 1.0);
    }

    fun float maxTempoBpm(float fallbackBpm)
    {
        (tempoMap != null && !tempoMap.isEmpty() ? tempoMap.maxBpm(fallbackBpm) : fallbackBpm) => float base;
        return base * (tempoScale > 0.0 ? tempoScale : 1.0);
    }

    fun float endTempoBpm(float fallbackBpm)
    {
        (tempoMap != null && !tempoMap.isEmpty() ? tempoMap.endBpm(fallbackBpm) : fallbackBpm) => float base;
        return base * (tempoScale > 0.0 ? tempoScale : 1.0);
    }

    fun string tempoScopeLabel()
    {
        if (tempoMap != null && tempoMap.scope == TempoScope.FINAL_PASS_ONLY()) {
            return "final";
        }
        return "";
    }

    fun string tempoLabel(float fallbackBpm)
    {
        if (!hasTempoOverride()) return "";
        Math.round(minTempoBpm(fallbackBpm)) $ int => int lo;
        Math.round(maxTempoBpm(fallbackBpm)) $ int => int hi;
        Math.round(initialTempoBpm(fallbackBpm)) $ int => int st;
        Math.round(endTempoBpm(fallbackBpm)) $ int => int en;
        if (lo == hi) {
            return Std.itoa(lo) + " BPM";
        }
        if ((st == hi && en == lo) || (st == lo && en == hi)) {
            return Std.itoa(st) + "→" + Std.itoa(en) + " BPM";
        }
        return Std.itoa(lo) + "–" + Std.itoa(hi) + " BPM";
    }

    fun void link(Fragment tos[], float weights[])
    {
        if (tos == null || tos.cap() == 0) {
            FragmentTransition empty[0];
            empty @=> nextFragments;
            return;
        }
        0.0 => float sum;
        for (0 => int i; i < tos.cap(); i++) {
            0.0 => float w;
            if (weights != null && i < weights.cap() && weights[i] > 0.0) {
                weights[i] => w;
            }
            w +=> sum;
        }
        FragmentTransition @ fts[tos.cap()];
        for (0 => int i; i < tos.cap(); i++) {
            0.0 => float w;
            if (sum <= 0.0) {
                1.0 / tos.cap() => w;
            } else if (weights != null && i < weights.cap() && weights[i] > 0.0) {
                weights[i] / sum => w;
            }
            new FragmentTransition(tos[i], w) @=> fts[i];
        }
        fts @=> nextFragments;
    }

    fun void linkTo(Fragment next)
    {
        if (next == null) {
            FragmentTransition empty[0];
            empty @=> nextFragments;
            return;
        }
        [new FragmentTransition(next, 1.0)] @=> nextFragments;
    }

    fun void notifyTransition(Fragment next)
    {
        if (next == null) return;
        GuiLink.sendTransition(name, next.name);
    }

    fun Fragment getNextSongFragment()
    {
        if (nextFragments == null || nextFragments.cap() == 0) {
            return null;
        }

        Math.random2f(0.0, 1.0) => float r;
        if (SongContext.golden) {
            0.0 => r;
        }
        0 => float prob;

        for (FragmentTransition frag : nextFragments) {
            if (frag == null || frag.probability <= 0.0) continue;
            frag.probability + prob => prob;
            if (r <= prob) {
                notifyTransition(frag.nextFragment);
                return frag.nextFragment;
            }
        }
        notifyTransition(nextFragments[0].nextFragment);
        return nextFragments[0].nextFragment;
    }

    fun Fragment resolveNextFragment(SongState song)
    {
        if (song != null && song.queuedFragment != null) {
            song.queuedFragment @=> Fragment next;
            null @=> song.queuedFragment;
            notifyTransition(next);
            return next;
        }
        if (song != null && song.loopFragment != null) {
            notifyTransition(song.loopFragment);
            return song.loopFragment;
        }
        if (song != null && song.hasActiveSequence()) {
            song.advanceSequenceFragment() @=> Fragment next;
            if (next != null) {
                notifyTransition(next);
            }
            return next;
        }
        return getNextSongFragment();
    }

    fun Fragment play(SongState song)
    {
        for (0 => int i; i < repeatCount; i++) {
            i + 1 => currentRepeat;
            parts @=> song.currentParts;
            song.applyFragmentTempo(this, (i + 1) == repeatCount);
            song.notifyStateChanged();
            song.playPartOnce();
            if (song.restartRequested) return null;
        }
        resolveNextFragment(song) @=> Fragment next;
        if (next != null) {
            <<< "Next Fragment:", next.name >>>;
        }
        return next;
    }

    fun static Fragment[] collectReachable(Fragment start)
    {
        Fragment @ queue[0];
        if (start == null) return queue;
        int seen[0];
        queue << start;
        1 => seen[start.name];
        0 => int qi;
        while (qi < queue.size()) {
            queue[qi] @=> Fragment f;
            qi++;
            if (f.nextFragments != null) {
                for (FragmentTransition t : f.nextFragments) {
                    if (t == null || t.nextFragment == null) { continue; }
                    if (!seen.isInMap(t.nextFragment.name)) {
                        1 => seen[t.nextFragment.name];
                        queue << t.nextFragment;
                    }
                }
            }
        }
        return queue;
    }
}

// SongState extends SongContext with Part[] and Fragment references so controllers
// and broadcasters can inspect active parts and fragments without depending on Song.
public class SongState extends SongContext
{
    Part @ parts[];
    Part @ currentParts[];

    Fragment @ startFragment;
    Fragment @ currentFragment;
    Fragment @ queuedFragment;
    Fragment @ loopFragment;

    fun Fragment getInitialFragment() { return startFragment; }
    fun Fragment advanceSequenceFragment() { return null; }
    fun void applyFragmentTempo(Fragment @ frag, int isFinalRepeat) {}
}
