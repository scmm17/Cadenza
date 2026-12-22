// Runner script to execute all test modules

@import "test-helpers.ck"

// Import all test modules
@import "test-note-collection.ck"
@import "test-lsystem.ck"
@import "test-part-rhythm.ck"
@import "test-fragment-transitions.ck"
@import "test-drum-machine.ck"
@import "test-song-tempo.ck"
@import "test-mixer-and-presets.ck"
@import "test-rest-and-song-collect.ck"
@import "test-chord-chart.ck"
@import "test-grid-and-walker.ck"
@import "test-drum-kit-part.ck"
@import "test-bass-and-comp.ck"
@import "test-improv-part.ck"
@import "test-band-integration.ck"
@import "test-score-part.ck"
@import "test-midi-importer.ck"
@import "test-ending-sustain.ck"
@import "test-keyboard-controller.ck"
@import "test-musical-clock.ck"
@import "test-tempo-map.ck"

// Explicitly call the runner functions from each module
// since @import does not execute top-level statements.
NoteCollectionTests.run();
LSystemTests.run();
PartRhythmTests.run();
FragmentTransitionsTests.run();
DrumMachineTests.run();
SongTempoTests.run();
MixerAndPresetsTests.run();
RestAndSongCollectTests.run();
ChordChartTests.run();
GridAndWalkerTests.run();
DrumKitPartTests.run();
BassAndCompTests.run();
ImprovPartTests.run();
BandIntegrationTests.run();
ScorePartTests.run();
MidiImporterTests.run();
EndingSustainTests.run();
KeyboardControllerTests.run();
MusicalClockTests.run();
TempoMapTests.run();

// Print final summary
<<< "===========================" >>>;
<<< "  TOTAL: ", TestCounter.passed, "passed,", TestCounter.failed, "failed" >>>;
<<< "===========================" >>>;

if (TestCounter.failed > 0) {
    Machine.crash(); // Exit with error code if tests fail
}
