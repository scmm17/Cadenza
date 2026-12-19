@import "../framework/cadenza.ck"

// ============================================================
// NothingDoing.ck -- 12-Bar Blues in A ("Nothing Doing")
//
// Powered by Cadenza framework primitives and generators:
//   - ChordChart: 12-bar standard, quick-change, jazz turnaround,
//     4-bar intro/stop-time, and 5-bar outro charts.
//   - DrumKitPart: Chicago/Texas shuffles, laid-back ride, 4-bar
//     24-step randomized DrumBreaks (Purdie, Funky Drummer, Bonham),
//     and 5-bar outro.
//   - BassPart & CompPart & LeftHandGroovePart: walking/boogie/sparse/
//     stop-time bass, rhythm guitar/organ/Wurli/piano comping, and
//     two-handed piano stride, boogie, & Wurli funk left hands.
//   - ImprovPart: live A-blues-scale soloists (ImprovProfile +
//     OrnamentConfig.doubleTimeBlues() + barMask trading/splits).
//   - RestPart, Fragment.link/linkTo, and Song(..., devices).
// ============================================================

96 => float BPM;
57 => int root;          // A3

// ------------------------------------------------------------
// Devices (9 instruments -- order locked for .patch-sets/*.yaml)
// ------------------------------------------------------------
MoogMessenger bassDev(1, 2, 1, 104);           // Slot 1: Classic Bass: 1
RolandSH4d    drumKit(10, "Drums", 96);        // Slot 2: Channel 10 Drum Kit
DX7V          rhythmGtrDev("Swamp Guitar", 84);// Slot 3: Rhythm guitar
PianoV3       pianoDev("The Big Easy", 90);    // Slot 4: Blues acoustic piano
B3V2          organDev("Green Onionz", 86);    // Slot 5: Hammond B-3 organ
WurliV3       wurliDev("What'd He Say", 88);   // Slot 6: Blues electric piano
EmulatorIIV   leadGtrDev("Lead Guitar", 92);   // Slot 7: Lead guitar
Jup8V4        harpDev("Harmonica", 90);        // Slot 8: Blues harmonica
CS80V4        synthLeadDev("Rainy Blues", 86); // Slot 9: Analog blues synth lead

[bassDev, drumKit, rhythmGtrDev, pianoDev, organDev,
 wurliDev, leadGtrDev, harpDev, synthLeadDev] @=> Patch @ devices[];

// ------------------------------------------------------------
// Chord Charts (12-Bar Blues in A)
// ------------------------------------------------------------
ChordChart.DOM7() => int D7;
ChordChart.DOM9() => int D9;
ChordChart.DIM7() => int DIM;
ChordChart.MIN7() => int M7;

ChordChart stdChart(     [0, 0, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7],
                         [D7, D7, D7, D7, D7, D7, D7, D7, D9, D7, D7, D7]);
ChordChart qcChart(      [0, 5, 0, 0, 5, 5, 0, 0, 7, 5, 0, 7],
                         [D7, D7, D7, D7, D7, D7, D7, D7, D9, D7, D7, D7]);
ChordChart jazzChart(    [0, 5, 0, 0, 5, 6, 0, 9, 2, 7, 0, 7],
                         [D7, D7, D7, D7, D7, DIM, D7, D7, M7, D9, D7, D7]);
ChordChart introChart(   [0, 5, 0, 7],    [D7, D7, D7, D9]);
ChordChart soloStopChart([0, 0, 5, 7],    [D7, D7, D7, D9]);
ChordChart outroChart(   [0, 7, 0, 0, 0], [D7, D9, D7, D9, D9]);

// ------------------------------------------------------------
// Drum Builders (Grooves, 4-Bar 24-Step Breaks, Outro)
// ------------------------------------------------------------
DrumMachine.BassDrum()  => int BD;
DrumMachine.SnareDrum() => int SD;
DrumMachine.LowTom()    => int LT;
DrumMachine.HiTom()     => int HT;
DrumMachine.Clap()      => int CL;
DrumMachine.Cymbal()    => int CY;
DrumMachine.OpenHat()   => int OH;
DrumMachine.ClosedHat() => int CH;

fun DrumKitPart mkBluesGrooveDrums(int numBars, int style)
{
    // style: 0=Chicago shuffle, 1=laid-back ride, 2=Texas shuffle
    DrumKitPart dk(drumKit, 12, numBars);

    // Crash cymbal on bars 0, 4, 8
    dk.addStepPattern(CY, [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], (style == 1 ? 82 : 104)).setBars([0, 4, 8]);

    // Kick
    if (style == 2) {
        dk.addStepPattern(BD, [1.0, 0.0, 0.6, 0.0, 0.0, 0.0, 1.0, 0.0, 0.6, 0.0, 0.0, 0.35],
                              [108, 0,   90,  0,   0,   0,   108, 0,   90,  0,   0,   84]);
    } else {
        (style == 1 ? 94 : 108) => int kv;
        dk.addStepPattern(BD, [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.35],
                              [kv,  0,   0,   0,   0,   0,   kv,  0,   0,   0,   0,   84]);
    }

    // Snare backbeat + ghost notes (plus Texas clap)
    (style == 1 ? 88 : 104) => int sv;
    dk.addStepPattern(SD, [0.0, 0.0, 0.0, 1.0, 0.0, 0.25, 0.0, 0.0, 0.25, 1.0, 0.0, 0.0],
                          [0,   0,   0,   sv,  0,   56,   0,   0,   56,   sv,  0,   0]);
    if (style == 2) {
        dk.addStepPattern(CL, [0.0, 0.0, 0.0, 0.45, 0.0, 0.0, 0.0, 0.0, 0.0, 0.45, 0.0, 0.0], 74);
    }

    // Swung ride or shuffle hats
    if (style == 1) {
        dk.addStepPattern(CY, [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
                              [74,  0,   56,  74,  0,   56,  74,  0,   56,  74,  0,   56]);
        dk.addStepPattern(CH, [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0], 66);
    } else {
        dk.addStepPattern(CH, [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0],
                              [92,  0,   68,  92,  0,   68,  92,  0,   68,  92,  0,   68]).setBarModulo(4, 0);
        // On bar % 4 == 3, allow open hat on step 11
        for (1 => int b; b < numBars; b++) {
            if (b % 4 != 0) {
                int barList[1]; b => barList[0];
                dk.addStepPattern(CH, [1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, 1.0, 1.0, 0.0, (b % 4 == 3 ? 0.5 : 1.0)],
                                      [92,  0,   68,  92,  0,   68,  92,  0,   68,  92,  0,   68]).setBars(barList);
                if (b % 4 == 3) {
                    dk.addStepPattern(OH, [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.5], 86).setBars(barList);
                }
            }
        }
    }

    // Fills on second half of bars 4, 8, 12 (0-based: 3, 7, 11)
    dk.setFillBars([3, 7, 11], 6);
    dk.addFillLane(new DrumLane(SD, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0], [0,0,0,0, 0,0, 98,  0, 0,   106, 0,   0]));
    dk.addFillLane(new DrumLane(BD, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0], [0,0,0,0, 0,0, 100, 0, 0,   0,   0,   0]));
    dk.addFillLane(new DrumLane(HT, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 0.0], [0,0,0,0, 0,0, 0,   0, 96,  0,   98,  0]));
    dk.addFillLane(new DrumLane(LT, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0], [0,0,0,0, 0,0, 0,   0, 0,   0,   0,   104]));
    if (style == 2) {
        dk.addFillLane(new DrumLane(OH, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0], 88));
    }

    return dk;
}

fun DrumBreak mkPurdieBreak()
{
    DrumBreak b;
    // Bar 0
    b.hit(0,0,CY,116);  b.hit(0,0,BD,120);  b.hit(0,4,CH,74);   b.hit(0,4,SD,40);
    b.hit(0,5,SD,46);   b.hit(0,6,SD,116);  b.hit(0,6,CL,72);   b.hit(0,6,CH,86);
    b.hit(0,8,SD,40);   b.hit(0,10,OH,92);  b.hit(0,10,BD,106); b.hit(0,12,CH,88);
    b.hit(0,12,BD,110); b.hit(0,14,SD,42);  b.hit(0,16,CH,78);  b.hit(0,16,BD,96);
    b.hit(0,17,SD,48);  b.hit(0,18,SD,120); b.hit(0,18,CL,76);  b.hit(0,18,CH,88);
    b.hit(0,20,SD,42);  b.hit(0,22,CH,74);  b.hit(0,22,BD,94);
    // Bar 1
    b.hit(1,0,BD,116);  b.hit(1,0,CH,92);   b.hit(1,2,SD,40);   b.hit(1,4,CH,76);
    b.hit(1,4,SD,44);   b.hit(1,6,SD,116);  b.hit(1,6,CH,88);   b.hit(1,8,SD,42);
    b.hit(1,8,BD,96);   b.hit(1,10,OH,94);  b.hit(1,10,SD,44);  b.hit(1,12,CH,90);
    b.hit(1,12,BD,112); b.hit(1,14,SD,44);  b.hit(1,16,SD,104); b.hit(1,18,HT,104);
    b.hit(1,20,LT,108); b.hit(1,21,SD,56);  b.hit(1,22,BD,112); b.hit(1,22,OH,92);
    b.hit(1,23,SD,98);
    // Bar 2
    b.hit(2,0,CY,118);  b.hit(2,0,BD,122);  b.hit(2,4,SD,46);   b.hit(2,5,SD,62);
    b.hit(2,6,SD,118);  b.hit(2,6,CL,80);   b.hit(2,8,HT,98);   b.hit(2,10,BD,110);
    b.hit(2,12,HT,102); b.hit(2,14,LT,108); b.hit(2,16,BD,112); b.hit(2,18,SD,118);
    b.hit(2,18,OH,96);  b.hit(2,20,SD,48);  b.hit(2,20,CH,80);  b.hit(2,22,BD,108);
    b.hit(2,23,SD,64);
    // Bar 3
    b.hit(3,0,BD,114);  b.hit(3,0,CH,92);   b.hit(3,2,SD,52);   b.hit(3,4,CH,82);
    b.hit(3,4,BD,98);   b.hit(3,6,SD,114);  b.hit(3,6,CH,90);   b.hit(3,8,SD,68);
    b.hit(3,10,SD,84);  b.hit(3,10,OH,92);  b.hit(3,12,SD,108); b.hit(3,13,SD,96);
    b.hit(3,14,HT,110); b.hit(3,15,HT,102); b.hit(3,16,LT,116); b.hit(3,17,BD,114);
    b.hit(3,18,SD,124); b.hit(3,18,CL,88);  b.hit(3,18,CY,110); b.hit(3,22,LT,114);
    b.hit(3,22,BD,114); b.hit(3,23,SD,120); b.hit(3,23,OH,100);
    return b;
}

fun DrumBreak mkFunkyDrummerBreak()
{
    DrumBreak b;
    // Bar 0
    b.hit(0,0,CY,116);  b.hit(0,0,BD,120);  b.hit(0,3,CH,76);   b.hit(0,4,BD,96);
    b.hit(0,6,SD,116);  b.hit(0,6,CH,88);   b.hit(0,8,SD,40);   b.hit(0,9,CH,72);
    b.hit(0,10,SD,44);  b.hit(0,10,OH,90);  b.hit(0,12,CH,90);  b.hit(0,12,BD,108);
    b.hit(0,14,SD,42);  b.hit(0,15,BD,102); b.hit(0,15,CH,76);  b.hit(0,16,SD,44);
    b.hit(0,18,SD,118); b.hit(0,18,CL,76);  b.hit(0,18,CH,88);  b.hit(0,20,SD,42);
    b.hit(0,21,CH,74);  b.hit(0,22,SD,46);  b.hit(0,22,OH,86);
    // Bar 1
    b.hit(1,0,BD,118);  b.hit(1,0,CH,92);   b.hit(1,2,SD,38);   b.hit(1,3,CH,74);
    b.hit(1,4,BD,104);  b.hit(1,6,SD,116);  b.hit(1,6,CH,86);   b.hit(1,8,SD,42);
    b.hit(1,10,SD,108); b.hit(1,12,CH,86);  b.hit(1,12,SD,44);  b.hit(1,14,BD,110);
    b.hit(1,16,OH,94);  b.hit(1,16,SD,46);  b.hit(1,18,SD,120); b.hit(1,18,CL,80);
    b.hit(1,18,CH,90);  b.hit(1,20,HT,102); b.hit(1,22,LT,106); b.hit(1,22,BD,104);
    // Bar 2
    b.hit(2,0,CY,118);  b.hit(2,0,BD,122);  b.hit(2,6,SD,116);  b.hit(2,6,CH,90);
    b.hit(2,8,SD,44);   b.hit(2,10,BD,108); b.hit(2,10,OH,92);  b.hit(2,12,CH,88);
    b.hit(2,14,SD,106); b.hit(2,15,SD,48);  b.hit(2,16,BD,110); b.hit(2,18,SD,120);
    b.hit(2,18,CL,82);  b.hit(2,20,SD,46);  b.hit(2,21,HT,100); b.hit(2,22,LT,106);
    b.hit(2,23,BD,110);
    // Bar 3
    b.hit(3,0,BD,116);  b.hit(3,0,CY,110);  b.hit(3,2,SD,46);   b.hit(3,4,CH,82);
    b.hit(3,4,BD,100);  b.hit(3,6,SD,116);  b.hit(3,6,CH,88);   b.hit(3,8,SD,48);
    b.hit(3,10,SD,108); b.hit(3,10,OH,94);  b.hit(3,12,CH,88);  b.hit(3,12,BD,108);
    b.hit(3,14,SD,96);  b.hit(3,15,SD,84);  b.hit(3,16,SD,112); b.hit(3,18,HT,110);
    b.hit(3,19,SD,88);  b.hit(3,20,LT,114); b.hit(3,21,BD,112); b.hit(3,22,SD,122);
    b.hit(3,22,CL,86);  b.hit(3,23,OH,100);
    return b;
}

fun DrumBreak mkBonhamBreak()
{
    DrumBreak b;
    // Bar 0
    b.hit(0,0,CY,118);  b.hit(0,0,BD,122);  b.hit(0,4,BD,108);  b.hit(0,6,SD,120);
    b.hit(0,6,CL,78);   b.hit(0,6,OH,84);   b.hit(0,8,SD,42);   b.hit(0,10,CH,86);
    b.hit(0,10,BD,104); b.hit(0,12,CH,88);  b.hit(0,14,BD,112); b.hit(0,16,BD,102);
    b.hit(0,16,CH,80);  b.hit(0,18,SD,122); b.hit(0,18,CL,82);  b.hit(0,18,CH,88);
    b.hit(0,20,SD,44);  b.hit(0,22,OH,92);
    // Bar 1
    b.hit(1,0,BD,120);  b.hit(1,0,CH,90);   b.hit(1,4,BD,106);  b.hit(1,6,SD,118);
    b.hit(1,6,CL,76);   b.hit(1,8,LT,104);  b.hit(1,10,BD,110); b.hit(1,12,HT,108);
    b.hit(1,14,LT,112); b.hit(1,16,BD,114); b.hit(1,18,SD,120); b.hit(1,18,OH,94);
    b.hit(1,20,SD,50);  b.hit(1,22,LT,112); b.hit(1,22,BD,112);
    // Bar 2
    b.hit(2,0,CY,120);  b.hit(2,0,BD,124);  b.hit(2,6,HT,106);  b.hit(2,8,LT,110);
    b.hit(2,10,BD,116); b.hit(2,12,SD,114); b.hit(2,14,HT,112); b.hit(2,16,BD,118);
    b.hit(2,18,HT,108); b.hit(2,19,LT,110); b.hit(2,20,BD,114); b.hit(2,21,SD,114);
    b.hit(2,22,LT,118); b.hit(2,23,BD,118);
    // Bar 3
    b.hit(3,0,CH,62);   b.hit(3,0,BD,68);   b.hit(3,2,SD,36);   b.hit(3,4,CH,56);
    b.hit(3,6,CH,68);   b.hit(3,6,SD,60);   b.hit(3,8,SD,44);   b.hit(3,10,CH,66);
    b.hit(3,10,SD,58);  b.hit(3,12,SD,76);  b.hit(3,12,BD,88);  b.hit(3,13,SD,80);
    b.hit(3,14,SD,90);  b.hit(3,15,HT,96);  b.hit(3,16,HT,104); b.hit(3,17,LT,110);
    b.hit(3,18,SD,118); b.hit(3,18,CL,82);  b.hit(3,18,BD,116); b.hit(3,20,HT,114);
    b.hit(3,21,LT,118); b.hit(3,22,LT,122); b.hit(3,22,BD,120); b.hit(3,23,SD,124);
    b.hit(3,23,OH,104);
    return b;
}

fun DrumKitPart mkDrumSoloBreaks()
{
    DrumKitPart dk(drumKit, 24, 4);
    dk.addBreak(mkPurdieBreak());
    dk.addBreak(mkFunkyDrummerBreak());
    dk.addBreak(mkBonhamBreak());
    return dk;
}

fun DrumKitPart mkDrumOutro()
{
    DrumKitPart dk(drumKit, 12, 5);
    dk.addStepPattern(BD, [1.0,0.0,0.0,0.0, 0.0,0.0, 1.0,0.0, 0.0,0.0,0.0,0.0], 104).setBars([0, 1, 2]);
    dk.addStepPattern(SD, [0.0,0.0,0.0,1.0, 0.0,0.0, 0.0,0.0, 0.0,1.0,0.0,0.0], 100).setBars([0, 1, 2]);
    dk.addStepPattern(CH, [1.0,0.0,1.0, 1.0,0.0,1.0, 1.0,0.0,1.0, 1.0,0.0,1.0],
                          [92, 0,  70,  92, 0,  70,  92, 0,  70,  92, 0,  70]).setBars([0, 1, 2]);
    dk.addStepPattern(HT, [0.0,0.0,0.0,0.0, 0.0,0.0, 1.0,1.0,1.0, 0.0,0.0,0.0], 102).setBars([2]);
    dk.addStepPattern(LT, [0.0,0.0,0.0,0.0, 0.0,0.0, 0.0,0.0,0.0, 1.0,1.0,1.0], 102).setBars([2]);
    dk.addFixedHit(3, 0, BD, 118);
    dk.addFixedHit(3, 0, CY, 118);
    return dk;
}

// ------------------------------------------------------------
// Part Builders
// ------------------------------------------------------------
NoteCollection.bluesScale2Oct() @=> NoteCollection @ bluesScale;

[1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1] @=> int maskLead[];
[0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 1] @=> int maskHarp[];
[0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1] @=> int maskSynth[];

fun BassPart mkBass(ChordChart chart, int numBars, int mode)
{
    BassPart b(bassDev, chart, 12, numBars, mode);
    if (numBars == 12) b.enable12BarTurnaround();
    if (mode == BassPart.STOP_TIME()) [0, 2] @=> b.stopHitBars;
    return b;
}

fun ImprovPart mkSolo(Patch p, ChordChart chart, ImprovProfile prof, int numBars, int vel, int mask[])
{
    ImprovPart s(p, chart, bluesScale, prof, 12, numBars, 1, vel);
    if (mask != null && mask.cap() > 0) mask @=> s.barMask;
    if (numBars == 12) s.enable12BarBluesTurnaround();
    return s;
}

// ------------------------------------------------------------
// Shared Rhythm Section Parts & Soloists
// ------------------------------------------------------------
mkBass(introChart,    4,  BassPart.WALKING())   @=> BassPart bassIntro;
mkBass(stdChart,      12, BassPart.WALKING())   @=> BassPart bassWalkStd;
mkBass(qcChart,       12, BassPart.WALKING())   @=> BassPart bassWalkQC;
mkBass(jazzChart,     12, BassPart.WALKING())   @=> BassPart bassWalkJazz;
mkBass(stdChart,      12, BassPart.RIFF())      @=> BassPart bassBoogieStd;
mkBass(qcChart,       12, BassPart.RIFF())      @=> BassPart bassBoogieQC;
mkBass(soloStopChart, 4,  BassPart.STOP_TIME()) @=> BassPart bassStop;
mkBass(qcChart,       12, BassPart.SPARSE())    @=> BassPart bassSparse;
BassPart bassOutro(bassDev, outroChart, 12, 5, BassPart.WALKING());
bassOutro.enableBluesOutro();

mkBluesGrooveDrums(4,  0) @=> DrumKitPart drumIntro;
mkBluesGrooveDrums(12, 0) @=> DrumKitPart drumChicago;
mkBluesGrooveDrums(12, 1) @=> DrumKitPart drumRide;
mkBluesGrooveDrums(12, 2) @=> DrumKitPart drumTexas;
mkDrumSoloBreaks()        @=> DrumKitPart drumSoloPart;
mkDrumOutro()             @=> DrumKitPart drumOutro;

CompPart.rhythmShuffle(rhythmGtrDev, stdChart,      12, 0, 82)         @=> CompPart rgtrStd;
CompPart.rhythmShuffle(rhythmGtrDev, qcChart,       12, 0, 82)         @=> CompPart rgtrQC;
CompPart.rhythmShuffle(rhythmGtrDev, jazzChart,     12, 0, 80)         @=> CompPart rgtrJazz;
CompPart.stopTime(     rhythmGtrDev, soloStopChart, 4,  0, 88, [0, 2]) @=> CompPart rgtrStop;
CompPart.outroHold(    rhythmGtrDev, outroChart,    5,  0, 84, 3, 23.0)@=> CompPart rgtrOutro;

// Piano comping (RH + LH stride pairs)
CompPart.pianoComp(pianoDev, stdChart,      12, 0, 82)         @=> CompPart pianoCompStd;
CompPart.pianoComp(pianoDev, qcChart,       12, 0, 82)         @=> CompPart pianoCompQC;
CompPart.pianoComp(pianoDev, qcChart,       12, 0, 68)         @=> CompPart pianoCompBreakdown;
CompPart.pianoComp(pianoDev, jazzChart,     12, 0, 80)         @=> CompPart pianoCompJazz;
CompPart.stopTime( pianoDev, soloStopChart, 4,  0, 90, [0, 2]) @=> CompPart pianoStop;
CompPart.outroHold(pianoDev, outroChart,    5,  0, 86, 3, 23.0)@=> CompPart pianoOutro;

LeftHandGroovePart pianoLHStd(pianoDev, stdChart,  12, LeftHandGroovePart.PIANO_STRIDE(), 82); pianoLHStd.enable12BarTurnaround();
LeftHandGroovePart pianoLHQC( pianoDev, qcChart,   12, LeftHandGroovePart.PIANO_STRIDE(), 82); pianoLHQC.enable12BarTurnaround();
LeftHandGroovePart pianoLHBrk(pianoDev, qcChart,   12, LeftHandGroovePart.PIANO_STRIDE(), 68); pianoLHBrk.enable12BarTurnaround();
LeftHandGroovePart pianoLHJaz(pianoDev, jazzChart, 12, LeftHandGroovePart.PIANO_STRIDE(), 80); pianoLHJaz.enable12BarTurnaround();

CompPart.organSwell(organDev, introChart,    4,  0, 78)         @=> CompPart organIntro;
CompPart.organSwell(organDev, stdChart,      12, 0, 74)         @=> CompPart organCompStd;
CompPart.organSwell(organDev, qcChart,       12, 0, 74)         @=> CompPart organCompQC;
CompPart.stopTime(  organDev, soloStopChart, 4,  0, 84, [0, 2]) @=> CompPart organStop;
CompPart.outroHold( organDev, outroChart,    5,  0, 78, 3, 23.0)@=> CompPart organOutro;

CompPart.wurliComp(wurliDev, stdChart,   12, 0, 80)         @=> CompPart wurliCompStd;
CompPart.wurliComp(wurliDev, qcChart,    12, 0, 80)         @=> CompPart wurliCompQC;
CompPart.outroHold(wurliDev, outroChart, 5,  0, 82, 3, 23.0)@=> CompPart wurliOutro;

// Soloists & two-handed Boogie / Wurli Funk left hands
int emptyMask[0];
mkSolo(leadGtrDev, qcChart,   ImprovProfile.swungLicks(), 12, 108, maskLead)  @=> ImprovPart headGtr;
mkSolo(harpDev,    qcChart,   ImprovProfile.sustained(),  12, 88,  maskHarp)  @=> ImprovPart headHarp;

mkSolo(leadGtrDev,   qcChart,   ImprovProfile.swungLicks(),  12, 114, emptyMask) @=> ImprovPart soloGtrClean;
mkSolo(leadGtrDev,   stdChart,  ImprovProfile.swungLicks(),  12, 120, emptyMask) @=> ImprovPart soloGtrFire;
mkSolo(harpDev,      stdChart,  ImprovProfile.sustained(),   12, 94,  emptyMask) @=> ImprovPart soloHarpSlow;
mkSolo(harpDev,      qcChart,   ImprovProfile.sustained(),   12, 98,  emptyMask) @=> ImprovPart soloHarpJuke;
mkSolo(synthLeadDev, jazzChart, ImprovProfile.tripletRuns(), 12, 114, emptyMask) @=> ImprovPart soloClavSmoky;
mkSolo(synthLeadDev, jazzChart, ImprovProfile.lyrical(),     12, 114, emptyMask) @=> ImprovPart soloSynthRainy;

mkSolo(pianoDev, qcChart, ImprovProfile.swungLicks(), 12, 116, emptyMask) @=> ImprovPart soloPianoBoogie;
soloPianoBoogie.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());
LeftHandGroovePart boogieLH(pianoDev, qcChart, 12, LeftHandGroovePart.BOOGIE_SHUFFLE(), 96);
boogieLH.randomizeFrom([LeftHandGroovePart.BOOGIE_SHUFFLE(), LeftHandGroovePart.BOOGIE_WALKING(), LeftHandGroovePart.BOOGIE_ROLLING()]);
boogieLH.enable12BarTurnaround();

mkSolo(wurliDev, stdChart, ImprovProfile.swungLicks(), 12, 116, emptyMask) @=> ImprovPart soloWurliFunk;
soloWurliFunk.enableDoubleTimeOrnaments(OrnamentConfig.doubleTimeBlues());
LeftHandGroovePart wurliLH(wurliDev, stdChart, 12, LeftHandGroovePart.WURLI_RAY(), 94);
wurliLH.randomizeFrom([LeftHandGroovePart.WURLI_RAY(), LeftHandGroovePart.WURLI_SHELL(), LeftHandGroovePart.WURLI_SLIDE()]);
wurliLH.enable12BarTurnaround();

mkSolo(leadGtrDev,   stdChart, ImprovProfile.swungLicks(), 12, 116, maskLead)  @=> ImprovPart tradeGtr;
mkSolo(harpDev,      stdChart, ImprovProfile.sustained(),  12, 94,  maskHarp)  @=> ImprovPart tradeHarp;
mkSolo(synthLeadDev, stdChart, ImprovProfile.lyrical(),    12, 114, maskSynth) @=> ImprovPart tradeSynth;

mkSolo(harpDev, qcChart, ImprovProfile.sustained(), 12, 96, emptyMask) @=> ImprovPart breakdownHarp;

mkSolo(leadGtrDev,   stdChart, ImprovProfile.swungLicks(),  12, 118, maskLead)  @=> ImprovPart jamGtr;
mkSolo(organDev,     stdChart, ImprovProfile.tripletRuns(), 12, 114, maskHarp)  @=> ImprovPart jamOrgan;
mkSolo(synthLeadDev, stdChart, ImprovProfile.lyrical(),     12, 112, maskSynth) @=> ImprovPart jamSynth;

ImprovPart outroGtr(leadGtrDev, outroChart, bluesScale, ImprovProfile.swungLicks(), 12, 5, 1, 108);
outroGtr.enableBluesOutroTag();
ImprovPart outroHarp(harpDev, outroChart, bluesScale, ImprovProfile.sustained(), 12, 5, 1, 86);
outroHarp.enableBluesOutroTag();

RestPart silPart(2);

// ------------------------------------------------------------
// Fragments
// ------------------------------------------------------------
Fragment fIntro(     "Intro",                   1, [bassIntro, drumIntro, organIntro]);
Fragment fGtrFire(   "SQ80 V — Fire",           1, [bassBoogieStd, drumTexas, rgtrStd, wurliCompStd, soloGtrFire]);
Fragment fGtrClean(  "SQ80 V — Clean",          1, [bassWalkQC, drumChicago, rgtrQC, organCompQC, soloGtrClean]);
Fragment fHarpSlow(  "Harmonica — Slow Burn",   1, [bassWalkStd, drumRide, rgtrStd, pianoLHStd, pianoCompStd, soloHarpSlow]);
Fragment fPianoSolo( "Piano — Boogie",          1, [bassWalkQC, drumRide, rgtrQC, organCompQC, boogieLH, soloPianoBoogie]);
Fragment fClavSolo(  "Clavinet — Smoky",        1, [bassWalkJazz, drumRide, rgtrJazz, pianoLHJaz, pianoCompJazz, soloClavSmoky]);
Fragment fHead(      "Head (Full Band)",        1, [bassWalkQC, drumChicago, rgtrQC, pianoLHQC, pianoCompQC, headGtr, headHarp]);
Fragment fWurliSolo( "Wurli — Funky",           1, [bassBoogieStd, drumChicago, rgtrStd, organCompStd, wurliLH, soloWurliFunk]);
Fragment fSynthSolo( "Synth — Rainy Blues",     1, [bassWalkJazz, drumRide, rgtrJazz, pianoLHJaz, pianoCompJazz, organCompStd, soloSynthRainy]);
Fragment fHarpJuke(  "Harmonica — Juke Joint",  1, [bassBoogieQC, drumChicago, rgtrQC, organCompQC, soloHarpJuke]);
Fragment fTrading(   "Trading Licks",           1, [bassWalkStd, drumChicago, rgtrStd, wurliCompStd, tradeGtr, tradeHarp, tradeSynth]);
Fragment fBreakdown( "Breakdown (Keys & Harp)", 1, [bassSparse, pianoLHBrk, pianoCompBreakdown, wurliCompQC, breakdownHarp]);
Fragment fDrumSolo(  "Drum Solo",               1, [bassStop, drumSoloPart, rgtrStop, pianoStop, organStop]);
Fragment fAllOut(    "All-Out Jam",             1, [bassBoogieStd, drumTexas, rgtrStd, pianoLHStd, pianoCompStd, jamGtr, jamOrgan, jamSynth]);
Fragment fOutro(     "Outro",                   1, [bassOutro, drumOutro, rgtrOutro, pianoOutro, organOutro, wurliOutro, outroGtr, outroHarp]);
Fragment fSilence(   "Silence",                 1, [silPart]);

// ------------------------------------------------------------
// Transition Graph (tos[0] defines Golden Mode tour)
// ------------------------------------------------------------
fIntro.linkTo(fGtrFire);

fGtrFire.link([fGtrClean, fHarpSlow, fPianoSolo, fClavSolo, fWurliSolo],
              [Math.random2f(1.5, 3.0), Math.random2f(1.2, 2.5), Math.random2f(1.0, 2.0), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);
fGtrClean.link([fHarpSlow, fPianoSolo, fClavSolo, fTrading, fHead],
               [Math.random2f(1.5, 2.8), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.0), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);
fHarpSlow.link([fPianoSolo, fClavSolo, fSynthSolo, fBreakdown, fTrading],
               [Math.random2f(1.4, 2.8), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.9), Math.random2f(0.9, 1.8)]);
fPianoSolo.link([fClavSolo, fWurliSolo, fHead, fHarpJuke, fTrading],
                [Math.random2f(1.4, 2.8), Math.random2f(1.1, 2.3), Math.random2f(1.0, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.9)]);
fClavSolo.link([fHead, fSynthSolo, fWurliSolo, fTrading],
               [Math.random2f(1.4, 2.8), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.1), Math.random2f(0.9, 1.8)]);
fHead.link([fWurliSolo, fHarpJuke, fAllOut, fTrading, fDrumSolo],
           [Math.random2f(1.4, 2.6), Math.random2f(1.1, 2.3), Math.random2f(1.0, 2.2), Math.random2f(0.9, 1.8), Math.random2f(0.15, 0.35)]);
fWurliSolo.link([fSynthSolo, fHarpJuke, fBreakdown, fTrading],
                [Math.random2f(1.4, 2.6), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.0), Math.random2f(1.0, 2.0)]);
fSynthSolo.link([fHarpJuke, fBreakdown, fTrading, fGtrClean, fAllOut],
                [Math.random2f(1.4, 2.7), Math.random2f(1.1, 2.2), Math.random2f(1.1, 2.2), Math.random2f(0.8, 1.8), Math.random2f(0.9, 1.9)]);
fHarpJuke.link([fTrading, fAllOut, fHead, fBreakdown],
               [Math.random2f(1.5, 2.8), Math.random2f(1.1, 2.2), Math.random2f(0.9, 1.9), Math.random2f(0.8, 1.6)]);
fTrading.link([fBreakdown, fAllOut, fGtrClean, fHarpSlow, fDrumSolo],
              [Math.random2f(1.4, 2.6), Math.random2f(1.2, 2.4), Math.random2f(0.8, 1.6), Math.random2f(0.8, 1.6), Math.random2f(0.15, 0.35)]);
fBreakdown.link([fDrumSolo, fAllOut, fHarpSlow, fClavSolo, fSynthSolo],
                [Math.random2f(0.25, 0.55), Math.random2f(1.2, 2.4), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.8), Math.random2f(0.9, 1.8)]);
fDrumSolo.link([fAllOut, fHead, fHarpJuke, fTrading],
               [Math.random2f(2.0, 3.5), Math.random2f(1.2, 2.2), Math.random2f(1.0, 2.0), Math.random2f(0.9, 1.8)]);
fAllOut.link([fOutro, fGtrFire, fTrading],
             [Math.random2f(1.8, 3.2), Math.random2f(1.0, 2.0), Math.random2f(0.8, 1.8)]);

fOutro.linkTo(fSilence);
fSilence.linkTo(fIntro);

Song song("NothingDoing", BPM, root, fIntro, devices);
song.setTimeSignature("6:8");

song.play();
