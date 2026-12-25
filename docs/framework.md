# The Cadenza Framework

This document describes the internal architecture of the Cadenza framework for contributors who want to extend it — adding new devices, new generative algorithms, or new features to the engine.

## Overview

Cadenza is a layered framework. From the bottom up:

```
Song / Fragment          ← Orchestration and timing
    Generators           ← DrumKitPart, BassPart, CompPart, LeftHandGroovePart, ImprovPart
    Composition          ← Part, GridPart, RestPart, ChordProgression, Melody, DrumMachine
    Harmonic & Scale     ← ChordChart, Chord, NoteCollection, LSystemNotes, ScaleWalker
    Patch                ← MIDI device abstraction
```

The `Song` class is the runtime engine. It drives timing, manages state, listens to hardware controls (via `LaunchControl`) and the GUI (via OSC), and coordinates all `Part` playback using ChucK's sporking model.

---

## File Map

All song scripts import a single entry point: `@import "../framework/cadenza.ck"`.

| File / Directory | Contents |
|---|---|
| `framework/cadenza.ck` | Umbrella import for the entire framework in topological order |
| `framework/core/constants.ck` | `CadenzaConstants` (OSC ports, MIDI CCs, LaunchControl mappings) |
| `framework/core/tempo-map.ck` | `TempoCurve`, `TempoScope`, `TempoSegment`, `TempoMap` (piecewise beat-indexed tempo curves) |
| `framework/core/musical-clock.ck` | `ClockTickListener`, `MusicalClock` (authoritative 1 ms monotonic beat clock with slew smoothing & note-off dispatch) |
| `framework/core/gui-link.ck` | `GuiLink`, `ClockTelemetryListener` (shared `OscOut` to `localhost:9450` and throttled tempo updates) |
| `framework/core/yaml.ck` | `YamlNode`, `YamlParser` (YAML parser and writer) |
| `framework/core/midi-file.ck` | `MidiFile`, `MidiNoteEvent`, `MidiPitchBendEvent`, `MidiTempoEvent`, `MidiTimeSigEvent`, `MidiMarkerEvent` (SMF binary parser) |
| `framework/devices/patch.ck` | `Patch` base class (extends `ClockTickListener`), beat-scheduled note-offs, and polymorphic preset/state hooks |
| `framework/devices/midi-clock-out.ck` | `MidiClockOut` (opt-in 24-PPQN MIDI System Realtime Clock `0xF8`/`0xFA`/`0xFB`/`0xFC` output) |
| `framework/devices/presets/` | `Preset`, `PresetCollection`, and `generated/*.ck` (from `presets/catalog.json` via `tools/gen-presets.js`) |
| `framework/devices/{hydrasynth,moog-messenger,roland-s1,roland-sh4d,behringer-rd6,v3-grand-piano,acid-v,augmented-mallets}.ck` | Hardware & Arturia virtual synth subclasses of `Patch` |
| `framework/devices/synth-registry.ck` | `SynthRegistry` factory and channel auto-assignment rules |
| `framework/composition/song-context.ck` | `SongContext` (BPM/durations, device array, virtual hooks) |
| `framework/composition/part.ck` | `Part` (probability rhythms, `barMask` gating, MIDI/velocity clamping & `playNote`) |
| `framework/composition/rest-part.ck` | `RestPart` (patchless silent N-measure rest) |
| `framework/composition/grid-part.ck` | `GridPart` (live step-grid base class with `subdivision` ticks and lifecycle hooks) |
| `framework/composition/fragment.ck` | `FragmentTransition`, `Fragment` (`link()`, `linkTo()`), `SongState` |
| `framework/composition/note-collection.ck` | `NoteCollection` (scales, chord factories) |
| `framework/composition/lsystem-notes.ck` | `LSystemNotes` (YAML L-system grammar expander) |
| `framework/composition/chord-chart.ck` | `ChordChart` (per-bar root/quality table, `stretch()`, `buildChords()`, `isChordTone()`) |
| `framework/composition/scale-walker.ck` | `ScaleWalker` (stateful melodic walker with `ChordChart` downbeat gravity) |
| `framework/composition/{chords,chord-progression,melody,score-part,midi-part,midi-importer,drum-machine}.ck` | `Chord`, `ChordProgression`, `Melody`, `AleatoricMelody`, `SequentialMelody`, `ScorePart`, `ScoreEvent`, `MidiPart`, `MidiImporter`, `MidiSectionSpec`, `DrumMachine` |
| `framework/generators/drum-kit-part.ck` | `DrumKitPart`, `DrumLane`, `DrumBreak`, `DrumBarEvent` (polyphonic drums, fills, breaks) |
| `framework/generators/bass-part.ck` | `BassPart`, `BassStepOverride` (walking, riff, sparse, stop-time, turnarounds) |
| `framework/generators/comp-part.ck` | `CompPart`, `LeftHandGroovePart` (voicing/rhythm comping + piano/Wurli left-hand grooves) |
| `framework/generators/improv-part.ck` | `ImprovPart`, `ImprovProfile`, `OrnamentConfig`, `ImprovMotifStep` (live improvising soloist) |
| `framework/control/midi-mapper.ck` | `MidiMapper` (legacy keyboard-to-synth MIDI forwarder) |
| `framework/control/keyboard-controller.ck` | `KeyboardController`, `KeyboardRoute` (dynamic per-device MIDI keyboard routing) |
| `framework/control/launch-control.ck` | `LaunchControl`, `ControlChange` (Launch Control XL input & LEDs) |
| `framework/control/keyboard-control.ck` | `KeyboardControl` (terminal `KBHit` loop) |
| `framework/control/osc-control.ck` | `OscControl` (OSC `:9449` receiver & dispatcher — see [osc-protocol.md](osc-protocol.md)) |
| `framework/control/terminal-display.ck` | `TerminalDisplay` (ANSI device table & `dashboard.md` writer) |
| `framework/control/state-broadcaster.ck` | `StateBroadcaster` (JSON state & fragment graph → GUI) |
| `framework/song/mixer.ck` | `Mixer` (mute/solo state machine) |
| `framework/song/patch-set-store.ck` | `PatchSetStore` (`.patch-sets/*.yaml` & `.default` persistence) |
| `framework/song/sequence-store.ck` | `SequenceStore` (`.sequences/*.yaml` & `.default` persistence) |
| `framework/song/song.ck` | `Song` (wires transport, `Mixer`, `PatchSetStore`, `SequenceStore`, and controllers) |

---

## Class Reference

### `Patch` (`framework/devices/patch.ck` & `framework/devices/*.ck`)

The base class for all MIDI devices. It owns the `MidiOut` connection, handles note-on/note-off messaging, controller changes, volume, pan, filter, mute state, and polymorphic preset navigation hooks. Note and all-notes-off events are forwarded to the GUI via `GuiLink`.

**Key fields:**

| Field | Type | Description |
|---|---|---|
| `deviceName` | `string` | System name of the MIDI device (must match OS MIDI device name) |
| `uiName` | `string` | Short display name shown in the GUI |
| `midiChannel` | `int` | 0-based MIDI channel |
| `patchName` | `string` | Patch/preset label (display only) |
| `volume` | `int` | 0–127 (sends CC 7 on init) |
| `filterCutoff` | `int` | 0–127 or -1 to disable (CC 74) |
| `filterResonance` | `int` | 0–127 or -1 to disable (CC 71) |
| `pan` | `int` | 0–127, 64=center (CC 10) |
| `muted` | `int` | Effective mute state (runtime, controlled by Song) |
| `userMuted` | `int` | User-explicit mute toggle |
| `devIndex` | `int` | 1-based index set by Song; used for OSC to GUI |

**Key methods:**

- `noteOn(int note, int velocity, dur duration)` — sends Note On, schedules a Note Off (beat-scheduled via `MusicalClock` when active, otherwise wall-clock timer) with a generation check, and emits `/cadenza/noteOn` to the GUI. Skips if `muted`.
- `noteOnBeats(int note, int velocity, float durBeats[, dur fallbackDur])` — schedules a beat-accurate Note Off on `MusicalClock` (enforcing a 15 ms minimum wall-clock hold floor under rapid tempo increases). Falls back to `noteOn()` when no beat clock is active.
- `attachClock(MusicalClock c)` / `detachClock()` — subscribes or unsubscribes the `Patch` (`extends ClockTickListener`) from `MusicalClock`'s synchronous note-off dispatch.
- `noteOff(int note)` — sends Note Off and emits OSC.
- `sendControllerChange(int cc, int value)` — sends a raw MIDI CC.
- `setVolume(int val)` — sets `volume` and sends volume CC (overridden by Arturia synths whose default Master Volume CC differs from CC 7).
- `sendAllNotesOff()` — clears pending beat/wall note-offs and sends CC 0x7B on the device's channel.
- `updateControllers()` — called on init; sends volume, pan, filter, and calls `setPreset()`.
- `setPreset()` — override in subclasses to send program change messages.
- `saveConfig(YamlNode config)` / `loadConfig(YamlNode config)` — override in subclasses for YAML persistence.

**OSC bridge**: All `noteOn` / `noteOff` messages are also sent via `OscOut` to `localhost:9450`. The path `/cadenza/noteOn` carries `devIndex, note, velocity, beat` (where `beat` comes directly from `MusicalClock.songBeat` when active). This is how the GUI's piano roll and notation scroll are populated.

#### Adding a New Device

To add a new hardware synth, extend `Patch`:

```chuck
public class MyNewSynth extends Patch
{
    fun MyNewSynth(int channel, string preset, int v)
    {
        "My Synth MIDI Name" => deviceName;  // Must match OS name exactly
        "MySynth" => uiName;                 // Shown in the GUI
        channel - 1 => midiChannel;
        preset => patchName;
        Patch(v);                            // Must call parent constructor last
    }

    fun void setPreset()
    {
        // Send program change messages here
        sendProgramChange(bank, bank, program);  // or write custom MIDI messages
    }

    fun void saveConfig(YamlNode @config)
    {
        saveCommonConfig(config);
        config.SetString("preset", patchName);
    }

    fun void loadConfig(YamlNode @config)
    {
        loadCommonConfig(config);
        config.GetString("preset") => patchName;
        updateControllers();
    }
}
```

> Always call `Patch(v)` **last** in your constructor — it opens the MIDI port and initializes controllers.

---

### `NoteCollection` (`framework/composition/note-collection.ck`)

Stores an array of semitone offsets from the song's root note. The fundamental unit of musical content.

**Key method:**

```chuck
fun int getMidiNote(SongContext song, int noteIndex, int offset)
```

Returns `song.rootNote + offset + notes[noteIndex % numNotes()]`. The `noteIndex` wraps around, so you can pass any integer and it cycles the collection.

**Adding new scale/chord factories**: Add a `static` method to `NoteCollection` following the existing pattern:

```chuck
fun static NoteCollection myCustomChord()
{
    [0, 3, 6, 9] => int notes[];  // Diminished 7th
    NoteCollection chord(notes);
    return chord;
}
```

#### `LSystemNotes`

Extends `NoteCollection`. Reads a YAML file defining an L-system grammar and pre-computes a large array of note offsets by recursively expanding the grammar to `maxDepth`. This array is then used as the note collection, making L-system sequences usable as drop-in replacements for any `NoteCollection`.

The expansion is done once at construction time, so there is no runtime overhead during playback.

---

### `Part` (`framework/composition/part.ck`)

Abstract base class. All musical generators (progressions, melodies, drums) extend it.

**Key fields:**

| Field | Type | Description |
|---|---|---|
| `patch` | `Patch` | The device this part plays on |
| `notesPerMeasure` | `int` | Subdivisions per measure |
| `numberOfMeasures` | `int` | How many measures this part lasts |
| `rhythmProbabilities` | `float[]` | Per-beat play probability (loops) |
| `velocities` | `int[]` | Per-beat velocity (loops) |
| `legato` | `int` | If true, notes extend into the next beat |
| `mutateProbabilityRange` | `float` | Amount of random drift added to probabilities each cycle |
| `barMask` | `int[]` | Optional per-bar enable/disable mask (empty = play all bars) |

**Shared helpers on `Part`:** `clampMidi(n)`, `clampRange(n, lo, hi)`, `foldToRange(midi, lo, hi)`, `clampVel(v)`, `isBarEnabled(bar)`, and `playNote(midi, vel, d, remain, velJitter)` (clamps duration to `remain`, skips `< 15::ms`, applies velocity jitter, and clamps MIDI/velocity). `totalDuration(SongContext)` defaults to `song.whole() * numberOfMeasures`.

**Methods to implement in subclasses** (note: in ChucK, overrides must use `SongContext`, not `Song`, so virtual dispatch fires when called through `Part`):

```chuck
fun void play(SongContext song)           // Entry point — called by Song.playParts()
fun dur totalDuration(SongContext song)   // Must return the part's total runtime
fun int generateNote(SongContext song, int measure, int noteInMeasure)  // Return MIDI note number
```

**`playProbabilityRhythm(SongContext song)`** — the heart of the engine. Called by `play()` in most subclasses. For each note slot it:
1. Rolls a random number against `rhythmProbabilities`.
2. Calls `generateNote()` to get the MIDI pitch.
3. Calls `patch.noteOnBeats()` with the appropriate beat duration.
4. Calls `song.syncPartBeat()` to advance on the authoritative beat clock (falling back to `song.advanceBeats()` when no beat clock is active).

If `legato` is true, notes are extended to fill the full duration slot.

#### Adding a New Part Type

```chuck
public class MyWalkingBass extends Part
{
    NoteCollection scale;
    int currentNote;

    fun MyWalkingBass(Patch device, NoteCollection theScale, int npm, int numMeasures, float probs[])
    {
        initPart(device);
        theScale @=> scale;
        npm => notesPerMeasure;
        numMeasures => numberOfMeasures;
        probs @=> rhythmProbabilities;
        0 => currentNote;
    }

    fun dur totalDuration(SongContext song) { return song.whole() * numberOfMeasures; }

    fun void play(SongContext song) { playProbabilityRhythm(song); }

    fun int generateNote(SongContext song, int measure, int noteInMeasure)
    {
        scale.getMidiNote(song, currentNote++, 0) => int note;
        if (currentNote >= scale.numNotes()) 0 => currentNote;
        return note;
    }
}
```

---

### `ScorePart` & `ScoreEvent` (`framework/composition/score-part.ck`)

Deterministic scored/notated `Part` supporting multi-voice note strings, chords, ties across beats/barlines, dynamics, gates, transposition, and strict 4/4 bar-length validation at `TPQ() = 96` ticks per quarter note (`TICKS_PER_BAR() = 384`).

- **Voice token syntax**:
  - Pitches: scientific notation `[A-G][#|##|x|b|bb][-1..9]` (e.g., `G4`, `Bb4`, `F#4`, `G2`), or `+`-separated chords (`D2+D3`), or `r` for rests.
  - Durations (`:<dur>`, sticky per voice, default `q`): `w` (384), `h` (192), `q` (96), `e` (48), `s` (24), `t`/`32` (12), `64` (6), triplets (`h3`=128, `q3`=64, `e3`=32, `s3`=16), dots (`.`, `..`), and sums (`h+e`, `q+s`).
  - Ties (`~` suffix, or `~:dur` continuation): extends the matching `ScoreEvent`'s duration across beats or `|` barlines so only one `noteOn` fires.
  - Modifiers: `@ppp`..`@fff` or `@<1..127>` for dynamics; `g=<float>` for gate (`0.05..1.5`, default `0.94`).
- **Key methods**: `addVoice(notation)`, `addVoiceBars(bars[])`, `addNote(startTick, durTicks, midi, vel, gate)`, `addNoteBeats(startBeat, durBeats, midi, vel)`, `setVelocity(vel)`, `setGate(g)`, `setTranspose(semis)`, `setStrictBars(on)`.
- **Single-shred merged playback**: Multiple `addVoice`/`addVoiceBars` calls merge into one `ScoreEvent[]` array sorted chronologically on playback (`play(SongContext)`), advancing dynamically with `song.beat` so live BPM changes and `Song.restart()` shred cleanup work cleanly.

---

### `MidiFile`, `MidiPart`, & `MidiImporter` (`framework/core/midi-file.ck`, `framework/composition/midi-{part,importer}.ck`)

Pure-ChucK Standard MIDI File (SMF Format 0, 1, and 2) importer that assigns a distinct `Patch` device to every active MIDI channel and builds linearly-linked `Fragment`s:

- **`MidiFile`**: Binary parser (`MidiFile.load(path)` / `MidiFile.parseBytes(data[])`) handling big-endian chunks (`MThd` / `MTrk`), VLQ delta-times, running status, `0x90` velocity-0 Note Offs, FIFO overlapping note pairing, unclosed EOT notes, pitch-bend events (`0xE0`, sorted chronologically with `getPitchBendsForChannelInRange()` / `getPitchBendAtTick()`), SysEx/unknown-chunk skipping, tempo (`0x51`, sorted & deduplicated via `normalizeTempos()`), time signature (`0x58`), key signature (`0x59`), track/instrument names (`0x03`/`0x04`), markers (`0x06`), and program changes (`0xC0`). Notes and pitch bends are sorted with iterative bottom-up merge sort ($O(n \log n)$).
- **`MidiPart`**: Extends `Part` to play a slice of `MidiNoteEvent[]` and interleaved `MidiPitchBendEvent[]` synced dynamically to `MusicalClock` beats (`playNoteBeats` and `Patch.sendPitchBend()`, dispatching same-tick bends before `noteOn` and resetting to center `8192` on restart / `sendAllNotesOff()`), with fluent `setGate()`, `setVelocityScale()`, `setVelocity()`, `setTranspose()`, and `setPitchBendEvents()`.
- **`MidiImporter`**: Maps each active MIDI channel to a distinct `Patch` (caller-provided or auto-assigned `V3GrandPiano` slots with GM/organ preset selection), slices the file by `addSection()` (inclusive 1-based bars), `addSectionTicks()`, MIDI markers (auto-deduplicated), or `buildByBars()`, attaches per-fragment `TempoMap`s from normalized `0x51` events (opt out via `setUseTempoMap(0)`), and returns the head of a linearly-linked `Fragment` chain (optionally looped with `setLoop(1)`).

---

### `Fragment` and `FragmentTransition` (`framework/composition/fragment.ck`)

`Fragment` groups a set of `Part` objects for one section of a song. It plays the parts together for `repeatCount` cycles. After playing, `resolveNextFragment(SongState)` selects the next Fragment in the following precedence order:

1. `song.queuedFragment` (one-shot GUI/manual queue override)
2. `song.loopFragment` (active loop-fragment override)
3. `song.advanceSequenceFragment()` when `song.hasActiveSequence()` is true (ordered Song Sequence playback, returning `null` after the final entry)
4. `getNextSongFragment()` (weighted random transition from `nextFragments`)

`FragmentTransition` pairs a target `Fragment` with a `float` probability weight. `frag.link(tos, weights)` normalizes arbitrary positive weights into `FragmentTransition[]`, and `frag.linkTo(next)` sets a deterministic `1.0` transition. The `Fragment.getNextSongFragment()` method iterates over `nextFragments`, accumulating probabilities until a random draw is satisfied. This creates a Markov-chain style arrangement system.

---

### Composition & Band Generator Layers

- **`RestPart` (`framework/composition/rest-part.ck`)**: Patchless silent `Part` advancing `numMeasures` bars (e.g., for song endings/loops).
- **`GridPart` (`framework/composition/grid-part.ck`)**: Live step-grid `Part` supporting `barMask`, `subdivision` double-time ticks, `restartRequested` checks, and `onPlayStart` / `onBarStart` / `onBarDisabled` / `onMainStep` / `onSubStep` hooks.
- **`ChordChart` (`framework/composition/chord-chart.ck`)**: Per-bar root-offset and chord-quality table (`DOM7()`, `DOM9()`, `MIN7()`, `DIM7()`, `MAJ7()`, `ADD9()`, `SUS2()`, `SUS4()`, `MIN9()`, `MAJ7S11()`, `MAJ6()`, etc.) with `stretch()`, `isChordTone()`, and `buildChords()` voicing builders.
- **`ScaleWalker` (`framework/composition/scale-walker.ck`)**: Stateful directional walk over any `NoteCollection` with range bounds, leaps, and downbeat nudging toward `ChordChart` chord tones.
- **`DrumKitPart` (`framework/generators/drum-kit-part.ck`)**: Polyphonic step-grid drums combining multiple `DrumLane`s (float arrays or string patterns like `"X..x..o..g.."`), bar-scoped lanes/fills (`fillBars`, `fillLastBar`), and randomized multi-bar `DrumBreak`s.
- **`BassPart` (`framework/generators/bass-part.ck`)**: `ChordChart`-driven bass generator (`WALKING`, `RIFF`, `SPARSE`, `STOP_TIME`) with octave folding, chromatic approach pickups, `enable12BarTurnaround()`, and `BassStepOverride`s.
- **`CompPart` & `LeftHandGroovePart` (`framework/generators/comp-part.ck`)**: `ChordChart`-driven rhythmic comping (`rhythmShuffle`, `pianoComp`, `organSwell`, `wurliComp`, `stopTime`, `outroHold`) and modular left-hand keyboard grooves (`PIANO_STRIDE`, `BOOGIE_*`, `WURLI_*`).
- **`ImprovPart` (`framework/generators/improv-part.ck`)**: Live soloist combining `ChordChart`, `ScaleWalker`, `ImprovProfile` (`swungLicks`, `sustained`, `tripletRuns`, `lyrical`), optional double-time `OrnamentConfig` (grace notes, passing tones, trills), and `ImprovMotifStep` overrides.

---

### `Song` (`framework/song/song.ck`)

The runtime engine. Created once per performance. Key responsibilities:

**Timing:** `song.whole()`, `song.half()`, `song.quarter()`, etc. return `dur` values derived from BPM (inherited from `SongContext`). Live playback is driven by a shared 1 ms `MusicalClock` (`framework/core/musical-clock.ck`) that integrates monotonic `songBeat` from `activeTempoMap × fragmentTempoScale × smoothedUserScale`, dispatching beat-scheduled `Patch` note-offs (with a 15 ms hardware hold floor) strictly before waking part shreds via `waitUntilBeat()` / `syncPartBeat()`. `song.setBPM()` adjusts the global `userTempoScale` (slewed over ~40 ms while playing) so tempo curves and per-fragment contrasts remain intact; `song.addMidiClockOutput(name)` optionally emits 24-PPQN MIDI Clock (`0xF8`/`0xFA`/`0xFB`/`0xFC`). `song.setTimeSignature(string ts)` stores a display time signature (`"4:4"` default, plus `"3:4"`, `"2:4"`, `"2:2"`, `"5:4"`, `"9:4"`, `"3:8"`, `"6:8"`, `"9:8"`, `"12:8"`, `"9:16"`) that is broadcast in `/cadenza/state` and used for bar/beat counting (`beatsPerBar()`) and the GUI notation scroll.

**Device management:** `Song` accepts `(songName, bpm, root, startFrag, allParts)` or `(songName, bpm, root, startFrag, deviceOrder[])` (which registers `Patch`es in exact slot order for `.patch-sets/*.yaml` compatibility and auto-collects all reachable `Part`s via `Song.collectReachableParts(startFrag)`). `initDevices()` sets each device's 1-based `devIndex` used by `Patch` / `GuiLink` to route OSC to the GUI.

**Mute/Solo (`framework/song/mixer.ck`):** `Song` delegates mute/solo state to `Mixer`, managing two parallel mute concepts:
- `userMuted` — what the user has toggled via GUI or LaunchControl.
- `muted` — the *effective* mute state, which may be overridden by Solo mode.

`updateEffectiveMuteStates()` reconciles these whenever mute/solo state changes.

**Playback:** `song.play()` drives a fragment chain loop starting from `getInitialFragment()` (the first valid fragment in the active sequence when a sequence is selected, or `startFragment` in `"Random"` mode). For each Fragment, it calls `playPartOnce()`, which sporks each Part into its own shred. All parts run concurrently; the song waits for the longest one to complete before advancing to the next Fragment. When a finite sequence finishes (returning `null`), `song.play()` cleans up active shreds, resets the sequence index to `0` and `currentFragment` back to `getInitialFragment()`, and pauses ready to replay.

**Keyboard Controls (`framework/control/keyboard-control.ck`):**

| Key | Action |
|---|---|
| `1`–`9` | Select device by index |
| `g` | Toggle Golden Mode (deterministic transitions) |
| `a` | Toggle All Mode (play all parts, ignoring Fragment membership) |
| `w` | Save current config to YAML |
| `Q` | Shutdown gracefully |

**OSC Control Loop (`framework/control/osc-control.ck`):** Runs on port `9449`. Each GUI action is received as an OSC message and dispatched in `OscControl.dispatch()`. See [`docs/osc-protocol.md`](osc-protocol.md) for the full address list and `gui/server/osc-bridge.js` + `gui/js/` for the frontend bridge.

---

### `LaunchControl` (`framework/control/launch-control.ck`)

Integrates a **Novation Launch Control XL** hardware control surface. On init it opens the device by name and listens for MIDI CC messages. The `ControlChange` objects define the mapping from physical knob ranges to MIDI CC output channels:

| Knobs (CC input) | Function | Output CC |
|---|---|---|
| 77–84 | Volume, channels 1–8 | CC 7 |
| 13–20 | Filter Cutoff, channels 1–8 | CC 74 |
| 29–36 | Resonance, channels 1–8 | CC 71 |
| 49–56 | Pan, channels 1–8 | CC 10 |

The pad buttons (notes 41–48 and 73–80) select the active device or toggle mute/solo. Buttons 104–107 step preset categories/presets; buttons 109 and 110 toggle mute and solo mode. The LEDs provide visual feedback about the current state.

---

### `YamlNode` (`framework/core/yaml.ck`)

A minimal YAML parser and writer built in ChucK. Supports scalars (string, int, float), arrays (block and flow style), and nested maps.

**Reading:**
```chuck
YamlNode.ParseFile("config.yaml") @=> YamlNode root;
root.GetString("name") => string name;
root.GetInt("count") => int count;
root.GetFloat("ratio") => float ratio;
root.GetMap("devices") @=> YamlNode devices;
root.GetArray() @=> YamlNode items[];
```

**Writing:**
```chuck
root.SetString("name", "MySong");
root.SetInt("count", 4);
root.SetFloat("ratio", 0.75);
root.SetMap("section") @=> YamlNode section;
root.WriteFile("output.yaml");
```

Songs persist BPM and per-device state via `PatchSetStore` to `music/<name>.patch-sets/*.yaml` (`.default` tracks the startup patch set), and ordered fragment sequences via `SequenceStore` to `music/<name>.sequences/*.yaml` (`.default` tracks the startup sequence, defaulting to `"Random"`).

---

## Data Flow

```
ChucK Script (.ck)
    → Constructs Patches, Parts, Fragments, Song
    → song.play() begins

Song
    → sporkes oscControlLoop() (listens OSC port 9449)
    → sporkes keyboardLoop()
    → sporkes launchControl.startEventLoop()
    → Iterates Fragment chain
        → For each Fragment, sporkes each Part into its own shred

Part (per shred)
    → Calls generateNote() for each beat
    → Calls patch.noteOn(note, velocity, duration)

Patch.noteOn()
    → Sends MIDI Note On via MidiOut
    → Sends OSC /cadenza/noteOn to localhost:9450 (→ GUI)
    → Sporkes delayed noteOff

GUI (Node.js server, localhost:3000)
    → Receives OSC from ChucK on port 9450
    → Forwards to browser via WebSocket
    → Browser renders piano roll

GUI user action
    → Browser sends JSON command over WebSocket
    → Node.js server converts to OSC
    → Sends to ChucK on port 9449
    → Song's oscControlLoop() handles it
```

---

## Testing

Run the full verification script (unit tests, YAML round-trip tests, `chuck --syntax` across `music/*.ck`, JS syntax checks, and generated preset sync check):

```bash
./scripts/check.sh
```

Or run the suites directly in silent mode:

```bash
chuck -s test/run-all.ck
(cd test && chuck -s test-yaml.ck)
```
