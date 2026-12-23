# Creating Music with Cadenza

This guide walks you through the structure of a Cadenza composition file, from declaring instruments to building a full song with fragments and transitions. All compositions live in the `music/` directory as `.ck` files.

## The Anatomy of a Song File

Every composition follows the same pattern:

1. Import the framework
2. Declare global parameters (BPM, root note)
3. Create MIDI device (Patch) instances
4. Define musical content (NoteCollections, Chords, Parts)
5. Organize Parts into Fragments
6. Create the Song and call `play()`

### Imports

Import the umbrella framework entry point at the top of your song file:

```chuck
@import "../framework/cadenza.ck"
```

This single import pulls in `Song`, all `Patch` subclasses, `NoteCollection`, `Chord`, `ChordProgression`, `Melody`, `AleatoricMelody`, `SequentialMelody`, `ScorePart`, `DrumMachine`, `LSystemNotes`, and `MidiMapper`.

### Global Parameters

```chuck
90  => float BPM;    // Beats per minute
60  => int root;     // MIDI note number for the root (60 = middle C)
```

`root` is the tonal center of the composition. All chord and scale offsets are calculated relative to it.

You can also specify a display time signature on the `Song` object after constructing it:

```chuck
song.setTimeSignature("6:8");   // supported: "4:4" (default), "3:4", "2:4", "2:2", "5:4", "3:8", "6:8", "9:8", "12:8", "9:16"
```

This currently affects only the GUI notation scroll (note durations, beaming, barlines, rests, and the clef/meter display) and does not change playback timing.

---

## Instruments (Patches)

A `Patch` represents a physical or virtual MIDI device. Each class maps to a specific hardware synth. All constructors end with a volume argument (0–127).

### Available Patch Types

| Class | Hardware | Key Constructor Arguments |
|---|---|---|
| `Hydrasynth` | ASM Hydrasynth Explorer | `(string preset, int volume)` |
| `RolandS1` | Roland S-1 | `(int bank, int program, int volume)` |
| `RolandSH4d` | Roland SH-4d | `(int channel, int bank, int program, int volume)` or `(int channel, string patchName, int volume)` |
| `MoogMessenger` | Moog Messenger | `(int channel, int bank, int program, int volume)` |
| `BehringerRD6` | Behringer RD-6 | `(int volume)` |
| `V3GrandPiano` | V3 Grand Piano (XXL) | `(int channel, string presetName, int volume)` |

**Examples:**

```chuck
// Hydrasynth — load preset "D008" at volume 100
Hydrasynth hydra("D008", 100);

// Roland S-1 — bank 2, program 1, volume 64
RolandS1 s1(2, 1, 64);

// Roland SH-4d — channel 1, bank 3, program 7, volume 80
RolandSH4d sh4d(1, 3, 7, 80);

// Roland SH-4d used as a named drum kit on channel 10
RolandSH4d drumKit(10, "Drums", 70);

// Behringer RD-6 analog drum machine
BehringerRD6 rd6(94);
```

> **MIDI Channels**: MIDI channels in Cadenza are **1-based** when passed to constructors, but are stored as 0-based internally. Channel 10 is the standard General MIDI drum channel.

---

## Note Collections

A `NoteCollection` is an array of semitone offsets from the current root note. They are the building blocks for chords, scales, and arpeggios.

### Using Static Factories

`NoteCollection` provides a rich set of built-in collections:

```chuck
// Common chord voicings (I, IV, V, bVII)
NoteCollection.I_notes()
NoteCollection.IV_notes()
NoteCollection.V_notes()
NoteCollection.bVII_notes()

// Standard scales
NoteCollection.majorScale()
NoteCollection.minorScale()
NoteCollection.mixolydian_notes()

// Seventh chords
NoteCollection.I7_notes()
NoteCollection.IV7_notes()
NoteCollection.V7_notes()
```

### Creating Custom Note Collections

Pass any array of semitone offsets:

```chuck
[0, 4, 7, 12] => int major[];
NoteCollection majorNotes(major);
```

### Chords

A `Chord` wraps a `NoteCollection` and adds an octave offset, shifting its register up or down:

```chuck
Chord I_Low(NoteCollection.I_notes(), -1);   // I chord, one octave down
Chord IV_High(NoteCollection.IV_notes(), 0); // IV chord, normal register
```

### L-System Notes

`LSystemNotes` extends `NoteCollection` to generate algorithmic sequences from a YAML-defined L-system grammar (Lindenmayer system). This is an advanced technique for generating complex, self-similar melodic or rhythmic sequences.

```chuck
NoteCollection basis(NoteCollection.majorScale());
LSystemNotes lsys(basis, "my-lsystem.yaml");
```

The YAML file defines the start symbol, rewrite rules, offsets, and recursion depth. See `fz01.ck` for a real-world example.

---

## Rhythm and Probability

Parts use a `rhythmProbabilities` float array to decide which notes to actually play on each beat. A value of `1.0` means the note always plays; `0.0` means it always rests; values in between are probabilistic.

The array loops — if you have 8 beats but only 4 probabilities, the pattern repeats.

```chuck
// Play on beat 1 and 3, never on 2 and 4
[1.0, 0.0, 1.0, 0.0] => float probs[];
```

Velocities work the same way — they loop over the duration of the part:

```chuck
[120, 80, 100, 80] => int vels[];
```

Assign velocities to a part after constructing it:

```chuck
vels => myPart.velocities;
```

### Probability Mutation

Set `mutateProbabilityRange` on a Part to add subtle randomness to your probabilities each cycle, preventing mechanical repetition:

```chuck
0.4 => prog.mutateProbabilityRange;
```

---

## Musical Parts

Parts are the core performers. Each Part is attached to one Patch and plays for a specified number of measures at a given subdivision (notes-per-measure).

### ChordProgression

Plays a sequence of chords on a device, either simultaneously or arpeggiated.

```chuck
ChordProgression(
    Patch device,
    Chord chords[],
    int offsets[],      // semitone offset per chord
    int arpeggiated,    // true = arpeggio, false = block chord
    int notesPerMeasure,
    int numMeasures,
    float probabilities[]
)
```

**Example — block chords:**
```chuck
[0, 0, 0, 0] => int offsets[];
[I_Low, IV_Low, bVII_Low, IV_Low] => Chord chords[];
[1.0] => float probs[];
ChordProgression prog(sh4d, chords, offsets, false, 1, 4, probs);
```

**Example — arpeggiated:**
```chuck
ChordProgression arp(s1, chords, offsets, true, 16, 4, probs);
```

Set `true => prog.random` to randomize note selection within each chord instead of cycling through them in order.

### Melody

Plays individual notes from a `NoteCollection` sequentially.

```chuck
Melody(Patch device, NoteCollection scale, int npm, int numMeasures, float probs[])
```

### AleatoricMelody

Like `Melody`, but picks notes at random from the scale each time:

```chuck
AleatoricMelody melody(hydra, NoteCollection.majorScale(), 16, 4, probs);
```

### SequentialMelody

Steps through the scale in order, note by note. Set `true => mel.useAllNotes` to step continuously across multiple measures rather than resetting each measure:

```chuck
SequentialMelody bassLine(moog, NoteCollection.majorScale(), 8, 4, probs);
true => bassLine.useAllNotes;
```

### Scored / Notated Music (`ScorePart`)

`ScorePart` plays deterministic notated parts with exact durations, chords, ties across barlines, dynamics, and multiple merged voices on one instrument:

```chuck
ScorePart organ(greatOrgan);
organ.setVelocity(92);
organ.addVoiceBars([
    "G4:q D5:q Bb4:q. A4:e",
    "G4:e Bb4 A4 G4 F#4 A4 D4:q",
    "G4:h~",
    "G4:q D4+G4:h."
]);
```

- **Pitches & chords**: `C4` = middle C, `Bb4`, `F#4`, `G2`, chords with `+` (`D2+D3`), rests `r`.
- **Durations** (`:<dur>`, sticky across following notes): `w`, `h`, `q`, `e`, `s`, `t`/`32`, `64`, triplets (`e3`, `q3`, `h3`), dots (`.`), and sums (`h+e`).
- **Ties & modifiers**: trailing `~` ties across beats or bars; `@p`/`@mf`/`@f` or `@100` sets velocity; `g=1.0` sets gate; `setTranspose(semis)` transposes at playback.

### Standard MIDI File Import (`MidiImporter`)

`MidiImporter` loads a Standard MIDI File (`.mid`, SMF Format 0/1/2), assigns a distinct `Patch` device to every active MIDI channel in the file, and builds linearly-linked `Fragment`s ready for `Song`:

```chuck
MidiImporter imp("music/midi/bwv565-toccata-and-fugue.mid");
imp.setGate(0.96);
imp.addSection("Toccata I: Adagio",        1,  11);
imp.addSection("Toccata II: Prestissimo", 12,  30);
imp.addSection("Fugue: Exposition",       31,  52);
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

Song song("Toccata and Fugue in D Minor", imp.bpm(), imp.rootNote(), startFrag, imp.devices());
song.setTimeSignature(imp.timeSignature());
song.play();
```

- **Device assignment**: When no custom `Patch[]` is passed, `MidiImporter` auto-creates one `V3GrandPiano` per active MIDI channel using GM program and register heuristics (e.g., church organ stops for Great, Positiv, and Pedal). Pass custom devices via `new MidiImporter(path, customDevices)` or `imp.setChannelDevice(ch0Based, patch)`.
- **Sections & modifiers**: Slice into named bar ranges with `addSection(name, startBar, endBar)`, chunk automatically with `buildByBars(n)` (or MIDI marker meta events), or play straight through with `buildSingle(name)`. Adjust articulation/levels globally or per channel with `setGate()`, `setChannelTranspose()`, `setVelocityScale()`, and `setLoop(1)`. Mid-piece SMF `0x51` tempo changes are normalized and applied automatically as fragment `TempoMap`s; opt out with `imp.setUseTempoMap(0)`.

See [`music/Bach/toccata-and-fugue.ck`](../music/Bach/toccata-and-fugue.ck) for a complete Bach organ demo driven by `music/midi/bwv565-toccata-and-fugue.mid`.

### DrumMachine

Plays a fixed sequence of General MIDI drum notes. Unlike melodic parts, the `NoteCollection` is an array of explicit MIDI note numbers, not scale offsets.

```chuck
// Build the pattern using static constants
[
    DrumMachine.BassDrum(),
    0,
    DrumMachine.SnareDrum(),
    0,
    DrumMachine.BassDrum(),
    DrumMachine.ClosedHat(),
    DrumMachine.Clap(),
    0
] => int drumNotes[];

NoteCollection pattern(drumNotes);
RolandSH4d drumKit(10, "Drums", 70);
DrumMachine drums(pattern, 8, 1, probs, drumKit);
```

**Available drum constants:**

| Method | Drum Part |
|---|---|
| `DrumMachine.BassDrum()` | Kick / Bass Drum |
| `DrumMachine.SnareDrum()` | Snare |
| `DrumMachine.Clap()` | Clap |
| `DrumMachine.ClosedHat()` | Closed Hi-Hat |
| `DrumMachine.OpenHat()` | Open Hi-Hat |
| `DrumMachine.LowTom()` | Low Tom |
| `DrumMachine.HiTom()` | High Tom |
| `DrumMachine.Cymbal()` | Crash Cymbal |

Use `0` as a rest in the pattern array.

### Generative Band Parts (`framework/generators/`)

For live-generated grooves, chord-chart accompaniment, and polyphonic drums:

- **`ChordChart`**: Defines per-bar root offsets and chord qualities (`ChordChart.DOM7()`, `MIN7()`, `MAJ7()`, `ADD9()`, etc.), and can generate `Chord[]` voicings via `chart.buildChords(octave, ChordChart.VOICING_POOL_9())` or `stretch(barsPerChord)`.
- **`DrumKitPart`**: Polyphonic drum grid combining simultaneous `DrumLane`s (float probability arrays or step strings like `"X..x..o."`), fill bars (`setFillLastBar(8)` / `setFillBars([3, 7, 11], 6)`), and randomized multi-bar `DrumBreak`s.
- **`BassPart`**: Generates `WALKING`, `RIFF`, `SPARSE`, or `STOP_TIME` bass lines over a `ChordChart` with low-end octave folding and chromatic approach notes.
- **`CompPart` & `LeftHandGroovePart`**: Generates rhythmic chord comping (`CompPart.rhythmShuffle`, `pianoComp`, `organSwell`, `wurliComp`, `stopTime`, `outroHold`) and keyboard left-hand grooves (`PIANO_STRIDE`, `BOOGIE_SHUFFLE`, `WURLI_RAY`, etc.).
- **`ImprovPart`**: Live soloist over any `ChordChart` and `NoteCollection` scale using `ImprovProfile` (`swungLicks()`, `sustained()`, `tripletRuns()`, `lyrical()`), optional double-time `OrnamentConfig`, and `barMask` splits for trading bars.
- **`RestPart`**: Patchless silent part (`RestPart sil(4);`) for silence/turnaround gaps.

See [`music/NothingDoing.ck`](../music/NothingDoing.ck) for a complete example using all of these generators.

---

## Fragments and Song Structure

### Simple Songs (Single Fragment)

For a straightforward looping composition, create one Fragment and pass it to the Song:

```chuck
[prog, melody, drums] => Part parts[];
Fragment frag("main", 1, parts);
Song song("my-song", BPM, root, frag, parts);
song.play();
```

The `Fragment` constructor takes a name string, a repeat count, and the Parts array.

### Structured Songs (Multiple Fragments)

For an arrangement that builds over time — a song that starts sparse, adds instruments, then reaches a climax — use multiple Fragments connected by transitions:

```chuck
[drums]                    => Part parts1[];
[prog, drums]              => Part parts2[];
[prog, melody, drums]      => Part parts3[];

Fragment frag1("intro",   1, parts1);
Fragment frag2("verse",   2, parts2);
Fragment frag3("chorus",  4, parts3);

// Chain transitions (linkTo for 1.0, or link(tos, weights) for weighted edges)
frag1.linkTo(frag2);
frag2.linkTo(frag3);
frag3.linkTo(frag1);  // Loop back to start

// Pass either allParts[] or an ordered Patch[] device list (auto-collects reachable Parts)
[drums, prog, melody] @=> Patch @ devices[];
Song song("my-song", BPM, root, frag1, devices);
song.play();
```

`Fragment.link(Fragment tos[], float weights[])` normalizes arbitrary positive weights into `FragmentTransition` edges. `FragmentTransition(Fragment target, float probability)` can also be constructed directly if you prefer explicit probabilities.

> **Golden Mode**: When Golden mode is active (press `g` in the terminal or click the button in the GUI), the Song always takes the first listed transition, making the arrangement deterministic and repeatable.

> **Song Sequences**: From the Live Dashboard's **Sequence** button (default `"Random"`), you can also build and select named, ordered lists of fragments (stored in `music/<song>.sequences/*.yaml`). When a sequence is selected, the song plays those fragments in exact order—pausing and resetting to the beginning once the sequence completes—instead of following random transitions.

### Tempo Changes & Curves

Fragments support scoped tempo overrides and smooth beat-accurate tempo curves driven by `MusicalClock` (all parts and beat-scheduled note-offs follow ramps without drifting, and the live tempo slider scales the entire curve multiplicatively):

```chuck
chorus.setTempo(132.0);                              // Static scoped tempo override
bridge.setTempoScale(0.85);                          // Relative multiplier of song baseline
outro.ritardandoFinalPass(3, 2, 72.0);               // Ease-in rit. bars 3–4 on final repeat only
coda.accelerando(1, 2, 150.0, TempoCurve.LINEAR());  // Linear accel. bars 1–2
coda.fermata(8.0, 40.0, 2.0, 120.0);                 // Dip to 40 BPM at beat 8 for 2 beats, resume 120
```

For custom multi-segment curves, build a `TempoMap` (`atBeat`, `atBar`, `rampBeats`, `rampFromToBeats`, `ritardando`, `accelerando`, `fermata`, `setScope`) and attach it with `frag.setTempoMap(tm)`. To send 24-PPQN MIDI System Realtime Clock (`0xF8`/`0xFA`/`0xFB`/`0xFC`) to external hardware, call `song.addMidiClockOutput("Device Name")`.

---

## Configuration and State (YAML)

When a song is first loaded, its initial state (BPM, device volumes, mute states, presets) is persisted under `music/<song>.patch-sets/` (migrating any legacy `music/<song>.yaml` file). Saved fragment sequences are stored separately under `music/<song>.sequences/`.

You can manually save the current state from the Live Dashboard or by pressing `w` in the terminal. This makes Cadenza's "studio" settings persistent across sessions without modifying your `.ck` source file.

---

## Full Example

See [`music/plink01.ck`](../music/plink01.ck) for a concise, complete song combining an arpeggiated chord progression, aleatoric melody, and a full drum machine pattern across three separate physical devices.

For a structured arrangement with Fragments, see [`music/song01.ck`](../music/song01.ck).
