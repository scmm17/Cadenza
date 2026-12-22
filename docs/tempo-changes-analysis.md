# Tempo Changes in Cadenza: Architectural Analysis

This document analyzes two levels of tempo-change support in Cadenza:

1. **Part 1 — Per-fragment tempo changes**, including whether they are sufficient for Standard MIDI Files (SMFs) that contain multiple tempo events.
2. **Part 2 — General and continuous tempo changes** (*accelerando*, *ritardando*, smooth MIDI tempo maps, and responsive live tempo-slider adjustments), focusing on why future wall-clock note-off scheduling breaks down today and how to redesign scheduling and tempo representation in Cadenza.

> **Status:** Implemented across Phases 1–3 on branch `feature/musical-clock` (`MusicalClock`, beat-scheduled note-offs, `TempoMap`, `MidiImporter` tempo-map ingestion, live `userTempoScale` slider UX, Fragment Graph tempo badges/tooltips, and opt-in 24-PPQN `MidiClockOut`). See [docs/framework.md](framework.md), [docs/creating-music.md](creating-music.md), and [docs/osc-protocol.md](osc-protocol.md) for current APIs and wire protocols.

---

## Executive Summary

- **Per-fragment tempo changes (Part 1)** are small and localized to implement. They work well for authored multi-section pieces and macro multi-movement MIDI files (such as *Brandenburg Concerto No. 3*'s movement boundaries), **but they cannot faithfully handle** the intra-bar ritardandos, sub-beat fermatas, or expressive rubato found in most multi-tempo MIDI files currently in `music/midi/`.
- **General tempo changes (Part 2)** require decoupling **musical time (beats)** from **wall-clock time (`dur` / `now`)** via a single authoritative `MusicalClock` and a **musical-beat Note-Off scheduler** (`offBeat` queue). That eliminates pre-baked future note-off drift, fixes inter-shred phase drift across `Song.playParts()`, `GridPart`, `ChordProgression`, `MidiPart`, and `ScorePart`, makes the live tempo slider respond immediately and coherently, and subsumes Part 1 as a trivial single-segment `TempoMap`.

---

## Part 1: Per-Fragment Tempo Changes & Multi-Tempo MIDI Files

### 1.1 Current State of Tempo in Cadenza

Tempo is currently modeled as a single mutable scalar on `SongContext` with no fragment-level ownership or distinction between authored score tempo and live user override:

| Component | File | Current Behavior |
|---|---|---|
| Core timing state | `framework/composition/song-context.ck:11-12, 38-42, 60-67` | Stores scalar `float BPM` and `dur beat` (`60::second / bpm`). Helper methods (`whole()`, `half()`, `quarter()`, `eighth()`, `sixteenth()`, `dottedQuarter()`, `dottedHalf()`, `tripletEighth()`) compute durations directly from `beat`. |
| Engine tempo setter | `framework/song/song.ck:460-465` | `Song.setBPM(float bpm)` updates `BPM` and `beat`, then calls `GuiLink.onBpmChanged(beat)`. |
| Fragment model | `framework/composition/fragment.ck:22-28, 127-141` | `Fragment` holds `name`, `repeatCount`, `currentRepeat`, `parts[]`, and `nextFragments[]` — no tempo field. |
| OSC control | `framework/control/osc-control.ck:110-115, 210` | Receives `/cadenza/tempo, i`, clamps to `40..240`, calls `song.setBPM(bpm * 1.0)` and `song.notifyStateChanged()`. |
| Patch-set persistence | `framework/song/patch-set-store.ck:234-245` | Persists a single top-level `bpm` float in each patch-set YAML file. |
| Unsaved-diff detection | `gui/js/state.js:173, 211-218` | Normalizes `bpm` to an integer and flags `base.bpm !== curr.bpm` as an unsaved patch-set change. |
| Live clock & GUI beat | `framework/core/gui-link.ck:29-43, 62-93` | Tracks a beat anchor (`clockBaseBeat`, `clockBaseTime`, `clockBeatDur`). `onBpmChanged(beat)` rebases cleanly; `Song.playParts()` emits `GuiLink.sendBeat(musicalBar, b, quarter(), BPM)` on each quarter note (`framework/song/song.ck:963, 997, 1007`). |
| Tempo slider UI | `gui/index.html:64`, `gui/js/devices-table.js:582-595, 680-688` | `<input type="range" id="tempoSlider" min="40" max="240">` sends integer `setTempo` on `input` events. |
| Notation scroll | `gui/js/notation-scroll.js:1046-1086` | `notationOnBeat()` already updates `clockBpm` on every beat packet (clamped to `20..300`). |

### 1.2 What Is Involved in Supporting Per-Fragment Tempo Changes

Implementing clean per-fragment tempo changes requires coordinated changes across five small areas:

#### A. Data Model on `Fragment` and Scoped vs. Sticky Semantics

A `Fragment` needs an optional tempo specification (conceptual API sketch — not implemented):

```chuck
// Conceptual fields on Fragment
float tempoBpm;    // <= 0.0 means "inherit song baseline"
float tempoScale;  // default 1.0 (optional relative contrast, e.g., 0.85x)

fun Fragment setTempo(float bpm)      { bpm => tempoBpm; return this; }
fun Fragment setTempoScale(float s)   { s => tempoScale; return this; }
```

A crucial design choice is **scoped (auto-restore)** vs. **sticky** tempo semantics:

- **Sticky** (mutate `song.BPM` when entering a fragment and leave it there): breaks down immediately in Cadenza's non-linear `Fragment` graph (`FragmentTransition` weighted random jumps, `queueFragmentByName`, `loopFragmentByName`, and `SequenceStore`). Jumping from a slow bridge (72 BPM) back to a verse with no explicit tempo would trap the verse at 72 BPM.
- **Scoped (recommended)** (compute effective BPM from `fragment.tempoBpm > 0 ? fragment.tempoBpm : song.baseBPM`): guarantees every fragment always plays at its intended tempo regardless of which path reached it.

#### B. Execution Point in `Fragment.play()` / `Song.playParts()`

The fragment's effective BPM must be applied in `Fragment.play()` **before** both `song.notifyStateChanged()` and `song.playPartOnce()` (`Song.playParts()`):

1. `Song.playParts()` (`framework/song/song.ck:951-964`) calls `part.totalDuration(this)` and broadcasts beat 0 via `GuiLink.sendBeat(musicalBar, 0, quarter(), BPM)` before sporking part shreds.
2. `GridPart.play()` (`framework/composition/grid-part.ck:38-39`) and `ChordProgression.play()` (`framework/composition/chord-progression.ck:74`) cache `tickDur`, `mainStepDur`, and `noteDuration` once upon entering `play()`. Setting BPM even one step late leaves those parts running at the previous fragment's tempo for the entire fragment.
3. On `Song.restart()` (`framework/song/song.ck:513-538`) and natural end-of-song reset, restore the initial fragment's effective BPM (or `song.baseBPM`).

#### C. Separating Authored Tempo from Live User Tempo Override (Critical Subtlety)

Without separating **score tempo** from **user tempo multiplier**, per-fragment tempos create two immediate bugs:

1. **Slider clobbering:** If the user drags the tempo slider during Fragment A (say, 120 → 135 BPM), entering Fragment B (authored at 96 BPM) either silently overwrites the user's speed preference or destroys the authored contrast between A and B.
2. **False patch-set diffs:** `PatchSetStore` (`framework/song/patch-set-store.ck:236`) saves `song.BPM`, and `gui/js/state.js:211-218` compares `base.bpm !== curr.bpm`. Every fragment transition with a different BPM would falsely mark the active patch set as having unsaved edits — and pressing Save would overwrite the song's baseline tempo with whichever fragment happened to be playing.

The clean fix is:

- `song.baseBPM`: authored baseline tempo (persisted in patch-set YAML).
- `frag.tempoBpm` / `frag.tempoScale`: authored fragment-level tempo override (never persisted as a patch-set edit).
- `song.userTempoScale` (default `1.0`): global user multiplier controlled by the slider, so:
  - `scoreBpm = (frag.tempoBpm > 0 ? frag.tempoBpm : song.baseBPM) * frag.tempoScale`
  - `effectiveBpm = scoreBpm * song.userTempoScale`

#### D. Boundary Note-Offs and Sustain

Step changes strictly at fragment boundaries are mostly safe from note-off bleed because `Part.playNote()` (`framework/composition/part.ck:97`) and `MidiPart.play()` (`framework/composition/midi-part.ck:115`) clamp note durations to `remainDur` (the end of the fragment), and `Patch.noteOn()` subtracts `1::ms` (`framework/devices/patch.ck:457`). Remaining edge cases to watch:

- `legato` notes in `Part.playProbabilityRhythm()` pass `duration = 0::ms` (`framework/composition/part.ck:148-149`), relying on the next note-on or `sendAllNotesOff()` to end them.
- `MidiPart.setGate(float g)` allows `g` up to `1.5` (`framework/composition/midi-part.ck:48-54`), which can extend past a fragment boundary until clamped by `remainDur` in `Part.playNote()`.
- `oldShreds` cleanup in `Song.playParts()` (`framework/song/song.ck:1029-1034`) kills prior-fragment part shreds, though any already-sporked `noteOffFun` shreds continue on their own timers until they fire or are invalidated by `noteGen[note]`.
- `Song.holdEndingSustainTail()` (`framework/song/song.ck:799-833`) counts 8 `quarter()` beats, so it naturally tracks the final fragment's BPM.

#### E. OSC, GUI, and Visualization Touchpoints

- `StateBroadcaster.buildGraphNodeJson()` (`framework/control/state-broadcaster.ck:137-162`) can emit an optional `"bpm"` field so `gui/js/fragment-graph.js` can show tempo badges or tooltip lines on nodes.
- `OscControl` (`framework/control/osc-control.ck:112`) and `#tempoSlider` (`gui/index.html:64`) currently clamp to `40..240` BPM, which cannot represent slow musical markings (such as 20 BPM in *Brandenburg Concerto No. 3* or 15 BPM in *Passacaglia and Fugue*).
- `notation-scroll.js:1052` already accepts per-beat `bpm` updates from `/cadenza/beat`, clamped to `20..300`, so macro per-fragment shifts render cleanly in notation scroll without major changes.

---

### 1.3 Would Per-Fragment Tempo Changes Help with Multi-Tempo MIDI Files?

Today, `MidiFile` (`framework/core/midi-file.ck:458-462`) parses every `0xFF 0x51` (`Set Tempo`) meta event into `mf.tempos[]` (unsorted), but only uses the earliest event to populate `mf.initialBpm` (`framework/core/midi-file.ck:595-604`). `MidiImporter` (`framework/composition/midi-importer.ck:280`) only exposes `imp.bpm()` and slices fragments by manual `addSection(...)`, SMF markers (`>= 2`), or fixed `defaultBarsPerFragment` (`16`) chunks (`framework/composition/midi-importer.ck:59, 372-408`).

Inspecting the actual tempo maps in `music/midi/` reveals **three distinct categories** of multi-tempo MIDI files:

| Category | Real Examples in `music/midi/` | Observed Tempo Structure | Does Per-Fragment Tempo Help? |
|---|---|---|---|
| **A. Macro / movement-level shifts** | `bwv1048-brandenburg-3.mid` (`music/Bach/brandenburg-3.ck`, already manually split into 11 sections across 282 bars) | `105 BPM` (bar 0) → `95` (bar 136.0) → `50` (bar 136.5, *II. Adagio*) → `115` (bar 138.0, *III. Allegro*) | **Yes, partially.** Assigning a tempo per section handles movement boundaries cleanly (e.g., 105 → 50 → 115 BPM), especially if `MidiImporter` can auto-apply each section's starting/dominant BPM. *(Still misses intra-bar dips like bar 136.5 and the ending rit.)* |
| **B. Intra-bar / sub-beat ritardandos & fermatas** | `bwv582-passacaglia-and-fugue.mid` (17 raw `0x51` events, 10 distinct changes)<br>`bwv787-sinfonia-01.mid` (9 events)<br>`bwv847-wtc1-fugue-02.mid` (6 events)<br>`bwv1048-brandenburg-3.mid` (final bar) | • `bwv582`: `72→66→50→72` across bars 125.75–126.25; `64→15→72` inside bar 214 (beats 213.12–213.38); `68→44→32` across bars 217.25–218.44<br>• `bwv787`: `88→86→83→80→75→72→68→57` inside bar 20 alone (bars 19.15–19.89), then `88` at bar 20.0<br>• `bwv847`: `80→75→70→60→54` inside bar 31 (bars 30.0–30.5)<br>• `bwv1048`: `80→20` inside bar 282 (bars 281.25–281.88) | **No.** `Fragment` is a whole-measure structural container (`numberOfMeasures`, 4-beat bar loop, Cytoscape graph node, Sequence Editor slot). It cannot switch tempo on beat 2.5 or step 7 times inside a single measure. |
| **C. Expressive rubato / performance-captured MIDI** | `bwv1050-brandenburg-5-mvt1.mid` (tpq=48, ~228 bars) | **274 raw `0x51` events** (208 tick-deduplicated entries, including consecutive duplicate `86.0` BPM events), continuously varying across `37.0–146.0` BPM | **No.** Converting tempo changes into fragments would explode the fragment graph into hundreds of nodes and break phrasing by cutting sustained notes at `sliceEndTick`. |

> **Coupled meter caveat:** `MidiImporter.addSection()` converts 1-based bar numbers to ticks using a single initial `midi.ticksPerBar()` (`framework/composition/midi-importer.ck:325-335`), and `MidiPart` hardcodes `ticksPerQuarter * 4` (`framework/composition/midi-part.ck:43, 91`). Files with mid-piece time-signature changes (such as `bwv1048-brandenburg-3.mid`'s 4/4 → 12/8 transition) also drift in bar alignment independently of tempo.

**Part 1 Verdict:** Per-fragment tempo changes are a worthwhile feature for authored multi-tempo songs and Category A MIDI sections, but they **do not solve** general multi-tempo MIDI playback (Categories B and C).

---

## Part 2: General & Continuous Tempo Changes

Supporting *accelerando*, *ritardando*, dense MIDI tempo maps, and responsive live slider changes requires confronting the deeper architectural assumption in Cadenza: **today, musical time is converted into wall-clock `dur` too early and cached independently in multiple shreds.**

### 2.1 Root-Cause Diagnosis: Four Places Where the Current Architecture Breaks

#### 1. Pre-Baked Wall-Clock Note-Offs (`framework/devices/patch.ck:456-470, 552-559`)

When a part calls `patch.noteOn(note, velocity, duration)`, `duration` is a wall-clock `dur` computed at Note-On time. `Patch` either pushes `(note, offDur, gen)` onto `pendingOffNotes` for `noteOffDispatcherLoop()` or directly sporks `noteOffFun(note, offDur, gen)`, which blocks on:

```chuck
duration => now;
if (note >= 0 && note < 128 && noteGen[note] != gen) {
    return;
}
noteOff(note);
```

Because `offDur` is frozen at Note-On time:

- **During an accelerando or upward slider drag:** the next beat arrives early, while previously triggered notes are still waiting on the old (longer) wall-clock duration. Notes hang past their musical release, causing harmonic mud, voice stealing, or unintended monosynth legato/glide on instruments like Moog Messenger or Roland S-1.
- **During a ritardando or downward slider drag:** previously triggered notes expire early on the old (shorter) wall-clock duration while the next onset is delayed, leaving audible gaps and choppy articulation.

#### 2. Wall-Clock `Song.advance(dur d)` (`framework/song/song.ck:488-511`) & Inter-Shred Drift

`Song.advance(dur d)` locks `now + d => time target` on entry and polls every `20::ms` only for `restartRequested` and `SongContext.isPaused` — it never re-evaluates tempo. This causes two failures:

- **Lag on long values:** A whole-note chord or multi-beat rest ignores tempo changes until the full pre-computed `advance(d)` finishes (seconds of lag at slow tempos).
- **Permanent phase drift between shreds:** Different shreds sample `song.beat` at different intervals:
  - `Song.playParts()` samples `quarter()` once per beat (`framework/song/song.ck:1005-1017`).
  - `Part.playProbabilityRhythm()` samples `song.whole() / notesPerMeasure` once per step (`framework/composition/part.ck:164`).
  - `MidiPart` (`framework/composition/midi-part.ck:108-109`) and `ScorePart` (`framework/composition/score-part.ck:580-581`) sample `song.beat` only between note onsets — so a dense 16th-note voice tracks a ramp closely while a sparse bass voice holding half notes lags behind and permanently desynchronizes.

#### 3. Cached Step Durations in `GridPart` and `ChordProgression`

- `GridPart.play()` (`framework/composition/grid-part.ck:38-39`) computes `tickDur` and `mainStepDur` **once** before its bar loop. Because all four modern generators extend `GridPart`, **`DrumKitPart`, `BassPart`, `CompPart`/`LeftHandGroovePart`, and `ImprovPart` completely ignore live tempo changes for an entire multi-bar cycle**, drifting completely out of sync with `Song.playParts()`.
- `ChordProgression.play()` (`framework/composition/chord-progression.ck:74`) similarly caches `noteDuration` once before its chord loop.

#### 4. OSC, Telemetry, and UI Bottlenecks

- `/cadenza/tempo, i` (`framework/control/osc-control.ck:110-115, 210`) accepts integers only (`40..240`).
- Every incoming tempo message calls `song.notifyStateChanged()`, which reprints the terminal table, rewrites `dashboard.md` to disk, and serializes full device state JSON (`framework/song/song.ck:205-211`). That is far too expensive for smooth 20–60 Hz tempo ramps or live slider drags.

---

### 2.2 Core Architectural Solution: A Single Authoritative `MusicalClock`

The principled fix is to schedule **all** musical events — part advances, bar/beat ticks, GUI playhead position, and Note-Offs — in **monotonic musical beats ($B$)** driven by a single authoritative clock that integrates instantaneous effective BPM over wall-clock time:

$$B(t) = B(t_0) + \int_{t_0}^{t} \frac{\text{BPM}_{\text{eff}}(\tau)}{60} \, d\tau$$

In discrete steps of duration $\Delta t$ (e.g., 1–2 ms), while not paused:

$$\Delta B = \frac{\Delta t}{60\text{ s}} \cdot \text{BPM}_{\text{eff}}$$

```text
CURRENT (Wall-Clock Per-Shred)
  Song.playParts() ─▶ advance(quarter()) ────────▶ now += frozen dur
  GridPart         ─▶ cached tickDur ────────────▶ now += frozen dur   (drifts!)
  MidiPart         ─▶ advance(ticks * song.beat) ▶ now += frozen dur   (drifts!)
  Patch.noteOn()   ─▶ spork noteOffFun(dur) ─────▶ now += frozen dur   (hangs / clips!)

PROPOSED (Shared Musical-Beat Clock)
  TempoMap (score BPM as f(fragmentBeat)) ┐
                                          ├─▶ effectiveBpm(B) ─▶ MusicalClock (1..2 ms tick)
  userTempoScale (smoothed live slider)  ┘       │
                                                  ├──▶ NoteOffScheduler (fires due offBeat FIRST)
                                                  ├──▶ Song.playParts() (wakes on integer beats)
                                                  ├──▶ All Part shreds  (waitUntilBeat(targetBeat))
                                                  └──▶ GuiLink.currentBeat() (exact clock.songBeat)
```

#### ChucK-Specific Execution Mechanics

ChucK has **no `select()` / timed `Event => now` primitive** — a shred can wait on a `dur` OR an `Event`, never both in a single statement. Two integration strategies fit ChucK cleanly:

| Strategy | How It Works | Trade-offs |
|---|---|---|
| **Fixed fine-quantum tick (`1::ms`–`2::ms`)** | Single clock shred advances `1::ms => now` (or `2::ms`), integrates `songBeat`, dispatches due Note-Offs, and wakes waiting beat waiters (`Event.broadcast()`). | Simplest code, bounded ≤1–2 ms jitter (smaller than typical USB-MIDI jitter), reacts to slider drags within 1–2 ms. Very low CPU in ChucK for one shred looping at 500–1000 Hz. |
| **Adaptive chunked sleep (`min(estDurToNextDeadline, 2..5::ms)`)** | Extends the existing `20::ms` chunking pattern already used in `Song.advance()` (`framework/song/song.ck:505-509`), shortening the chunk cap to 2–5 ms during active playback/ramps (and clamping against `pause` / `restart`). | Lower idle wakeup rate while preserving crisp beat transitions and rapid slider response; slightly more edge-case logic when deadlines shift mid-sleep. |

In headless `--silent` unit tests (`MockSong` in `test/mock-patch.ck`), `advanceBeats(float dBeats)` jumps `songBeat` directly and fires all due Note-Offs synchronously in virtual order — keeping tests instantaneous and deterministic without running 1 ms loops.

#### Respecting Cadenza's Acyclic `@import` Hierarchy

ChucK forbids circular `@import`s, and Cadenza enforces `core → devices → composition → control → song`. Two placement options exist:

- **Option A — `MusicalClock` in `framework/core/musical-clock.ck` (Recommended):**
  - Imported by `GuiLink`, `Patch`, `SongContext`, and `Song`.
  - Allows `GuiLink.currentBeat()` (`framework/core/gui-link.ck:29-43`) to read `clock.songBeat` directly instead of maintaining a parallel dead-reckoning estimator.
  - Allows `Patch` to enqueue beat-scheduled Note-Offs directly if desired, keeping `Patch` self-contained across live and test usage.
- **Option B — Clock-agnostic `Patch`, scheduler in `framework/composition/`:**
  - `Patch` stays ignorant of musical beats (only sends MIDI Note-On/Off immediately); a `NoteOffScheduler` lives in `composition/` and is called through `SongContext` / `Part.playNoteBeats()`.
  - Cleaner separation of device I/O from timing, at the cost of ensuring all callers go through `Part`/`SongContext` (or leaving `Patch.noteOn(note, vel, dur)` as a pure wall-clock fallback).

A practical hybrid puts the lightweight `MusicalClock` (state + beat math + waiter registry) in `framework/core/`, while `Song` owns the running clock shred and `NoteOffScheduler` loop (so `MockSong` never spawns background shreds).

---

### 2.3 Fixing Future Note-Off Scheduling: Comparing Three Approaches

| Approach | Mechanism | Pros | Cons |
|---|---|---|---|
| **1. Beat-Scheduled Note-Off Queue (Recommended)** | Notes enqueue `(patch, note, offSongBeat, gen, minWallTime)` into a single scheduler queue instead of sporking `noteOffFun(note, dur, gen)`. | • Always releases on the exact musical beat across accelerando, ritardando, and live slider drags.<br>• Zero accumulated drift.<br>• **Deterministic phase ordering:** the clock dispatches due Note-Offs *strictly before* waking part shreds at the same `songBeat`, eliminating the fragile `duration - 1::ms` hack (`patch.ck:457`) while keeping `Patch.noteOn`'s active-note safety net.<br>• Replaces thousands of per-note shreds (e.g., 25,151 in *Brandenburg 3*) with 1 loop over `O(active notes)` (typically < 32).<br>• Monotonic `offSongBeat` allows notes tied across fragment boundaries to sustain naturally instead of being clipped by `oldShreds.exit()`. | • Needs a small optional wall-clock floor (e.g., `15–20::ms`) for drums/staccato at extreme speeds so hardware synths receive a full trigger pulse.<br>• Requires beat-based API (`noteOnBeats` / `playNoteBeats`) alongside legacy `noteOn(note, vel, dur)`. |
| **2. Mutable `remainingBeats` Countdown** | Track active notes by decrementing `remainingBeats` on each tempo change and recomputing a wall-clock timer. | • Conceptually close to current code if tempo changes are rare. | • Strictly inferior to absolute `offSongBeat`: accumulates floating-point drift during dense ramps (hundreds of updates), requires cancelling/re-sporking timers, and still risks per-shred race conditions. |
| **3. Explicit Note-On / Note-Off Streams per `Part`** | Each `Part` emits paired onset and release events as it advances. | • Maps naturally onto pre-parsed note lists like `MidiPart` and `ScorePart`. | • Duplicates pending-note bookkeeping across every generative part (`GridPart`, `CompPart`, `BassPart`, `ImprovPart`, `Part.playProbabilityRhythm`) and complicates cleanup on `restart()` or fragment transitions. |

---

### 2.4 Making the Live Tempo Slider Respond Sensibly

#### Multiplicative Scale Over Score Tempo

With a `TempoMap` active, the slider should control a **multiplicative `userTempoScale`** rather than overwriting `scoreBpm`:

$$\text{BPM}_{\text{eff}}(B) = \operatorname{clamp}\!\left(\text{scoreBpm}(B) \cdot \text{smoothedScale},\; \text{MIN\_BPM},\; \text{MAX\_BPM}\right)$$

- When a song has a constant tempo (`scoreBpm == baseBPM`), this behaves identically to a standard BPM slider (`userTempoScale = sliderBpm / baseBPM`).
- When a song has authored accelerandos, ritardandos, fermatas, or per-fragment tempo contrasts, dragging the slider scales the *entire expressive curve* proportionally instead of flattening it or being overwritten at the next event.

#### Slider UX Options When a Dynamic `TempoMap` Is Active

| Option | Behavior | Pros / Cons |
|---|---|---|
| **1. Base/Reference BPM Slider + Live Effective Readout (Recommended)** | Slider always controls `baseBPM` / `userTempoScale = sliderVal / baseBPM`. When a map or ramp is active, an adjacent small readout shows live effective BPM (and optionally a `100%` / `×1.10` reset pill). | Never jumps wildly under the user's cursor during a 20 BPM fermata; easy to understand both the reference tempo and the live tempo. |
| **2. Dual-Mode Slider (BPM vs. Speed %)** | Shows `40–240 BPM` for static songs, and switches (or toggles) to `50%–200%` speed scale when a song uses a dynamic `TempoMap`. | Explicit and musically accurate for dynamic pieces; slight UI mode change to learn. |
| **3. Tracking Slider with Scale Capture** | Slider visually moves with live effective BPM when idle, and captures `userTempoScale` on pointer down. | Intuitive on gentle ramps, **but suffers from a fermata trap**: grabbing the slider while a piece briefly dips to 20 BPM computes a huge multiplier relative to instantaneous `scoreBpm`. |

#### Smoothing, OSC Protocol, and Telemetry Decoupling

- **Slew-rate smoothing:** Smooth `userTempoScale` transitions with a short one-pole filter (`~30–80 ms` time constant) so discrete integer steps from the HTML range slider never produce audible staircase jumps.
- **Float OSC & wider internal range:** Upgrade `/cadenza/tempo` to float (or add `/cadenza/tempoScale, f` for backwards compatibility with older live `chuck` processes). Keep internal `scoreBpm` bounds wide (e.g., `5.0..400.0` BPM) so Baroque fermatas (15–20 BPM) play accurately without clamping.
- **Decouple live tempo telemetry from `notifyStateChanged()`:** During smooth ramps or slider drags, send a lightweight throttled message (e.g., `/cadenza/tempoUpdate, ff` with `effectiveBpm` and `userTempoScale`, ~15–20 Hz) rather than calling `Song.notifyStateChanged()` (which reprints the terminal table, writes `dashboard.md`, and serializes full device state).
- **Persistence & diffing:** Persist only `baseBPM` in `PatchSetStore`, and commit slider edits on the DOM `change` event (release) rather than continuous `input` events, so dynamic tempo ramps never trigger false unsaved-change indicators in `gui/js/state.js`.

#### Visualizer Impact (`piano-roll.js` & `notation-scroll.js`)

- **`gui/js/piano-roll.js`** scrolls in wall-clock milliseconds (`pxPerMs = 0.12`), so accelerandos naturally compress notes and ritardandos stretch them with **no changes required**.
- **`gui/js/notation-scroll.js`** operates in beat space. Because `GuiLink.currentBeat()` can report exact `clock.songBeat`, notation continues engraving clean rhythmic values (quarters, eighths, triplets) even through steep ritardandos and fermatas! It only needs smooth `clockBpm` updates and relaxing the hard `bpm >= 20 && bpm <= 300` clamp in `notationOnBeat()` (`gui/js/notation-scroll.js:1052`).

---

### 2.5 Representing Tempo Curves & Maps in the Cadenza Framework

#### `TempoSegment` and `TempoMap` (`framework/composition/tempo-map.ck`)

Define tempo as a piecewise curve in **musical beat coordinates**, evaluated at fragment-local beat $b$:

- `startBeat`: start offset in beats (`>= 0.0`).
- `durationBeats`: ramp length in beats (`0.0` = instantaneous step change).
- `startBpm`: starting BPM (`<= 0.0` = inherit previous segment's end BPM / `song.baseBPM`).
- `endBpm`: ending BPM.
- `curveType`: `STEP`, `LINEAR`, `EXPONENTIAL`, `EASE_IN`, `EASE_OUT`, `EASE_IN_OUT`.

For normalized progress $u = \operatorname{clamp}((b - b_0) / d,\; 0,\; 1)$:

| Curve | Formula for $T(u)$ | Musical Character |
|---|---|---|
| `STEP` | $T_1$ | Instantaneous *subito* tempo change (standard SMF `0x51` event). |
| `LINEAR` | $T_0 + (T_1 - T_0) \cdot u$ | Constant BPM change per beat; simple and predictable for small ramps. |
| `EXPONENTIAL` | $T_0 \cdot (T_1 / T_0)^u$ | Perceptually symmetric for large ratios (e.g., halving or doubling tempo feels uniform throughout). |
| `EASE_IN` | $T_0 + (T_1 - T_0) \cdot u^2$ | Holds steady initially, then pulls back/pushes harder toward the end (natural *poco a poco ritardando*). |
| `EASE_OUT` | $T_0 + (T_1 - T_0) \cdot (1 - (1 - u)^2)$ | Responds immediately, then settles gently into the target tempo. |
| `EASE_IN_OUT` | Smoothstep: $T_0 + (T_1 - T_0) \cdot (3u^2 - 2u^3)$ | Graceful transitions between two steady sections. |

#### Fragment-Local Attachment & Repeat Scope

Attaching a `TempoMap` to each `Fragment` in **fragment-local beats** (`0 .. fragmentBeats`) preserves Cadenza's compositional model:

- Fragments remain self-contained and composable in non-linear graphs, loops, queued jumps, and `SequenceStore` sequences.
- A fragment's `tempoMap` can carry a repeat scope (`EVERY_PASS` vs. `FINAL_PASS_ONLY`), which makes cadential ritardandos on the last repeat effortless.
- **Part 1 unifies cleanly:** a static per-fragment tempo is just a 1-segment `TempoMap` with `STEP` at beat `0.0`.

#### Illustrative ChucK API Sketches *(Initial Design — see [creating-music.md](creating-music.md) for final shipped signatures)*

```chuck
// 1. Static per-fragment tempo (Part 1 as a 1-segment TempoMap)
chorus.setTempo(128.0);

// 2. Authored cadential ritardando on the final repeat only
TempoMap outroTempo;
outroTempo.atBar(1, 120.0);
outroTempo.ritardando(3, 2, 72.0, TempoCurve.EASE_IN); // startBar, lenBars, targetBpm, curve
outro.setTempoMap(outroTempo);
outro.setTempoScope(TempoScope.FINAL_PASS_ONLY);

// 3. Mid-section accelerando and fermata dip-and-return
TempoMap bridgeTempo;
bridgeTempo.atBeat(0.0, 96.0);
bridgeTempo.accelerandoBeats(8.0, 8.0, 132.0, TempoCurve.EXPONENTIAL);
bridgeTempo.atBeat(20.0, 48.0);   // fermata
bridgeTempo.atBeat(22.0, 132.0);  // a tempo

// 4. MidiImporter auto-populating per-fragment TempoMaps from sorted/deduplicated 0x51 events
// (For each section [sec.startTick, sec.endTick): map initial active BPM at beat 0.0,
//  plus every distinct tempo event inside the slice as a STEP segment at localBeat.)
```

#### Part Migration & Testing Surface

| File / Class | Migration Needed for Beat-Based Clock |
|---|---|
| `framework/song/song.ck` (`Song.playParts`) | Replace `advance(quarter())` with `clock.waitUntilBeat(targetBeat)` using the same authoritative beat grid; stop clipping cross-boundary beat-scheduled note-offs. |
| `framework/composition/grid-part.ck` (`GridPart`) | Remove cached `tickDur` / `mainStepDur`; step by `tickBeats` via `waitUntilBeat(...)` and pass `stepBeats` / `remainBeats` (or compute `dur` dynamically for legacy callers). Automatically fixes `DrumKitPart`, `BassPart`, `CompPart`, `LeftHandGroovePart`, and `ImprovPart`. |
| `framework/composition/chord-progression.ck` | Replace cached `noteDuration` with beat-based step and `playNoteBeats(...)`. |
| `framework/composition/part.ck` (`Part.playProbabilityRhythm`) | Advance by fractional beats (`4.0 / notesPerMeasure`) and schedule note-offs in beats. |
| `framework/composition/midi-part.ck` | Advance directly by `relTicks / ticksPerQuarter` beats and call `playNoteBeats(..., durTicks / ticksPerQuarter)` — no pre-conversion to `dur`. |
| `framework/composition/score-part.ck` | Same as `MidiPart` using `ScorePart.TPQ()`. |
| `framework/composition/rest-part.ck` | Replace `song.advance(song.quarter())` with `song.advanceBeats(1.0)`. |
| `test/mock-patch.ck` (`MockSong`, `MockPatch`) | Advance `songBeat` instantaneously and synchronously flush due mock note-offs so unit tests stay fast and deterministic in `chuck -s`. |

#### Additional Edge Cases & Future Opportunities

- **Time-signature beat counts:** `Song.playParts()` (`framework/song/song.ck:993, 1005`) and `MidiPart` (`framework/composition/midi-part.ck:43, 91`) assume 4 quarter-note beats per bar. Generalizing `beatsPerBar` alongside `TempoMap` will fix mid-piece meter changes in files like `bwv1048-brandenburg-3.mid` (4/4 → 12/8).
- **MIDI tempo-map preprocessing:** Sort `MidiFile.tempos[]` by tick (stable), keep the last event at identical ticks, and collapse consecutive duplicate BPM values (e.g., removing redundant `86.0` BPM events in `bwv1050-brandenburg-5-mvt1.mid`) to keep fragment `TempoMap`s compact.
- **Ending sustain tail:** Decide whether `Song.holdEndingSustainTail()` (`framework/song/song.ck:799-833`) should remain beat-based (following a final ritardando into a longer lush ring-out) or cap wall-clock duration so a 20 BPM ending doesn't hold the pedal for 24 seconds.
- **External MIDI Clock (`0xF8`, 24 PPQN):** Once `MusicalClock` integrates monotonic beats, emitting 24 pulses per quarter note becomes a trivial listener on `songBeat`, enabling tight tempo-ramp sync with external hardware sequencers and drum machines (e.g., Behringer RD-6, Roland S-1, SH-4d).

---

## Recommended Phased Roadmap

1. **Phase 1 — Authoritative Clock & Beat-Scheduled Note-Offs:**
   Add `MusicalClock` (`framework/core/musical-clock.ck`), integrate beat-scheduled Note-Offs (`offSongBeat` queue fired before beat waiters), wire `GuiLink.currentBeat()` to the clock, and migrate `Song.playParts()`, `GridPart` (fixing all four generator parts), `ChordProgression`, `Part.playProbabilityRhythm`, `MidiPart`, `ScorePart`, and `RestPart` — plus `MockSong` support in `test/mock-patch.ck`.
2. **Phase 2 — `TempoMap`, `MidiImporter` Ingestion & Live Tempo Scale:**
   Add `TempoSegment` / `TempoMap` on `Fragment` (covering static Part 1 per-fragment tempos as a 1-segment special case), sort/deduplicate `MidiFile.tempos[]` and populate fragment `TempoMap`s in `MidiImporter`, introduce `song.userTempoScale` with slew smoothing, widen internal BPM bounds (`5..400`), decouple throttled `/cadenza/tempoUpdate` telemetry from `notifyStateChanged()`, and update the dashboard slider UX.
3. **Phase 3 — Authoring Ergonomics & Visualization:**
   Add fluent `ritardando` / `accelerando` / `FINAL_PASS_ONLY` helpers, surface tempo badges/tooltips in `gui/js/fragment-graph.js`, relax `notation-scroll.js`'s `20..300` BPM clamp, and optionally add time-signature-aware `beatsPerBar` and 24-PPQN MIDI Clock (`0xF8`) output.
