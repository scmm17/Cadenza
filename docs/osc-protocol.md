# Cadenza OSC & WebSocket Protocol

Reference for the real-time wire protocol between **ChucK**, the **Node.js Bridge Server** (`gui/server.js` + `gui/server/osc-bridge.js`), and the **Live Dashboard** (`gui/index.html` + `gui/js/*`).

## Transport Ports

| Direction | Transport | Endpoint |
|---|---|---|
| GUI Bridge → ChucK | OSC over UDP | `127.0.0.1:9449` (`CadenzaConstants.OSC_CONTROL_PORT()`) |
| ChucK → GUI Bridge | OSC over UDP | `localhost:9450` (`CadenzaConstants.OSC_GUI_PORT()`) |
| Browser ↔ GUI Bridge | WebSocket (JSON) | `ws://localhost:3000` |

---

## 1. OSC: GUI Bridge → ChucK (`:9449`)

Handled by `framework/control/osc-control.ck` (`OscControl`).

### Transport & Modes

| Address | Args | Description |
|---|---|---|
| `/cadenza/play` | `i` | Resume playback (`1`). |
| `/cadenza/pause` | `i` | Pause playback and send All-Notes-Off (`1`). |
| `/cadenza/restart` | `i` | Reset fragment cursor to `startFragment`, clear queued/looped fragments, pause, and stop active shreds (`1`). |
| `/cadenza/tempo` | `i` | Set reference tempo in BPM (`5`–`400`) and broadcast full state (`notifyStateChanged`). |
| `/cadenza/tempoLive` | `f` | Smooth live tempo update in BPM (`5.0`–`400.0`) without triggering disk/terminal state redraws. |
| `/cadenza/tempoScale` | `f` | Set global multiplicative tempo scale (`0.2`–`5.0`) relative to the song's authored baseline BPM. |
| `/cadenza/golden` | `i` | Toggle deterministic ("golden") fragment transitions (`1`). |
| `/cadenza/allMode` | `i` | Toggle all-parts-active mode (`1`). |
| `/cadenza/save` | `i` | Persist current patch set YAML to disk (`1`). |
| `/cadenza/shutdown` | `i` | Send All-Notes-Off, clear LaunchControl LEDs, and exit ChucK (`1`). |

### Fragment Navigation

| Address | Args | Description |
|---|---|---|
| `/cadenza/nextFragment` | `s` | Queue fragment by name for next transition (or `""` to clear). |
| `/cadenza/loopFragment` | `s` | Toggle looping of fragment by name (or `""` to clear). |

### Device & Parameter Control

All `devIdx` arguments are **1-based** (`1`–`16`). All MIDI `channel` arguments are **1-based** (`1`–`16`).

| Address | Args | Description |
|---|---|---|
| `/cadenza/device` | `i` | Select active device (`devIdx`). |
| `/cadenza/muteDevice` | `i` | Toggle mute on device (`devIdx`). |
| `/cadenza/soloDevice` | `i` | Enable solo mode (if off) and toggle solo on device (`devIdx`). |
| `/cadenza/volume` | `ii` | Set volume (`devIdx`, `0`–`127`, CC 7). |
| `/cadenza/cutoff` | `ii` | Set filter cutoff (`devIdx`, `0`–`127`, CC 74 or CC 19 on Moog). |
| `/cadenza/resonance` | `ii` | Set filter resonance (`devIdx`, `0`–`127`, CC 71 or CC 21 on Moog). |
| `/cadenza/pan` | `ii` | Set stereo pan (`devIdx`, `-64`–`63`; stored as `0`–`127` with `64` center, CC 10 except on Moog). |
| `/cadenza/setSynth` | `is` | Replace device synth (`devIdx`, `uiName` e.g. `"V3"`, `"Hydrasynth"`, `"SH-4d"`, `"S-1"`, `"Moog"`, `"RD-6"`, `"Acid V"`, `"Augmented Mallets"`). |
| `/cadenza/setChannel` | `ii` | Change device MIDI channel (`devIdx`, `1`–`16`). |
| `/cadenza/setKeyboard` | `is` | Assign or clear a live MIDI keyboard controller for a device (`devIdx`, `keyboardName` or `""` to turn off). |

### Presets & Patch Sets

| Address | Args | Description |
|---|---|---|
| `/cadenza/prevPreset` | `i` | Step active device to previous preset (`1`). |
| `/cadenza/nextPreset` | `i` | Step active device to next preset (`1`). |
| `/cadenza/prevPresetCat` | `i` | Step active device to previous preset category / Moog bank (`1`). |
| `/cadenza/nextPresetCat` | `i` | Step active device to next preset category / Moog bank (`1`). |
| `/cadenza/setPreset` | `is` | Select device and apply named preset (`devIdx`, `presetName`). |
| `/cadenza/loadPatchSet` | `s` | Load named YAML patch set for the current song. |
| `/cadenza/setPatchSetName` | `ss` | Update in-memory `(currentPatchSet, defaultPatchSet)` names. |
| `/cadenza/createPatchSet` | `ss` | Create and save current settings as `(newName, defaultPatchSet)`. |
| `/cadenza/loadSequence` | `s` | Load named YAML sequence (or `"Random"` for transition-based playback). |
| `/cadenza/setSequenceName` | `ss` | Update in-memory `(currentSequence, defaultSequence)` names. |

---

## 2. OSC: ChucK → GUI Bridge (`:9450`)

Sent via `framework/core/gui-link.ck` (`GuiLink`).

| Address | Args | Description |
|---|---|---|
| `/cadenza/state` | `s` | Full dashboard state as JSON string (see schema below). |
| `/cadenza/graphNode` | `iis` | Fragment graph node batch: `(index, total, nodeJson)`. `(0, 0, "")` indicates no fragments. |
| `/cadenza/transition` | `ss` | Fragment transition edge taken: `(fromFragmentName, toFragmentName)`. |
| `/cadenza/noteOn` | `iiiff` | Note-on event for piano roll / notation: `(devIndex, midiNote, velocity, beat, durBeats)`. `beat` is ChucK's continuous 4/4 quarter-note beat (`-1.0` if clock inactive). Optional `durBeats` is the planned note duration in quarter-note beats (`-1.0` if unknown, e.g. live keyboard or legato). |
| `/cadenza/noteOff` | `iif` | Note-off event for piano roll: `(devIndex, midiNote, beat)`. `beat` is ChucK's continuous 4/4 quarter-note beat (`-1.0` if clock inactive). |
| `/cadenza/beat` | `iiff` | Quarter-note clock tick from `Song.playParts()`: `(bar, beatInBar, totalBeat, bpm)`. `beatInBar == 0` marks each 4/4 downbeat. |
| `/cadenza/tempoUpdate` | `fff` | Throttled (~20 Hz) lightweight tempo update: `(effectiveBpm, baseBpm, tempoScale)`. |
| `/cadenza/songEnded` | `i` | Emitted when a finite song or sequence finishes natural playback (`1`), after any ending sustain tail. |
| `/cadenza/allNotesOff` | `i` | All-notes-off for device: `(devIndex)`. |
| `/cadenza/activateSynth` | `s` | Request Node.js bridge to ensure the macOS standalone app for `uiName` is running (`"Acid V"`, `"Augmented Mallets"`, etc.). |

### `/cadenza/state` JSON Payload

```json
{
  "songName": "darius01",
  "patchSetName": "Default",
  "defaultPatchSetName": "Default",
  "sequenceName": "Random",
  "defaultSequenceName": "Random",
  "sequenceIndex": 0,
  "sequenceLength": 0,
  "fragmentName": "Verse 1",
  "nextFragmentName": "",
  "loopFragmentName": "",
  "bpm": 120.0,
  "authoredBpm": 120.0,
  "effectiveBpm": 120.0,
  "tempoScale": 1.0,
  "hasTempoMap": 0,
  "timeSignature": "4:4",
  "muteMode": 0,
  "soloMode": 1,
  "golden": 0,
  "allMode": 0,
  "isPaused": 1,
  "currentDeviceIndex": 0,
  "devices": [
    {
      "index": 1,
      "uiName": "Hydrasynth",
      "channel": 1,
      "patchName": "Sawpressive GD",
      "bank": 0,
      "program": 0,
      "volume": 100,
      "filterCutoff": -1,
      "filterResonance": -1,
      "pan": 0,
      "muted": 0,
      "soloed": 0,
      "active": 1,
      "playing": 0,
      "keyboard": ""
    }
  ],
  "repeatIndex": 1,
  "repeatCount": 2
}
```

Valid `timeSignature` values are `"4:4"` (default), `"3:4"`, `"2:4"`, `"2:2"`, `"5:4"`, `"3:8"`, `"6:8"`, `"9:8"`, `"12:8"`, and `"9:16"`. Used only by the GUI notation scroll; playback timing is unaffected.

### `/cadenza/graphNode` JSON Payload

```json
{
  "name": "Verse 1",
  "repeat": 2,
  "devices": [1, 3],
  "edges": [
    { "to": "Chorus 1", "p": 0.7 },
    { "to": "Bridge", "p": 0.3 }
  ],
  "tempo": "120→70 BPM",
  "tempoMin": 70,
  "tempoMax": 120,
  "tempoScope": "final"
}
```

`tempo`, `tempoMin`, `tempoMax`, and `tempoScope` (`"final"` for `TempoScope.FINAL_PASS_ONLY()`) are optional and omitted when a fragment has no tempo override.

---

## 3. WebSocket: Browser ↔ GUI Bridge (`ws://localhost:3000`)

### Server → Browser (`{ type, ... }`)

| `type` | Payload | Description |
|---|---|---|
| `presets` | `data: { V3, Hydrasynth, 'SH-4d', Moog, 'Acid V', 'Augmented Mallets', synths, synthMeta, moogBanks }` | Full catalog from `presets/catalog.json` (sent on connect and `getPresets`). |
| `state` | `data: <state>` | Parsed `/cadenza/state` payload. |
| `graph` | `fragments: <node[]>` | Reassembled fragment graph from `/cadenza/graphNode`. |
| `patchSets` | `data: { songName, patchSets, defaultPatchSet }` | Patch-set list and default metadata from disk. |
| `sequences` | `data: { songName, sequences, defaultSequence }` | Saved sequence list (`{ name, fragments }[]`) and default metadata from disk. |
| `sequenceSaveResult` | `data: { ok, name?, error? }` | Result of saving or validating a sequence. |
| `songList` | `songs: string[]` | `.ck` scripts discovered under `music/`. |
| `transition` | `from, to` | Fragment transition edge notification. |
| `noteOn` | `dev, note, vel, beat, durBeats` | Piano-roll / notation note-on (`beat` and `durBeats` are `null` when unknown). |
| `noteOff` | `dev, note` | Piano-roll note-off. |
| `allNotesOff` | `dev` | Piano-roll all-notes-off. |
| `tempoUpdate` | `effectiveBpm, baseBpm, tempoScale` | Lightweight live effective tempo readout (~20 Hz throttled). |
| `midiKeyboards` | `data: { id, label, midiName }[]` | Available hardware MIDI keyboard controllers discovered via `chuck --probe`. |
| `recordingStatus` | `data: { phase, ... }` | Video/audio recording lifecycle update (`idle`, `preparing`, `preroll`, `recording`, `postroll`, `finalizing`, plus optional `lastRecording` / `error`). |
| `recordReset` | — | Broadcast before recording pre-roll so the dashboard clears notes/scroll cleanly. |

### Browser → Server (`{ type, value }`)

- **Simple OSC pass-throughs:** `device`, `golden`, `allMode`, `save`, `shutdown`, `play`, `pause`, `restart`, `nextFragment`, `loopFragment`, `muteDevice`, `soloDevice`, `prevPresetCat`, `prevPreset`, `nextPreset`, `nextPresetCat`, `setTempo`, `setTempoLive`, `setTempoScale`.
- **Parameterized OSC commands:** `setParam` (`{ devIdx, param, value }`), `setPreset` (`{ devIdx, presetName }`), `setSynth` (`{ devIdx, synthName }`), `setChannel` (`{ devIdx, channel }`), `setKeyboard` (`{ devIdx, keyboardName }`), `setSynthAndPreset` (`{ devIdx, synthName, channel, presetName }`).
- **Disk / Process commands:** `getSongs`, `loadSong` (`value: relPath`), `editSong`, `openSynthApp` (`{ uiName }`), `getPresets`, `getMidiKeyboards`, `getPatchSets`, `selectPatchSet`, `createPatchSet`, `renamePatchSet`, `setDefaultPatchSet`, `deletePatchSet`, `getSequences`, `selectSequence`, `saveSequence`, `renameSequence`, `setDefaultSequence`, `deleteSequence`, `startRecording` (`{ viewport, songName, patchSetName }`), `stopRecording` (`{ abort? }`), `revealRecording` (`{ path }`), `openRecording` (`{ path }`).
