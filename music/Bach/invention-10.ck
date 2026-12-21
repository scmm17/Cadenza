@import "../../framework/cadenza.ck"

// ============================================================
// invention-10.ck -- Invention No. 10 in G Major, BWV 781 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv781-invention-10.mid
//   • Format 1, 3 tracks, 384 TPQ, 9/8, G major, 172 BPM, 32 bars, 439 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 3 linearly-linked fragments split cleanly at 4-beat-aligned zero-crossings:
//   1. Exposition             (mm.  1-8,   8 bars)
//   2. Development: D Major   (mm.  9-16,  8 bars)
//   3. Recapitulation & Coda  (mm. 17-32, 16 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (172 BPM)
67 => int root;            // G4 (G major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv781-invention-10.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",             1,  8);
imp.addSection("Development: D Major",   9, 16);
imp.addSection("Recapitulation & Coda", 17, 32);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 32)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 10 in G Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
