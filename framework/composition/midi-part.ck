// MidiPart
// Purpose: Tick-accurate Part playing imported MidiNoteEvent arrays dynamically synced to SongContext.beat.
// Imports: framework/composition/part.ck, framework/composition/song-context.ck, framework/core/midi-file.ck
// Imported by: framework/composition/midi-importer.ck, framework/cadenza.ck

@import "part.ck"
@import "song-context.ck"
@import "../core/midi-file.ck"

public class MidiPart extends Part
{
    MidiNoteEvent @ events[];
    int ticksPerQuarter;
    int sliceStartTick;
    int sliceEndTick;
    int sourceChannel;

    float gateScale;
    float velocityScale;
    int velocityOverride;
    int transpose;

    fun MidiPart(Patch initPatch, MidiNoteEvent evs[], int tpq, int startTick, int endTick, int ch)
    {
        initPart(initPatch);
        if (evs != null) {
            evs @=> events;
        } else {
            MidiNoteEvent @ empty[0];
            empty @=> events;
        }
        (tpq > 0 ? tpq : 480) => ticksPerQuarter;
        startTick => sliceStartTick;
        (endTick > startTick ? endTick : startTick) => sliceEndTick;
        ch => sourceChannel;

        1.0 => gateScale;
        1.0 => velocityScale;
        -1 => velocityOverride;
        0 => transpose;

        sliceEndTick - sliceStartTick => int spanTicks;
        ticksPerQuarter * 4 => int barTicks;
        (spanTicks <= 0 ? 1 : (spanTicks + barTicks - 1) / barTicks) => numberOfMeasures;
        16 => notesPerMeasure;
    }

    fun MidiPart setGate(float g)
    {
        if (g < 0.05) 0.05 => g;
        if (g > 1.5) 1.5 => g;
        g => gateScale;
        return this;
    }

    fun MidiPart setVelocityScale(float s)
    {
        if (s < 0.1) 0.1 => s;
        if (s > 2.0) 2.0 => s;
        s => velocityScale;
        return this;
    }

    fun MidiPart setVelocity(int v)
    {
        if (v < 0) {
            -1 => velocityOverride;
        } else {
            clampVel(v) => velocityOverride;
        }
        return this;
    }

    fun MidiPart setTranspose(int semis)
    {
        semis => transpose;
        return this;
    }

    fun dur totalDuration(SongContext song)
    {
        if (numberOfMeasures > 0) {
            return song.whole() * numberOfMeasures;
        }
        return ((sliceEndTick - sliceStartTick) * 1.0 / ticksPerQuarter) * song.beat;
    }

    fun void play(SongContext song)
    {
        sliceEndTick - sliceStartTick => int spanTicks;
        numberOfMeasures * ticksPerQuarter * 4 => int targetEndOffset;
        if (targetEndOffset < spanTicks) {
            spanTicks => targetEndOffset;
        }
        if (targetEndOffset <= 0) return;

        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;
        targetEndOffset * 1.0 / ticksPerQuarter => float endBeats;
        for (0 => int i; i < events.cap(); i++) {
            if (song.restartRequested) return;
            events[i] @=> MidiNoteEvent @ ev;
            if (ev == null) continue;

            ev.startTick - sliceStartTick => int relStart;
            if (relStart < 0) continue;
            if (relStart >= targetEndOffset) break;

            relStart * 1.0 / ticksPerQuarter => float relStartBeats;
            if (relStartBeats > curRelBeat) {
                song.syncPartBeat(partStartBeat, curRelBeat, relStartBeats);
                if (song.restartRequested) return;
                relStartBeats => curRelBeat;
            }

            (ev.durTicks * 1.0 / ticksPerQuarter) * gateScale => float noteBeats;
            endBeats - curRelBeat => float remainBeats;
            if (song.beat > 0::samp && noteBeats * song.beat < 20::ms && remainBeats * song.beat >= 20::ms) {
                (20::ms / song.beat) => noteBeats;
            }

            0 => int vel;
            if (velocityOverride > 0) {
                velocityOverride => vel;
            } else {
                Math.round(ev.velocity * velocityScale) $ int => vel;
            }
            playNoteBeats(song, ev.midi + transpose, vel, noteBeats, remainBeats);
        }

        if (endBeats > curRelBeat && !song.restartRequested) {
            song.syncPartBeat(partStartBeat, curRelBeat, endBeats);
        }
    }
}
