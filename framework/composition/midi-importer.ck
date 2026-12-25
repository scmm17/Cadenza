// MidiImporter
// Purpose: High-level Standard MIDI File importer assigning one Cadenza Patch device per active MIDI channel and building Fragment chains.
// Imports: framework/core/midi-file.ck, framework/core/tempo-map.ck, framework/devices/patch.ck, framework/devices/v3-grand-piano.ck, framework/composition/{part,rest-part,midi-part,fragment}.ck
// Imported by: framework/cadenza.ck

@import "../core/midi-file.ck"
@import "../core/tempo-map.ck"
@import "../devices/patch.ck"
@import "../devices/v3-grand-piano.ck"
@import "part.ck"
@import "rest-part.ck"
@import "midi-part.ck"
@import "fragment.ck"

public class MidiSectionSpec
{
    string name;
    int startTick;
    int endTick;

    fun MidiSectionSpec(string n, int st, int et)
    {
        n => name;
        st => startTick;
        et => endTick;
    }
}

public class MidiImporter
{
    MidiFile @ midi;
    Patch @ channelDevices[16];
    int channelTranspose[16];
    float channelGate[16];
    float channelVelScale[16];
    int channelVelOverride[16];

    Patch @ orderedDevices[];
    MidiSectionSpec @ sections[];
    Fragment @ builtFragments[];
    int loopEnd;
    int defaultBarsPerFragment;
    int applyMidiTempoMap;

    fun void initImporter(MidiFile @ loadedMidi, Patch customDevices[])
    {
        if (loadedMidi != null) {
            loadedMidi @=> midi;
        } else {
            new MidiFile() @=> midi;
        }

        Patch @ emptyDevs[0];
        emptyDevs @=> orderedDevices;
        MidiSectionSpec @ emptySecs[0];
        emptySecs @=> sections;
        Fragment @ emptyFrags[0];
        emptyFrags @=> builtFragments;

        0 => loopEnd;
        16 => defaultBarsPerFragment;
        1 => applyMidiTempoMap;

        for (0 => int ch; ch < 16; ch++) {
            null @=> channelDevices[ch];
            0 => channelTranspose[ch];
            1.0 => channelGate[ch];
            1.0 => channelVelScale[ch];
            -1 => channelVelOverride[ch];
        }

        if (customDevices != null && customDevices.cap() > 0) {
            setDevices(customDevices);
        }
    }

    fun MidiImporter(string midiPath)
    {
        initImporter(MidiFile.load(midiPath), null);
    }

    fun MidiImporter(string midiPath, Patch customDevices[])
    {
        initImporter(MidiFile.load(midiPath), customDevices);
    }

    fun MidiImporter(MidiFile @ loadedMidi)
    {
        initImporter(loadedMidi, null);
    }

    fun MidiImporter(MidiFile @ loadedMidi, Patch customDevices[])
    {
        initImporter(loadedMidi, customDevices);
    }

    // ── Device Assignment ────────────────────────────────────────────────────

    fun MidiImporter setDevices(Patch devs[])
    {
        if (devs == null || midi == null) return this;
        for (0 => int i; i < midi.usedChannels.cap() && i < devs.cap(); i++) {
            if (devs[i] != null) {
                devs[i] @=> channelDevices[midi.usedChannels[i]];
            }
        }
        return this;
    }

    fun MidiImporter setChannelDevice(int ch0Based, Patch p)
    {
        if (ch0Based >= 0 && ch0Based < 16) {
            p @=> channelDevices[ch0Based];
        }
        return this;
    }

    fun static string defaultPresetForChannel(int ch0Based, int gmProgram, int slotIndex, float avgPitch)
    {
        if (ch0Based == 9) {
            return "Orchestra Percussion Mapping Page 23 2";
        }
        if (gmProgram == 19 || gmProgram == 20) {
            if (avgPitch > 0.0 && avgPitch < 54.0) {
                return "Classic Organ Pedal Flute 16";
            }
            if (slotIndex == 0) return "Classic Organ Pipe Combi Funds 8";
            if (slotIndex == 1) return "Classic Organ Pipe Pos Nazard";
            if (slotIndex == 2) return "Classic Organ Pedal Flute 16";
            if (slotIndex == 3) return "Classic Organ Tutti 1";
            if (slotIndex == 4) return "Classic Organ Pipe 4";
            return "Classic Organ Tutti 2";
        }
        if (gmProgram >= 0 && gmProgram <= 5) {
            return (slotIndex % 2 == 0) ? "Grand Piano Vienna" : "Grand Piano Hamburg";
        }
        if (gmProgram == 6) return "Harpsichord - 2";
        if (gmProgram == 7) return "Clavinet - 2";
        if (gmProgram >= 8 && gmProgram <= 15) return "Vibraphone 2";
        if (gmProgram >= 16 && gmProgram <= 18) {
            return (gmProgram == 18) ? "Rock Organ" : "Organ 776555678 slow";
        }
        if (gmProgram >= 24 && gmProgram <= 31) return "Nylon Guitar 2";
        if (gmProgram >= 32 && gmProgram <= 39) return "Upright Bass finger attack";
        if (gmProgram >= 40 && gmProgram <= 51) return "Full Strings Chamber 1 Emotion 6";
        if (gmProgram >= 52 && gmProgram <= 55) return "Choir Classic Aah 2";
        if (gmProgram >= 56 && gmProgram <= 63) return "Trumpet 2";
        if (gmProgram >= 64 && gmProgram <= 79) return "Flute 2";
        if (gmProgram >= 80 && gmProgram <= 95) return "Classic Polysynth 4";
        return "Grand Piano Vienna";
    }

    fun void ensureDevices()
    {
        Patch @ out[0];
        if (midi == null || !midi.loaded) {
            out @=> orderedDevices;
            return;
        }

        int v3Used[16];
        for (0 => int c; c < 16; c++) { 0 => v3Used[c]; }
        for (0 => int c; c < 16; c++) {
            if (channelDevices[c] != null && channelDevices[c].uiName == "V3") {
                channelDevices[c].midiChannel => int mc;
                if (mc >= 0 && mc < 16) {
                    1 => v3Used[mc];
                }
            }
        }

        for (0 => int i; i < midi.usedChannels.cap(); i++) {
            midi.usedChannels[i] => int ch;
            if (channelDevices[ch] == null) {
                -1 => int v3Ch;
                if (ch >= 0 && ch < 16 && !v3Used[ch]) {
                    ch => v3Ch;
                } else {
                    for (0 => int c; c < 16; c++) {
                        if (!v3Used[c]) {
                            c => v3Ch;
                            break;
                        }
                    }
                }
                if (v3Ch < 0) ch % 16 => v3Ch;
                1 => v3Used[v3Ch];

                defaultPresetForChannel(ch, midi.channelPrograms[ch], i, midi.channelAvgPitch[ch]) => string presetName;
                90 => int vol;
                if (presetName == "Classic Organ Pedal Flute 16") {
                    104 => vol;
                } else if (i == 0) {
                    98 => vol;
                }
                new V3GrandPiano(v3Ch + 1, presetName, vol) @=> channelDevices[ch];
            }
            0 => int alreadyInOut;
            for (0 => int k; k < out.cap(); k++) {
                if (out[k] == channelDevices[ch]) {
                    1 => alreadyInOut;
                    break;
                }
            }
            if (!alreadyInOut) {
                out << channelDevices[ch];
            }
        }
        out @=> orderedDevices;
    }

    fun Patch[] devices()
    {
        ensureDevices();
        return orderedDevices;
    }

    fun Patch getChannelDevice(int ch0Based)
    {
        if (ch0Based < 0 || ch0Based >= 16) return null;
        ensureDevices();
        return channelDevices[ch0Based];
    }

    // ── Playback Modifiers ───────────────────────────────────────────────────

    fun MidiImporter setGate(float g)
    {
        for (0 => int ch; ch < 16; ch++) {
            g => channelGate[ch];
        }
        return this;
    }

    fun MidiImporter setChannelGate(int ch0Based, float g)
    {
        if (ch0Based >= 0 && ch0Based < 16) {
            g => channelGate[ch0Based];
        }
        return this;
    }

    fun MidiImporter setTranspose(int semis)
    {
        for (0 => int ch; ch < 16; ch++) {
            semis => channelTranspose[ch];
        }
        return this;
    }

    fun MidiImporter setChannelTranspose(int ch0Based, int semis)
    {
        if (ch0Based >= 0 && ch0Based < 16) {
            semis => channelTranspose[ch0Based];
        }
        return this;
    }

    fun MidiImporter setVelocityScale(float s)
    {
        for (0 => int ch; ch < 16; ch++) {
            s => channelVelScale[ch];
        }
        return this;
    }

    fun MidiImporter setChannelVelocityScale(int ch0Based, float s)
    {
        if (ch0Based >= 0 && ch0Based < 16) {
            s => channelVelScale[ch0Based];
        }
        return this;
    }

    fun MidiImporter setChannelVelocity(int ch0Based, int vel)
    {
        if (ch0Based >= 0 && ch0Based < 16) {
            vel => channelVelOverride[ch0Based];
        }
        return this;
    }

    fun MidiImporter setLoop(int on)
    {
        (on != 0) => loopEnd;
        return this;
    }

    fun MidiImporter setUseTempoMap(int on)
    {
        (on != 0) => applyMidiTempoMap;
        return this;
    }

    // ── Metadata Helpers ─────────────────────────────────────────────────────

    fun int isLoaded() { return midi != null && midi.loaded; }
    fun float bpm() { return midi != null ? midi.initialBpm : 120.0; }
    fun int rootNote() { return midi != null ? midi.rootNote : 60; }
    fun string timeSignature() { return midi != null ? midi.timeSignatureString() : "4:4"; }
    fun int totalBars() { return midi != null ? midi.totalBars() : 0; }
    fun int[] usedChannels() { return midi != null ? midi.usedChannels : new int[0]; }

    fun void printSummary()
    {
        if (midi == null || !midi.loaded) {
            <<< "MidiImporter: failed to load MIDI file:", (midi != null ? midi.error : "null") >>>;
            return;
        }
        <<< "MIDI File:", midi.filePath,
            "| fmt:", midi.format,
            "| tracks:", midi.numTracks,
            "| tpq:", midi.ticksPerQuarter,
            "| bars:", midi.totalBars(),
            "| bpm:", midi.initialBpm,
            "| ts:", midi.timeSignatureString(),
            "| root:", midi.rootNote >>>;
        for (0 => int i; i < midi.usedChannels.cap(); i++) {
            midi.usedChannels[i] => int ch;
            "unassigned" => string devDesc;
            if (channelDevices[ch] != null) {
                channelDevices[ch].uiName + " ch" + Std.itoa(channelDevices[ch].midiChannel + 1) +
                    " (" + channelDevices[ch].patchName + ")" => devDesc;
            }
            <<< "  MIDI ch", (ch + 1),
                "| notes:", midi.channelNoteCounts[ch],
                "| prog:", midi.channelPrograms[ch],
                "| pitch:", midi.channelMinPitch[ch], "..", midi.channelMaxPitch[ch],
                "| name:", midi.channelNames[ch],
                "| ->", devDesc >>>;
        }
    }

    // ── Section & Fragment Building ──────────────────────────────────────────

    fun MidiImporter clearSections()
    {
        MidiSectionSpec @ emptySecs[0];
        emptySecs @=> sections;
        return this;
    }

    fun MidiImporter addSection(string name, int startBar1Based, int endBar1Based)
    {
        if (midi == null) return this;
        if (startBar1Based < 1) 1 => startBar1Based;
        if (endBar1Based < startBar1Based) startBar1Based => endBar1Based;
        midi.ticksPerBar() => int tpb;
        (startBar1Based - 1) * tpb => int st;
        endBar1Based * tpb => int et;
        sections << new MidiSectionSpec(name, st, et);
        return this;
    }

    fun MidiImporter addSectionTicks(string name, int startTick, int endTick)
    {
        if (startTick < 0) 0 => startTick;
        if (endTick <= startTick) return this;
        sections << new MidiSectionSpec(name, startTick, endTick);
        return this;
    }

    fun int hasFragmentName(Fragment @ list[], string candidate)
    {
        for (0 => int i; i < list.cap(); i++) {
            if (list[i] != null && list[i].name == candidate) {
                return 1;
            }
        }
        return 0;
    }

    fun string makeUniqueName(Fragment @ list[], string baseName)
    {
        (baseName != "" ? baseName : "Section") => string clean;
        if (!hasFragmentName(list, clean)) {
            return clean;
        }
        2 => int suffix;
        while (true) {
            clean + " (" + Std.itoa(suffix) + ")" => string candidate;
            if (!hasFragmentName(list, candidate)) {
                return candidate;
            }
            suffix++;
        }
        return clean;
    }

    fun void populateDefaultSections()
    {
        if (midi == null || !midi.loaded) return;
        midi.ticksPerBar() => int tpb;
        (midi.totalTicks > 0 ? midi.totalTicks : tpb) => int endAll;

        if (midi.markers.cap() >= 2) {
            0 => int firstMarkerTick;
            midi.markers[0].tick => firstMarkerTick;
            if (firstMarkerTick > 0) {
                sections << new MidiSectionSpec("Intro", 0, firstMarkerTick);
            }
            for (0 => int i; i < midi.markers.cap(); i++) {
                midi.markers[i].tick => int st;
                (i + 1 < midi.markers.cap() ? midi.markers[i + 1].tick : endAll) => int et;
                if (et <= st) continue;
                (midi.markers[i].name != "" ? midi.markers[i].name : ("Section " + Std.itoa(i + 1))) => string mName;
                sections << new MidiSectionSpec(mName, st, et);
            }
            if (sections.cap() > 0) return;
        }

        midi.totalBars() => int nBars;
        if (nBars < 1) 1 => nBars;
        if (nBars > defaultBarsPerFragment && defaultBarsPerFragment > 0) {
            1 => int b;
            while (b <= nBars) {
                b + defaultBarsPerFragment - 1 => int bEnd;
                if (bEnd > nBars) nBars => bEnd;
                "Bars " + Std.itoa(b) + "-" + Std.itoa(bEnd) => string label;
                addSection(label, b, bEnd);
                bEnd + 1 => b;
            }
        } else {
            addSection("Main", 1, nBars);
        }
    }

    fun Fragment build()
    {
        if (midi == null || !midi.loaded) {
            <<< "MidiImporter.build(): MIDI file not loaded:", (midi != null ? midi.error : "null") >>>;
            return null;
        }

        ensureDevices();

        if (sections.cap() == 0) {
            populateDefaultSections();
        }

        Fragment @ frags[0];
        midi.ticksPerBar() => int barTicks;
        if (barTicks < 1) {
            midi.ticksPerQuarter * 4 => barTicks;
            if (barTicks < 1) 1920 => barTicks;
        }

        for (0 => int s; s < sections.cap(); s++) {
            sections[s] @=> MidiSectionSpec @ sec;
            if (sec == null) continue;
            sec.endTick - sec.startTick => int spanTicks;
            if (spanTicks <= 0) continue;

            (spanTicks + barTicks - 1) / barTicks => int secMeasures;
            if (secMeasures < 1) 1 => secMeasures;

            Part @ fragParts[0];
            for (0 => int i; i < midi.usedChannels.cap(); i++) {
                midi.usedChannels[i] => int ch;
                midi.getNotesForChannelInRange(ch, sec.startTick, sec.endTick) @=> MidiNoteEvent @ evs[];
                if (evs.cap() == 0) continue;
                MidiPart mp(channelDevices[ch], evs, midi.ticksPerQuarter, sec.startTick, sec.endTick, ch);
                midi.getPitchBendsForChannelInRange(ch, sec.startTick, sec.endTick) @=> MidiPitchBendEvent @ pbs[];
                midi.getPitchBendAtTick(ch, sec.startTick) => int initPb;
                if (pbs.cap() > 0 || initPb != 8192) {
                    mp.setPitchBendEvents(pbs, initPb);
                }
                mp.setGate(channelGate[ch]);
                mp.setTranspose(channelTranspose[ch]);
                mp.setVelocityScale(channelVelScale[ch]);
                if (channelVelOverride[ch] > 0) {
                    mp.setVelocity(channelVelOverride[ch]);
                }
                secMeasures => mp.numberOfMeasures;
                fragParts << mp;
            }

            if (fragParts.cap() == 0) {
                new RestPart(secMeasures) @=> RestPart @ rp;
                rp.setDurationBeats(spanTicks * 1.0 / midi.ticksPerQuarter);
                fragParts << rp;
            }

            makeUniqueName(frags, sec.name) => string uniqueName;
            new Fragment(uniqueName, 1, fragParts) @=> Fragment @ frag;
            if (applyMidiTempoMap && midi.hasTempoChanges()) {
                new TempoMap() @=> TempoMap @ tm;
                tm.atBeat(0.0, midi.getBpmAtTick(sec.startTick));
                midi.getTemposInRange(sec.startTick, sec.endTick) @=> MidiTempoEvent @ secTempos[];
                for (0 => int ti; ti < secTempos.cap(); ti++) {
                    secTempos[ti] @=> MidiTempoEvent @ tev;
                    if (tev != null && tev.tick > sec.startTick) {
                        (tev.tick - sec.startTick) * 1.0 / midi.ticksPerQuarter => float localBeat;
                        tm.atBeat(localBeat, tev.bpm);
                    }
                }
                frag.setTempoMap(tm);
            }
            frags << frag;
        }

        for (0 => int i; i + 1 < frags.cap(); i++) {
            frags[i].linkTo(frags[i + 1]);
        }
        if (loopEnd && frags.cap() > 1) {
            frags[frags.cap() - 1].linkTo(frags[0]);
        }

        frags @=> builtFragments;
        if (builtFragments.cap() == 0) return null;
        return builtFragments[0];
    }

    fun Fragment buildByBars(int barsPerFragment)
    {
        if (barsPerFragment > 0) {
            barsPerFragment => defaultBarsPerFragment;
        }
        clearSections();
        midi.totalBars() => int nBars;
        if (nBars < 1) 1 => nBars;
        1 => int b;
        while (b <= nBars) {
            b + defaultBarsPerFragment - 1 => int bEnd;
            if (bEnd > nBars) nBars => bEnd;
            addSection("Bars " + Std.itoa(b) + "-" + Std.itoa(bEnd), b, bEnd);
            bEnd + 1 => b;
        }
        return build();
    }

    fun Fragment buildSingle(string name)
    {
        clearSections();
        midi.totalBars() => int nBars;
        if (nBars < 1) 1 => nBars;
        addSection(name, 1, nBars);
        return build();
    }

    fun Fragment[] fragments()
    {
        return builtFragments;
    }

    fun Fragment startFragment()
    {
        if (builtFragments == null || builtFragments.cap() == 0) return null;
        return builtFragments[0];
    }
}
