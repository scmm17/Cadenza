// GridPart
// Purpose: Live step-grid Part base class with barMask gating, subdivision ticks, and restart handling.
// Imports: framework/composition/part.ck, framework/composition/song-context.ck
// Imported by: framework/generators/*.ck, framework/cadenza.ck

@import "part.ck"
@import "song-context.ck"

public class GridPart extends Part
{
    int subdivision;

    fun void initGrid(Patch p, int npm, int numBars, int sub)
    {
        initPart(p);
        npm => notesPerMeasure;
        numBars => numberOfMeasures;
        (sub < 1 ? 1 : sub) => subdivision;
    }

    fun void initGrid(Patch p, int npm, int numBars)
    {
        initGrid(p, npm, numBars, 1);
    }

    // Virtual lifecycle hooks for subclasses (always declare with SongContext)
    fun void onPlayStart(SongContext song) {}
    fun void onBarStart(SongContext song, int bar) {}
    fun void onBarDisabled(SongContext song, int bar) {}
    fun void onMainStep(SongContext song, int bar, int step, dur stepDur, dur remain) {}
    fun void onSubStep(SongContext song, int bar, int tick, dur tickDur, dur remain) {}

    fun void play(SongContext song)
    {
        if (notesPerMeasure <= 0 || numberOfMeasures <= 0) return;
        (subdivision < 1 ? 1 : subdivision) => int sub;
        notesPerMeasure * sub => int ticksPerBar;
        numberOfMeasures * ticksPerBar => int totalTicks;
        4.0 / ticksPerBar => float tickBeats;
        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;

        onPlayStart(song);

        for (0 => int bar; bar < numberOfMeasures; bar++) {
            onBarStart(song, bar);
            isBarEnabled(bar) => int enabled;
            if (!enabled) {
                onBarDisabled(song, bar);
            }

            for (0 => int tick; tick < ticksPerBar; tick++) {
                if (song.restartRequested) return;
                song.whole() / ticksPerBar => dur tickDur;
                song.whole() / notesPerMeasure => dur mainStepDur;
                if (enabled) {
                    (totalTicks - (bar * ticksPerBar + tick)) * tickDur => dur remain;
                    if (sub == 1 || tick % sub == 0) {
                        onMainStep(song, bar, tick / sub, mainStepDur, remain);
                    } else {
                        onSubStep(song, bar, tick, tickDur, remain);
                    }
                }
                (bar * ticksPerBar + tick + 1) * tickBeats => float nextRelBeat;
                song.syncPartBeat(partStartBeat, curRelBeat, nextRelBeat);
                nextRelBeat => curRelBeat;
            }
        }
    }
}
