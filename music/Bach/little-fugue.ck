@import "../../framework/cadenza.ck"

// ============================================================
// little-fugue.ck -- "Little" Fugue in G Minor, BWV 578 (J. S. Bach)
//
// Complete 68-measure 4-voice organ fugue transcribed from score
// using Cadenza's ScorePart notation engine, arranged for 3 V3 pipe
// organ divisions across 7 linearly-linked fragments:
//   1. Exposition I          (mm. 1-11,  11 bars)
//   2. Exposition II         (mm. 12-21, 10 bars)
//   3. Episode I & G Minor   (mm. 22-32, 11 bars)
//   4. Bb Major & Episode II (mm. 33-40,  8 bars)
//   5. Pedal Bb & Episode III(mm. 41-49,  9 bars)
//   6. C Minor Entry         (mm. 50-58,  9 bars)
//   7. Final Episode & Coda  (mm. 59-68, 10 bars)
//
// Tweak BPM for tempo or set PEDAL_TRANSPOSE = -12 if swapping
// Device 3 (pedalOrgan) from a 16' pedal stop to an 8' synth patch.
// ============================================================

84 => float BPM;
55 => int root;            // G3 (G minor)
0  => int PEDAL_TRANSPOSE; // 0 for 16' organ pedal stop; set -12 if swapping Device 3 to an 8' patch

// ------------------------------------------------------------
// Devices -- 3 V3 Organ Divisions (order locked for .patch-sets/*.yaml)
// ------------------------------------------------------------
V3GrandPiano greatOrgan(1, "Classic Organ Pipe Combi Funds 8", 98);   // Slot 1: Great Manual (Soprano)
V3GrandPiano positivOrgan(2, "Classic Organ Pipe Pos Nazard", 90);    // Slot 2: Positiv Manual (Alto + Tenor)
V3GrandPiano pedalOrgan(3, "Classic Organ Pedal Flute 16", 104);      // Slot 3: Pedalboard (Bass / Pedal)

[greatOrgan, positivOrgan, pedalOrgan] @=> Patch @ devices[];

// ------------------------------------------------------------
// ScorePart Builder Helper
// ------------------------------------------------------------
fun ScorePart mkScore(Patch p, int vel, int transpose)
{
    ScorePart sp(p);
    sp.setVelocity(vel);
    sp.setTranspose(transpose);
    return sp;
}

// ============================================================
// Fragment 1: Exposition I (mm. 1-11, 11 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f1Great;
f1Great.addVoiceBars([
    "G4:q D5:q Bb4:q. A4:e",
    "G4:e Bb4 A4 G4 F#4 A4 D4:q",
    "G4:e D4 A4 D4 Bb4 A4:s G4 A4:e D4",
    "G4:e D4:s G4 A4:e D4:s A4 Bb4:e A4:s G4 A4:s D4 D5 C5",
    "Bb4:s A4 G4 Bb4 A4 G4 F#4 A4 G4 D4 G4 A4 Bb4 C5 D5 E5",
    "F5:s E5 D5 F5 E5 D5 C#5 E5 D5:e A4 D5 F5",
    "F5:s G5 F5 G5 A5:t G5 A5 G5 A5 G5 F5 G5 A5:s G5 A5 Bb5 A5 G5 F5 E5",
    "F5:s A5 G5 A5 C#5 A5 G5 A5 D5 A5 G5 A5 C#5 A5 G5 A5",
    "F5:s D5 C#5 D5 G5 D5 C#5 D5 A5 D5 C#5 D5 G5 D5 C#5 D5",
    "A4:e F5 G4 E5 F4 A4 D5 F5",
    "F5:e A5 r Eb5 D5 G5 r C5"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f1Positiv;
f1Positiv.addVoiceBars([
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "D4:q A4:q F4:q. E4:e",
    "D4:e F4 E4 D4 C#4 E4 A3:q",
    "D4:e A3 E4 A3 F4 E4:s D4 E4:e A3",
    "D4:e A3:s D4 E4:e A3:s E4 F4:e E4:s D4 E4:s A3 A4 G4",
    "F4:s E4 D4 F4 E4 D4 C#4 E4 D4 A3 D4 E4 F4 G4 A4 B4",
    "C5:s Bb4 C5 D5 C5 Bb4 A4 C5 Bb4 A4 Bb4 C5 Bb4 A4 G4 Bb4"
]);

[f1Great, f1Positiv] @=> Part @ frag1Parts[];
Fragment frag1("Exposition I", 1, frag1Parts);

// ============================================================
// Fragment 2: Exposition II (mm. 12-21, 10 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f2Great;
f2Great.addVoiceBars([
    "D5:s C5 D5 Eb5 D5 A5 G5 A5 C5 G5 F#5 G5 Bb4 G5 F5 G5",
    "G5:h r:h",
    "D5:s C5 D5 Eb5 D5 C5 Bb4 A4 Bb4 D5 C5 D5 F#4 D5 C5 D5",
    "G4:s D5 C5 D5 F#4 D5 C5 D5 G4:q A4:q",
    "Bb4:q A4:q~ A4:e G4 r F#4",
    "r:e G4 G4:s A4 Bb4 G4 A4:e D5 C#5 E5",
    "A5:s Bb5 A5 G5 F5 E5 D5 C#5 D5:e r Bb4 r",
    "A4:s G4 A4 Bb4 A4 G4 F4 E4 F4 A4 G4 A4 C#4 A4 G4 A4",
    "D4:s A4 G4 A4 C#4 A4 G4 A4 F4 E4 D4 E4 G4 E4 D4 E4",
    "A4:s D4 C#4 D4 G4 D4 C#4 D4 F4 G4 A4 Bb4 A4 G4 F4 E4"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f2Positiv;
f2Positiv.addVoiceBars([
    "A4:e G4 F#4 D4 G4:q r:q",
    "r:e D4 G4 Bb4 Bb4:s C5 Bb4 C5 D5:t C5 D5 C5 D5 C5 Bb4 C5",
    "r:h G4:e r D4 r",
    "G4:e r D4 r r:s G4 F#4 G4 r G4 F#4 G4",
    "r:s G4 F#4 G4 r G4 F#4 G4 D4:q C4:q",
    "Bb3:q r:q r:h",
    "r:w",
    "E4:e r r A3 A3:q A3:q",
    "A3:q A3 A3 A3",
    "A3:q A3 D4:e E4:s D4 C#4:e. B3:t C#4"
]);
f2Positiv.addVoiceBars([
    "r:h G3:q D4:q",
    "Bb3:q. A3:e G3:e Bb3 A3 G3",
    "F#3:e A3 D3:q G3:e D3 A3 D3",
    "Bb3:e A3:s G3 A3:e D3 G3:e D3:s G3 A3:e D3:s A3",
    "Bb3:e A3:s G3 A3:s D3 D4 C4 Bb3 A3 G3 Bb3 A3 G3 F#3 A3",
    "G3:s D3 G3 A3 Bb3 C4 D4 E4 F4 E4 D4 F4 E4 D4 C#4 E4",
    "D4:e A3 D4 E4 F4:s G4 F4 G4 A4:t G4 A4 G4 A4 G4 F4 G4",
    "r:w",
    "r:w",
    "r:w"
]);

mkScore(pedalOrgan, 98, PEDAL_TRANSPOSE) @=> ScorePart f2Pedal;
f2Pedal.addVoiceBars([
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:h D3:q A3:q",
    "F3:q. E3:e D3:e F3 E3 D3",
    "C#3:e E3 A2:q D3:e A2 E3 A2",
    "F3:e E3:s D3 E3:e A2 D3:e A2:s D3 E3:e A2:s E3",
    "F3:e E3:s D3 E3:e A2 D3:e A2 A2:q"
]);

[f2Great, f2Positiv, f2Pedal] @=> Part @ frag2Parts[];
Fragment frag2("Exposition II", 1, frag2Parts);

// ============================================================
// Fragment 3: Episode I & G Minor (mm. 22-32, 11 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f3Great;
f3Great.addVoiceBars([
    "F4:h~ F4:e D4 G4 F4",
    "G4:h~ G4:e Bb4 D5 C5",
    "D5:q~ D5:s G5 F#5 G5 C5:q~ C5:s Bb4 A4 C5",
    "Bb4:s A4 G4 Bb4 A4 G4 F#4 A4 G4 D4 E4 F4 G4 D4 G4 A4",
    "Bb4:s G4 A4 Bb4 C5 G4 C5 Bb4 Bb4:q. A4:e",
    "G4:e Bb4 A4 G4 F#4 A4 D4:q",
    "G4:e D4 A4 D4 Bb4 A4:s G4 A4:e D4",
    "G4:e D4:s G4 A4:e D4:s A4 Bb4:e A4:s G4 A4:s D4 D5 C5",
    "Bb4:s A4 G4 Bb4 A4 G4 F#4 A4 G4 A4 Bb4 C5 D5 G4 F4 E4",
    "F#4:s A4 Bb4 C5 D5 G4 F4 E4 E4 G4 A4 Bb4 C5 F4 Eb4 D4",
    "Eb4:s G4 A4 Bb4 C5 D5 C5 Bb4 A4 C5 D5 Eb5 F5 G5 F5 Eb5"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f3Positiv;
f3Positiv.addVoiceBars([
    "r:e A3 D4 C4 Bb3:h~",
    "Bb3:e G4 Bb4 A4 Bb4:h~",
    "Bb4:q A4:h F#4:q",
    "G4:e r r:q r:h",
    "r:w",
    "Eb4:s F4 Eb4 F4 G4:t F4 G4 F4 G4 F4 Eb4 F4 Eb4:s D4 Eb4 F4 D4 C4 Bb3 A3",
    "Bb3:s D4 G3 A3 F#3 D4 A3 Bb3 G3 F4 Bb3 C4 F#3 D4 A3 Bb3",
    "Bb3:s G3 F#3 G3 C4 G3 F#3 G3 D4 G3 F#3 G3 C4 G3 F#3 G3",
    "G3:e Bb3 D4:s C4 Bb3 D4 C4:q~ C4:s Eb4 D4 C4",
    "C4:q~ C4:s Eb4 D4 C4 Bb3:q~ Bb3:s D4 C4 Bb3",
    "A3:q. E3:e F3:e Eb3 D3 C3"
]);
f3Positiv.addVoiceBars([
    "D3:s E3 F3 G3 F3 E3 D3 C3 G3 F3 G3 A3 G3 F3 Eb3 D3",
    "Eb3:s D3 Eb3 F3 Eb3 D3 C3 Bb2 F3 Eb3 F3 G3 F3 Eb3 D3 C3",
    "D3:s Bb3 C4 D4 Eb4:q~ Eb4:s A3 Bb3 C4 D4:q",
    "G3:q D4:q Bb3:q. A3:e",
    "G3:s Bb3 A3 G3 F#3 A3 E3 F#3 G3 D3 E4 F#4 G3 D3 F3 G3",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:w"
]);

mkScore(pedalOrgan, 98, PEDAL_TRANSPOSE) @=> ScorePart f3Pedal;
f3Pedal.addVoiceBars([
    "D3:q r:q+h",
    "r:w",
    "r:w",
    "r:w",
    "r:h r:e G3:e G3 F3",
    "Eb3:e r C3 r A2 D3 D3:q~",
    "D3:q D3 D3 D3",
    "D3:q D3 D3 D3",
    "D3:q D3:h C3:q~",
    "C3:q Bb2:h A2:q",
    "G3:e F3 Eb3:q F2:q r:q"
]);

[f3Great, f3Positiv, f3Pedal] @=> Part @ frag3Parts[];
Fragment frag3("Episode I & G Minor", 1, frag3Parts);

// ============================================================
// Fragment 4: Bb Major & Episode II (mm. 33-40, 8 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f4Great;
f4Great.addVoiceBars([
    "D5:s F5 Eb5 D5 C5 Bb4 A4 C5 Bb4 F4 G4 A4 Bb4 C5 Bb4 C5",
    "D5:s E5 D5 E5 F5:t E5 F5 E5 F5 E5 D5 E5 F5:s Eb5 F5 G5 F5 Eb5 D5 C5",
    "D5:s F5 Eb5 F5 A4 F5 Eb5 F5 Bb4 F5 Eb5 F5 A4 F5 Eb5 F5",
    "D5:s Bb4 A4 Bb4 Eb5 Bb4 A4 Bb4 F5 Bb4 A4 Bb4 Eb5 Bb4 A4 Bb4",
    "A4:s Bb4 C5 A4 D5 C5 Bb4 D5 C5 Bb4 C5 D5 C5 Bb4 A4 C5",
    "Bb4:s A4 Bb4 C5 Bb4 A4 G4 Bb4 A4 G4 A4 Bb4 A4 G4 F4 A4",
    "Bb4:e F5 r Ab4 G4 Eb5 r G4",
    "F4:e D5 r F4 F4:s Bb4 Eb5 D5 C5 Bb4 A4 G4"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f4Positiv;
f4Positiv.addVoiceBars([
    "r:w",
    "r:h r:q r:e F4:e",
    "F4:w~",
    "F4:w~",
    "F4:h r:h",
    "r:w",
    "r:w",
    "r:w"
]);
f4Positiv.addVoiceBars([
    "Bb3:q F4:q D4:q. C4:e",
    "Bb3:e D4 C4 Bb3 A3 C4 F3:q",
    "Bb3:e F3 C4 F3 D4 C4:s Bb3 C4:e F3",
    "Bb3:e F3:s Bb3 C4:e F3:s C4 D4:e C4:s Bb3 C4:s F3 F4 Eb4",
    "D4:s C4 Bb3 D4 C4 Bb3 A3 C4 Bb3:e F4 r Bb3",
    "Bb3:e G4 r A3 Bb3 G4 C4 E4",
    "F4:s Eb4 F4 G4 F4 Eb4 D4 F4 Eb4 D4 Eb4 F4 Eb4 D4 C4 Eb4",
    "D4:s C4 D4 Eb4 D4 C4 Bb3 D4 C4 Bb3 C4 D4 C4 Bb3 A3 C4"
]);

mkScore(pedalOrgan, 98, PEDAL_TRANSPOSE) @=> ScorePart f4Pedal;
f4Pedal.addVoiceBars([
    "Bb2:q r:q r:e A3:e Bb3 A3",
    "G3:h F3:q r:q",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:w"
]);

[f4Great, f4Positiv, f4Pedal] @=> Part @ frag4Parts[];
Fragment frag4("Bb Major & Episode II", 1, frag4Parts);

// ============================================================
// Fragment 5: Pedal Bb & Episode III (mm. 41-49, 9 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f5Great;
f5Great.addVoiceBars([
    "F4:s G4 A4 Bb4 C5 D5 Eb5 C5 D5 G4 A4 Bb4 C5 D5 C5 D5",
    "D5:s E5 D5 E5 F5:t E5 F5 E5 F5 E5 D5 E5 F5:s Eb5 F5 G5 F5:e F5:s Eb5",
    "D5:s F5 Eb5 F5 A4 F5 Eb5 F5 Bb4 F5 Eb5 F5 A4 F5 Eb5 F5",
    "D5:s G5 F5 G5 C5 G5 F5 G5 D5 G5 F5 G5 C5 G5 F5 G5",
    "F5:s Eb5 F5 G5 F5:e. G5:s A5:s G5 A5 Bb5 A5 G5 F5 Eb5",
    "D5:s C5 D5 Eb5 D5 C5 Bb4 A4 G5 F5 G5 A5 G5 F5 Eb5 D5",
    "Eb5:s D5 Eb5 F5 Eb5 D5 C5 Bb4 G5 F5 G5 Ab5 G5 F5 Eb5 D5",
    "C5:s B4 C5 D5 C5 D5 Eb5 C5 C5:q~ C5:s Db5 C5 Bb4",
    "C5:h~ C5:s G4 A4 B4 C5:s Eb5 D5 C5"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f5Positiv;
f5Positiv.addVoiceBars([
    "D4:s Eb4 F4 D4 A4 Bb4 C5 A4 Bb4 G4 F4 G4 A4 Bb4 A4 Bb4",
    "Bb4:s C5 Bb4 C5 C5:q D5:s C5 D5 Eb5 D5:s C5 Bb4:e",
    "Bb4:q C5 D5 C5",
    "Bb4:q A4 Bb4 A4",
    "D5:s C5 Bb4 A4 Bb4 A4 G4 F4 r:e F4 Bb4 A4",
    "Bb4:h~ Bb4:e C5 D5 C5",
    "C5:h~ C5:e Bb4 Eb5 D5",
    "G4:h~ G4:s F4 Eb4 D4 E4:q",
    "F4:q r:q r:e Ab3 Db4 C4"
]);
f5Positiv.addVoiceBars([
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:h D4:h~",
    "D4:e G3 C4 Bb3 A3 Bb3 Eb4 D4",
    "r:e G3 C4 Bb3 C4:h~",
    "C4:e F3 Bb3 Ab3 G3:q C4:q~",
    "C4:s G3 A3 B3 C4 D4 Eb4 C4 Bb3:q r:q"
]);

mkScore(pedalOrgan, 98, PEDAL_TRANSPOSE) @=> ScorePart f5Pedal;
f5Pedal.addVoiceBars([
    "Bb2:q F3:q D3:q. C3:e",
    "Bb2:e D3 C3 Bb2 A2 C3 F2:q",
    "Bb2:e F2 C3 F2 D3 C3:s Bb2 C3:e F2",
    "Bb2:e F2:s Bb2 C3:e F2:s C3 D3:e C3:s Bb2 C3:e F2",
    "D3:e F3 G3 A2 Bb2:q r:q",
    "D3:q r:q Bb2:q r:q",
    "C3:q r:q F2:q r:q",
    "Ab2:q r:q F2:q C3:q",
    "F2:q r:q G2:q r:q"
]);

[f5Great, f5Positiv, f5Pedal] @=> Part @ frag5Parts[];
Fragment frag5("Pedal Bb & Episode III", 1, frag5Parts);

// ============================================================
// Fragment 6: C Minor Entry (mm. 50-58, 9 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f6Great;
f6Great.addVoiceBars([
    "B4:s C5 D5 B4 C5:e r C5:q G5:q",
    "Eb5:q. D5:e C5:e Eb5 D5 C5",
    "B4:e D5 G4:q C5:e G4 D5 G4",
    "Eb5:e D5:s C5 D5:e G4 C5:e G4:s C5 D5:e G4:s D5",
    "Eb5:e D5:s C5 D5:s G4 G5 F5 Eb5 D5 C5 Eb5 D5 C5 B4 D5",
    "G4:s C5 Bb4 C5 A4 C5 F4 A4 G4 Bb4 G4 Bb4 F4 A4 C4 F4",
    "G4:s G5 F5 G5 C5 D5 G4 C5 Bb4 C5 Bb4 C5 A4 C5 F4 A4",
    "F4:s F5 Eb5 F5 Bb4 C5 E4 G#4 A4 Bb4 A4 Bb4 G4 Bb4 E4 G4",
    "F4:e A4 E4 G#4 A4:q r:q"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f6Positiv;
f6Positiv.addVoiceBars([
    "G4:q~ G4:s F4 Eb4 D4 Eb4 D4 C4 Eb4 r:q",
    "C4:s G3 C4 D4 Eb4 F4 Eb4 F4 G4 Eb4 C4 G4 Ab4 F4 G4 Ab4",
    "G4:s F4 Eb4 D4 B3:e D4 G4:h~",
    "G4:w~",
    "G4:h~ G4:e G4 G4:s F4 Eb4 F4",
    "Eb4:q r:q r:h",
    "D4:h~ D4:e Eb4 D4 C4",
    "C4:h~ C4:e D4 C4 Bb3",
    "A3:q r:q C4:s D4 C4 B3 E4 C4 A3 E4"
]);
f6Positiv.addVoiceBars([
    "C4:e D4 E4:q r:q D4:s C4 B3 D4",
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:e G3 F3 Eb3 r Bb3 A3 G3",
    "r:e G3 F3 Eb3 G3:q r:q",
    "r:e A3 G3 F3 F3:q r:q",
    "r:w"
]);

mkScore(pedalOrgan, 98, PEDAL_TRANSPOSE) @=> ScorePart f6Pedal;
f6Pedal.addVoiceBars([
    "G2:w",
    "C3:e G2 C3 D3 Eb3:q F3:q",
    "G3:q~ G3:s F3 G3 F3 Eb3 G3 F3 G3 B2 G3 F3 G3",
    "C3:s G3 F3 G3 B2 G3 F3 G3 Eb3 C4 B3 C4 F3 C4 B3 C4",
    "G3:s C4 B3 C4 F3 C4 B3 C4 C3:e Eb3 F3 G3",
    "C3:q r:q F3:q r:q",
    "r:w",
    "r:w",
    "D3:s E3 D3 C3 B2 D3 B2 D3 E3:e F3 C#3 E3"
]);

[f6Great, f6Positiv, f6Pedal] @=> Part @ frag6Parts[];
Fragment frag6("C Minor Entry", 1, frag6Parts);

// ============================================================
// Fragment 7: Final Episode & Coda (mm. 59-68, 10 bars)
// ============================================================
mkScore(greatOrgan, 94, 0) @=> ScorePart f7Great;
f7Great.addVoiceBars([
    "A4:s Bb4 A4 G4 C5 G4 F4 C5 Bb4 C5 Bb4 A4 D5 A4 G4 D5",
    "C5:s D5 C5 Bb4 Eb5 Bb4 A4 Eb5 E5 F5 E5 D5 G5 D5 C5 G5",
    "F#5:s Eb5 D5 C5 G5:e A5 Bb5:h~",
    "Bb5:q A5:h G5:q~",
    "G5:q F#5:q G5:q A4:s C5 B4 C5",
    "r:e D5 Eb5 F5 G5:s F5 Eb5 F5 F#5 G5 F#5 G5",
    "A5:s G5 F#5 E5 D5 C5 Bb4 A4 Bb4 D5 C5 D5 F#4 D5 C5 D5",
    "G4:s D5 C5 D5 F#4 D5 C5 D5 Bb4 G4 F4 G4 C5 G4 F4 G4",
    "D5:s G4 F#4 G4 C5 G4 F#4 G4 Bb4:e G5 A4 F#5",
    "g=1.0 @f G5:w"
]);

mkScore(positivOrgan, 88, 0) @=> ScorePart f7Positiv;
f7Positiv.addVoiceBars([
    "D4:e F4 E4 G4~ G4:e A4 G4 Bb4~",
    "Bb4:e A4 G4 Bb4~ Bb4:e A4 G4 C5~",
    "C5:q B4:s D5 C5 D5 G5 F5 E5 D5 Eb5 D5 C5 Bb4",
    "D5:h C5:h",
    "Bb4:h Bb4:s C5 Bb4 A4 F#4 A4 G4 A4",
    "G4:s Bb4 A4 Bb4 C5 D5 F#4 C5 G4:e D5 C5 Bb4",
    "A4:q. G4:e G4:h~",
    "G4:w~",
    "G4:h G4:q D4+A4:q",
    "g=1.0 @f D4:w"
]);
f7Positiv.addVoiceBars([
    "D4:q C#4 D4 E4",
    "F4:q E4 F4 F#4",
    "G4:q F4:e F#4 G4:q G4:e A4",
    "D5:s Bb4 A4 G4 D5 Bb4 A4 C5 F4 Bb4 A4 G4 C5 Bb4 A4 Bb4",
    "Eb4:s Bb4 A4 G4 C5 A4 F#4 A4 G3 Bb3 D4 G4 D4:q",
    "G3:s Bb3 C4 Bb3 A3:e D4 G3 Bb3 A3 G3",
    "D4:q. C4:e Bb3:e r A3 r",
    "Bb3:e r A3 r Bb3 r C4 r",
    "D4:e r C4 r Bb3 D4 A3 D4",
    "g=1.0 @f B3:w"
]);

mkScore(pedalOrgan, 98, PEDAL_TRANSPOSE) @=> ScorePart f7Pedal;
f7Pedal.addVoiceBars([
    "r:w",
    "r:w",
    "r:w",
    "r:w",
    "r:h G2:q D3:q",
    "Bb2:q. A2:e G2:e Bb2 A2 G2",
    "F#2:e A2 D2:q G2:e D2 A2 D2",
    "Bb2:e A2:s G2 A2:e D2 G2:e D2:s G2 A2:e D2:s A2",
    "Bb2:e A2:s G2 A2:e D2 G2:e C3 D3 D2",
    "g=1.0 @f G2:w"
]);

[f7Great, f7Positiv, f7Pedal] @=> Part @ frag7Parts[];
Fragment frag7("Final Episode & Coda", 1, frag7Parts);

// ------------------------------------------------------------
// Linear Fragment Transitions (ends cleanly and pauses after m. 68)
// ------------------------------------------------------------
frag1.linkTo(frag2);
frag2.linkTo(frag3);
frag3.linkTo(frag4);
frag4.linkTo(frag5);
frag5.linkTo(frag6);
frag6.linkTo(frag7);

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
Song song("Little Fugue in G Minor", BPM, root, frag1, devices);
song.play();
