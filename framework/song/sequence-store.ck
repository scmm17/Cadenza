// SequenceStore
// Purpose: Loads song sequence YAML files and .default metadata from music/<song>.sequences/.
// Imports: framework/core/yaml.ck, framework/composition/fragment.ck
// Imported by: framework/song/song.ck

@import "../core/yaml.ck"
@import "../composition/fragment.ck"

public class SequenceStore
{
    SongState @ song;

    fun SequenceStore(SongState @ s)
    {
        s @=> song;
    }

    fun string getSequencesDir()
    {
        return "music/" + song.name + ".sequences";
    }

    fun string getSequenceFile(string seqName)
    {
        return getSequencesDir() + "/" + seqName + ".yaml";
    }

    fun void readDefaultSequenceMeta()
    {
        getSequencesDir() + "/.default" => string defaultMetaFile;
        FileIO df;
        df.open(defaultMetaFile, FileIO.READ);
        if (df.good()) {
            "" => string found;
            while (df.more()) {
                YamlNode.trimLeft(YamlNode.trimRight(df.readLine())) => string line;
                if (line != "") {
                    line => found;
                    break;
                }
            }
            df.close();
            if (found != "") {
                found => song.defaultSequence;
                return;
            }
        } else {
            df.close();
        }
        "Random" => song.defaultSequence;
    }

    fun int loadSequenceFromFile(string seqName, string outFrags[])
    {
        return loadSequenceFromPath(getSequenceFile(seqName), outFrags);
    }

    fun int loadSequenceFromPath(string seqFile, string outFrags[])
    {
        FileIO f;
        f.open(seqFile, FileIO.READ);
        if (!f.good()) {
            f.close();
            return 0;
        }
        f.close();

        YamlNode.ParseFile(seqFile) @=> YamlNode @ root;
        if (root == null || root.GetType() != YamlNode.TYPE_MAP()) {
            return 0;
        }
        if (root.findChild("fragments") >= 0) {
            root.GetValue("fragments") @=> YamlNode @ fragsNode;
            if (fragsNode != null && fragsNode.GetType() == YamlNode.TYPE_ARRAY()) {
                fragsNode.GetArray() @=> YamlNode items[];
                if (items != null) {
                    for (0 => int i; i < items.cap(); i++) {
                        if (items[i] != null && items[i].GetType() == YamlNode.TYPE_STRING()) {
                            items[i].GetString() => string fragName;
                            if (fragName != "") {
                                outFrags << fragName;
                            }
                        }
                    }
                }
            }
        }
        return 1;
    }

    fun void loadDefaultSequence()
    {
        readDefaultSequenceMeta();
        song.defaultSequence => song.currentSequence;
        if (song.currentSequence != "" && song.currentSequence != "Random") {
            loadSequence(song.currentSequence);
        } else {
            "Random" => song.currentSequence;
            string empty[0];
            empty @=> song.sequenceFragments;
            0 => song.sequenceIndex;
        }
    }

    fun void loadSequence(string seqName)
    {
        readDefaultSequenceMeta();
        if (seqName == "" || seqName == "Random") {
            "Random" => song.currentSequence;
            string empty[0];
            empty @=> song.sequenceFragments;
            0 => song.sequenceIndex;
            return;
        }

        string frags[0];
        if (loadSequenceFromFile(seqName, frags)) {
            seqName => song.currentSequence;
            frags @=> song.sequenceFragments;
            0 => song.sequenceIndex;
        } else {
            <<< "Sequence file not found:", getSequenceFile(seqName) >>>;
            "Random" => song.currentSequence;
            string emptyFallback[0];
            emptyFallback @=> song.sequenceFragments;
            0 => song.sequenceIndex;
        }
    }

    fun void setSequenceMetadata(string curName, string defName)
    {
        if (curName != "") { curName => song.currentSequence; }
        if (defName != "") { defName => song.defaultSequence; }
    }
}
