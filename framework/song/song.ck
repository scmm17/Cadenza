// Song
// Purpose: Top-level composition orchestrator wiring transport, Mixer, PatchSetStore, and hardware/GUI controllers.
// Imports: core/*, devices/*, composition/*, song/*, control/*
// Imported by: framework/cadenza.ck

@import "../core/constants.ck"
@import "../core/gui-link.ck"
@import "../core/yaml.ck"
@import "../devices/synth-registry.ck"
@import "../devices/midi-clock-out.ck"
@import "../composition/song-context.ck"
@import "../composition/part.ck"
@import "../composition/fragment.ck"
@import "mixer.ck"
@import "patch-set-store.ck"
@import "sequence-store.ck"
@import "../control/midi-mapper.ck"
@import "../control/keyboard-controller.ck"
@import "../control/terminal-display.ck"
@import "../control/state-broadcaster.ck"
@import "../control/launch-control.ck"
@import "../control/keyboard-control.ck"
@import "../control/osc-control.ck"

public class Song extends SongState
{
    Event pauseEvent;
    Event resumeEvent;

    // Active playback shreds (always access qualified as Song.shreds / Song.oldShreds)
    static Shred shreds[];
    static Shred oldShreds[];

    Mixer mixer;
    PatchSetStore @ patchSetStore;
    SequenceStore @ sequenceStore;
    KeyboardController @ keyboardController;
    LaunchControl @ launchControl;
    TerminalDisplay terminalDisplay;
    StateBroadcaster stateBroadcaster;
    KeyboardControl keyboardControl;
    OscControl @ oscControl;
    ClockTelemetryListener @ tempoTelemetry;
    MidiClockOut @ midiClockOuts[];
    int liveUiEnabled;
    int musicalBar;
    float musicalBeat;
    int inPlaybackLoop;

    fun Song(string songName, float bpm, int root, Fragment startFrag, Part allParts[])
    {
        initSong(songName, bpm, root, startFrag, allParts, null);
    }

    fun Song(string songName, float bpm, int root, Fragment startFrag, Patch deviceOrder[])
    {
        collectReachableParts(startFrag) @=> Part @ collected[];
        initSong(songName, bpm, root, startFrag, collected, deviceOrder);
    }

    fun Song(string songName, float bpm, int root, Fragment startFrag)
    {
        collectReachableParts(startFrag) @=> Part @ collected[];
        initSong(songName, bpm, root, startFrag, collected, null);
    }

    fun static Part[] collectReachableParts(Fragment startFrag)
    {
        Part @ out[0];
        Fragment.collectReachable(startFrag) @=> Fragment @ reachable[];
        for (Fragment f : reachable) {
            if (f == null || f.parts == null) continue;
            for (Part p : f.parts) {
                if (p == null) continue;
                false => int seen;
                for (Part existing : out) {
                    if (existing == p) {
                        true => seen;
                        break;
                    }
                }
                if (!seen) {
                    out << p;
                }
            }
        }
        return out;
    }

    fun void initSong(string songName, float bpm, int root, Fragment startFrag, Part allParts[], Patch deviceOrder[])
    {
        songName => name;
        "Default" => currentPatchSet;
        "Default" => defaultPatchSet;
        "Random" => currentSequence;
        "Random" => defaultSequence;
        string emptySeq[0];
        emptySeq @=> sequenceFragments;
        0 => sequenceIndex;
        0 => inPlaybackLoop;
        MusicalClock.clampBpm(bpm) => authoredBaseBpm;
        1.0 => userTempoScale;
        new MusicalClock() @=> clock;
        clock.setSlewMs(40.0);
        clock.setImmediateBpm(authoredBaseBpm);
        clock.pause();
        new ClockTelemetryListener(clock) @=> tempoTelemetry;
        clock.addNoteOffListener(tempoTelemetry);
        MidiClockOut @ emptyClockOuts[0];
        emptyClockOuts @=> midiClockOuts;
        GuiLink.bindClock(clock);
        setBPM(bpm);
        "4:4" => timeSignature;
        root => rootNote;
        allParts @=> parts;
        startFrag @=> startFragment;
        startFrag @=> currentFragment;
        null @=> queuedFragment;
        null @=> loopFragment;
        false => SongContext.debug;
        false => SongContext.shuttingDown;
        false => SongContext.golden;
        false => muteMode;
        true => soloMode;
        false => allMode;
        1 => SongContext.isPaused;
        0 => restartRequested;
        1 => liveUiEnabled;
        0 => musicalBar;
        0.0 => musicalBeat;
        GuiLink.resetClock();

        Shred emptyShreds[0];
        emptyShreds @=> shreds;
        Shred emptyOldShreds[0];
        emptyOldShreds @=> oldShreds;

        initDevices(deviceOrder);
        clock.start();
        if (startFrag != null) {
            startFrag.parts @=> currentParts;
        }

        new PatchSetStore(this) @=> patchSetStore;
        new KeyboardController(this) @=> keyboardController;
        new LaunchControl(this) @=> launchControl;
        new OscControl(this) @=> oscControl;

        patchSetStore.loadConfig();

        new SequenceStore(this) @=> sequenceStore;
        sequenceStore.loadDefaultSequence();
        getInitialFragment() @=> Fragment @ initFrag;
        if (initFrag != null) {
            initFrag @=> currentFragment;
            initFrag.parts @=> currentParts;
            applyFragmentTempo(initFrag, initFrag.repeatCount <= 1);
        }

        spork ~ launchControl.startEventLoop();
        spork ~ keyboardControl.keyboardLoop(this);
        spork ~ oscControl.oscControlLoop();

        notifyStateChanged();
    }

    fun void initDevicesFromParts()
    {
        initDevices(null);
    }

    fun void initDevices(Patch deviceOrder[])
    {
        if (deviceOrder != null) {
            for (Patch orderedPatch : deviceOrder) {
                if (orderedPatch == null) continue;
                for (0 => int j; j < devices.cap(); j++) {
                    if (devices[j] == null) {
                        orderedPatch @=> devices[j];
                        (j + 1) => orderedPatch.devIndex;
                        break;
                    }
                    if (devices[j] == orderedPatch ||
                        (orderedPatch.deviceName == devices[j].deviceName &&
                         orderedPatch.midiChannel == devices[j].midiChannel)) {
                        (j + 1) => orderedPatch.devIndex;
                        break;
                    }
                }
            }
        }
        if (parts != null) {
            for (Part part : parts) {
                if (part == null || part.patch == null) continue;
                part.patch @=> Patch patch;
                for (0 => int j; j < devices.cap(); j++) {
                    if (devices[j] == null) {
                        patch @=> devices[j];
                        (j + 1) => patch.devIndex;
                        break;
                    }
                    if (patch.deviceName == devices[j].deviceName &&
                        patch.midiChannel == devices[j].midiChannel) {
                        devices[j] @=> part.patch;
                        (j + 1) => patch.devIndex;
                        break;
                    }
                }
            }
        }
        if (devices[0] != null) {
            devices[0] @=> currentDevice;
        }
        for (0 => int i; i < devices.cap(); i++) {
            if (devices[i] != null) {
                (i + 1) => devices[i].devIndex;
                devices[i].syncPresetCursor();
                if (clock != null) {
                    devices[i].attachClock(clock);
                }
                devices[i].startNoteOffScheduler();
            }
        }
    }

    fun void notifyStateChanged()
    {
        if (!liveUiEnabled) return;
        terminalDisplay.printDevices(this);
        terminalDisplay.writeDashboardMarkdown(this);
        stateBroadcaster.broadcastState(this);
    }

    // ── Patch-set persistence delegates ──────────────────────────────────────
    fun void loadConfig() { if (patchSetStore != null) patchSetStore.loadConfig(); }
    fun void saveConfig() { if (patchSetStore != null) patchSetStore.saveConfig(); }
    fun void createAndSavePatchSet(string newName, string defName) { if (patchSetStore != null) patchSetStore.createAndSavePatchSet(newName, defName); }
    fun void loadPatchSet(string setName) { if (patchSetStore != null) patchSetStore.loadPatchSet(setName); }
    fun void setPatchSetMetadata(string curName, string defName) { if (patchSetStore != null) patchSetStore.setPatchSetMetadata(curName, defName); }

    // ── Sequence management ──────────────────────────────────────────────────
    fun int hasActiveSequence()
    {
        return (currentSequence != "" && currentSequence != "Random"
            && sequenceFragments != null && sequenceFragments.cap() > 0);
    }

    fun Fragment findNextValidSequenceFragment(int startIdx)
    {
        if (sequenceFragments == null) return null;
        for (startIdx => int i; i < sequenceFragments.cap(); i++) {
            findFragmentByName(sequenceFragments[i]) @=> Fragment f;
            if (f != null) {
                i => sequenceIndex;
                return f;
            }
        }
        sequenceFragments.cap() => sequenceIndex;
        return null;
    }

    fun Fragment getInitialFragment()
    {
        if (hasActiveSequence()) {
            findNextValidSequenceFragment(0) @=> Fragment f;
            if (f != null) return f;
        }
        return startFragment;
    }

    fun Fragment advanceSequenceFragment()
    {
        if (!hasActiveSequence()) return null;
        return findNextValidSequenceFragment(sequenceIndex + 1);
    }

    fun void setSequenceFragments(string seqName, string frags[])
    {
        if (seqName == "" || seqName == "Random" || frags == null || frags.cap() == 0) {
            "Random" => currentSequence;
            string empty[0];
            empty @=> sequenceFragments;
            0 => sequenceIndex;
            if (!inPlaybackLoop && startFragment != null) {
                startFragment @=> currentFragment;
                1 => startFragment.currentRepeat;
            }
        } else {
            seqName => currentSequence;
            frags @=> sequenceFragments;
            if (inPlaybackLoop) {
                -1 => sequenceIndex;
            } else {
                0 => sequenceIndex;
                getInitialFragment() @=> Fragment @ initFrag;
                if (initFrag != null) {
                    initFrag @=> currentFragment;
                    1 => initFrag.currentRepeat;
                }
            }
        }
        notifyStateChanged();
    }

    fun void loadSequence(string seqName)
    {
        if (sequenceStore != null) {
            sequenceStore.loadSequence(seqName);
        }
        if (inPlaybackLoop && hasActiveSequence()) {
            -1 => sequenceIndex;
        } else {
            0 => sequenceIndex;
            if (!inPlaybackLoop) {
                getInitialFragment() @=> Fragment @ initFrag;
                if (initFrag != null) {
                    initFrag @=> currentFragment;
                    1 => initFrag.currentRepeat;
                }
            }
        }
        notifyStateChanged();
    }

    fun void setSequenceMetadata(string curName, string defName)
    {
        if (sequenceStore != null) {
            sequenceStore.setSequenceMetadata(curName, defName);
        } else {
            if (curName != "") { curName => currentSequence; }
            if (defName != "") { defName => defaultSequence; }
        }
        notifyStateChanged();
    }

    // ── Device registry & switching ──────────────────────────────────────────
    fun Patch createEmptyPatchForSynth(string synthUiName) { return SynthRegistry.createEmpty(synthUiName); }
    fun Patch createDefaultPatchForSynth(string synthUiName, int midiChan, int vol) { return SynthRegistry.createDefault(synthUiName, midiChan, vol); }
    fun int findFirstUnusedMidiChannel(int excludeIdx, string synthUiName, int maxChannels) { return SynthRegistry.findFirstUnusedChannel(devices, excludeIdx, synthUiName, maxChannels); }
    fun int resolveMidiChannelForSynth(int idx, string synthUiName) { return SynthRegistry.resolveMidiChannel(devices, idx, synthUiName); }

    fun void setMidiThruChannel(int ch)
    {
    }

    fun void setDeviceKeyboard(int devIdx, string keyboardName)
    {
        if (keyboardController != null) {
            keyboardController.setDeviceKeyboard(devIdx - 1, keyboardName);
        }
        notifyStateChanged();
    }

    fun string getDeviceKeyboard(int devIdx0)
    {
        if (keyboardController != null) {
            return keyboardController.getKeyboardForDevice(devIdx0);
        }
        return "";
    }

    fun int selectDevice(int idx)
    {
        if (idx < 0 || idx >= devices.cap() || devices[idx] == null) {
            return 0;
        }
        devices[idx] @=> currentDevice;
        currentDevice.syncPresetCursor();
        return 1;
    }

    fun void replacePatchInParts(Part @ list[], Patch @ oldPatch, Patch @ newPatch, int devIdx1Based)
    {
        if (list == null) return;
        for (Part part : list) {
            if (part != null && (part.patch == oldPatch || (part.patch != null && part.patch.devIndex == devIdx1Based))) {
                newPatch @=> part.patch;
            }
        }
    }

    fun void replaceDevice(int idx, Patch @ newPatch)
    {
        if (idx < 0 || idx >= devices.cap() || newPatch == null) return;
        if (keyboardController != null) {
            keyboardController.onBeforeDeviceChange(idx);
        }
        devices[idx] @=> Patch @ oldPatch;
        if (oldPatch != null && oldPatch != newPatch) {
            oldPatch.detachClock();
            oldPatch.stopNoteOffScheduler();
        }
        (idx + 1) => newPatch.devIndex;
        newPatch @=> devices[idx];
        if (clock != null) {
            newPatch.attachClock(clock);
        }
        newPatch.startNoteOffScheduler();

        if (currentDevice == oldPatch) {
            newPatch @=> currentDevice;
        }
        if (keyboardController != null) {
            keyboardController.onAfterDeviceChange(idx);
        }

        mixer.replacePatchReference(oldPatch, newPatch);
        replacePatchInParts(parts, oldPatch, newPatch, idx + 1);
        replacePatchInParts(currentParts, oldPatch, newPatch, idx + 1);

        Fragment.collectReachable(startFragment) @=> Fragment @ reachable[];
        for (Fragment f : reachable) {
            replacePatchInParts(f.parts, oldPatch, newPatch, idx + 1);
        }
    }

    fun void setDeviceSynth(int devIdx, string synthUiName)
    {
        devIdx - 1 => int idx;
        if (idx < 0 || idx >= devices.cap() || devices[idx] == null) return;
        devices[idx] @=> Patch @ oldPatch;
        if (oldPatch.uiName == synthUiName) {
            selectDevice(idx);
            notifyStateChanged();
            return;
        }
        resolveMidiChannelForSynth(idx, synthUiName) => int targetMidiChannel;
        if (targetMidiChannel < 0) {
            0 => targetMidiChannel;
        }
        null @=> Patch @ sharedPatch;
        for (0 => int i; i < devices.cap(); i++) {
            if (i != idx && devices[i] != null && devices[i].uiName == synthUiName && devices[i].midiChannel == targetMidiChannel) {
                devices[i] @=> sharedPatch;
                break;
            }
        }
        oldPatch.sendAllNotesOff();
        createDefaultPatchForSynth(synthUiName, targetMidiChannel, oldPatch.volume) @=> Patch @ newPatch;
        if (newPatch == null) return;
        targetMidiChannel => newPatch.midiChannel;
        oldPatch.volume => newPatch.volume;
        oldPatch.filterCutoff => newPatch.filterCutoff;
        oldPatch.filterResonance => newPatch.filterResonance;
        oldPatch.pan => newPatch.pan;
        oldPatch.userMuted => newPatch.userMuted;
        oldPatch.muted => newPatch.muted;
        if (sharedPatch != null && sharedPatch.patchName != "") {
            newPatch.selectPresetByName(sharedPatch.patchName, newPatch.volume);
        }
        replaceDevice(idx, newPatch);
        selectDevice(idx);
        newPatch.updateControllers();
        notifyStateChanged();
    }

    fun void setDeviceChannel(int devIdx, int channel)
    {
        devIdx - 1 => int idx;
        if (idx < 0 || idx >= devices.cap() || devices[idx] == null) return;
        if (channel < 1) { 1 => channel; }
        if (channel > 16) { 16 => channel; }
        channel - 1 => int newMidiChannel;
        devices[idx] @=> Patch @ p;
        if (p.midiChannel == newMidiChannel) {
            selectDevice(idx);
            notifyStateChanged();
            return;
        }
        if (keyboardController != null) {
            keyboardController.onBeforeDeviceChange(idx);
        }
        p.sendAllNotesOff();
        newMidiChannel => p.midiChannel;
        p.onChannelChanged(channel);
        if (keyboardController != null) {
            keyboardController.onAfterDeviceChange(idx);
        }
        selectDevice(idx);
        p.updateControllers();
        notifyStateChanged();
    }

    // ── Transport & fragment scheduling ──────────────────────────────────────
    fun void setBPM(float bpm)
    {
        MusicalClock.clampBpm(bpm) => float clamped;
        clamped => BPM;
        60::second / clamped => beat;
        (authoredBaseBpm > 0.0 ? MusicalClock.clampScale(clamped / authoredBaseBpm) : 1.0) => userTempoScale;
        if (clock != null) {
            clock.setUserTempoScale(userTempoScale, clamped);
        }
        GuiLink.onBpmChanged(beat);
    }

    fun void setLiveBPM(float bpm)
    {
        setBPM(bpm);
        GuiLink.sendTempoUpdate(currentEffectiveBpm(), BPM, userTempoScale);
    }

    fun void setTempoScale(float scale)
    {
        MusicalClock.clampScale(scale) => float sc;
        (authoredBaseBpm > 0.0 ? authoredBaseBpm : 120.0) * sc => float targetBase;
        setBPM(targetBase);
    }

    fun void applyFragmentTempo(Fragment @ frag, int isFinalRepeat)
    {
        if (clock == null) return;
        (authoredBaseBpm > 0.0 ? authoredBaseBpm : BPM) => float songBase;
        currentSongBeat() => float fragBaseBeat;
        null @=> TempoMap @ activeMap;
        songBase => float staticBpm;
        1.0 => float fScale;
        if (frag != null) {
            if (frag.tempoScale > 0.0) {
                frag.tempoScale => fScale;
            }
            if (frag.tempoMap != null && !frag.tempoMap.isEmpty()) {
                if (frag.tempoMap.scope == TempoScope.FINAL_PASS_ONLY() && !isFinalRepeat) {
                    frag.tempoMap.bpmAt(0.0, songBase) => staticBpm;
                } else {
                    frag.tempoMap @=> activeMap;
                }
            }
        }
        clock.setFragmentTempo(activeMap, fragBaseBeat, staticBpm, fScale);
    }

    fun int hasDynamicTempo()
    {
        if (startFragment == null) return 0;
        Fragment.collectReachable(startFragment) @=> Fragment @ reachable[];
        for (0 => int i; i < reachable.cap(); i++) {
            if (reachable[i] != null && reachable[i].hasTempoOverride()) {
                return 1;
            }
        }
        return 0;
    }

    fun MidiClockOut addMidiClockOutput(string midiDeviceName)
    {
        new MidiClockOut() @=> MidiClockOut @ mc;
        mc.open(midiDeviceName);
        attachMidiClockOutput(mc);
        return mc;
    }

    fun void attachMidiClockOutput(MidiClockOut @ mc)
    {
        if (mc == null) return;
        if (midiClockOuts == null) {
            MidiClockOut @ emptyClockOuts[0];
            emptyClockOuts @=> midiClockOuts;
        }
        midiClockOuts << mc;
        if (clock != null) {
            clock.addNoteOffListener(mc);
        }
    }

    fun void pause()
    {
        1 => SongContext.isPaused;
        if (clock != null) {
            clock.pause();
        }
        if (midiClockOuts != null) {
            for (0 => int i; i < midiClockOuts.cap(); i++) {
                if (midiClockOuts[i] != null) midiClockOuts[i].onStop();
            }
        }
        GuiLink.pauseClock();
        for (0 => int i; i < devices.cap(); i++) {
            if (devices[i] != null) {
                devices[i].sendAllNotesOff();
            }
        }
        pauseEvent.broadcast();
        notifyStateChanged();
    }

    fun void resume()
    {
        0 => SongContext.isPaused;
        if (clock != null) {
            clock.resume();
        }
        if (midiClockOuts != null) {
            for (0 => int i; i < midiClockOuts.cap(); i++) {
                if (midiClockOuts[i] != null) midiClockOuts[i].onPlay(currentSongBeat());
            }
        }
        GuiLink.resumeClock();
        resumeEvent.broadcast();
        notifyStateChanged();
    }

    fun void advanceBeats(float beats)
    {
        if (beats <= 0.0) return;
        if (isBeatClockActive()) {
            waitUntilBeat(clock.songBeat + beats);
        } else {
            advance(beats * beat);
        }
    }

    fun void waitUntilBeat(float targetBeat)
    {
        if (!isBeatClockActive()) {
            return;
        }
        while (clock.songBeat < targetBeat - 1e-6) {
            if (restartRequested || !clock.running) break;
            if (SongContext.isPaused) {
                resumeEvent => now;
                if (restartRequested || !clock.running) break;
                continue;
            }
            clock.tickEvent => now;
        }
    }

    fun void advance(dur d)
    {
        now + d => time target;
        while (now < target) {
            if (restartRequested) break;

            target - now => dur remain;

            if (SongContext.isPaused) {
                resumeEvent => now;
                if (restartRequested) break;
                now + remain => target;
                target - now => remain;
            }

            if (remain <= 0::samp) break;

            if (remain > 20::ms) {
                20::ms => now;
            } else {
                remain => now;
            }
        }
    }

    fun void restart()
    {
        1 => restartRequested;
        null @=> queuedFragment;
        null @=> loopFragment;
        0 => sequenceIndex;
        getInitialFragment() @=> Fragment @ initFrag;
        if (initFrag != null) {
            initFrag @=> currentFragment;
            1 => initFrag.currentRepeat;
        }
        pause();
        0 => musicalBar;
        0.0 => musicalBeat;
        if (clock != null) {
            clock.resetBeat();
        }
        if (midiClockOuts != null) {
            for (0 => int i; i < midiClockOuts.cap(); i++) {
                if (midiClockOuts[i] != null) midiClockOuts[i].onReset();
            }
        }
        applyFragmentTempo(initFrag, initFrag != null && initFrag.repeatCount <= 1);
        GuiLink.resetClock();
        if (shreds != null) {
            for (0 => int i; i < shreds.cap(); i++) {
                if (shreds[i] != null) shreds[i].exit();
            }
        }
        if (oldShreds != null) {
            for (0 => int i; i < oldShreds.cap(); i++) {
                if (oldShreds[i] != null) oldShreds[i].exit();
            }
        }
        resumeEvent.broadcast();
    }

    fun Fragment findFragmentByName(string fragName)
    {
        if (startFragment == null || fragName == "") return null;
        Fragment.collectReachable(startFragment) @=> Fragment @ queue[];
        for (Fragment f : queue) {
            if (f.name == fragName) {
                return f;
            }
        }
        return null;
    }

    fun void queueFragmentByName(string fragName)
    {
        if (fragName == "") {
            null @=> queuedFragment;
            return;
        }
        findFragmentByName(fragName) @=> Fragment f;
        if (f != null) {
            f @=> queuedFragment;
        }
    }

    fun void loopFragmentByName(string fragName)
    {
        if (fragName == "") {
            null @=> loopFragment;
            return;
        }
        findFragmentByName(fragName) @=> Fragment f;
        if (f == null) return;
        if (loopFragment == f) {
            null @=> loopFragment;
        } else {
            f @=> loopFragment;
            null @=> queuedFragment;
        }
    }

    fun void shutdown()
    {
        <<< "Shutting Down" >>>;
        CadenzaConstants.LC_SELECT_BASE() => int selBase;
        CadenzaConstants.LC_MUTE_BASE() => int muteBase;
        CadenzaConstants.LC_LED_GREEN() => int green;
        CadenzaConstants.LC_LED_RED() => int red;

        if (launchControl != null) {
            launchControl.setActiveSelectionLED(0, selBase, 0, green);
        }
        if (soloMode) {
            toggleSoloMode(CadenzaConstants.LC_SOLO_MODE());
        }
        if (muteMode) {
            toggleMuteMode(CadenzaConstants.LC_MUTE_MODE());
        }
        if (launchControl != null) {
            launchControl.setActiveMutedLED(0, muteBase, red);
            launchControl.setLED(0, CadenzaConstants.LC_MUTE_MODE(), green, false);
            launchControl.setLED(0, CadenzaConstants.LC_SOLO_MODE(), green, false);
        }
        if (keyboardController != null) {
            keyboardController.shutdown();
        }
        GuiLink.unbindClock();
        if (midiClockOuts != null) {
            for (0 => int i; i < midiClockOuts.cap(); i++) {
                if (midiClockOuts[i] != null) {
                    midiClockOuts[i].onStop();
                    if (clock != null) clock.removeNoteOffListener(midiClockOuts[i]);
                }
            }
        }
        if (clock != null) {
            if (tempoTelemetry != null) {
                clock.removeNoteOffListener(tempoTelemetry);
            }
            clock.stop();
        }
        for (Patch device : devices) {
            if (device != null) {
                device.detachClock();
                device.sendAllNotesOff();
                device.stopNoteOffScheduler();
            }
        }

        if (SongContext.debug) {
            <<< "Stopping shreds" >>>;
        }
        if (shreds != null) {
            for (Shred shred : shreds) {
                if (shred != null) shred.exit();
            }
        }
        if (oldShreds != null) {
            for (Shred shred : oldShreds) {
                if (shred != null) shred.exit();
            }
        }
        true => SongContext.shuttingDown;
        me.exit();
    }

    // ── Preset delegates ─────────────────────────────────────────────────────
    fun void syncSharedPatchMetadata(Patch @ source)
    {
        if (source == null) return;
        for (0 => int i; i < devices.cap(); i++) {
            devices[i] @=> Patch @ other;
            if (other != null && other != source
                && other.uiName == source.uiName
                && other.midiChannel == source.midiChannel) {
                other.copyPresetMetadataFrom(source);
            }
        }
    }

    fun void applyMoogPreset(int b, int p, int volume)
    {
        if (currentDevice == null || currentDevice.uiName != "Moog") return;
        currentDevice $ MoogMessenger @=> MoogMessenger @ moog;
        moog.applyBankProgram(b, p, volume);
        syncSharedPatchMetadata(currentDevice);
    }

    fun setNextPreset(int volume)
    {
        if (currentDevice != null) {
            currentDevice.stepPreset(1, volume);
            syncSharedPatchMetadata(currentDevice);
        }
    }

    fun setNextPresetCategory(int volume)
    {
        if (currentDevice != null) {
            currentDevice.stepPresetCategory(1, volume);
            syncSharedPatchMetadata(currentDevice);
        }
    }

    fun setPreviousPreset(int volume)
    {
        if (currentDevice != null) {
            currentDevice.stepPreset(-1, volume);
            syncSharedPatchMetadata(currentDevice);
        }
    }

    fun setPreviousPresetCategory(int volume)
    {
        if (currentDevice != null) {
            currentDevice.stepPresetCategory(-1, volume);
            syncSharedPatchMetadata(currentDevice);
        }
    }

    fun void setPresetByName(string presetName, int volume)
    {
        if (currentDevice == null) return;
        if (!currentDevice.selectPresetByName(presetName, volume)) {
            currentDevice.refreshSiblingPresets(devices);
        }
        syncSharedPatchMetadata(currentDevice);
    }

    // ── Mixer delegates ──────────────────────────────────────────────────────
    fun void updateEffectiveMuteStates() { mixer.updateEffectiveMuteStates(devices); }
    fun void startMuteMode() { true => muteMode; }
    fun void endMuteMode() { false => muteMode; mixer.clearAllMutes(devices); }
    fun void mutePatch(Patch patch) { mixer.mutePatch(patch, devices); }
    fun void unMutePatch(Patch patch) { mixer.unMutePatch(patch, devices); }
    fun void startSoloMode() { true => soloMode; }
    fun void endSoloMode() { false => soloMode; mixer.unsetSoloPatch(devices); }
    fun void setSoloPatch(Patch patch) { mixer.setSoloPatch(patch, devices); }
    fun void unsetSoloPatch() { mixer.unsetSoloPatch(devices); }
    fun void toggleMute(Patch patch) { mixer.toggleMute(patch, devices); }
    fun void toggleSoloPatch(Patch patch) { mixer.toggleSoloPatch(patch, devices); }
    fun int isPatchSoloed(Patch p) { return mixer.soloPatch == p; }
    fun int mutedPatchCount() { return mixer.mutedPatches.cap(); }

    fun void toggleMuteMode(int note)
    {
        if (soloMode) {
            endSoloMode();
        }
        if (muteMode) {
            endMuteMode();
        } else {
            startMuteMode();
        }
    }

    fun void toggleSoloMode(int note)
    {
        if (muteMode) {
            endMuteMode();
        }
        if (soloMode) {
            endSoloMode();
        } else {
            startSoloMode();
        }
    }

    fun int hasNextValidSequenceFragment(int startIdx)
    {
        if (sequenceFragments == null) return false;
        for (startIdx => int i; i < sequenceFragments.cap(); i++) {
            if (findFragmentByName(sequenceFragments[i]) != null) {
                return true;
            }
        }
        return false;
    }

    fun int isFinalPassOfSong()
    {
        if (forever || queuedFragment != null || loopFragment != null) {
            return false;
        }
        if (startFragment == null) {
            return (parts != null);
        }
        if (currentFragment == null) {
            return false;
        }
        if (currentFragment.currentRepeat < currentFragment.repeatCount) {
            return false;
        }
        if (hasActiveSequence()) {
            return !hasNextValidSequenceFragment(sequenceIndex + 1);
        }
        if (currentFragment.nextFragments != null) {
            for (0 => int i; i < currentFragment.nextFragments.cap(); i++) {
                currentFragment.nextFragments[i] @=> FragmentTransition @ t;
                if (t != null && t.nextFragment != null && t.probability > 0.0) {
                    return false;
                }
            }
        }
        return true;
    }

    fun void armEndingSustainForFinalBar()
    {
        if (!isFinalPassOfSong()) return;
        for (0 => int i; i < devices.cap(); i++) {
            if (devices[i] != null && !devices[i].muted && devices[i].isPiano()) {
                devices[i].armEndingSustain();
            }
        }
    }

    fun int hasActiveEndingSustain()
    {
        for (0 => int i; i < devices.cap(); i++) {
            if (devices[i] != null && devices[i].sustainActive != 0) {
                return true;
            }
        }
        return false;
    }

    fun void disarmEndingSustainAll()
    {
        for (0 => int i; i < devices.cap(); i++) {
            if (devices[i] != null) {
                devices[i].disarmEndingSustain();
            }
        }
    }

    fun void holdEndingSustainTail()
    {
        for (0 => int i; i < devices.cap(); i++) {
            if (devices[i] != null) {
                0 => devices[i].endingSustainArmed;
            }
        }
        for (0 => int beatIdx; beatIdx < 8; beatIdx++) {
            quarter() => dur beatDur;
            now + beatDur => time target;
            while (now < target) {
                if (restartRequested || SongContext.isPaused || !hasActiveEndingSustain()) {
                    return;
                }
                target - now => dur rem;
                if (rem > 20::ms) {
                    advance(20::ms);
                } else {
                    advance(rem);
                }
            }
        }
        if (restartRequested || SongContext.isPaused) return;
        disarmEndingSustainAll();
        now + 200::ms => time decayTarget;
        while (now < decayTarget) {
            if (restartRequested || SongContext.isPaused) return;
            decayTarget - now => dur rem;
            if (rem > 20::ms) {
                advance(20::ms);
            } else {
                advance(rem);
            }
        }
    }

    // ── Playback loop ────────────────────────────────────────────────────────
    fun void play()
    {
        while (true) {
            while (SongContext.isPaused) {
                resumeEvent => now;
            }
            0 => restartRequested;
            0 => musicalBar;
            0.0 => musicalBeat;
            if (clock != null) {
                clock.resetBeat();
            }
            GuiLink.resetClock();
            if (startFragment != null) {
                1 => inPlaybackLoop;
                for (getInitialFragment() @=> Fragment frag;
                     frag != null;
                     playFragment(frag) @=> frag) {
                    while (SongContext.isPaused) {
                        resumeEvent => now;
                        if (restartRequested) break;
                    }
                    if (restartRequested) break;
                    frag @=> currentFragment;
                }
                0 => inPlaybackLoop;
                if (!restartRequested) {
                    if (shreds != null) {
                        for (0 => int i; i < shreds.cap(); i++) {
                            if (shreds[i] != null) shreds[i].exit();
                        }
                    }
                    if (oldShreds != null) {
                        for (0 => int i; i < oldShreds.cap(); i++) {
                            if (oldShreds[i] != null) oldShreds[i].exit();
                        }
                    }
                    if (hasActiveEndingSustain()) {
                        holdEndingSustainTail();
                    }
                    disarmEndingSustainAll();
                    0 => sequenceIndex;
                    getInitialFragment() @=> Fragment @ initFrag;
                    if (initFrag != null) {
                        initFrag @=> currentFragment;
                        1 => initFrag.currentRepeat;
                    }
                    0 => musicalBar;
                    0.0 => musicalBeat;
                    if (clock != null) {
                        clock.resetBeat();
                    }
                    applyFragmentTempo(initFrag, initFrag != null && initFrag.repeatCount <= 1);
                    GuiLink.resetClock();
                    if (!SongContext.shuttingDown) {
                        GuiLink.sendSongEnded();
                    }
                    pause();
                    continue;
                }
                disarmEndingSustainAll();
            } else if (parts != null) {
                while (SongContext.isPaused) {
                    resumeEvent => now;
                    if (restartRequested) break;
                }
                if (!restartRequested) {
                    playParts();
                    if (!restartRequested) {
                        if (shreds != null) {
                            for (0 => int i; i < shreds.cap(); i++) {
                                if (shreds[i] != null) shreds[i].exit();
                            }
                        }
                        if (oldShreds != null) {
                            for (0 => int i; i < oldShreds.cap(); i++) {
                                if (oldShreds[i] != null) oldShreds[i].exit();
                            }
                        }
                        if (hasActiveEndingSustain()) {
                            holdEndingSustainTail();
                        }
                        if (!SongContext.shuttingDown) {
                            GuiLink.sendSongEnded();
                        }
                    }
                    disarmEndingSustainAll();
                }
            }
            if (!restartRequested) break;
        }
        pause();
    }

    fun void playPartOnce()
    {
        if (currentParts != null) {
            playParts();
        }
    }

    fun Fragment playFragment(Fragment frag)
    {
        frag.play(this) @=> Fragment @ next;
        if (next != null) {
            disarmEndingSustainAll();
        }
        return next;
    }

    fun int containsPart(Part part)
    {
        if (currentParts == null) {
            return true;
        }
        for (Part currentPart : currentParts) {
            if (currentPart == part) {
                return true;
            }
        }
        return false;
    }

    fun void playParts()
    {
        0::second => dur total;
        Shred myShreds[parts.cap()];
        myShreds @=> shreds;
        0 => int partIndex;
        0 => int maxBars;
        0.0 => float maxBeats;
        for (Part part : parts) {
            if (!allMode && !containsPart(part)) {
                continue;
            }
            if (part.numberOfMeasures > maxBars) {
                part.numberOfMeasures => maxBars;
            }
            part.totalBeats(this) => float pBeats;
            if (pBeats > maxBeats) {
                pBeats => maxBeats;
            }
            if (part.totalDuration(this) > total) {
                part.totalDuration(this) => total;
            }
        }
        beatsPerBar() => float bpb;
        if (bpb <= 0.0) 4.0 => bpb;
        currentSongBeat() => float fragStartBeat;
        (isBeatClockActive() ? clock.songBeat : musicalBeat) => float absBaseBeat;
        0.0 => float curBeat;
        if (clock != null) {
            fragStartBeat => clock.fragmentStartBeat;
        }
        if (maxBeats > 0.0 || maxBars > 0 || forever) {
            Math.floor((absBaseBeat + 1e-4) / bpb) $ int => int startBar;
            Math.floor(absBaseBeat - startBar * bpb + 1e-4) $ int => int startBib;
            GuiLink.sendBeat(
                startBar,
                startBib,
                absBaseBeat,
                isBeatClockActive() ? clock.currentBeatDur() : quarter(),
                isBeatClockActive() ? clock.bpm : BPM
            );
        }
        Patch @ syncedPatches[0];
        for (Part part : parts) {
            if (!allMode && !containsPart(part)) {
                partIndex++;
                continue;
            }
            if (part.patch != null) {
                false => int alreadySynced;
                for (0 => int s; s < syncedPatches.cap(); s++) {
                    if (syncedPatches[s] == part.patch) {
                        true => alreadySynced;
                        break;
                    }
                }
                if (!alreadySynced) {
                    syncedPatches << part.patch;
                    part.patch.onFragmentStart();
                }
            }
            spork ~ playPart(part, maxBeats) @=> shreds[partIndex];
            partIndex++;
        }
        if (forever) {
            while (!restartRequested) {
                syncPartBeat(fragStartBeat, curBeat, curBeat + 1.0);
                curBeat + 1.0 => curBeat;
                if (restartRequested) break;
                absBaseBeat + curBeat => musicalBeat;
                Math.floor((musicalBeat + 1e-4) / bpb) $ int => musicalBar;
                Math.floor(musicalBeat - musicalBar * bpb + 1e-4) $ int => int beatInBar;
                GuiLink.sendBeat(
                    musicalBar,
                    beatInBar,
                    musicalBeat,
                    isBeatClockActive() ? clock.currentBeatDur() : quarter(),
                    isBeatClockActive() ? clock.bpm : BPM
                );
            }
        } else {
            if (maxBeats > 0.0) {
                (maxBeats > bpb ? maxBeats - bpb : 0.0) => float finalBarStartBeat;
                0 => int sustainArmed;
                if (finalBarStartBeat <= 1e-4) {
                    armEndingSustainForFinalBar();
                    1 => sustainArmed;
                }
                while (curBeat < maxBeats - 1e-4) {
                    if (curBeat > 0.0) {
                        absBaseBeat + curBeat => float absCur;
                        Math.floor((absCur + 1e-4) / bpb) $ int => int barNum;
                        Math.floor(absCur - barNum * bpb + 1e-4) $ int => int bib;
                        GuiLink.sendBeat(
                            barNum,
                            bib,
                            absCur,
                            isBeatClockActive() ? clock.currentBeatDur() : quarter(),
                            isBeatClockActive() ? clock.bpm : BPM
                        );
                    }
                    curBeat + 1.0 => float nextBeat;
                    if (nextBeat > maxBeats) maxBeats => nextBeat;
                    if (!sustainArmed && nextBeat >= finalBarStartBeat - 1e-4) {
                        if (finalBarStartBeat > curBeat + 1e-4) {
                            if (isBeatClockActive()) {
                                finalBarStartBeat - 0.005 => float preBeat;
                                if (preBeat > curBeat) {
                                    syncPartBeat(fragStartBeat, curBeat, preBeat);
                                    if (restartRequested) break;
                                    preBeat => curBeat;
                                }
                                armEndingSustainForFinalBar();
                                1 => sustainArmed;
                                syncPartBeat(fragStartBeat, curBeat, nextBeat);
                            } else {
                                finalBarStartBeat - curBeat => float beatsToFinal;
                                beatsToFinal * beat => dur durToFinal;
                                if (durToFinal > 1::samp) {
                                    advance(durToFinal - 1::samp);
                                    if (restartRequested) break;
                                    armEndingSustainForFinalBar();
                                    1 => sustainArmed;
                                    advance(1::samp);
                                    nextBeat - finalBarStartBeat => float remAfterFinal;
                                    if (remAfterFinal > 1e-4) {
                                        advance(remAfterFinal * beat);
                                    }
                                } else {
                                    armEndingSustainForFinalBar();
                                    1 => sustainArmed;
                                    syncPartBeat(fragStartBeat, curBeat, nextBeat);
                                }
                            }
                        } else {
                            armEndingSustainForFinalBar();
                            1 => sustainArmed;
                            syncPartBeat(fragStartBeat, curBeat, nextBeat);
                        }
                    } else {
                        syncPartBeat(fragStartBeat, curBeat, nextBeat);
                    }
                    nextBeat => curBeat;
                    if (restartRequested) break;
                }
                if (!restartRequested) {
                    absBaseBeat + curBeat => musicalBeat;
                    Math.floor((musicalBeat + 1e-4) / bpb) $ int => musicalBar;
                }
            } else if (total > 0::samp) {
                advance(total);
            }
            if (SongContext.shuttingDown) {
                <<< "Exiting" >>>;
                me.exit();
            }
            for (Shred shred : oldShreds) {
                if (shred != null) {
                    shred.exit();
                }
            }
            shreds @=> oldShreds;
        }
    }

    fun void waitIfPaused()
    {
        while (SongContext.isPaused) {
            resumeEvent => now;
            if (restartRequested) return;
        }
    }

    fun void playPart(Part part, float maxBeats)
    {
        waitIfPaused();
        if (restartRequested) return;
        part.totalBeats(this) => float pBeats;
        1 => int reps;
        if (pBeats > 0.0 && maxBeats > 0.0) {
            Math.floor(maxBeats / pBeats + 1e-6) $ int => reps;
            if (reps < 1) 1 => reps;
        }
        for (0 => int i; i < reps; i++) {
            part.play(this);
        }
    }
}
