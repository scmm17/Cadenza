// MidiFile
// Purpose: Pure-ChucK Standard MIDI File (SMF Format 0, 1, 2) binary parser and metadata inspector.
// Imports: none (standard ChucK FileIO only)
// Imported by: framework/composition/midi-part.ck, framework/composition/midi-importer.ck, framework/cadenza.ck

public class MidiNoteEvent
{
    int startTick;
    int durTicks;
    int channel;
    int track;
    int midi;
    int velocity;

    fun MidiNoteEvent(int st, int dt, int ch, int trk, int m, int v)
    {
        st => startTick;
        dt => durTicks;
        ch => channel;
        trk => track;
        m => midi;
        v => velocity;
    }
}

public class MidiPitchBendEvent
{
    int tick;
    int channel;
    int track;
    int value; // 14-bit 0..16383 (center = 8192)

    fun MidiPitchBendEvent(int t, int ch, int trk, int v)
    {
        t => tick;
        ch => channel;
        trk => track;
        v => value;
    }
}

public class MidiTempoEvent
{
    int tick;
    int usecPerQuarter;
    float bpm;

    fun MidiTempoEvent(int t, int us)
    {
        t => tick;
        us => usecPerQuarter;
        if (us > 0) {
            60000000.0 / us => bpm;
        } else {
            120.0 => bpm;
        }
    }
}

public class MidiTimeSigEvent
{
    int tick;
    int numerator;
    int denominator;

    fun MidiTimeSigEvent(int t, int num, int den)
    {
        t => tick;
        num => numerator;
        den => denominator;
    }
}

public class MidiMarkerEvent
{
    int tick;
    string name;

    fun MidiMarkerEvent(int t, string n)
    {
        t => tick;
        n => name;
    }
}

public class MidiFile
{
    string filePath;
    int loaded;
    string error;

    int format;
    int numTracks;
    int ticksPerQuarter;
    int totalTicks;

    float initialBpm;
    int timeSigNum;
    int timeSigDen;

    int keySigSf;
    int keySigMinor;
    int hasKeySig;
    int rootNote;

    MidiNoteEvent @ notes[];
    MidiPitchBendEvent @ pitchBends[];
    MidiTempoEvent @ tempos[];
    MidiTimeSigEvent @ timeSigs[];
    MidiMarkerEvent @ markers[];

    int usedChannels[];
    int channelNoteCounts[16];
    int channelPrograms[16];
    int channelMinPitch[16];
    int channelMaxPitch[16];
    float channelAvgPitch[16];
    string channelNames[16];

    fun MidiFile()
    {
        "" => filePath;
        0 => loaded;
        "" => error;

        0 => format;
        0 => numTracks;
        480 => ticksPerQuarter;
        0 => totalTicks;

        120.0 => initialBpm;
        4 => timeSigNum;
        4 => timeSigDen;

        0 => keySigSf;
        0 => keySigMinor;
        0 => hasKeySig;
        60 => rootNote;

        MidiNoteEvent @ emptyNotes[0];
        emptyNotes @=> notes;
        MidiPitchBendEvent @ emptyBends[0];
        emptyBends @=> pitchBends;
        MidiTempoEvent @ emptyTempos[0];
        emptyTempos @=> tempos;
        MidiTimeSigEvent @ emptyTimeSigs[0];
        emptyTimeSigs @=> timeSigs;
        MidiMarkerEvent @ emptyMarkers[0];
        emptyMarkers @=> markers;
        int emptyChans[0];
        emptyChans @=> usedChannels;

        for (0 => int ch; ch < 16; ch++) {
            0 => channelNoteCounts[ch];
            -1 => channelPrograms[ch];
            128 => channelMinPitch[ch];
            -1 => channelMaxPitch[ch];
            0.0 => channelAvgPitch[ch];
            "" => channelNames[ch];
        }
    }

    // ── Big-endian binary & text helpers ─────────────────────────────────────

    fun static int readU16(int data[], int offset)
    {
        return ((data[offset] & 0xFF) << 8) | (data[offset + 1] & 0xFF);
    }

    fun static int readU32(int data[], int offset)
    {
        return ((data[offset] & 0xFF) << 24)
             | ((data[offset + 1] & 0xFF) << 16)
             | ((data[offset + 2] & 0xFF) << 8)
             | (data[offset + 3] & 0xFF);
    }

    fun static int matchChunkId(int data[], int offset, int b0, int b1, int b2, int b3)
    {
        if (offset + 4 > data.cap()) return 0;
        return data[offset] == b0
            && data[offset + 1] == b1
            && data[offset + 2] == b2
            && data[offset + 3] == b3;
    }

    fun static string bytesToString(int data[], int offset, int len)
    {
        "" => string s;
        offset + len => int end;
        if (end > data.cap()) data.cap() => end;
        for (offset => int i; i < end; i++) {
            data[i] & 0xFF => int b;
            if (b > 0) {
                s.appendChar(b);
            }
        }
        return s;
    }

    fun static int keySigToRootMidi(int sf, int isMinor)
    {
        ((sf * 7) % 12 + 12) % 12 => int majPc;
        (isMinor != 0 ? (majPc + 9) % 12 : majPc) => int pc;
        return 60 + pc;
    }

    // Read a MIDI Variable-Length Quantity into out[0] = value, out[1] = nextOffset.
    fun static void readVlq(int data[], int pos, int end, int out[])
    {
        0 => int val;
        0 => int count;
        while (pos < end && count < 4) {
            data[pos] & 0xFF => int b;
            pos++;
            count++;
            (val << 7) | (b & 0x7F) => val;
            if ((b & 0x80) == 0) {
                break;
            }
        }
        val => out[0];
        pos => out[1];
    }

    // ── Sorting ──────────────────────────────────────────────────────────────

    fun static int noteLessOrEqual(MidiNoteEvent @ a, MidiNoteEvent @ b)
    {
        if (a.startTick != b.startTick) return a.startTick < b.startTick;
        if (a.channel != b.channel) return a.channel < b.channel;
        return a.midi <= b.midi;
    }

    // Iterative bottom-up merge sort (stable, O(n log n))
    fun static MidiNoteEvent[] sortNotes(MidiNoteEvent @ arr[])
    {
        arr.cap() => int n;
        if (n <= 1) return arr;

        MidiNoteEvent @ src[n];
        MidiNoteEvent @ dst[n];
        for (0 => int i; i < n; i++) {
            arr[i] @=> src[i];
        }

        1 => int width;
        while (width < n) {
            0 => int left;
            while (left < n) {
                left + width => int mid;
                if (mid > n) n => mid;
                left + width * 2 => int right;
                if (right > n) n => right;

                left => int i;
                mid => int j;
                left => int k;
                while (i < mid && j < right) {
                    if (noteLessOrEqual(src[i], src[j])) {
                        src[i] @=> dst[k];
                        i++;
                    } else {
                        src[j] @=> dst[k];
                        j++;
                    }
                    k++;
                }
                while (i < mid) {
                    src[i] @=> dst[k];
                    i++;
                    k++;
                }
                while (j < right) {
                    src[j] @=> dst[k];
                    j++;
                    k++;
                }
                right => left;
            }
            src @=> MidiNoteEvent @ tmp[];
            dst @=> src;
            tmp @=> dst;
            width * 2 => width;
        }
        return src;
    }

    fun static int pitchBendLessOrEqual(MidiPitchBendEvent @ a, MidiPitchBendEvent @ b)
    {
        if (a.tick != b.tick) return a.tick < b.tick;
        if (a.channel != b.channel) return a.channel < b.channel;
        return a.track <= b.track;
    }

    // Iterative bottom-up merge sort (stable, O(n log n))
    fun static MidiPitchBendEvent[] sortPitchBends(MidiPitchBendEvent @ arr[])
    {
        arr.cap() => int n;
        if (n <= 1) return arr;

        MidiPitchBendEvent @ src[n];
        MidiPitchBendEvent @ dst[n];
        for (0 => int i; i < n; i++) {
            arr[i] @=> src[i];
        }

        1 => int width;
        while (width < n) {
            0 => int left;
            while (left < n) {
                left + width => int mid;
                if (mid > n) n => mid;
                left + width * 2 => int right;
                if (right > n) n => right;

                left => int i;
                mid => int j;
                left => int k;
                while (i < mid && j < right) {
                    if (pitchBendLessOrEqual(src[i], src[j])) {
                        src[i] @=> dst[k];
                        i++;
                    } else {
                        src[j] @=> dst[k];
                        j++;
                    }
                    k++;
                }
                while (i < mid) {
                    src[i] @=> dst[k];
                    i++;
                    k++;
                }
                while (j < right) {
                    src[j] @=> dst[k];
                    j++;
                    k++;
                }
                right => left;
            }
            src @=> MidiPitchBendEvent @ tmp[];
            dst @=> src;
            tmp @=> dst;
            width * 2 => width;
        }
        return src;
    }

    fun static void sortMarkers(MidiMarkerEvent @ arr[])
    {
        if (arr == null || arr.cap() <= 1) return;
        for (1 => int i; i < arr.cap(); i++) {
            arr[i] @=> MidiMarkerEvent @ key;
            i - 1 => int j;
            while (j >= 0 && arr[j].tick > key.tick) {
                arr[j] @=> arr[j + 1];
                j--;
            }
            key @=> arr[j + 1];
        }
    }

    fun static void sortTempos(MidiTempoEvent @ arr[])
    {
        if (arr == null || arr.cap() <= 1) return;
        for (1 => int i; i < arr.cap(); i++) {
            arr[i] @=> MidiTempoEvent @ key;
            if (key == null) continue;
            i - 1 => int j;
            while (j >= 0 && arr[j] != null && arr[j].tick > key.tick) {
                arr[j] @=> arr[j + 1];
                j--;
            }
            key @=> arr[j + 1];
        }
    }

    // Sort stably by tick, keep only the last event at identical ticks,
    // and collapse consecutive duplicate BPM values.
    fun static MidiTempoEvent[] normalizeTempos(MidiTempoEvent @ arr[])
    {
        MidiTempoEvent @ out[0];
        if (arr == null || arr.cap() == 0) return out;
        sortTempos(arr);

        MidiTempoEvent @ dedup[0];
        for (0 => int i; i < arr.cap(); i++) {
            arr[i] @=> MidiTempoEvent @ ev;
            if (ev == null) continue;
            if (dedup.cap() > 0 && dedup[dedup.cap() - 1].tick == ev.tick) {
                ev @=> dedup[dedup.cap() - 1];
            } else {
                dedup << ev;
            }
        }

        for (0 => int i; i < dedup.cap(); i++) {
            dedup[i] @=> MidiTempoEvent @ ev;
            if (out.cap() > 0 && Math.fabs(ev.bpm - out[out.cap() - 1].bpm) < 0.01) {
                continue;
            }
            out << ev;
        }
        return out;
    }

    // ── File Loading & Parsing ───────────────────────────────────────────────

    fun static MidiFile load(string path)
    {
        MidiFile mf;
        if (path == null || path == "") {
            "Empty MIDI file path" => mf.error;
            return mf;
        }

        [path, "music/" + path, "../" + path, "../../" + path] @=> string candidates[];
        FileIO f;
        "" => string resolved;
        0 => int opened;
        for (0 => int i; i < candidates.cap(); i++) {
            f.open(candidates[i], FileIO.READ | FileIO.BINARY);
            if (f.good()) {
                candidates[i] => resolved;
                1 => opened;
                break;
            }
            f.close();
        }

        if (!opened) {
            "Could not open MIDI file: " + path => mf.error;
            return mf;
        }

        f.size() => int sz;
        if (sz <= 0) {
            f.close();
            "MIDI file is empty or unreadable: " + resolved => mf.error;
            return mf;
        }

        int data[sz];
        for (0 => int i; i < sz; i++) {
            f.readInt(FileIO.UINT8) => data[i];
        }
        f.close();

        parseBytes(data) @=> mf;
        resolved => mf.filePath;
        return mf;
    }

    fun static MidiFile parseBytes(int data[])
    {
        MidiFile mf;
        if (data == null || data.cap() < 14) {
            "SMF data too short (expected at least 14 bytes)" => mf.error;
            return mf;
        }

        // 'M' 'T' 'h' 'd' = 0x4D 0x54 0x68 0x64
        if (!matchChunkId(data, 0, 0x4D, 0x54, 0x68, 0x64)) {
            "Invalid SMF header (missing MThd chunk)" => mf.error;
            return mf;
        }

        readU32(data, 4) => int headerLen;
        if (headerLen < 6) {
            "Invalid SMF header length: " + Std.itoa(headerLen) => mf.error;
            return mf;
        }
        if (8 + headerLen > data.cap()) {
            "Truncated SMF header chunk" => mf.error;
            return mf;
        }

        readU16(data, 8) => int fmt;
        if (fmt < 0 || fmt > 2) {
            "Unsupported SMF format: " + Std.itoa(fmt) => mf.error;
            return mf;
        }
        fmt => mf.format;
        readU16(data, 10) => mf.numTracks;
        readU16(data, 12) => int division;

        if ((division & 0x8000) == 0) {
            if (division <= 0) {
                "Invalid TPQ division: " + Std.itoa(division) => mf.error;
                return mf;
            }
            division => mf.ticksPerQuarter;
        } else {
            // SMPTE time code: upper byte is negative fps in two's complement
            (division >> 8) & 0xFF => int fpsByte;
            256 - fpsByte => int fps;
            division & 0xFF => int tpf;
            Math.round(fps * tpf * 0.5) $ int => int effectiveTpq;
            if (effectiveTpq < 1) 1 => effectiveTpq;
            effectiveTpq => mf.ticksPerQuarter;
        }

        8 + headerLen => int pos;
        0 => int parsedTracks;
        int vlq[2];

        while (pos + 8 <= data.cap() && parsedTracks < mf.numTracks) {
            matchChunkId(data, pos, 0x4D, 0x54, 0x72, 0x6B) => int isMTrk;
            readU32(data, pos + 4) => int chunkLen;
            pos + 8 => int chunkStart;
            chunkStart + chunkLen => int chunkEnd;
            if (chunkEnd < chunkStart || chunkEnd > data.cap()) {
                data.cap() => chunkEnd;
            }

            if (!isMTrk) {
                chunkEnd => pos;
                continue;
            }

            parsedTracks => int trkIdx;
            0 => int absTick;
            0 => int runningStatus;
            "" => string trackName;
            "" => string instName;
            int trkChans[16];
            for (0 => int c; c < 16; c++) { 0 => trkChans[c]; }
            MidiNoteEvent @ openNotes[0];

            chunkStart => int p;
            while (p < chunkEnd) {
                readVlq(data, p, chunkEnd, vlq);
                vlq[0] => int delta;
                vlq[1] => p;
                delta +=> absTick;
                if (p >= chunkEnd) break;

                data[p] & 0xFF => int nextByte;
                0 => int status;
                if ((nextByte & 0x80) != 0) {
                    nextByte => status;
                    p++;
                    if (status < 0xF0) {
                        status => runningStatus;
                    } else if (status == 0xF0 || status == 0xF7) {
                        0 => runningStatus;
                    }
                    // Meta events (0xFF) leave runningStatus untouched to support
                    // both strict and legacy SMF encoders.
                } else {
                    if (runningStatus == 0) {
                        break;
                    }
                    runningStatus => status;
                }

                if (status == 0xFF) {
                    if (p >= chunkEnd) break;
                    data[p] & 0xFF => int metaType;
                    p++;
                    readVlq(data, p, chunkEnd, vlq);
                    vlq[0] => int metaLen;
                    vlq[1] => p;
                    p => int metaStart;
                    metaStart + metaLen => int metaEnd;
                    if (metaEnd < metaStart || metaEnd > chunkEnd) {
                        chunkEnd => metaEnd;
                    }
                    metaEnd => p;
                    metaEnd - metaStart => int availLen;

                    if (metaType == 0x03) {
                        bytesToString(data, metaStart, availLen).trim() => trackName;
                    } else if (metaType == 0x04) {
                        bytesToString(data, metaStart, availLen).trim() => instName;
                    } else if (metaType == 0x06) {
                        bytesToString(data, metaStart, availLen).trim() => string mkName;
                        mf.markers << new MidiMarkerEvent(absTick, mkName);
                    } else if (metaType == 0x2F) {
                        break;
                    } else if (metaType == 0x51 && availLen == 3) {
                        ((data[metaStart] & 0xFF) << 16)
                        | ((data[metaStart + 1] & 0xFF) << 8)
                        | (data[metaStart + 2] & 0xFF) => int usec;
                        mf.tempos << new MidiTempoEvent(absTick, usec);
                    } else if (metaType == 0x58 && availLen >= 2) {
                        data[metaStart] & 0xFF => int num;
                        data[metaStart + 1] & 0xFF => int denPow;
                        1 => int den;
                        for (0 => int d; d < denPow; d++) { den * 2 => den; }
                        mf.timeSigs << new MidiTimeSigEvent(absTick, num, den);
                    } else if (metaType == 0x59 && availLen == 2) {
                        data[metaStart] & 0xFF => int sfByte;
                        (sfByte >= 128 ? sfByte - 256 : sfByte) => int sf;
                        data[metaStart + 1] & 0xFF => int mi;
                        if (!mf.hasKeySig) {
                            1 => mf.hasKeySig;
                            sf => mf.keySigSf;
                            mi => mf.keySigMinor;
                            keySigToRootMidi(sf, mi) => mf.rootNote;
                        }
                    }
                } else if (status == 0xF0 || status == 0xF7) {
                    readVlq(data, p, chunkEnd, vlq);
                    vlq[0] => int sysLen;
                    vlq[1] => p;
                    sysLen +=> p;
                    if (p > chunkEnd) chunkEnd => p;
                } else {
                    status & 0xF0 => int cmd;
                    status & 0x0F => int ch;

                    if (cmd == 0xC0) {
                        if (p >= chunkEnd) break;
                        data[p] & 0xFF => int prog;
                        p++;
                        if (mf.channelPrograms[ch] < 0) {
                            prog => mf.channelPrograms[ch];
                        }
                        1 => trkChans[ch];
                    } else if (cmd == 0xD0) {
                        if (p >= chunkEnd) break;
                        p++;
                    } else if (cmd == 0xA0 || cmd == 0xB0) {
                        if (p + 2 > chunkEnd) break;
                        p + 2 => p;
                    } else if (cmd == 0xE0) {
                        if (p + 2 > chunkEnd) break;
                        data[p] & 0x7F => int lsb;
                        data[p + 1] & 0x7F => int msb;
                        p + 2 => p;
                        (msb << 7) | lsb => int val14;
                        mf.pitchBends << new MidiPitchBendEvent(absTick, ch, trkIdx, val14);
                    } else if (cmd == 0x90 || cmd == 0x80) {
                        if (p + 2 > chunkEnd) break;
                        data[p] & 0x7F => int noteNum;
                        data[p + 1] & 0x7F => int vel;
                        p + 2 => p;

                        if (cmd == 0x90 && vel > 0) {
                            new MidiNoteEvent(absTick, 1, ch, trkIdx, noteNum, vel) @=> MidiNoteEvent @ ev;
                            openNotes << ev;
                            1 => trkChans[ch];
                        } else {
                            // Note Off or Note On with velocity 0: FIFO pair with oldest open note
                            -1 => int matchIdx;
                            for (0 => int oi; oi < openNotes.cap(); oi++) {
                                openNotes[oi] @=> MidiNoteEvent @ cand;
                                if (cand != null && cand.channel == ch && cand.midi == noteNum) {
                                    oi => matchIdx;
                                    break;
                                }
                            }
                            if (matchIdx >= 0) {
                                openNotes[matchIdx] @=> MidiNoteEvent @ ev;
                                absTick - ev.startTick => int dt;
                                if (dt < 1) 1 => dt;
                                dt => ev.durTicks;
                                mf.notes << ev;
                                if (ev.startTick + ev.durTicks > mf.totalTicks) {
                                    ev.startTick + ev.durTicks => mf.totalTicks;
                                }
                                // Remove matched entry preserving FIFO order
                                openNotes.erase(matchIdx);
                            }
                        }
                    }
                }
            }

            // Close any unclosed open notes at End of Track
            for (0 => int oi; oi < openNotes.cap(); oi++) {
                openNotes[oi] @=> MidiNoteEvent @ ev;
                if (ev == null) continue;
                absTick - ev.startTick => int dt;
                if (dt < 1) 1 => dt;
                dt => ev.durTicks;
                mf.notes << ev;
                if (ev.startTick + ev.durTicks > mf.totalTicks) {
                    ev.startTick + ev.durTicks => mf.totalTicks;
                }
            }

            if (absTick > mf.totalTicks) {
                absTick => mf.totalTicks;
            }

            (trackName != "" ? trackName : instName) => string label;
            if (label != "") {
                for (0 => int c; c < 16; c++) {
                    if (trkChans[c] && mf.channelNames[c] == "") {
                        label => mf.channelNames[c];
                    }
                }
            }

            chunkEnd => pos;
            parsedTracks++;
        }

        // Sort notes chronologically by (startTick, channel, midi)
        sortNotes(mf.notes) @=> mf.notes;
        sortPitchBends(mf.pitchBends) @=> mf.pitchBends;

        // Per-channel stats & ascending usedChannels list
        float pitchSums[16];
        for (0 => int c; c < 16; c++) { 0.0 => pitchSums[c]; }
        for (0 => int i; i < mf.notes.cap(); i++) {
            mf.notes[i] @=> MidiNoteEvent @ ev;
            if (ev == null) continue;
            ev.channel => int ch;
            mf.channelNoteCounts[ch]++;
            if (ev.midi < mf.channelMinPitch[ch]) ev.midi => mf.channelMinPitch[ch];
            if (ev.midi > mf.channelMaxPitch[ch]) ev.midi => mf.channelMaxPitch[ch];
            ev.midi +=> pitchSums[ch];
        }
        int used[0];
        for (0 => int ch; ch < 16; ch++) {
            if (mf.channelNoteCounts[ch] > 0) {
                pitchSums[ch] / mf.channelNoteCounts[ch] => mf.channelAvgPitch[ch];
                used << ch;
            }
        }
        used @=> mf.usedChannels;

        // Sort & deduplicate tempo events; earliest sets initialBpm
        normalizeTempos(mf.tempos) @=> mf.tempos;
        if (mf.tempos.cap() > 0) {
            mf.tempos[0].bpm => mf.initialBpm;
        }

        // Earliest time signature event sets timeSigNum / timeSigDen
        if (mf.timeSigs.cap() > 0) {
            mf.timeSigs[0] @=> MidiTimeSigEvent @ bestTs;
            for (1 => int i; i < mf.timeSigs.cap(); i++) {
                if (mf.timeSigs[i].tick < bestTs.tick) {
                    mf.timeSigs[i] @=> bestTs;
                }
            }
            bestTs.numerator => mf.timeSigNum;
            bestTs.denominator => mf.timeSigDen;
        }

        sortMarkers(mf.markers);
        1 => mf.loaded;
        return mf;
    }

    // ── Query helpers ────────────────────────────────────────────────────────

    fun int ticksPerBar()
    {
        if (timeSigDen <= 0) return ticksPerQuarter * 4;
        Math.round(ticksPerQuarter * 4.0 * timeSigNum / timeSigDen) $ int => int tpb;
        if (tpb < 1) 1 => tpb;
        return tpb;
    }

    fun int totalBars()
    {
        if (totalTicks <= 0) return 0;
        ticksPerBar() => int tpb;
        return (totalTicks + tpb - 1) / tpb;
    }

    fun string timeSignatureString()
    {
        return Std.itoa(timeSigNum) + ":" + Std.itoa(timeSigDen);
    }

    fun int numUsedChannels()
    {
        return usedChannels.cap();
    }

    fun int isChannelUsed(int ch)
    {
        if (ch < 0 || ch >= 16) return 0;
        return channelNoteCounts[ch] > 0;
    }

    fun MidiNoteEvent[] getNotesForChannel(int channel)
    {
        MidiNoteEvent @ out[0];
        for (0 => int i; i < notes.cap(); i++) {
            if (notes[i] != null && notes[i].channel == channel) {
                out << notes[i];
            }
        }
        return out;
    }

    fun int hasTempoChanges()
    {
        return tempos != null && tempos.cap() > 1;
    }

    fun float getBpmAtTick(int tick)
    {
        initialBpm => float cur;
        if (tempos == null || tempos.cap() == 0) {
            return cur;
        }
        for (0 => int i; i < tempos.cap(); i++) {
            tempos[i] @=> MidiTempoEvent @ ev;
            if (ev == null) continue;
            if (ev.tick <= tick) {
                ev.bpm => cur;
            } else {
                break;
            }
        }
        return cur;
    }

    fun MidiTempoEvent[] getTemposInRange(int startTick, int endTick)
    {
        MidiTempoEvent @ out[0];
        if (tempos == null || tempos.cap() == 0) return out;
        for (0 => int i; i < tempos.cap(); i++) {
            tempos[i] @=> MidiTempoEvent @ ev;
            if (ev == null) continue;
            if (ev.tick >= endTick) break;
            if (ev.tick >= startTick) {
                out << ev;
            }
        }
        return out;
    }

    fun MidiPitchBendEvent[] getPitchBendsForChannelInRange(int channel, int startTick, int endTick)
    {
        MidiPitchBendEvent @ out[0];
        if (pitchBends == null || pitchBends.cap() == 0) return out;
        for (0 => int i; i < pitchBends.cap(); i++) {
            pitchBends[i] @=> MidiPitchBendEvent @ ev;
            if (ev == null) continue;
            if (ev.tick >= endTick) break;
            if (ev.channel == channel && ev.tick >= startTick) {
                out << ev;
            }
        }
        return out;
    }

    fun int getPitchBendAtTick(int channel, int tick)
    {
        8192 => int cur;
        if (pitchBends == null || pitchBends.cap() == 0) return cur;
        for (0 => int i; i < pitchBends.cap(); i++) {
            pitchBends[i] @=> MidiPitchBendEvent @ ev;
            if (ev == null) continue;
            if (ev.tick > tick) break;
            if (ev.channel == channel) {
                ev.value => cur;
            }
        }
        return cur;
    }

    fun MidiNoteEvent[] getNotesForChannelInRange(int channel, int startTick, int endTick)
    {
        MidiNoteEvent @ out[0];
        for (0 => int i; i < notes.cap(); i++) {
            notes[i] @=> MidiNoteEvent @ ev;
            if (ev == null) continue;
            if (ev.startTick >= endTick) break;
            if (ev.channel == channel && ev.startTick >= startTick) {
                out << ev;
            }
        }
        return out;
    }
}
