// Patch
// Purpose: Base MIDI instrument patch abstraction with controller helpers, note/MIDI output, and polymorphic preset hooks.
// Imports: framework/core/constants.ck, framework/core/musical-clock.ck, framework/core/gui-link.ck, framework/core/yaml.ck, framework/devices/presets/preset.ck, framework/devices/presets/preset-collection.ck
// Imported by: framework/devices/*.ck, framework/devices/synth-registry.ck, framework/composition/part.ck

@import "../core/constants.ck"
@import "../core/musical-clock.ck"
@import "../core/gui-link.ck"
@import "../core/yaml.ck"
@import "presets/preset.ck"
@import "presets/preset-collection.ck"

public class SustainBusState
{
    static int held[];
    static float onsetSec[];

    fun static void ensureInit()
    {
        if (held == null) {
            int h[0];
            h @=> held;
        }
        if (onsetSec == null) {
            float o[0];
            o @=> onsetSec;
        }
    }

    fun static int isHeld(string key)
    {
        ensureInit();
        if (!held.isInMap(key)) return 0;
        return held[key] != 0;
    }

    fun static float getOnsetSec(string key)
    {
        ensureInit();
        if (!onsetSec.isInMap(key)) return -1.0;
        return onsetSec[key];
    }

    fun static void setState(string key, int isOn, float sec)
    {
        ensureInit();
        (isOn != 0) => held[key];
        sec => onsetSec[key];
    }

    fun static void clearAll()
    {
        if (held != null) held.clear();
        if (onsetSec != null) onsetSec.clear();
    }
}

public class Patch extends ClockTickListener
{
    string deviceName;
    int midiChannel;      // 0-based (0..15)
    string patchName;
    int volume;           // 0-127, -1 for unused
    int filterCutoff;     // 0-127, -1 for unused
    int filterResonance;  // 0-127, -1 for unused
    int pan;              // 0=left, 64=center, 127=right, -1 for unused
    string uiName;
    int muted;            // Effective runtime muted state (used by noteOn)
    int userMuted;        // User-toggled explicit mute state
    int program;
    int bank;
    int devIndex;         // 1-based device index (1-16)
    int activeNotes[128];
    int noteGen[128];
    int pitchBendValue;   // 14-bit 0..16383 (center = 8192)
    int sustainActive;
    int endingSustainArmed;
    int pendingOffNotes[0];
    dur pendingOffDurs[0];
    int pendingOffGens[0];
    Event noteOffScheduleEvent;
    int noteOffSchedulerRunning;
    MusicalClock @ clock;
    int beatOffNotes[0];
    float beatOffBeats[0];
    time beatOffMinTimes[0];
    int beatOffGens[0];
    float nextNoteOnDurBeats;

    MidiOut gma;
    string openedDeviceName;
    PresetCollection @ presetCollection;

    fun Patch()
    {
        127 => volume;
        -1 => filterCutoff;
        -1 => filterResonance;
        64 => pan;
        8192 => pitchBendValue;
        false => muted;
        false => userMuted;
        0 => sustainActive;
        0 => endingSustainArmed;
        -1.0 => nextNoteOnDurBeats;
        "" => openedDeviceName;
    }

    fun void openDevice()
    {
        if (deviceName != "" && deviceName != openedDeviceName) {
            gma.open(deviceName) => int status;
            deviceName => openedDeviceName;
            if (!status) {
                <<< "Failed to open", gma.name() >>>;
            }
        }
    }

    fun Patch(int v)
    {
        openDevice();
        v => volume;
        if (volume == -1) {
            127 => volume;
        }
        -1 => filterCutoff;
        -1 => filterResonance;
        64 => pan;
        8192 => pitchBendValue;
        false => muted;
        false => userMuted;
        0 => sustainActive;
        0 => endingSustainArmed;
        -1.0 => nextNoteOnDurBeats;
        updateControllers();
    }

    fun void setPreset()
    {
    }

    fun void saveConfig(YamlNode @config)
    {
        <<< "saveConfig not implemented for:", deviceName >>>;
    }

    fun void loadConfig(YamlNode @config)
    {
        <<< "loadConfig not implemented for:", deviceName >>>;
    }

    fun void loadCommonConfig(YamlNode @config)
    {
        if (config.findChild("deviceName") >= 0) {
            config.GetString("deviceName") => deviceName;
        }
        if (config.findChild("midiChannel") >= 0) {
            config.GetInt("midiChannel") => midiChannel;
        }
        if (midiChannel < 0) { 0 => midiChannel; }
        if (midiChannel > 15) { 15 => midiChannel; }
        if (config.findChild("patchName") >= 0) {
            config.GetString("patchName") => patchName;
        }
        if (config.findChild("uiName") >= 0) {
            config.GetString("uiName") => uiName;
        }
        if (config.findChild("muted") >= 0) {
            config.GetInt("muted") => userMuted;
            userMuted => muted;
        }
        if (config.findChild("volume") >= 0) {
            config.GetInt("volume") => volume;
        }
        if (config.findChild("filterCutoff") >= 0) {
            config.GetInt("filterCutoff") => filterCutoff;
        }
        if (config.findChild("filterResonance") >= 0) {
            config.GetInt("filterResonance") => filterResonance;
        }
        if (config.findChild("pan") >= 0) {
            config.GetInt("pan") => pan;
        }
        openDevice();
    }

    fun void saveCommonConfig(YamlNode @config)
    {
        config.SetString("deviceName", deviceName);
        config.SetInt("midiChannel", midiChannel);
        config.SetString("patchName", patchName);
        config.SetString("uiName", uiName);
        config.SetInt("muted", userMuted);
        config.SetInt("volume", volume);
        config.SetInt("filterCutoff", filterCutoff);
        config.SetInt("filterResonance", filterResonance);
        config.SetInt("pan", pan);
    }

    fun void setCutoff(int val)
    {
        val => filterCutoff;
        if (filterCutoff != -1) {
            sendControllerChange(CadenzaConstants.CC_CUTOFF(), filterCutoff);
        }
    }

    fun void setResonance(int val)
    {
        val => filterResonance;
        if (filterResonance != -1) {
            sendControllerChange(CadenzaConstants.CC_RESONANCE(), filterResonance);
        }
    }

    fun void setVolume(int val)
    {
        val => volume;
        if (volume != -1) {
            sendControllerChange(CadenzaConstants.CC_VOLUME(), volume);
        }
    }

    fun void setPan(int val)
    {
        val => pan;
        if (pan != -1) {
            sendControllerChange(CadenzaConstants.CC_PAN(), pan);
        }
    }

    fun void updateControllers()
    {
        setPreset();

        if (filterCutoff != -1) {
            setCutoff(filterCutoff);
        }
        if (filterResonance != -1) {
            setResonance(filterResonance);
        }
        if (pan != -1) {
            setPan(pan);
        }
        if (volume != -1) {
            setVolume(volume);
        }
    }

    fun void sendControllerChange(int controller, int value)
    {
        MidiMsg msg;
        0xB0 | midiChannel => msg.data1;
        controller => msg.data2;
        value => msg.data3;
        gma.send(msg);
    }

    fun void sendProgramChange(int bankMsb, int bankLsb, int prog)
    {
        if (bankMsb >= 0) {
            sendControllerChange(CadenzaConstants.CC_BANK_MSB(), bankMsb);
        }
        if (bankLsb >= 0) {
            sendControllerChange(CadenzaConstants.CC_BANK_LSB(), bankLsb);
        }
        MidiMsg msg;
        0xC0 | midiChannel => msg.data1;
        0 => msg.data2;
        prog => msg.data3;
        gma.send(msg);
    }

    fun void cancelPendingControllers()
    {
    }

    fun void startNoteOffScheduler()
    {
        if (noteOffSchedulerRunning) return;
        1 => noteOffSchedulerRunning;
        spork ~ noteOffDispatcherLoop();
    }

    fun void stopNoteOffScheduler()
    {
        if (!noteOffSchedulerRunning) return;
        0 => noteOffSchedulerRunning;
        noteOffScheduleEvent.broadcast();
    }

    fun void noteOffDispatcherLoop()
    {
        while (noteOffSchedulerRunning) {
            while (noteOffSchedulerRunning && pendingOffNotes.cap() == 0) {
                noteOffScheduleEvent => now;
            }
            if (!noteOffSchedulerRunning) break;
            pendingOffNotes.cap() => int count;
            for (0 => int i; i < count; i++) {
                spork ~ noteOffFun(pendingOffNotes[i], pendingOffDurs[i], pendingOffGens[i]);
            }
            pendingOffNotes.clear();
            pendingOffDurs.clear();
            pendingOffGens.clear();
        }
    }

    fun string sustainBusKey()
    {
        if (deviceName != "") {
            return deviceName + ":" + Std.itoa(midiChannel);
        }
        return "mock:" + Std.itoa(devIndex) + ":" + Std.itoa(midiChannel);
    }

    fun int hasActiveNotes()
    {
        for (0 => int n; n < 128; n++) {
            if (activeNotes[n] > 0) return true;
        }
        return false;
    }

    fun void setSustain(int on)
    {
        (on != 0) => int target;
        target => sustainActive;
        SustainBusState.setState(sustainBusKey(), target, target ? (now / 1::second) : -1.0);
        sendControllerChange(CadenzaConstants.CC_SUSTAIN(), target ? 127 : 0);
    }

    fun int isPiano()
    {
        if (uiName == "Augmented Grand Piano" ||
            uiName == "Piano V3" ||
            uiName == "CP-70 V" ||
            uiName == "Stage-73 V2" ||
            uiName == "Wurli V3") {
            return true;
        }
        if (uiName == "V3") {
            presets() @=> PresetCollection @ col;
            if (col != null && patchName != "" && col.hasPreset(patchName)) {
                col.getPreset(patchName) @=> Preset @ p;
                if (p != null) {
                    p.category => string cat;
                    return (cat == "Grand Piano" ||
                            cat == "Grand Piano & Layer" ||
                            cat == "Electric Piano" ||
                            cat == "E-Piano" ||
                            cat == "Piano & Bass & Cymbal Split " ||
                            cat == "Sympathetic Resonance");
                }
            }
            if (patchName != "") {
                if (patchName.find("Grand Piano") >= 0 ||
                    patchName.find("Upright Piano") >= 0 ||
                    patchName.find("Electric Piano") >= 0 ||
                    patchName.find("E-Piano") >= 0 ||
                    patchName.find("Honky Tonk") >= 0) {
                    return true;
                }
            }
        }
        return false;
    }

    fun void armEndingSustain()
    {
        if (endingSustainArmed) return;
        1 => endingSustainArmed;
        if (hasActiveNotes()) {
            sustainBusKey() => string bKey;
            if (!SustainBusState.isHeld(bKey)) {
                setSustain(1);
            } else {
                1 => sustainActive;
            }
        }
    }

    fun void disarmEndingSustain()
    {
        0 => endingSustainArmed;
        if (sustainActive) {
            0 => sustainActive;
            sustainBusKey() => string bKey;
            if (SustainBusState.isHeld(bKey)) {
                setSustain(0);
            }
        }
    }

    fun void attachClock(MusicalClock @ c)
    {
        detachClock();
        c @=> clock;
        if (clock != null) {
            clock.addNoteOffListener(this);
        }
    }

    fun void detachClock()
    {
        if (clock != null) {
            clock.removeNoteOffListener(this);
        }
        null @=> clock;
        beatOffNotes.clear();
        beatOffBeats.clear();
        beatOffMinTimes.clear();
        beatOffGens.clear();
    }

    fun void onClockTick(float curBeat, time curTime)
    {
        processBeatNoteOffs(curBeat, curTime);
    }

    fun void processBeatNoteOffs(float curBeat, time curTime)
    {
        for (beatOffNotes.cap() - 1 => int i; i >= 0; i--) {
            beatOffNotes[i] => int n;
            beatOffGens[i] => int g;
            if (n < 0 || n >= 128 || noteGen[n] != g) {
                beatOffNotes.erase(i);
                beatOffBeats.erase(i);
                beatOffMinTimes.erase(i);
                beatOffGens.erase(i);
                continue;
            }
            if (curBeat >= beatOffBeats[i] - 1e-6 && curTime >= beatOffMinTimes[i]) {
                beatOffNotes.erase(i);
                beatOffBeats.erase(i);
                beatOffMinTimes.erase(i);
                beatOffGens.erase(i);
                noteOff(n);
            }
        }
    }

    fun void sendAllNotesOff()
    {
        cancelPendingControllers();
        0 => endingSustainArmed;
        0 => sustainActive;
        pendingOffNotes.clear();
        pendingOffDurs.clear();
        pendingOffGens.clear();
        beatOffNotes.clear();
        beatOffBeats.clear();
        beatOffMinTimes.clear();
        beatOffGens.clear();
        for (0 => int n; n < 128; n++) {
            noteGen[n]++;
            while (activeNotes[n] > 0) {
                noteOff(n);
            }
        }
        GuiLink.sendAllNotesOff(devIndex);
        SustainBusState.setState(sustainBusKey(), 0, -1.0);
        sendControllerChange(CadenzaConstants.CC_SUSTAIN(), 0);
        sendControllerChange(CadenzaConstants.CC_ALL_SOUND_OFF(), 0);
        sendControllerChange(CadenzaConstants.CC_ALL_NOTES_OFF(), 0);
        resetPitchBend();
    }

    fun void onFragmentStart()
    {
    }

    fun void beforeNoteOn()
    {
    }

    fun float resolveDurationBeats(dur duration)
    {
        if (duration <= 0::ms) return -1.0;
        if (clock != null && clock.useBeatScheduling()) {
            clock.refBeatDur() => dur refBeat;
            if (refBeat > 0::samp) {
                return duration / refBeat;
            }
        }
        if (clock != null) {
            clock.targetBeatDur() => dur targetBeat;
            if (targetBeat > 0::samp) {
                return duration / targetBeat;
            }
        }
        if (GuiLink.clockBeatDur > 0::samp) {
            return duration / GuiLink.clockBeatDur;
        }
        return -1.0;
    }

    fun int triggerNoteOn(int note, int velocity)
    {
        nextNoteOnDurBeats => float durBeats;
        -1.0 => nextNoteOnDurBeats;
        if (muted) {
            return 0;
        }
        beforeNoteOn();
        0 => int gen;
        if (activeNotes[note] > 0) {
            noteOff(note);
        }
        noteGen[note]++;
        noteGen[note] => gen;
        1 => activeNotes[note];
        0 => int engageEndingSustain;
        if (endingSustainArmed) {
            now / 1::second => float nowSec;
            sustainBusKey() => string bKey;
            SustainBusState.isHeld(bKey) => int busHeld;
            if (!busHeld) {
                1 => engageEndingSustain;
            } else {
                SustainBusState.getOnsetSec(bKey) => float prevSec;
                if (prevSec < 0.0 || (nowSec - prevSec) > 0.025) {
                    setSustain(0);
                    1 => engageEndingSustain;
                } else {
                    1 => sustainActive;
                }
            }
        }
        GuiLink.sendNoteOn(devIndex, note, velocity, durBeats);
        MidiMsg msg;
        0x90 | midiChannel => msg.data1;
        note => msg.data2;
        velocity => msg.data3;
        gma.send(msg);
        if (engageEndingSustain) {
            setSustain(1);
        }
        return gen;
    }

    fun void scheduleWallNoteOff(int note, dur duration, int gen)
    {
        duration - 1::ms => dur offDur;
        if (offDur < 0::ms) {
            0::ms => offDur;
        }
        if (noteOffSchedulerRunning) {
            pendingOffNotes << note;
            pendingOffDurs << offDur;
            pendingOffGens << gen;
            noteOffScheduleEvent.broadcast();
        } else {
            spork ~ noteOffFun(note, offDur, gen);
        }
    }

    fun void scheduleBeatNoteOff(int note, float durBeats, dur minFloorDur, int gen)
    {
        clock.songBeat + durBeats => float offBeat;
        15::ms => dur floorDur;
        if (minFloorDur >= 0::samp && minFloorDur < floorDur) {
            minFloorDur => floorDur;
        }
        now + floorDur => time minOffTime;
        beatOffNotes << note;
        beatOffBeats << offBeat;
        beatOffMinTimes << minOffTime;
        beatOffGens << gen;
    }

    fun void noteOn(int note, int velocity, dur duration)
    {
        if (note < 0) 0 => note;
        if (note > 127) 127 => note;
        if (velocity < 1) 1 => velocity;
        if (velocity > 127) 127 => velocity;
        resolveDurationBeats(duration) => nextNoteOnDurBeats;
        triggerNoteOn(note, velocity) => int gen;
        -1.0 => nextNoteOnDurBeats;
        if (gen == 0) return;
        if (duration > 0::ms) {
            if (clock != null && clock.useBeatScheduling()) {
                clock.refBeatDur() => dur refBeat;
                if (refBeat > 0::samp) {
                    scheduleBeatNoteOff(note, duration / refBeat, duration, gen);
                } else {
                    scheduleWallNoteOff(note, duration, gen);
                }
            } else {
                scheduleWallNoteOff(note, duration, gen);
            }
        }
    }

    fun void noteOnBeats(int note, int velocity, float durBeats, dur fallbackDur)
    {
        if (clock != null && clock.useBeatScheduling()) {
            if (note < 0) 0 => note;
            if (note > 127) 127 => note;
            if (velocity < 1) 1 => velocity;
            if (velocity > 127) 127 => velocity;
            (durBeats > 0.0 ? durBeats : -1.0) => nextNoteOnDurBeats;
            triggerNoteOn(note, velocity) => int gen;
            -1.0 => nextNoteOnDurBeats;
            if (gen == 0) return;
            if (durBeats > 0.0) {
                scheduleBeatNoteOff(note, durBeats, 15::ms, gen);
            }
        } else {
            noteOn(note, velocity, fallbackDur);
        }
    }

    fun void noteOnBeats(int note, int velocity, float durBeats)
    {
        0::ms => dur fallbackDur;
        if (durBeats > 0.0) {
            (clock != null ? clock.targetBeatDur() : 500::ms) * durBeats => fallbackDur;
        }
        noteOnBeats(note, velocity, durBeats, fallbackDur);
    }

    fun void noteOff(int note)
    {
        if (note >= 0 && note < 128) {
            noteGen[note]++;
            if (activeNotes[note] > 0) {
                activeNotes[note]--;
            }
        }
        GuiLink.sendNoteOff(devIndex, note);
        MidiMsg msg;
        0x80 | midiChannel => msg.data1;
        note => msg.data2;
        0 => msg.data3;
        gma.send(msg);
    }

    // ── Live keyboard performance helpers (bypass muted & endingSustainArmed) ─
    fun void sendLiveNoteOn(int note, int velocity)
    {
        if (note < 0) 0 => note;
        if (note > 127) 127 => note;
        if (velocity < 1) 1 => velocity;
        if (velocity > 127) 127 => velocity;
        beforeNoteOn();
        GuiLink.sendNoteOn(devIndex, note, velocity);
        MidiMsg msg;
        0x90 | midiChannel => msg.data1;
        note => msg.data2;
        velocity => msg.data3;
        gma.send(msg);
    }

    fun void sendLiveNoteOff(int note)
    {
        if (note < 0) 0 => note;
        if (note > 127) 127 => note;
        GuiLink.sendNoteOff(devIndex, note);
        MidiMsg msg;
        0x80 | midiChannel => msg.data1;
        note => msg.data2;
        0 => msg.data3;
        gma.send(msg);
    }

    fun void sendLiveCC(int cc, int value)
    {
        if (cc < 0) 0 => cc;
        if (cc > 127) 127 => cc;
        if (value < 0) 0 => value;
        if (value > 127) 127 => value;
        sendControllerChange(cc, value);
    }

    fun void sendPitchBend(int value14)
    {
        if (value14 < 0) 0 => value14;
        if (value14 > 16383) 16383 => value14;
        if (muted) return;
        value14 => pitchBendValue;
        sendLivePitchBend(value14 & 0x7F, (value14 >> 7) & 0x7F);
    }

    fun void resetPitchBend()
    {
        if (pitchBendValue == 8192) return;
        8192 => pitchBendValue;
        sendLivePitchBend(0, 64);
    }

    fun void sendLivePitchBend(int lsb, int msb)
    {
        MidiMsg msg;
        0xE0 | midiChannel => msg.data1;
        lsb & 0x7F => msg.data2;
        msb & 0x7F => msg.data3;
        gma.send(msg);
    }

    fun void sendLiveChannelPressure(int pressure)
    {
        MidiMsg msg;
        0xD0 | midiChannel => msg.data1;
        pressure & 0x7F => msg.data2;
        0 => msg.data3;
        gma.send(msg);
    }

    fun void sendLivePolyPressure(int note, int pressure)
    {
        MidiMsg msg;
        0xA0 | midiChannel => msg.data1;
        note & 0x7F => msg.data2;
        pressure & 0x7F => msg.data3;
        gma.send(msg);
    }

    fun void noteOffFun(int note, dur duration, int gen)
    {
        duration => now;
        if (note >= 0 && note < 128 && noteGen[note] != gen) {
            return;
        }
        noteOff(note);
    }

    fun noteOffFun(int note, dur duration)
    {
        duration => now;
        noteOff(note);
    }

    // ── Polymorphic preset & state hooks ──────────────────────────────────────
    fun PresetCollection presets()
    {
        return presetCollection;
    }

    fun PresetCollection ensurePresets()
    {
        if (presetCollection == null) {
            presets() @=> presetCollection;
            if (presetCollection != null) {
                syncPresetCursor();
            }
        }
        return presetCollection;
    }

    fun void syncPresetCursor()
    {
        presets() @=> PresetCollection @ col;
        if (col != null) {
            col.setPresetState(patchName);
        }
    }

    fun string declaration()
    {
        return "";
    }

    fun void applyPresetObject(Preset preset, int vol)
    {
    }

    fun void stepPreset(int delta, int vol)
    {
        ensurePresets() @=> PresetCollection @ col;
        if (col == null) return;
        Preset @ preset;
        if (delta >= 0) {
            col.getNextPreset() @=> preset;
        } else {
            col.getPreviousPreset() @=> preset;
        }
        if (preset != null) {
            applyPresetObject(preset, vol);
        }
    }

    fun void stepPresetCategory(int delta, int vol)
    {
        ensurePresets() @=> PresetCollection @ col;
        if (col == null) return;
        Preset @ preset;
        if (delta >= 0) {
            col.getNextCategory() @=> preset;
        } else {
            col.getPreviousCategory() @=> preset;
        }
        if (preset != null) {
            <<< "Category:", preset.category >>>;
            applyPresetObject(preset, vol);
        }
    }

    fun int selectPresetByName(string name, int vol)
    {
        ensurePresets() @=> PresetCollection @ col;
        if (col == null) return 0;
        col.setPresetState(name);
        col.getPreset(name) @=> Preset @ preset;
        if (preset != null) {
            applyPresetObject(preset, vol);
            return 1;
        }
        return 0;
    }

    fun int stateBank() { return bank; }
    fun int stateProgram() { return program; }
    fun void copyPresetMetadataFrom(Patch @ source)
    {
        if (source == null) return;
        source.patchName => patchName;
        source.stateBank() => bank;
        source.stateProgram() => program;
        syncPresetCursor();
    }
    fun void onChannelChanged(int channel1Based) {}
    fun void reapplyLoadedPreset() {}
    fun void refreshSiblingPresets(Patch @ devices[]) {}
}
