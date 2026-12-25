// SongContext
// Purpose: Base context holding musical timing, device registry, mode flags, and virtual hooks for composition/control layers.
// Imports: framework/core/musical-clock.ck, framework/devices/patch.ck
// Imported by: framework/composition/part.ck, framework/composition/fragment.ck, framework/composition/note-collection.ck, framework/composition/melody.ck, framework/composition/chord-progression.ck, framework/composition/drum-machine.ck

@import "../core/musical-clock.ck"
@import "../devices/patch.ck"

public class SongContext
{
    string name;
    float BPM;
    float authoredBaseBpm;
    float userTempoScale;
    dur beat;
    MusicalClock @ clock;
    string timeSignature;
    int rootNote;

    Patch @ devices[16];
    Patch @ currentDevice;

    int muteMode;
    int soloMode;
    int allMode;
    int forever;
    int restartRequested;

    string currentPatchSet;
    string defaultPatchSet;
    string currentSequence;
    string defaultSequence;
    string sequenceFragments[];
    int sequenceIndex;

    // Static flags — always access qualified as SongContext.<field>
    static int debug;
    static int golden;
    static int shuttingDown;
    static int isPaused;

    fun void setBPM(float bpm)
    {
        bpm => BPM;
        60::second / bpm => beat;
    }

    fun static int isValidTimeSignature(string ts)
    {
        return (
            ts == "4:4" || ts == "3:4" || ts == "2:4" || ts == "2:2" || ts == "5:4" ||
            ts == "9:4" || ts == "3:8" || ts == "6:8" || ts == "9:8" || ts == "12:8" ||
            ts == "9:16"
        );
    }

    fun void setTimeSignature(string ts)
    {
        if (isValidTimeSignature(ts)) {
            ts => timeSignature;
        } else {
            <<< "SongContext: unsupported time signature '" + ts + "', defaulting to 4:4" >>>;
            "4:4" => timeSignature;
        }
        notifyStateChanged();
    }

    fun float beatsPerBar()
    {
        if (timeSignature == "9:4") return 9.0;
        if (timeSignature == "5:4") return 5.0;
        if (timeSignature == "3:4") return 3.0;
        if (timeSignature == "2:4") return 2.0;
        if (timeSignature == "2:2") return 4.0;
        if (timeSignature == "3:8") return 1.5;
        if (timeSignature == "6:8") return 2.0;
        if (timeSignature == "9:8") return 4.5;
        if (timeSignature == "12:8") return 6.0;
        if (timeSignature == "9:16") return 2.25;
        return 4.0;
    }

    fun dur whole() { return beat * 4; }
    fun dur half() { return beat * 2; }
    fun dur quarter() { return beat; }
    fun dur eighth() { return beat / 2; }
    fun dur sixteenth() { return beat / 4; }
    fun dur dottedQuarter() { return quarter() + eighth(); }
    fun dur dottedHalf() { return half() + quarter(); }
    fun dur tripletEighth() { return quarter() / 3; }

    fun int isBeatClockActive()
    {
        return clock != null && clock.useBeatScheduling();
    }

    fun float currentSongBeat()
    {
        return isBeatClockActive() ? clock.songBeat : 0.0;
    }

    fun float currentEffectiveBpm()
    {
        return isBeatClockActive() ? clock.bpm : BPM;
    }

    fun void setLiveBPM(float bpm)
    {
        setBPM(bpm);
    }

    fun void setTempoScale(float scale) {}

    fun int hasDynamicTempo()
    {
        return 0;
    }

    fun void advanceBeats(float beats)
    {
        if (beats > 0.0) {
            advance(beats * beat);
        }
    }

    fun void waitUntilBeat(float targetBeat) {}

    fun void syncPartBeat(float partStartBeat, float prevRelBeats, float nextRelBeats)
    {
        if (nextRelBeats <= prevRelBeats) return;
        if (isBeatClockActive()) {
            waitUntilBeat(partStartBeat + nextRelBeats);
        } else {
            advanceBeats(nextRelBeats - prevRelBeats);
        }
    }

    // ── Virtual hooks (overridden by Song) ───────────────────────────────────
    fun void advance(dur d) {}
    fun void waitIfPaused() {}
    fun void notifyStateChanged() {}
    fun void playPartOnce() {}
    fun int selectDevice(int idx) { return 0; }
    fun void setMidiThruChannel(int ch) {}
    fun void replaceDevice(int idx, Patch @ newPatch) {}
    fun void setDeviceSynth(int devIdx, string synthUiName) {}
    fun void setDeviceChannel(int devIdx, int channel) {}
    fun void setDeviceKeyboard(int devIdx, string keyboardName) {}
    fun string getDeviceKeyboard(int devIdx0) { return ""; }
    fun void setNextPreset(int volume) {}
    fun void setPreviousPreset(int volume) {}
    fun void setNextPresetCategory(int volume) {}
    fun void setPreviousPresetCategory(int volume) {}
    fun void setPresetByName(string presetName, int volume) {}
    fun void updateEffectiveMuteStates() {}
    fun void toggleMute(Patch patch) {}
    fun void toggleSoloPatch(Patch patch) {}
    fun void toggleMuteMode(int note) {}
    fun void toggleSoloMode(int note) {}
    fun void startSoloMode() {}
    fun int isPatchSoloed(Patch p) { return false; }
    fun int mutedPatchCount() { return 0; }
    fun void saveConfig() {}
    fun void loadPatchSet(string setName) {}
    fun void setPatchSetMetadata(string curName, string defName) {}
    fun void createAndSavePatchSet(string newName, string defName) {}
    fun int hasActiveSequence() { return false; }
    fun void loadSequence(string seqName) {}
    fun void setSequenceMetadata(string curName, string defName) {}
    fun void setSequenceFragments(string seqName, string frags[]) {}
    fun void pause() {}
    fun void resume() {}
    fun void restart() {}
    fun void shutdown() {}
    fun void queueFragmentByName(string fragName) {}
    fun void loopFragmentByName(string fragName) {}
}
