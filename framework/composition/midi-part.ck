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
    MidiPitchBendEvent @ pitchBendEvents[];
    int initialPitchBend;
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
        MidiPitchBendEvent @ emptyBends[0];
        emptyBends @=> pitchBendEvents;
        8192 => initialPitchBend;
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

    fun MidiPart setPitchBendEvents(MidiPitchBendEvent pbs[], int initVal)
    {
        if (pbs != null) {
            pbs @=> pitchBendEvents;
        } else {
            MidiPitchBendEvent @ emptyBends[0];
            emptyBends @=> pitchBendEvents;
        }
        if (initVal < 0) 0 => initVal;
        if (initVal > 16383) 16383 => initVal;
        initVal => initialPitchBend;
        return this;
    }

    fun float totalBeats(SongContext song)
    {
        if (sliceEndTick > sliceStartTick) {
            return (sliceEndTick - sliceStartTick) * 1.0 / ticksPerQuarter;
        }
        return numberOfMeasures * 4.0;
    }

    fun dur totalDuration(SongContext song)
    {
        return totalBeats(song) * song.beat;
    }

    fun void play(SongContext song)
    {
        sliceEndTick - sliceStartTick => int spanTicks;
        (spanTicks > 0 ? spanTicks : numberOfMeasures * ticksPerQuarter * 4) => int targetEndOffset;
        if (targetEndOffset <= 0) return;

        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;
        targetEndOffset * 1.0 / ticksPerQuarter => float endBeats;

        if (patch != null && (pitchBendEvents.cap() > 0 || initialPitchBend != 8192)) {
            patch.sendPitchBend(initialPitchBend);
        }

        0 => int ni;
        0 => int bi;
        while (ni < events.cap() || bi < pitchBendEvents.cap()) {
            if (song.restartRequested) {
                if (patch != null && pitchBendEvents.cap() > 0) {
                    patch.resetPitchBend();
                }
                return;
            }

            // Advance past any events before sliceStartTick
            while (ni < events.cap() && (events[ni] == null || events[ni].startTick - sliceStartTick < 0)) {
                ni++;
            }
            while (bi < pitchBendEvents.cap() && (pitchBendEvents[bi] == null || pitchBendEvents[bi].tick - sliceStartTick < 0)) {
                bi++;
            }

            targetEndOffset + 1 => int nextNoteTick;
            targetEndOffset + 1 => int nextBendTick;
            if (ni < events.cap()) {
                events[ni].startTick - sliceStartTick => nextNoteTick;
                if (nextNoteTick >= targetEndOffset) {
                    events.cap() => ni;
                    targetEndOffset + 1 => nextNoteTick;
                }
            }
            if (bi < pitchBendEvents.cap()) {
                pitchBendEvents[bi].tick - sliceStartTick => nextBendTick;
                if (nextBendTick >= targetEndOffset) {
                    pitchBendEvents.cap() => bi;
                    targetEndOffset + 1 => nextBendTick;
                }
            }

            if (ni >= events.cap() && bi >= pitchBendEvents.cap()) {
                break;
            }

            // On identical ticks, dispatch pitch bend before noteOn
            if (nextBendTick <= nextNoteTick) {
                pitchBendEvents[bi] @=> MidiPitchBendEvent @ pb;
                bi++;
                nextBendTick * 1.0 / ticksPerQuarter => float relBendBeats;
                if (relBendBeats > curRelBeat) {
                    song.syncPartBeat(partStartBeat, curRelBeat, relBendBeats);
                    if (song.restartRequested) {
                        if (patch != null && pitchBendEvents.cap() > 0) {
                            patch.resetPitchBend();
                        }
                        return;
                    }
                    relBendBeats => curRelBeat;
                }
                if (patch != null) {
                    patch.sendPitchBend(pb.value);
                }
            } else {
                events[ni] @=> MidiNoteEvent @ ev;
                ni++;
                nextNoteTick * 1.0 / ticksPerQuarter => float relStartBeats;
                if (relStartBeats > curRelBeat) {
                    song.syncPartBeat(partStartBeat, curRelBeat, relStartBeats);
                    if (song.restartRequested) {
                        if (patch != null && pitchBendEvents.cap() > 0) {
                            patch.resetPitchBend();
                        }
                        return;
                    }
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
        }

        if (endBeats > curRelBeat && !song.restartRequested) {
            song.syncPartBeat(partStartBeat, curRelBeat, endBeats);
        }
    }
}
