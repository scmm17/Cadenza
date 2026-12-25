// RestPart
// Purpose: Patchless silent Part that advances musical time for N measures.
// Imports: framework/composition/part.ck, framework/composition/song-context.ck
// Imported by: framework/cadenza.ck

@import "part.ck"
@import "song-context.ck"

public class RestPart extends Part
{
    float durationBeats;

    fun RestPart(int numMeasures)
    {
        initPart(null);
        4 => notesPerMeasure;
        numMeasures => numberOfMeasures;
        -1.0 => durationBeats;
    }

    fun RestPart(Patch p, int numMeasures)
    {
        initPart(p);
        4 => notesPerMeasure;
        numMeasures => numberOfMeasures;
        -1.0 => durationBeats;
    }

    fun RestPart setDurationBeats(float beats)
    {
        beats => durationBeats;
        return this;
    }

    fun float totalBeats(SongContext song)
    {
        return (durationBeats > 0.0 ? durationBeats : numberOfMeasures * 4.0);
    }

    fun dur totalDuration(SongContext song)
    {
        return totalBeats(song) * song.beat;
    }

    fun void play(SongContext song)
    {
        totalBeats(song) => float endBeats;
        if (endBeats <= 0.0) return;
        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;
        while (curRelBeat < endBeats - 1e-4) {
            if (song.restartRequested) return;
            curRelBeat + 1.0 => float nextRelBeat;
            if (nextRelBeat > endBeats) endBeats => nextRelBeat;
            song.syncPartBeat(partStartBeat, curRelBeat, nextRelBeat);
            nextRelBeat => curRelBeat;
        }
    }
}
