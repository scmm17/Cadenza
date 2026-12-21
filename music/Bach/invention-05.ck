@import "../../framework/cadenza.ck"

// ============================================================
// invention-05.ck -- Invention No. 5 in Eb Major, BWV 776 (J. S. Bach)
//
// Driven directly by the public-domain Standard MIDI File from the
// Mutopia Project:
//   music/midi/bwv776-invention-05.mid
//   • Format 1, 3 tracks, 384 TPQ, 4/4, Eb major, 105 BPM, 32 bars, 734 notes
//   • 2 active MIDI channels -> 2 distinct V3 harpsichord voices:
//       - MIDI Ch 2 (Upper Voice / RH) -> V3 Ch 1: Harpsichord - 2
//       - MIDI Ch 3 (Lower Voice / LH) -> V3 Ch 2: Harpsichord - 2
//
// 4 linearly-linked fragments split cleanly at zero-crossing barlines:
//   1. Exposition                   (mm.  1-8,  8 bars)
//   2. Development I: Bb & C Minor  (mm.  9-16, 8 bars)
//   3. Development II: F & Ab Major (mm. 17-24, 8 bars)
//   4. Recapitulation & Coda        (mm. 25-32, 8 bars)
// ============================================================

0  => float BPM_OVERRIDE;  // 0 = use BPM from MIDI file (105 BPM)
63 => int root;            // Eb4 (Eb major)

// ------------------------------------------------------------
// Devices -- 2 V3 Harpsichord Voices (order matches usedChannels)
// ------------------------------------------------------------
V3GrandPiano rightHand(1, "Harpsichord - 2", 94);  // MIDI Ch 2 (Upper Voice / RH)
V3GrandPiano leftHand(2, "Harpsichord - 2", 88);   // MIDI Ch 3 (Lower Voice / LH)
[rightHand, leftHand] @=> Patch @ devices[];

// ------------------------------------------------------------
// Import MIDI File
// ------------------------------------------------------------
MidiImporter imp("music/midi/bwv776-invention-05.mid", devices);

// Crisp Baroque clavier articulation
imp.setGate(0.92);

// ------------------------------------------------------------
// Musical Sections (inclusive 1-based bar ranges)
// ------------------------------------------------------------
imp.addSection("Exposition",                    1,  8);
imp.addSection("Development I: Bb & C Minor",   9, 16);
imp.addSection("Development II: F & Ab Major", 17, 24);
imp.addSection("Recapitulation & Coda",        25, 32);

// Build linearly-linked Fragment chain (ends cleanly and pauses after m. 32)
imp.build() @=> Fragment @ startFrag;
imp.printSummary();

// ------------------------------------------------------------
// Create Song & Play
// ------------------------------------------------------------
(BPM_OVERRIDE > 0.0 ? BPM_OVERRIDE : imp.bpm()) => float BPM;
Song song("Invention No. 5 in Eb Major", BPM, root, startFrag, imp.devices());
if (SongContext.isValidTimeSignature(imp.timeSignature())) {
    song.setTimeSignature(imp.timeSignature());
}
song.play();
