// GuiLink
// Purpose: Single shared OSC sender to the GUI bridge (localhost:9450).
// Imports: framework/core/constants.ck
// Imported by: framework/devices/patch.ck, framework/composition/fragment.ck, framework/control/state-broadcaster.ck

@import "constants.ck"

public class GuiLink
{
    static OscOut @ xmit;
    static int disabled;

    fun static void setEnabled(int on)
    {
        if (on) {
            0 => GuiLink.disabled;
        } else {
            1 => GuiLink.disabled;
        }
    }

    fun static void init()
    {
        if (GuiLink.xmit == null) {
            new OscOut @=> GuiLink.xmit;
            GuiLink.xmit.dest("localhost", CadenzaConstants.OSC_GUI_PORT());
        }
    }

    fun static void sendNoteOn(int devIndex, int note, int velocity)
    {
        if (GuiLink.disabled || devIndex <= 0) return;
        init();
        GuiLink.xmit.start("/cadenza/noteOn");
        devIndex => GuiLink.xmit.add;
        note => GuiLink.xmit.add;
        velocity => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendNoteOff(int devIndex, int note)
    {
        if (GuiLink.disabled || devIndex <= 0) return;
        init();
        GuiLink.xmit.start("/cadenza/noteOff");
        devIndex => GuiLink.xmit.add;
        note => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendAllNotesOff(int devIndex)
    {
        if (GuiLink.disabled || devIndex <= 0) return;
        init();
        GuiLink.xmit.start("/cadenza/allNotesOff");
        devIndex => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendTransition(string fromName, string toName)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/transition");
        fromName => GuiLink.xmit.add;
        toName => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendState(string json)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/state");
        json => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendGraphNode(int index, int total, string json)
    {
        if (GuiLink.disabled) return;
        init();
        GuiLink.xmit.start("/cadenza/graphNode");
        index => GuiLink.xmit.add;
        total => GuiLink.xmit.add;
        json => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }

    fun static void sendActivateSynth(string synthUiName)
    {
        if (GuiLink.disabled || synthUiName == "") return;
        init();
        GuiLink.xmit.start("/cadenza/activateSynth");
        synthUiName => GuiLink.xmit.add;
        GuiLink.xmit.send();
    }
}
