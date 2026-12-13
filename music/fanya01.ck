@import "../framework/cadenza.ck"

// ============================================================
// fanya01.ck -- Extended-harmony groove with melody fragments
//
// Five chord progressions in D (minor / dorian / lydian colours,
// chromatic mediants, descending chromatic bass, rising lydian),
// built from extended chords (m9, maj9, maj7#11, 7b9, 7#9, m11,
// m7b5, sus9).
// ============================================================

100 => float BPM;
50 => int root;          // D

// ------------------------------------------------------------
// Devices -- V3 "Synthesizer" category presets (order locked for .patch-sets/*.yaml)
// ------------------------------------------------------------
V3GrandPiano lead1Dev(1, "OBLead", 100);
V3GrandPiano lead2Dev(2, "FMPluk", 95);
V3GrandPiano lead3Dev(3, "Bellz", 90);
V3GrandPiano lead4Dev(4, "SquareLead", 85);
V3GrandPiano lead5Dev(5, "Hook", 95);
V3GrandPiano lead6Dev(6, "Xypho", 90);
V3GrandPiano arpDev(7, "Polysynth Classic", 90);
V3GrandPiano bass1Dev(8, "Classic Synth Bass", 110);
V3GrandPiano bass2Dev(9, "JBass 1", 105);
V3GrandPiano padDev(11, "Soft Pad", 85);
RolandSH4d drumKit(10, "Drums", 43);

[lead1Dev, lead2Dev, lead3Dev, lead4Dev, lead5Dev, lead6Dev,
 arpDev, bass1Dev, bass2Dev, padDev, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Chord quality aliases
// ------------------------------------------------------------
ChordChart.MIN9()    => int Q_m9;
ChordChart.MAJ9()    => int Q_maj9;
ChordChart.MAJ7S11() => int Q_maj7s11;
ChordChart.DOM9()    => int Q_dom9;
ChordChart.DOM7B9()  => int Q_7b9;
ChordChart.DOM7S9()  => int Q_7s9;
ChordChart.MIN11()   => int Q_m11;
ChordChart.MIN7B5()  => int Q_m7b5;
ChordChart.SUS9()    => int Q_sus9;

fun ChordProgression mkMel(Patch p, Chord ch[], int mel[], float probs[], float durs[], int vels[])
{
    int offs[ch.cap()];
    ChordProgression cp(p, ch, offs, true, 16, ch.cap(), probs);
    true => cp.useMelody;
    mel @=> cp.melody;
    vels @=> cp.velocities;
    durs @=> cp.durations;
    return cp;
}

fun ChordProgression mkPad(Patch p, Chord ch[])
{
    int offs[ch.cap()];
    [1.0] @=> float probs[];
    [72, 58, 60, 56, 54] @=> int vels[];
    ChordProgression cp(p, ch, offs, false, 1, ch.cap(), probs);
    vels @=> cp.velocities;
    return cp;
}

// Polyphonic DrumKitPart builder
DrumMachine.BassDrum()  => int K;
DrumMachine.SnareDrum() => int S;
DrumMachine.Clap()      => int C;
DrumMachine.ClosedHat() => int H;
DrumMachine.OpenHat()   => int O;
DrumMachine.HiTom()     => int HT;
DrumMachine.LowTom()    => int LT;
DrumMachine.Cymbal()    => int CY;

[125, 90, 90, 100, 120, 80, 85, 100, 90, 95, 110, 85, 120, 80, 85, 90] @=> int ksVel[];
[90, 45, 65, 45, 85, 45, 65, 50, 90, 45, 65, 45, 85, 50, 70, 80] @=> int hVel[];

fun DrumKitPart mkGrooveDrums(int ksStyle, int hatStyle, int withFill, int n)
{
    DrumKitPart dk(drumKit, 16, n);

    if (ksStyle == 1) {
        dk.addStepPattern(K, [1.0, 0.0,0.0,0.0, 0.0,0.0,0.0, 0.7, 0.0,0.0, 0.9, 0.0, 0.0,0.0,0.0,0.0], ksVel);
        dk.addStepPattern(S, [0.0,0.0,0.0,0.0, 1.0, 0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 1.0, 0.0,0.0, 0.3], ksVel);
    } else if (ksStyle == 2) {
        dk.addStepPattern(K, [1.0, 0.0,0.0, 0.7, 0.0,0.0,0.0, 0.0,0.0, 0.8, 0.0,0.0,0.0, 0.0, 0.6, 0.0], ksVel);
        dk.addStepPattern(S, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0,0.0,0.0], ksVel);
        dk.addStepPattern(C, [0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0, 0.4], ksVel);
    } else if (ksStyle == 3) {
        dk.addStepPattern(K, [1.0, 0.0,0.0,0.0, 0.0,0.0,0.0, 0.6, 0.0,0.0, 0.8, 0.0, 0.0,0.0,0.0,0.0], ksVel);
        dk.addStepPattern(S, [0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 1.0, 0.0,0.0, 0.4], ksVel);
    }

    if (hatStyle == 1) {
        dk.addStepPattern(H, [1.0, 0.0, 0.9, 0.0, 1.0, 0.0, 0.9, 0.0, 1.0, 0.0, 0.9, 0.0, 1.0, 0.0, 0.0, 0.0], hVel);
        dk.addStepPattern(O, [0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0, 0.5, 0.0], hVel);
    } else if (hatStyle == 2) {
        dk.addStepPattern(H, [1.0, 0.4, 0.8, 0.5, 1.0, 0.4, 0.8, 0.6, 1.0, 0.4, 0.8, 0.5, 1.0, 0.5, 0.7, 0.0], hVel);
        dk.addStepPattern(O, [0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0, 0.35], hVel);
    }

    if (withFill) {
        dk.addFixedHit(n - 1, 0, CY, 100, 0.6);
        dk.setFillLastBar(8);
        [100, 85, 95, 90, 100, 85, 95, 110] @=> int fillVels[];
        dk.addFillLane(new DrumLane(S,  [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0, 1.0, 0.0,0.0,0.0,0.0,0.0,0.0,0.0], fillVels));
        dk.addFillLane(new DrumLane(C,  [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0, 0.0, 0.5, 0.0,0.0,0.0,0.0,0.0,0.0], fillVels));
        dk.addFillLane(new DrumLane(HT, [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0, 0.0,0.0, 0.8, 0.7, 0.0, 0.6, 0.0,0.0], fillVels));
        dk.addFillLane(new DrumLane(LT, [0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.9, 0.0, 0.9, 1.0], fillVels));
    }

    return dk;
}

// ------------------------------------------------------------
// Rhythm / melody material
// ------------------------------------------------------------
[1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0,
 1.0, 0.0, 0.0, 0.9, 0.0, 0.0, 0.8, 0.0] @=> float l1Probs[];
[4, 6, 5, 8, 6, 4, 5, 3, 2] @=> int l1Mel[];
[-1.0] @=> float l1Durs[];
[110, 90, 100, 85, 95] @=> int l1Vel[];

[1.0, 0.6, 0.8, 0.5, 0.9, 0.0, 0.7, 0.6,
 1.0, 0.5, 0.0, 0.8, 0.6, 0.7, 0.0, 0.5] @=> float l2Probs[];
[0, 2, 4, 2, 5, 4, 7, 5, 6, 8, 4] @=> int l2Mel[];
[0.9, 0.7, 0.8, 0.6] @=> float l2Durs[];
[105, 70, 80, 65, 95, 70] @=> int l2Vel[];

[0.0, 0.0, 0.9, 0.0, 0.0, 0.0, 0.0, 0.8,
 0.0, 0.0, 0.9, 0.0, 0.0, 0.7, 0.0, 0.0] @=> float l3Probs[];
[8, 6, 7, 4, 5, 3] @=> int l3Mel[];
[4.0, 3.0, 5.0] @=> float l3Durs[];
[95, 80, 88] @=> int l3Vel[];

[1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0,
 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.7] @=> float l4Probs[];
[2, 4, 3, 5, 4, 6, 5, 7, 6] @=> int l4Mel[];
[2.5, 2.5, 2.0] @=> float l4Durs[];
[100, 80, 90, 75] @=> int l4Vel[];

[1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 0.0, 1.0,
 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> float l5Probs[];
[5, 7, 8, 7, 5, 4, 5, 2] @=> int l5Mel[];
[1.5, 0.5, 1.0, -1.0] @=> float l5Durs[];
[105, 85, 95, 80] @=> int l5Vel[];

[1.0, 0.0, 0.8, 1.0, 0.0, 0.8, 1.0, 0.0,
 0.8, 1.0, 0.0, 0.8, 1.0, 0.0, 0.8, 0.0] @=> float l6Probs[];
[0, 4, 2, 6, 4, 8, 6, 3, 1, 5] @=> int l6Mel[];
[1.0, 1.0, 1.5] @=> float l6Durs[];
[100, 75, 85, 70, 90] @=> int l6Vel[];

[1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 1.0, 0.0,
 1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.9, 0.5] @=> float arpProbs[];
[0, 2, 4, 2, 0, 3, 5, 3] @=> int arpMel[];
[1.6] @=> float arpDurs[];
[90, 65, 75, 62] @=> int arpVel[];

[1.0, 0.0, 0.0, 0.8, 0.0, 0.0, 1.0, 0.0,
 0.0, 0.6, 1.0, 0.0, 0.0, 0.0, 0.7, 0.0] @=> float b1Probs[];
[0, 0, 5, 0, 2, 0, 5, 3] @=> int b1Mel[];
[2.0, 1.5, 3.0, 1.0] @=> float b1Durs[];
[120, 95, 105, 90] @=> int b1Vel[];

[1.0, 0.0, 1.0, 0.0, 1.0, 0.0, 0.8, 1.0,
 1.0, 0.0, 1.0, 0.0, 0.8, 0.0, 1.0, 0.0] @=> float b2Probs[];
[0, 5, 0, 5, 0, 2, 0, 3] @=> int b2Mel[];
[1.5] @=> float b2Durs[];
[115, 90, 100, 88] @=> int b2Vel[];

// ------------------------------------------------------------
// Fragments -- 5 progressions x 5 textures
// ------------------------------------------------------------
5 => int NUM_GROUPS;
5 => int NUM_VARIANTS;
Fragment @ frags[NUM_GROUPS * NUM_VARIANTS];

fun void buildSection(int g, string gname, int roots[], int quals[])
{
    ChordChart chart(roots, quals);
    chart.numBars() => int n;

    chart.buildChords(1,  ChordChart.VOICING_POOL_9())     @=> Chord hi[];
    chart.buildChords(0,  ChordChart.VOICING_POOL_9())     @=> Chord mid[];
    chart.buildChords(-1, ChordChart.VOICING_POOL_9())     @=> Chord lo[];
    chart.buildChords(0,  ChordChart.VOICING_OPEN_SHELL()) @=> Chord padChords[];

    mkMel(lead1Dev, hi,  l1Mel,  l1Probs,  l1Durs,  l1Vel)  @=> ChordProgression l1;
    mkMel(lead2Dev, mid, l2Mel,  l2Probs,  l2Durs,  l2Vel)  @=> ChordProgression l2;
    mkMel(lead3Dev, hi,  l3Mel,  l3Probs,  l3Durs,  l3Vel)  @=> ChordProgression l3;
    mkMel(lead4Dev, mid, l4Mel,  l4Probs,  l4Durs,  l4Vel)  @=> ChordProgression l4;
    mkMel(lead5Dev, hi,  l5Mel,  l5Probs,  l5Durs,  l5Vel)  @=> ChordProgression l5;
    mkMel(lead6Dev, mid, l6Mel,  l6Probs,  l6Durs,  l6Vel)  @=> ChordProgression l6;
    mkMel(arpDev,   mid, arpMel, arpProbs, arpDurs, arpVel) @=> ChordProgression arp;
    mkMel(bass1Dev, lo,  b1Mel,  b1Probs,  b1Durs,  b1Vel)  @=> ChordProgression bass1;
    mkMel(bass2Dev, lo,  b2Mel,  b2Probs,  b2Durs,  b2Vel)  @=> ChordProgression bass2;
    mkPad(padDev, padChords)                                @=> ChordProgression pad;

    mkGrooveDrums(1, 1, false, n) @=> DrumKitPart dGroove;
    mkGrooveDrums(2, 2, false, n) @=> DrumKitPart dPluck;
    mkGrooveDrums(0, 1, false, n) @=> DrumKitPart dHatsOnly;
    mkGrooveDrums(1, 2, true,  n) @=> DrumKitPart dFull;
    mkGrooveDrums(3, 1, true,  n) @=> DrumKitPart dHalftime;

    g * NUM_VARIANTS => int base;

    [bass1, pad, l1, dGroove]               @=> Part p0[];
    [bass2, arp, l2, l4, dPluck]            @=> Part p1[];
    [pad, l3, l5, dHatsOnly]                @=> Part p2[];
    [bass1, pad, arp, l1, l6, dFull]        @=> Part p3[];
    [bass2, l3, l4, dHalftime]              @=> Part p4[];

    new Fragment(gname + " groove",    1, p0) @=> frags[base + 0];
    new Fragment(gname + " pluck",     1, p1) @=> frags[base + 1];
    new Fragment(gname + " breakdown", 1, p2) @=> frags[base + 2];
    new Fragment(gname + " full",      2, p3) @=> frags[base + 3];
    new Fragment(gname + " halftime",  1, p4) @=> frags[base + 4];
}

buildSection(0, "A", [0, -4, 3, -2],         [Q_m9, Q_maj7s11, Q_maj9, Q_sus9]);
buildSection(1, "B", [5, 1, -4, -5],         [Q_m9, Q_maj9, Q_maj7s11, Q_7b9]);
buildSection(2, "C", [0, 4, -3, 2],          [Q_maj9, Q_m11, Q_m9, Q_dom9]);
buildSection(3, "D", [0, -1, -2, -4, -7, -5],[Q_m9, Q_m7b5, Q_maj7s11, Q_maj9, Q_m11, Q_7b9]);
buildSection(4, "E", [0, 2, 3, 5, 6, -5],    [Q_m9, Q_maj7s11, Q_maj7s11, Q_m9, Q_maj7s11, Q_7s9]);

// ------------------------------------------------------------
// Random transition graph
// ------------------------------------------------------------
[[1, 2, 3], [0, 2, 4], [1, 3, 0], [0, 4, 1], [2, 3, 0]] @=> int neighbours[][];

for (0 => int g; g < NUM_GROUPS; g++) {
    for (0 => int v; v < NUM_VARIANTS; v++) {
        g * NUM_VARIANTS + v => int idx;
        Fragment @ tos[(NUM_VARIANTS - 1) + 3 * NUM_VARIANTS];
        float w[(NUM_VARIANTS - 1) + 3 * NUM_VARIANTS];
        0 => int k;
        for (0 => int sv; sv < NUM_VARIANTS; sv++) {
            if (sv == v) continue;
            frags[g * NUM_VARIANTS + sv] @=> tos[k];
            Math.random2f(1.5, 4.0) => w[k];
            k++;
        }
        for (0 => int ni; ni < 3; ni++) {
            neighbours[g][ni] => int ng;
            for (0 => int nv; nv < NUM_VARIANTS; nv++) {
                frags[ng * NUM_VARIANTS + nv] @=> tos[k];
                Math.random2f(0.2, 1.5) => w[k];
                k++;
            }
        }
        frags[idx].link(tos, w);
    }
}

Song song("fanya01", BPM, root, frags[0], devices);

song.play();
