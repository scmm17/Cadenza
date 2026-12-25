// Part
// Purpose: Abstract base class for modular musical parts with probability-driven rhythms.
// Imports: framework/composition/song-context.ck, framework/devices/patch.ck
// Imported by: framework/composition/fragment.ck, framework/composition/chord-progression.ck, framework/composition/melody.ck

@import "song-context.ck"
@import "../devices/patch.ck"

public class Part
{
    string midiDevice;

    int notesPerMeasure;
    int numberOfMeasures;

    float rhythmProbabilities[];
    string rhythmProbabilityStrings[];
    float rhythmProbabilityMins[];
    float rhythmProbabilityMaxs[];
    float rhythmProbabilityRanges[];
    int velocities[];
    float durations[0];
    int legato;
    float mutateProbabilityRange;
    int barMask[];

    Patch patch;

    fun void initPart(Patch initPatch)
    {
        initPatch @=> patch;
        0.0 => mutateProbabilityRange;

        string emptyStrings[0];
        float emptyFloats[0];
        int emptyMask[0];
        emptyStrings @=> rhythmProbabilityStrings;
        emptyFloats @=> rhythmProbabilityMins;
        emptyFloats @=> rhythmProbabilityMaxs;
        emptyFloats @=> rhythmProbabilityRanges;
        emptyMask @=> barMask;
    }

    fun Part(Patch initPatch)
    {
        initPart(initPatch);
    }

    fun void play(SongContext song)
    {
        <<< "Part::play() Not Implemented!!" >>>;
    }

    fun float totalBeats(SongContext song)
    {
        return numberOfMeasures * 4.0;
    }

    fun dur totalDuration(SongContext song)
    {
        return song.whole() * numberOfMeasures;
    }

    fun int clampMidi(int n)
    {
        if (n < 0) return 0;
        if (n > 127) return 127;
        return n;
    }

    fun int clampRange(int n, int lo, int hi)
    {
        if (n < lo) return lo;
        if (n > hi) return hi;
        return n;
    }

    fun int foldToRange(int midi, int lo, int hi)
    {
        if (lo > hi) return midi;
        while (midi > hi) { 12 -=> midi; }
        while (midi < lo) { 12 +=> midi; }
        return midi;
    }

    fun int clampVel(int v)
    {
        if (v < 1) return 1;
        if (v > 127) return 127;
        return v;
    }

    fun int isBarEnabled(int bar)
    {
        if (barMask == null || barMask.cap() == 0) return true;
        return barMask[bar % barMask.cap()] != 0;
    }

    fun void playNote(int midi, int vel, dur d, dur remain, int velJitter)
    {
        if (patch == null) return;
        if (remain > 0::ms && d > remain) remain => d;
        if (d < 15::ms) return;
        if (velJitter > 0) {
            vel + Math.random2(-velJitter, velJitter) => vel;
        }
        patch.noteOn(clampMidi(midi), clampVel(vel), d);
    }

    fun void playNote(int midi, int vel, dur d, dur remain)
    {
        playNote(midi, vel, d, remain, 0);
    }

    fun void playNoteBeats(SongContext song, int midi, int vel, float durBeats, float remainBeats, int velJitter)
    {
        if (patch == null) return;
        if (remainBeats > 0.0 && durBeats > remainBeats) remainBeats => durBeats;
        durBeats * song.beat => dur fallbackDur;
        (song.isBeatClockActive() ? song.clock.currentBeatDur() : song.beat) * durBeats => dur effDur;
        if (effDur < 15::ms) return;
        if (velJitter > 0) {
            vel + Math.random2(-velJitter, velJitter) => vel;
        }
        patch.noteOnBeats(clampMidi(midi), clampVel(vel), durBeats, fallbackDur);
    }

    fun void playNoteBeats(SongContext song, int midi, int vel, float durBeats, float remainBeats)
    {
        playNoteBeats(song, midi, vel, durBeats, remainBeats, 0);
    }

    fun void playProbabilityRhythm(SongContext song)
    {
        notesPerMeasure * numberOfMeasures => int numNotes;
        int notesToPlay[numNotes];
        int velocitiesToPlay[numNotes];

        for (0 => int i; i < numberOfMeasures; i++) {
            isBarEnabled(i) => int enabled;
            for (0 => int j; j < notesPerMeasure; j++) {
                false => int playNote;
                i * notesPerMeasure + j => int index;
                if (enabled) {
                    if (rhythmProbabilities.cap() > 0) {
                        rhythmProbabilities[index % rhythmProbabilities.cap()] => float prob;
                        Math.random2f(0.0, 1.0) => float rand;
                        prob > rand => playNote;
                    } else {
                        true => playNote;
                    }
                }
                if (playNote) {
                    velocities[index % velocities.cap()] => velocitiesToPlay[index];
                    generateNote(song, i, j) => int note;
                    note => notesToPlay[index];
                } else {
                    0 => velocitiesToPlay[index];
                    0 => notesToPlay[index];
                }
            }
        }
        mutateProbabilities();

        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;
        4.0 / notesPerMeasure => float stepBeats;
        for (0 => int i; i < notesToPlay.cap(); i++) {
            if (song.restartRequested) return;
            notesToPlay[i] => int note;
            if (note > 0) {
                getNextNotePosition(notesToPlay, i) => int pos;
                (pos - i) * stepBeats => float durBeats;
                if (legato) {
                    0.0 => durBeats;
                } else if (durations.cap() > 0) {
                    durations[i % durations.cap()] => float durationFactor;
                    if (durationFactor > 0.0) {
                        durationFactor * stepBeats => durBeats;
                    }
                }
                (notesToPlay.cap() - i) * stepBeats => float remainBeats;
                if (durBeats > remainBeats) {
                    remainBeats => durBeats;
                }
                if (patch != null) {
                    patch.noteOnBeats(note, velocitiesToPlay[i], durBeats, durBeats * song.beat);
                }
            }
            (i + 1) * stepBeats => float nextRelBeat;
            song.syncPartBeat(partStartBeat, curRelBeat, nextRelBeat);
            nextRelBeat => curRelBeat;
        }
    }

    fun mutateProbabilities()
    {
        if (mutateProbabilityRange == 0.0 && (rhythmProbabilityStrings == null || rhythmProbabilityStrings.cap() == 0)) {
            return;
        }
        <<< "probabilities: ", arrayToString(rhythmProbabilities) >>>;
        for (0 => int i; i < rhythmProbabilities.cap(); i++) {
            mutateProbabilityRange => float currentRange;
            if (rhythmProbabilityRanges.cap() > i && rhythmProbabilityRanges[i] >= 0.0) {
                rhythmProbabilityRanges[i] => currentRange;
            }

            if (currentRange == 0.0 ||
                (rhythmProbabilityMins.cap() > i && rhythmProbabilityMins[i] < 0.0)) {
                continue;
            }

            Math.random2f(-1.1, 1.1) => float r;
            (1.0 - Math.exp(-r * r)) * currentRange => float change;
            if (r < 0.0) {
                -change => change;
            }
            rhythmProbabilities[i] + change => change;

            if (rhythmProbabilityMins.cap() > i && rhythmProbabilityMins[i] >= 0.0) {
                if (change < rhythmProbabilityMins[i]) {
                    rhythmProbabilityMins[i] => change;
                }
            } else {
                if (change < 0.0) {
                    0.0 => change;
                }
            }

            if (rhythmProbabilityMaxs.cap() > i && rhythmProbabilityMaxs[i] >= 0.0) {
                if (change > rhythmProbabilityMaxs[i]) {
                    rhythmProbabilityMaxs[i] => change;
                }
            } else {
                if (change > 1.0) {
                    1.0 => change;
                }
            }

            change => rhythmProbabilities[i];
        }
    }

    fun string arrayToString(float a[])
    {
        "[" => string s;
        for (0 => int i; i < a.cap(); i++) {
            s + Std.ftoa(a[i], 2) => s;
            if (i < a.cap() - 1) {
                s + ", " => s;
            }
        }
        return s + "]";
    }

    // Parse a probability string in format: "prob", "prob:min:max", or "prob:min:max:range"
    fun void parseProbabilityString(string probStr, int index)
    {
        string parts[0];
        0 => int start;
        for (0 => int i; i <= probStr.length(); i++) {
            if (i == probStr.length() || probStr.charAt(i) == ':') {
                if (i > start) {
                    probStr.substring(start, i - start) => string part;
                    parts << part;
                }
                i + 1 => start;
            }
        }

        if (parts.cap() == 1) {
            Std.atof(parts[0]) => rhythmProbabilities[index];
            -1.0 => rhythmProbabilityMins[index];
            -1.0 => rhythmProbabilityMaxs[index];
            -1.0 => rhythmProbabilityRanges[index];
        } else if (parts.cap() == 3) {
            Std.atof(parts[0]) => rhythmProbabilities[index];
            Std.atof(parts[1]) => rhythmProbabilityMins[index];
            Std.atof(parts[2]) => rhythmProbabilityMaxs[index];
            -1.0 => rhythmProbabilityRanges[index];
        } else if (parts.cap() == 4) {
            Std.atof(parts[0]) => rhythmProbabilities[index];
            Std.atof(parts[1]) => rhythmProbabilityMins[index];
            Std.atof(parts[2]) => rhythmProbabilityMaxs[index];
            Std.atof(parts[3]) => rhythmProbabilityRanges[index];
        } else {
            <<< "Invalid probability string format:", probStr >>>;
            1.0 => rhythmProbabilities[index];
            -1.0 => rhythmProbabilityMins[index];
            -1.0 => rhythmProbabilityMaxs[index];
            -1.0 => rhythmProbabilityRanges[index];
        }
    }

    fun void setProbabilitiesFromStrings(string probStrings[])
    {
        probStrings @=> rhythmProbabilityStrings;

        float newProbs[probStrings.cap()];
        float newMins[probStrings.cap()];
        float newMaxs[probStrings.cap()];
        float newRanges[probStrings.cap()];

        newProbs @=> rhythmProbabilities;
        newMins @=> rhythmProbabilityMins;
        newMaxs @=> rhythmProbabilityMaxs;
        newRanges @=> rhythmProbabilityRanges;

        for (0 => int i; i < probStrings.cap(); i++) {
            parseProbabilityString(probStrings[i], i);
        }
    }

    fun int getNextNotePosition(int notes[], int noteIndex)
    {
        for (noteIndex + 1 => int i; i < notes.cap(); i++) {
            if (notes[i] > 0) {
                return i;
            }
        }
        return notes.cap();
    }

    fun int generateNote(SongContext song, int measure, int noteInMeasure)
    {
        <<< "Generate Note not implemented!" >>>;
        return song.rootNote;
    }
}
