// ScoreEvent & ScorePart
// Purpose: Scored / notated Part supporting multi-voice note strings, chords, ties, dynamics, and bar validation.
// Imports: framework/composition/part.ck, framework/composition/song-context.ck
// Imported by: framework/cadenza.ck

@import "part.ck"
@import "song-context.ck"

public class ScoreEvent
{
    int startTick;
    int durTicks;
    int midi;
    int velocity;
    float gate;

    fun ScoreEvent(int st, int dt, int m, int v, float g)
    {
        st => startTick;
        dt => durTicks;
        m => midi;
        v => velocity;
        g => gate;
    }
}

public class ScorePart extends Part
{
    // 96 ticks per quarter note: cleanly divides 4/4 (384), 8th (48), 16th (24),
    // 32nd (12), 64th (6), and triplets (h3=128, q3=64, e3=32, s3=16).
    fun static int TPQ() { return 96; }
    fun static int TICKS_PER_BAR() { return 384; }

    ScoreEvent @ events[];
    int sorted;
    int totalTicks;
    int autoMeasures;
    int defaultVelocity;
    float defaultGate;
    int transpose;
    int strictBars;
    int barErrors;
    int voiceCount;

    // Internal voice-parser state (shared across addVoice / addVoiceBars)
    int _vCursor;
    int _vBarTicks;
    int _vBarIdx;
    int _vBarValidated;
    int _vCurDur;
    int _vCurVel;
    float _vCurGate;
    int _vPendingTie;
    ScoreEvent @ _vTiedEvents[];

    fun void initScore(Patch initPatch, int numBars, int isAuto)
    {
        initPart(initPatch);
        ScoreEvent @ empty[0];
        empty @=> events;
        ScoreEvent @ emptyTies[0];
        emptyTies @=> _vTiedEvents;

        1 => sorted;
        0 => totalTicks;
        isAuto => autoMeasures;
        88 => defaultVelocity;
        0.94 => defaultGate;
        0 => transpose;
        1 => strictBars;
        0 => barErrors;
        0 => voiceCount;

        16 => notesPerMeasure;
        numBars => numberOfMeasures;
    }

    fun ScorePart(Patch initPatch)
    {
        initScore(initPatch, 0, 1);
    }

    fun ScorePart(Patch initPatch, int numBars)
    {
        initScore(initPatch, numBars, 0);
    }

    fun ScorePart(Patch initPatch, string voiceNotation)
    {
        initScore(initPatch, 0, 1);
        addVoice(voiceNotation);
    }

    fun ScorePart(Patch initPatch, int numBars, string voiceNotation)
    {
        initScore(initPatch, numBars, 0);
        addVoice(voiceNotation);
    }

    fun ScorePart setVelocity(int vel)
    {
        clampVel(vel) => defaultVelocity;
        return this;
    }

    fun ScorePart setGate(float g)
    {
        if (g < 0.05) 0.05 => g;
        if (g > 1.5) 1.5 => g;
        g => defaultGate;
        return this;
    }

    fun ScorePart setTranspose(int semis)
    {
        semis => transpose;
        return this;
    }

    fun ScorePart setStrictBars(int on)
    {
        (on != 0) => strictBars;
        return this;
    }

    // ── Static Notation Parsers ──────────────────────────────────────────────

    fun static int isDigitChar(int ch)
    {
        return ch >= '0' && ch <= '9';
    }

    fun static int parsePitch(string tok)
    {
        if (tok == null || tok.length() < 2) return -1;

        tok.charAt(0) => int letter;
        -1 => int semitone;
        if (letter == 'C' || letter == 'c') 0 => semitone;
        else if (letter == 'D' || letter == 'd') 2 => semitone;
        else if (letter == 'E' || letter == 'e') 4 => semitone;
        else if (letter == 'F' || letter == 'f') 5 => semitone;
        else if (letter == 'G' || letter == 'g') 7 => semitone;
        else if (letter == 'A' || letter == 'a') 9 => semitone;
        else if (letter == 'B' || letter == 'b') 11 => semitone;
        else return -1;

        1 => int pos;
        0 => int acc;
        while (pos < tok.length()) {
            tok.charAt(pos) => int c;
            if (c == '#') {
                acc + 1 => acc;
                pos++;
            } else if (c == 'x') {
                acc + 2 => acc;
                pos++;
            } else if (c == 'b') {
                acc - 1 => acc;
                pos++;
            } else {
                break;
            }
        }

        if (pos >= tok.length()) return -1;
        1 => int sign;
        if (tok.charAt(pos) == '-') {
            -1 => sign;
            pos++;
        }
        if (pos >= tok.length()) return -1;

        0 => int octVal;
        for (pos => int i; i < tok.length(); i++) {
            tok.charAt(i) => int d;
            if (!isDigitChar(d)) return -1;
            octVal * 10 + (d - '0') => octVal;
        }
        sign * octVal => int octave;
        (octave + 1) * 12 + semitone + acc => int midi;
        if (midi < 0 || midi > 127) return -1;
        return midi;
    }

    fun static int parseDurationAtom(string atom)
    {
        if (atom == null || atom.length() == 0) return -1;

        0 => int dots;
        atom.length() => int coreEnd;
        while (coreEnd > 0 && atom.charAt(coreEnd - 1) == '.') {
            dots++;
            coreEnd--;
        }
        if (coreEnd <= 0) return -1;

        atom.substring(0, coreEnd) => string baseStr;
        -1 => int baseTicks;
        if (baseStr == "w") 384 => baseTicks;
        else if (baseStr == "h") 192 => baseTicks;
        else if (baseStr == "q") 96 => baseTicks;
        else if (baseStr == "e") 48 => baseTicks;
        else if (baseStr == "s") 24 => baseTicks;
        else if (baseStr == "t" || baseStr == "32") 12 => baseTicks;
        else if (baseStr == "64") 6 => baseTicks;
        else if (baseStr == "h3") 128 => baseTicks;
        else if (baseStr == "q3") 64 => baseTicks;
        else if (baseStr == "e3") 32 => baseTicks;
        else if (baseStr == "s3") 16 => baseTicks;
        else return -1;

        baseTicks => int total;
        baseTicks => int inc;
        for (0 => int d; d < dots; d++) {
            inc / 2 => inc;
            if (inc < 1) return -1;
            total + inc => total;
        }
        return total;
    }

    fun static int parseDurationTicks(string durSpec)
    {
        if (durSpec == null || durSpec.length() == 0) return -1;
        0 => int total;
        0 => int start;
        for (0 => int i; i <= durSpec.length(); i++) {
            if (i == durSpec.length() || durSpec.charAt(i) == '+') {
                if (i == start) return -1;
                durSpec.substring(start, i - start) => string atom;
                parseDurationAtom(atom) => int ticks;
                if (ticks <= 0) return -1;
                total + ticks => total;
                i + 1 => start;
            }
        }
        return total > 0 ? total : -1;
    }

    fun static int parseDynamic(string tok)
    {
        if (tok == null || tok.length() < 2 || tok.charAt(0) != '@') return -1;
        tok.substring(1, tok.length() - 1) => string body;
        if (body == "ppp") return 32;
        if (body == "pp") return 45;
        if (body == "p") return 58;
        if (body == "mp") return 72;
        if (body == "mf") return 86;
        if (body == "f") return 100;
        if (body == "ff") return 114;
        if (body == "fff") return 124;

        for (0 => int i; i < body.length(); i++) {
            if (!isDigitChar(body.charAt(i))) return -1;
        }
        Std.atoi(body) => int val;
        if (val < 1) 1 => val;
        if (val > 127) 127 => val;
        return val;
    }

    // ── Event & Voice Construction ───────────────────────────────────────────

    fun void updateAutoMeasures()
    {
        if (autoMeasures && totalTicks > 0) {
            (totalTicks + TICKS_PER_BAR() - 1) / TICKS_PER_BAR() => numberOfMeasures;
        }
    }

    fun ScorePart addNote(int startTick, int durTicks, int midi, int vel, float gate)
    {
        if (durTicks <= 0 || midi < 0 || midi > 127) return this;
        if (startTick < 0) 0 => startTick;
        if (gate < 0.05) 0.05 => gate;
        if (gate > 1.5) 1.5 => gate;
        new ScoreEvent(startTick, durTicks, midi, clampVel(vel), gate) @=> ScoreEvent @ ev;
        events << ev;
        0 => sorted;
        if (startTick + durTicks > totalTicks) {
            startTick + durTicks => totalTicks;
            updateAutoMeasures();
        }
        return this;
    }

    fun ScorePart addNoteBeats(float startBeat, float durBeats, int midi, int vel)
    {
        Math.round(startBeat * TPQ()) $ int => int st;
        Math.round(durBeats * TPQ()) $ int => int dt;
        return addNote(st, dt, midi, vel, defaultGate);
    }

    fun void resetVoiceCursor(int initVel)
    {
        0 => _vCursor;
        0 => _vBarTicks;
        0 => _vBarIdx;
        0 => _vBarValidated;
        TPQ() => _vCurDur;
        clampVel(initVel) => _vCurVel;
        defaultGate => _vCurGate;
        0 => _vPendingTie;
        ScoreEvent @ emptyTies[0];
        emptyTies @=> _vTiedEvents;
        voiceCount++;
    }

    fun void validateCurrentBar(int allowEmpty)
    {
        if (allowEmpty && _vBarTicks == 0) {
            return;
        }
        if (_vBarTicks != TICKS_PER_BAR()) {
            barErrors++;
            if (strictBars) {
                <<< "ScorePart bar mismatch: voice", voiceCount, "bar", (_vBarIdx + 1),
                    "has", _vBarTicks, "ticks (expected", TICKS_PER_BAR(), ")" >>>;
            }
        }
        0 => _vBarTicks;
        _vBarIdx++;
        1 => _vBarValidated;
    }

    fun ScoreEvent findTiedEventByMidi(int midi)
    {
        if (_vTiedEvents == null) return null;
        for (0 => int i; i < _vTiedEvents.cap(); i++) {
            if (_vTiedEvents[i] != null && _vTiedEvents[i].midi == midi) {
                return _vTiedEvents[i];
            }
        }
        return null;
    }

    fun void processVoiceToken(string tok)
    {
        if (tok == null || tok.length() == 0) return;

        if (tok == "|") {
            validateCurrentBar(true);
            return;
        }

        if (tok.charAt(0) == '@') {
            parseDynamic(tok) => int dyn;
            if (dyn > 0) {
                dyn => _vCurVel;
            } else {
                <<< "ScorePart invalid dynamic token:", tok >>>;
            }
            return;
        }

        if (tok.length() > 2 && tok.substring(0, 2) == "g=") {
            Std.atof(tok.substring(2, tok.length() - 2)) => float g;
            if (g >= 0.05 && g <= 1.5) {
                g => _vCurGate;
            } else {
                <<< "ScorePart invalid gate token:", tok >>>;
            }
            return;
        }

        0 => _vBarValidated;

        // Strip trailing '~' tie marker
        0 => int tieOut;
        tok => string core;
        if (core.length() > 1 && core.charAt(core.length() - 1) == '~') {
            1 => tieOut;
            core.substring(0, core.length() - 1) => core;
        }

        // Split optional :<dur>
        -1 => int colonIdx;
        for (0 => int i; i < core.length(); i++) {
            if (core.charAt(i) == ':') {
                i => colonIdx;
                break;
            }
        }

        core => string head;
        if (colonIdx >= 0) {
            core.substring(0, colonIdx) => head;
            core.substring(colonIdx + 1, core.length() - colonIdx - 1) => string durSpec;
            parseDurationTicks(durSpec) => int parsedDur;
            if (parsedDur > 0) {
                parsedDur => _vCurDur;
            } else {
                <<< "ScorePart invalid duration in token:", tok >>>;
                return;
            }
        }

        // Rest
        if (head == "r" || head == "R") {
            ScoreEvent @ emptyTies[0];
            emptyTies @=> _vTiedEvents;
            0 => _vPendingTie;
            _vCurDur +=> _vCursor;
            _vCurDur +=> _vBarTicks;
            return;
        }

        // Pure tie continuation (~ or ~:dur)
        if (head == "~") {
            if (_vPendingTie && _vTiedEvents != null && _vTiedEvents.cap() > 0) {
                for (0 => int i; i < _vTiedEvents.cap(); i++) {
                    if (_vTiedEvents[i] != null) {
                        _vCurDur +=> _vTiedEvents[i].durTicks;
                    }
                }
            }
            if (!tieOut) {
                ScoreEvent @ emptyTies[0];
                emptyTies @=> _vTiedEvents;
                0 => _vPendingTie;
            }
            _vCurDur +=> _vCursor;
            _vCurDur +=> _vBarTicks;
            return;
        }

        // Single pitch or '+' separated chord
        ScoreEvent @ nextTies[0];
        0 => int start;
        for (0 => int i; i <= head.length(); i++) {
            if (i == head.length() || head.charAt(i) == '+') {
                if (i > start) {
                    head.substring(start, i - start) => string pitchStr;
                    parsePitch(pitchStr) => int midi;
                    if (midi >= 0) {
                        null @=> ScoreEvent @ tiedEv;
                        if (_vPendingTie) {
                            findTiedEventByMidi(midi) @=> tiedEv;
                        }
                        if (tiedEv != null) {
                            _vCurDur +=> tiedEv.durTicks;
                            if (tieOut) {
                                nextTies << tiedEv;
                            }
                        } else {
                            new ScoreEvent(_vCursor, _vCurDur, midi, _vCurVel, _vCurGate) @=> ScoreEvent @ ev;
                            events << ev;
                            0 => sorted;
                            if (tieOut) {
                                nextTies << ev;
                            }
                        }
                    } else {
                        <<< "ScorePart invalid pitch in token:", tok >>>;
                    }
                }
                i + 1 => start;
            }
        }

        nextTies @=> _vTiedEvents;
        tieOut => _vPendingTie;
        _vCurDur +=> _vCursor;
        _vCurDur +=> _vBarTicks;
    }

    fun void parseTokensIntoCursor(string notation)
    {
        if (notation == null) return;
        -1 => int tokStart;
        for (0 => int i; i <= notation.length(); i++) {
            1 => int isSep;
            if (i < notation.length()) {
                notation.charAt(i) => int ch;
                if (ch != ' ' && ch != '\t' && ch != '\n' && ch != '\r') {
                    0 => isSep;
                }
            }
            if (isSep) {
                if (tokStart >= 0) {
                    notation.substring(tokStart, i - tokStart) => string tok;
                    processVoiceToken(tok);
                    -1 => tokStart;
                }
            } else if (tokStart < 0) {
                i => tokStart;
            }
        }
    }

    fun ScorePart addVoice(string notation, int voiceVel)
    {
        resetVoiceCursor(voiceVel);
        parseTokensIntoCursor(notation);
        if (_vBarTicks > 0) {
            validateCurrentBar(true);
        }
        if (_vCursor > totalTicks) {
            _vCursor => totalTicks;
            updateAutoMeasures();
        }
        return this;
    }

    fun ScorePart addVoice(string notation)
    {
        return addVoice(notation, defaultVelocity);
    }

    fun ScorePart addVoiceBars(string bars[], int voiceVel)
    {
        if (bars == null) return this;
        resetVoiceCursor(voiceVel);
        for (0 => int b; b < bars.cap(); b++) {
            0 => _vBarValidated;
            parseTokensIntoCursor(bars[b]);
            if (!_vBarValidated || _vBarTicks > 0) {
                validateCurrentBar(false);
            }
        }
        if (_vCursor > totalTicks) {
            _vCursor => totalTicks;
            updateAutoMeasures();
        }
        return this;
    }

    fun ScorePart addVoiceBars(string bars[])
    {
        return addVoiceBars(bars, defaultVelocity);
    }

    // ── Sorting & Playback ───────────────────────────────────────────────────

    fun void ensureSorted()
    {
        if (sorted || events == null || events.cap() <= 1) {
            1 => sorted;
            return;
        }
        // Stable insertion sort preserves voice order at identical startTicks
        for (1 => int i; i < events.cap(); i++) {
            events[i] @=> ScoreEvent @ key;
            i - 1 => int j;
            while (j >= 0 && events[j].startTick > key.startTick) {
                events[j] @=> events[j + 1];
                j--;
            }
            key @=> events[j + 1];
        }
        1 => sorted;
    }

    fun dur totalDuration(SongContext song)
    {
        if (numberOfMeasures > 0) {
            return song.whole() * numberOfMeasures;
        }
        return (totalTicks * 1.0 / TPQ()) * song.beat;
    }

    fun void play(SongContext song)
    {
        ensureSorted();
        totalTicks => int endTick;
        if (numberOfMeasures > 0) {
            numberOfMeasures * TICKS_PER_BAR() => endTick;
        }
        if (endTick <= 0) return;

        song.currentSongBeat() => float partStartBeat;
        0.0 => float curRelBeat;
        endTick * 1.0 / TPQ() => float endBeats;
        for (0 => int i; i < events.cap(); i++) {
            if (song.restartRequested) return;
            events[i] @=> ScoreEvent @ ev;
            if (ev == null) continue;
            if (ev.startTick >= endTick) break;

            ev.startTick * 1.0 / TPQ() => float evStartBeats;
            if (evStartBeats > curRelBeat) {
                song.syncPartBeat(partStartBeat, curRelBeat, evStartBeats);
                if (song.restartRequested) return;
                evStartBeats => curRelBeat;
            }

            (ev.durTicks * 1.0 / TPQ()) * ev.gate => float noteBeats;
            endBeats - curRelBeat => float remainBeats;
            playNoteBeats(song, ev.midi + transpose, ev.velocity, noteBeats, remainBeats);
        }

        if (endBeats > curRelBeat && !song.restartRequested) {
            song.syncPartBeat(partStartBeat, curRelBeat, endBeats);
        }
    }
}
