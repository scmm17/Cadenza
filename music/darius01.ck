@import "../framework/cadenza.ck"

// ============================================================
// darius01.ck -- Bluegrass breakdown with delayed drums
//
// Five bluegrass chord progressions in G major (root = 55):
//   A: Cabin Porch (I - IV - I - V7)               [Acoustic only]
//   B: Old Joe Modal (I - bVII - IV - I)           [Acoustic only]
//   C: Chorus Drive (IV - I - V7 - I)              [Drums enter]
//   D: Mountain Minor (vi - IV - I - V7 - ii - V7) [Full band + drums]
//   E: Salty Dog Turnaround (I - VI7 - II7 - V7 - Isus4 - V7) [-> Ending 1]
//   Ending 1 -> Ending 2 -> Silence (4 bars) -> back to A
// ============================================================

132 => float BPM;
55 => int root;          // G3 -- G major

// ------------------------------------------------------------
// Devices -- Bluegrass band + SH-4d drum kit (order locked for .patch-sets/*.yaml)
// ------------------------------------------------------------
V3GrandPiano guitarLeadDev(1, "Guitar Steel", 105);
V3GrandPiano guitarRhythmDev(2, "Guitar Steel soft", 90);
V3GrandPiano mandolinLeadDev(3, "Mandoline Ensemble", 100);
V3GrandPiano mandolinChopDev(4, "Mandoline Ensemble Tremolo", 88);
V3GrandPiano fiddleLeadDev(5, "Celtic fiddle", 100);
V3GrandPiano fiddleBowDev(6, "Celtic fiddle (softer attack)", 85);
V3GrandPiano bassDev(7, "Upright Bass finger attack", 115);
RolandSH4d drumKit(10, "Drums", 43);

[guitarLeadDev, guitarRhythmDev, mandolinLeadDev, mandolinChopDev,
 fiddleLeadDev, fiddleBowDev, bassDev, drumKit] @=> Patch @ devices[];

// ------------------------------------------------------------
// Bluegrass chord quality aliases
// ------------------------------------------------------------
ChordChart.ADD9()     => int Q_maj;
ChordChart.DOM7()     => int Q_dom7;
ChordChart.MIN7()     => int Q_min7;
ChordChart.SUS4_MAJ() => int Q_sus4;
ChordChart.MAJ6()     => int Q_maj6;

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

fun ChordProgression mkBow(Patch p, Chord ch[])
{
    int offs[ch.cap()];
    [1.0] @=> float probs[];
    [76, 68, 62, 58, 54] @=> int vels[];
    ChordProgression cp(p, ch, offs, false, 1, ch.cap(), probs);
    vels @=> cp.velocities;
    return cp;
}

// Polyphonic DrumKitPart builder (replaces stacked kick/snare + hats + fill parts)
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

fun DrumKitPart mkBluegrassDrums(int ksStyle, int hatStyle, int withFill, int n)
{
    DrumKitPart dk(drumKit, 16, n);

    if (ksStyle == 1) {
        // Driving backbeat on 2 and 4
        dk.addStepPattern(K, [1.0, 0.0,0.0,0.0, 0.0,0.0,0.0, 0.7, 0.0,0.0, 0.9, 0.0, 0.0,0.0,0.0,0.0], ksVel);
        dk.addStepPattern(S, [0.0,0.0,0.0,0.0, 1.0, 0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 1.0, 0.0,0.0, 0.3], ksVel);
    } else if (ksStyle == 2) {
        // Train-beat / syncopated ghost notes + clap layer
        dk.addStepPattern(K, [1.0, 0.0,0.0, 0.7, 0.0,0.0,0.0, 0.0,0.0, 0.8, 0.0,0.0,0.0, 0.0, 0.6, 0.0], ksVel);
        dk.addStepPattern(S, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0,0.0,0.0], ksVel);
        dk.addStepPattern(C, [0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0,0.0, 0.0,0.0,0.0, 0.4], ksVel);
    } else if (ksStyle == 3) {
        // Half-time / breakdown stomp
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
// Bluegrass rhythm / melody material
// ------------------------------------------------------------
[1.0, 0.6, 0.9, 0.5, 1.0, 0.0, 0.85, 0.6,
 1.0, 0.7, 0.9, 0.5, 0.95, 0.6, 0.8, 0.0] @=> float gtrLeadProbs[];
[0, 1, 2, 4, 5, 4, 2, 1, 2, 5, 6] @=> int gtrLeadMel[];
[0.95, 0.8, 0.9, 0.75] @=> float gtrLeadDurs[];
[112, 82, 96, 78, 105, 80] @=> int gtrLeadVel[];

[1.0, 0.0, 0.4, 0.0, 0.95, 0.0, 0.8, 0.0,
 1.0, 0.0, 0.4, 0.0, 0.95, 0.0, 0.85, 0.3] @=> float gtrRhythmProbs[];
[0, 4, 1, 2, 2, 5, 1, 4] @=> int gtrRhythmMel[];
[1.8, 0.9, 1.2, 0.9] @=> float gtrRhythmDurs[];
[105, 78, 92, 74] @=> int gtrRhythmVel[];

[1.0, 0.75, 0.9, 0.65, 0.95, 0.7, 0.0, 0.85,
 1.0, 0.7, 0.85, 0.6, 0.9, 0.0, 0.8, 0.65] @=> float mandoLeadProbs[];
[2, 5, 6, 7, 5, 4, 2, 6, 8, 7, 5, 2, 4] @=> int mandoLeadMel[];
[0.85, 0.7, 0.9, 0.65] @=> float mandoLeadDurs[];
[110, 80, 95, 75, 102, 78] @=> int mandoLeadVel[];

[0.0, 0.0, 0.6, 0.0, 1.0, 0.0, 0.7, 0.0,
 0.0, 0.0, 0.6, 0.0, 1.0, 0.0, 0.75, 0.3] @=> float mandoChopProbs[];
[6, 7, 5, 8, 6, 4, 7] @=> int mandoChopMel[];
[0.6, 0.5, 0.7] @=> float mandoChopDurs[];
[108, 84, 104, 80] @=> int mandoChopVel[];

[1.0, 0.8, 0.95, 0.7, 1.0, 0.75, 0.9, 0.6,
 1.0, 0.8, 0.9, 0.0, 1.0, 0.7, 0.85, 0.65] @=> float fidReelProbs[];
[5, 6, 7, 8, 7, 5, 4, 2, 4, 5, 7] @=> int fidReelMel[];
[1.1, 0.9, 1.0, 0.85] @=> float fidReelDurs[];
[108, 86, 98, 82, 104] @=> int fidReelVel[];

[1.0, 0.0, 0.9, 0.8, 0.0, 1.0, 0.0, 0.85,
 0.9, 0.0, 0.0, 0.7, 0.0, 0.0, 0.0, 0.0] @=> float fidCallProbs[];
[7, 8, 6, 5, 7, 4, 5, 2, 0] @=> int fidCallMel[];
[2.2, 1.2, 1.8, 3.0] @=> float fidCallDurs[];
[105, 88, 96, 84] @=> int fidCallVel[];

[1.0, 0.0, 0.0, 0.0, 0.25, 0.0, 0.0, 0.0,
 1.0, 0.0, 0.0, 0.0, 0.3, 0.0, 0.4, 0.0] @=> float bass1Probs[];
[0, 2, 0, 2, 0, 2, 0, 1] @=> int bass1Mel[];
[3.2, 2.8, 3.2, 1.8] @=> float bass1Durs[];
[122, 108, 116, 98] @=> int bass1Vel[];

[1.0, 0.0, 0.3, 0.0, 1.0, 0.0, 0.4, 0.0,
 1.0, 0.0, 0.3, 0.0, 1.0, 0.0, 0.7, 0.0] @=> float bass2Probs[];
[0, 1, 2, 4, 5, 4, 2, 1] @=> int bass2Mel[];
[2.0, 1.6, 2.0, 1.4] @=> float bass2Durs[];
[118, 100, 112, 96] @=> int bass2Vel[];

// ------------------------------------------------------------
// Fragments -- 5 progressions x 5 textures
// ------------------------------------------------------------
5 => int NUM_GROUPS;
5 => int NUM_VARIANTS;
Fragment @ frags[NUM_GROUPS * NUM_VARIANTS];

fun void buildSection(int g, string gname, int roots[], int quals[], int withDrums)
{
    ChordChart chart(roots, quals);
    chart.numBars() => int n;

    chart.buildChords(1,  ChordChart.VOICING_POOL_9())   @=> Chord hi[];
    chart.buildChords(0,  ChordChart.VOICING_POOL_9())   @=> Chord mid[];
    chart.buildChords(-1, ChordChart.VOICING_POOL_9())   @=> Chord lo[];
    chart.buildChords(0,  ChordChart.VOICING_OPEN_BOW()) @=> Chord bowChords[];

    mkMel(guitarLeadDev,   mid, gtrLeadMel,   gtrLeadProbs,   gtrLeadDurs,   gtrLeadVel)   @=> ChordProgression gtrLead;
    mkMel(guitarRhythmDev, mid, gtrRhythmMel, gtrRhythmProbs, gtrRhythmDurs, gtrRhythmVel) @=> ChordProgression gtrRhythm;
    mkMel(mandolinLeadDev, hi,  mandoLeadMel, mandoLeadProbs, mandoLeadDurs, mandoLeadVel) @=> ChordProgression mandoLead;
    mkMel(mandolinChopDev, hi,  mandoChopMel, mandoChopProbs, mandoChopDurs, mandoChopVel) @=> ChordProgression mandoChop;
    mkMel(fiddleLeadDev,   hi,  fidReelMel,   fidReelProbs,   fidReelDurs,   fidReelVel)   @=> ChordProgression fidReel;
    mkMel(fiddleLeadDev,   hi,  fidCallMel,   fidCallProbs,   fidCallDurs,   fidCallVel)   @=> ChordProgression fidCall;
    mkBow(fiddleBowDev,    bowChords)                                                      @=> ChordProgression fidBow;
    mkMel(bassDev,         lo,  bass1Mel,     bass1Probs,     bass1Durs,     bass1Vel)     @=> ChordProgression bass1;
    mkMel(bassDev,         lo,  bass2Mel,     bass2Probs,     bass2Durs,     bass2Vel)     @=> ChordProgression bass2;

    g * NUM_VARIANTS => int base;

    if (!withDrums) {
        [bass1, gtrRhythm, gtrLead]                               @=> Part p0[];
        [bass1, gtrRhythm, mandoChop, mandoLead]                  @=> Part p1[];
        [bass1, fidBow, fidCall, mandoChop]                       @=> Part p2[];
        [bass2, gtrRhythm, mandoChop, gtrLead, fidReel]           @=> Part p3[];
        [bass2, mandoLead, fidReel, fidBow]                       @=> Part p4[];
        new Fragment(gname + " porch",      1, p0) @=> frags[base + 0];
        new Fragment(gname + " mandolin",   1, p1) @=> frags[base + 1];
        new Fragment(gname + " lonesome",   1, p2) @=> frags[base + 2];
        new Fragment(gname + " stringband", 2, p3) @=> frags[base + 3];
        new Fragment(gname + " twin",       1, p4) @=> frags[base + 4];
    } else {
        mkBluegrassDrums(1, 1, false, n) @=> DrumKitPart dGroove;
        mkBluegrassDrums(2, 2, false, n) @=> DrumKitPart dPluck;
        mkBluegrassDrums(0, 1, false, n) @=> DrumKitPart dHatsOnly;
        mkBluegrassDrums(1, 2, true,  n) @=> DrumKitPart dFull;
        mkBluegrassDrums(3, 1, true,  n) @=> DrumKitPart dHalftime;

        [bass1, gtrRhythm, gtrLead, mandoChop, dGroove]                                  @=> Part p0[];
        [bass2, gtrRhythm, mandoLead, fidCall, dPluck]                                   @=> Part p1[];
        [bass1, fidBow, fidReel, mandoChop, dHatsOnly]                                   @=> Part p2[];
        [bass2, gtrRhythm, gtrLead, mandoChop, mandoLead, fidBow, fidReel, dFull]        @=> Part p3[];
        [bass2, fidBow, fidCall, gtrLead, dHalftime]                                     @=> Part p4[];
        new Fragment(gname + " groove",    1, p0) @=> frags[base + 0];
        new Fragment(gname + " pluck",     1, p1) @=> frags[base + 1];
        new Fragment(gname + " breakdown", 1, p2) @=> frags[base + 2];
        new Fragment(gname + " full",      2, p3) @=> frags[base + 3];
        new Fragment(gname + " halftime",  1, p4) @=> frags[base + 4];
    }
}

buildSection(0, "A", [0, 5, 0, -5],         [Q_maj, Q_maj6, Q_maj, Q_dom7],                    0);
buildSection(1, "B", [0, -2, 5, 0],         [Q_maj, Q_maj, Q_maj6, Q_maj],                    0);
buildSection(2, "C", [5, 0, -5, 0],         [Q_maj6, Q_maj, Q_dom7, Q_maj],                   1);
buildSection(3, "D", [-3, 5, 0, -5, 2, -5], [Q_min7, Q_maj, Q_maj, Q_dom7, Q_min7, Q_dom7],   1);
buildSection(4, "E", [0, -3, 2, -5, 0, -5], [Q_maj, Q_dom7, Q_dom7, Q_dom7, Q_sus4, Q_dom7], 1);

// ------------------------------------------------------------
// ENDING 1: 4 bars (IV - I - V7 - I)
// ------------------------------------------------------------
ChordChart end1Chart([5, 0, -5, 0], [Q_maj6, Q_maj, Q_dom7, Q_maj]);
end1Chart.buildChords(1,  ChordChart.VOICING_POOL_9())   @=> Chord end1Hi[];
end1Chart.buildChords(0,  ChordChart.VOICING_POOL_9())   @=> Chord end1Mid[];
end1Chart.buildChords(-1, ChordChart.VOICING_POOL_9())   @=> Chord end1Lo[];
end1Chart.buildChords(0,  ChordChart.VOICING_OPEN_BOW()) @=> Chord end1BowChords[];

[1.0, 0.0, 0.0, 0.0, 0.7, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.6, 0.0, 0.0, 0.0] @=> float end1GtrRhythmProbs[];
mkMel(guitarRhythmDev, end1Mid, [0, 2, 1, 3, 0, 2, 1, 0], end1GtrRhythmProbs, [4.0, 4.0, 4.0, 4.0], [64, 48, 56, 46]) @=> ChordProgression end1GtrRhythm;

[0.0, 0.0, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.8, 0.0, 0.0, 0.0, 0.0, 0.0] @=> float end1MandoProbs[];
mkMel(mandolinLeadDev, end1Hi, [6, 5, 3, 2, 1, 0], end1MandoProbs, [6.0, 6.0], [60, 50]) @=> ChordProgression end1Mando;

[1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.9, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> float end1FidProbs[];
mkMel(fiddleLeadDev, end1Hi, [7, 6, 5, 3, 2, 1, 0], end1FidProbs, [8.0, 8.0], [62, 52]) @=> ChordProgression end1FidLead;

mkBow(fiddleBowDev, end1BowChords) @=> ChordProgression end1FidBow;
[58, 50, 46, 42, 38] @=> end1FidBow.velocities;

[1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0] @=> float end1BassProbs[];
mkMel(bassDev, end1Lo, [0, 2, 0, 2, 0, 2, 0, 0], end1BassProbs, [7.5, 7.5], [72, 60]) @=> ChordProgression end1Bass;

[end1Bass, end1GtrRhythm, end1Mando, end1FidLead, end1FidBow] @=> Part ending1Parts[];
Fragment fEnding1("Ending 1", 1, ending1Parts);

// ------------------------------------------------------------
// ENDING 2: 6 bars (IV - V7 - I - I - I - I)
// ------------------------------------------------------------
ChordChart end2Chart([5, -5, 0, 0, 0, 0], [Q_maj, Q_dom7, Q_maj, Q_maj, Q_maj, Q_maj]);
end2Chart.buildChords(1,  ChordChart.VOICING_POOL_9()) @=> Chord end2Hi[];
end2Chart.buildChords(0,  ChordChart.VOICING_POOL_9()) @=> Chord end2Mid[];
end2Chart.buildChords(-1, ChordChart.VOICING_POOL_9()) @=> Chord end2Lo[];

float end2RollProbs[96]; float end2RollDurs[96];
float end2LeadProbs[96]; float end2LeadDurs[96];
float end2BassProbs[96]; float end2BassDurs[96];
for (0 => int i; i < 96; i++) {
    0.0 => end2RollProbs[i]; 0.0 => end2RollDurs[i];
    0.0 => end2LeadProbs[i]; 0.0 => end2LeadDurs[i];
    0.0 => end2BassProbs[i]; 0.0 => end2BassDurs[i];
}
for (0 => int s; s < 32; 8 +=> s) {
    1.0 => end2RollProbs[s]; 8.0 => end2RollDurs[s];
    1.0 => end2LeadProbs[s]; 8.0 => end2LeadDurs[s];
    1.0 => end2BassProbs[s]; 8.0 => end2BassDurs[s];
}
1.0 => end2RollProbs[32]; 64.0 => end2RollDurs[32];
1.0 => end2RollProbs[33]; 63.0 => end2RollDurs[33];
1.0 => end2RollProbs[34]; 62.0 => end2RollDurs[34];
1.0 => end2RollProbs[35]; 61.0 => end2RollDurs[35];

1.0 => end2LeadProbs[32]; 64.0 => end2LeadDurs[32];
1.0 => end2LeadProbs[33]; 63.0 => end2LeadDurs[33];
1.0 => end2LeadProbs[34]; 62.0 => end2LeadDurs[34];

1.0 => end2BassProbs[32]; 64.0 => end2BassDurs[32];

[0, 2, 0, 1, 0, 1, 2, 3] @=> int end2ChordMel[];
[6, 5, 6, 4, 5, 6, 7]    @=> int end2HiTriadMel[];
[0, 2, 0, 2, 0]          @=> int end2BassMel[];
[52, 44, 50, 42] @=> int end2SoftVel[];
[56, 48, 52, 46] @=> int end2LeadVel[];
[64, 54, 60, 52] @=> int end2BassVel[];

mkMel(guitarRhythmDev, end2Mid, end2ChordMel,   end2RollProbs, end2RollDurs, end2SoftVel) @=> ChordProgression end2GtrRhythm;
mkMel(mandolinLeadDev, end2Hi,  end2HiTriadMel, end2LeadProbs, end2LeadDurs, end2SoftVel) @=> ChordProgression end2Mando;
mkMel(fiddleLeadDev,   end2Hi,  end2HiTriadMel, end2LeadProbs, end2LeadDurs, end2LeadVel) @=> ChordProgression end2FidLead;
mkMel(fiddleBowDev,    end2Mid, end2ChordMel,   end2RollProbs, end2RollDurs, end2SoftVel) @=> ChordProgression end2FidBow;
mkMel(bassDev,         end2Lo,  end2BassMel,    end2BassProbs, end2BassDurs, end2BassVel) @=> ChordProgression end2Bass;

[end2Bass, end2GtrRhythm, end2Mando, end2FidLead, end2FidBow] @=> Part ending2Parts[];
Fragment fEnding2("Ending 2", 1, ending2Parts);

// ------------------------------------------------------------
// SILENCE: 4 bars of rest
// ------------------------------------------------------------
RestPart silPart(4);
Fragment fSilence("Silence", 1, [silPart]);

// ------------------------------------------------------------
// Random transition graph
// ------------------------------------------------------------
[[1], [2, 3], [3, 4], [4, 2], [2, 3]] @=> int neighbours[][];

for (0 => int g; g < NUM_GROUPS; g++) {
    neighbours[g].cap() => int numNeigh;
    (g == 4 ? 1 : 0) => int hasEnding;
    for (0 => int v; v < NUM_VARIANTS; v++) {
        g * NUM_VARIANTS + v => int idx;
        (NUM_VARIANTS - 1) + numNeigh * NUM_VARIANTS + hasEnding => int totalEdges;
        Fragment @ tos[totalEdges];
        float w[totalEdges];
        0 => int k;

        if (v < NUM_VARIANTS - 1) {
            frags[g * NUM_VARIANTS + v + 1] @=> tos[k];
            Math.random2f(1.5, 3.5) => w[k];
            k++;
        } else if (hasEnding) {
            fEnding1 @=> tos[k];
            Math.random2f(2.5, 4.5) => w[k];
            k++;
        }

        if (v == NUM_VARIANTS - 1 && !hasEnding) {
            for (0 => int ni; ni < numNeigh; ni++) {
                neighbours[g][ni] => int ng;
                for (0 => int nv; nv < NUM_VARIANTS; nv++) {
                    frags[ng * NUM_VARIANTS + nv] @=> tos[k];
                    Math.random2f(0.8, 2.2) => w[k];
                    k++;
                }
            }
        }

        for (0 => int sv; sv < NUM_VARIANTS; sv++) {
            if (sv == v || sv == v + 1) continue;
            frags[g * NUM_VARIANTS + sv] @=> tos[k];
            Math.random2f(1.0, 2.8) => w[k];
            k++;
        }

        if (v < NUM_VARIANTS - 1 || hasEnding) {
            for (0 => int ni; ni < numNeigh; ni++) {
                neighbours[g][ni] => int ng;
                for (0 => int nv; nv < NUM_VARIANTS; nv++) {
                    frags[ng * NUM_VARIANTS + nv] @=> tos[k];
                    Math.random2f(0.5, 2.0) => w[k];
                    k++;
                }
            }
        }

        if (hasEnding && v < NUM_VARIANTS - 1) {
            fEnding1 @=> tos[k];
            Math.random2f(1.8, 3.5) => w[k];
            k++;
        }

        frags[idx].link(tos, w);
    }
}

fEnding1.linkTo(fEnding2);
fEnding2.linkTo(fSilence);
fSilence.linkTo(frags[0]);

Song song("darius01", BPM, root, frags[0], devices);

song.play();
