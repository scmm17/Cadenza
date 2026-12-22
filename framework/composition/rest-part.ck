// RestPart
// Purpose: Patchless silent Part that advances musical time for N measures.
// Imports: framework/composition/part.ck, framework/composition/song-context.ck
// Imported by: framework/cadenza.ck

@import "part.ck"
@import "song-context.ck"

public class RestPart extends Part
{
    fun RestPart(int numMeasures)
    {
        initPart(null);
        4 => notesPerMeasure;
        numMeasures => numberOfMeasures;
    }

    fun RestPart(Patch p, int numMeasures)
    {
        initPart(p);
        4 => notesPerMeasure;
        numMeasures => numberOfMeasures;
    }

    fun void play(SongContext song)
    {
        numberOfMeasures * 4 => int totalBeats;
        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;
        for (0 => int b; b < totalBeats; b++) {
            if (song.restartRequested) return;
            (b + 1) * 1.0 => float nextRelBeat;
            song.syncPartBeat(partStartBeat, curRelBeat, nextRelBeat);
            nextRelBeat => curRelBeat;
        }
    }
}
