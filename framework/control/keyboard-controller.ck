// KeyboardController & KeyboardRoute
// Purpose: Manages dynamic routing from hardware MIDI keyboard inputs to Cadenza devices.
// Imports: framework/core/constants.ck, framework/composition/fragment.ck, framework/devices/patch.ck
// Imported by: framework/song/song.ck, framework/cadenza.ck

@import "../core/constants.ck"
@import "../composition/fragment.ck"
@import "../devices/patch.ck"

public class KeyboardRoute
{
    string inputDeviceName;
    int targetDevIdx;      // 0-based index into SongState.devices, or -1 if unassigned
    Patch @ activePatch;
    int activeChannel;
    int heldNotes[128];
    int sustainHeld;
    int running;
    int openSucceeded;
    MidiIn min;
    Shred @ listenerShred;

    fun KeyboardRoute(string name)
    {
        name => inputDeviceName;
        -1 => targetDevIdx;
        null @=> activePatch;
        0 => activeChannel;
        0 => sustainHeld;
        0 => running;
        0 => openSucceeded;
    }
}

public class KeyboardController
{
    SongState @ song;
    KeyboardRoute @ routes[0];
    int hardwareEnabled;

    fun KeyboardController(SongState @ s)
    {
        s @=> song;
        1 => hardwareEnabled;
    }

    fun KeyboardRoute findRouteByInput(string inputName)
    {
        if (inputName == "") return null;
        for (0 => int i; i < routes.cap(); i++) {
            if (routes[i] != null && routes[i].inputDeviceName == inputName) {
                return routes[i];
            }
        }
        return null;
    }

    fun KeyboardRoute findRouteByDevice(int devIdx0)
    {
        if (devIdx0 < 0) return null;
        for (0 => int i; i < routes.cap(); i++) {
            if (routes[i] != null && routes[i].targetDevIdx == devIdx0) {
                return routes[i];
            }
        }
        return null;
    }

    fun string getKeyboardForDevice(int devIdx0)
    {
        findRouteByDevice(devIdx0) @=> KeyboardRoute @ r;
        if (r != null) {
            return r.inputDeviceName;
        }
        return "";
    }

    fun int getDeviceForKeyboard(string inputName)
    {
        findRouteByInput(inputName) @=> KeyboardRoute @ r;
        if (r != null) {
            return r.targetDevIdx;
        }
        return -1;
    }

    fun void releaseHeldNotes(KeyboardRoute @ route)
    {
        if (route == null) return;
        if (route.activePatch != null) {
            for (0 => int n; n < 128; n++) {
                if (route.heldNotes[n] > 0) {
                    0 => route.heldNotes[n];
                    route.activePatch.sendLiveNoteOff(n);
                }
            }
            if (route.sustainHeld) {
                0 => route.sustainHeld;
                route.activePatch.sendLiveCC(CadenzaConstants.CC_SUSTAIN(), 0);
            }
        }
        for (0 => int n; n < 128; n++) {
            0 => route.heldNotes[n];
        }
        0 => route.sustainHeld;
    }

    fun void unassignRoute(KeyboardRoute @ route)
    {
        if (route == null) return;
        releaseHeldNotes(route);
        -1 => route.targetDevIdx;
        null @=> route.activePatch;
    }

    fun int openAndStartRoute(KeyboardRoute @ route)
    {
        route.min.open(route.inputDeviceName) => int status;
        if (!status) {
            <<< "KeyboardController: failed to open MIDI input:", route.inputDeviceName >>>;
            return 0;
        }
        1 => route.openSucceeded;
        1 => route.running;
        spork ~ listenLoop(route) @=> route.listenerShred;
        return 1;
    }

    fun int setDeviceKeyboard(int devIdx0, string inputName)
    {
        if (song == null || devIdx0 < 0 || devIdx0 >= song.devices.cap() || song.devices[devIdx0] == null) {
            return 0;
        }

        if (inputName == "") {
            findRouteByDevice(devIdx0) @=> KeyboardRoute @ existing;
            if (existing != null) {
                unassignRoute(existing);
            }
            return 1;
        }

        findRouteByDevice(devIdx0) @=> KeyboardRoute @ existingForDev;
        if (existingForDev != null && existingForDev.inputDeviceName != inputName) {
            unassignRoute(existingForDev);
        }

        findRouteByInput(inputName) @=> KeyboardRoute @ route;
        if (route != null && route.targetDevIdx == devIdx0) {
            song.devices[devIdx0] @=> route.activePatch;
            song.devices[devIdx0].midiChannel => route.activeChannel;
            return 1;
        }

        if (route != null) {
            if (route.targetDevIdx >= 0) {
                releaseHeldNotes(route);
            }
            devIdx0 => route.targetDevIdx;
            song.devices[devIdx0] @=> route.activePatch;
            song.devices[devIdx0].midiChannel => route.activeChannel;
            if (hardwareEnabled && !route.openSucceeded) {
                if (!openAndStartRoute(route)) {
                    unassignRoute(route);
                    return 0;
                }
            }
            return 1;
        }

        new KeyboardRoute(inputName) @=> route;
        devIdx0 => route.targetDevIdx;
        song.devices[devIdx0] @=> route.activePatch;
        song.devices[devIdx0].midiChannel => route.activeChannel;
        if (hardwareEnabled) {
            if (!openAndStartRoute(route)) {
                -1 => route.targetDevIdx;
                null @=> route.activePatch;
                return 0;
            }
        }
        routes << route;
        return 1;
    }

    fun void listenLoop(KeyboardRoute @ route)
    {
        MidiMsg msg;
        while (route.running) {
            route.min => now;
            while (route.min.recv(msg)) {
                handleMidiMessage(route, msg.data1, msg.data2, msg.data3);
            }
        }
    }

    fun int isPerformanceCC(int cc)
    {
        return (cc == 1 || cc == 2 || cc == 11 || cc == 64 || cc == 66 || cc == 67);
    }

    fun void handleMidiMessage(KeyboardRoute @ route, int d1, int d2, int d3)
    {
        if (route == null || song == null || route.targetDevIdx < 0 || route.targetDevIdx >= song.devices.cap()) {
            return;
        }
        song.devices[route.targetDevIdx] @=> Patch @ target;
        if (target == null) {
            return;
        }
        if (route.activePatch != target || route.activeChannel != target.midiChannel) {
            releaseHeldNotes(route);
            target @=> route.activePatch;
            target.midiChannel => route.activeChannel;
        }

        d1 & 0xF0 => int status;
        if (status == 0x90 && d3 > 0) {
            if (d2 >= 0 && d2 < 128) {
                1 => route.heldNotes[d2];
            }
            target.sendLiveNoteOn(d2, d3);
        } else if (status == 0x80 || (status == 0x90 && d3 == 0)) {
            if (d2 >= 0 && d2 < 128) {
                0 => route.heldNotes[d2];
            }
            target.sendLiveNoteOff(d2);
        } else if (status == 0xB0) {
            if (isPerformanceCC(d2)) {
                if (d2 == CadenzaConstants.CC_SUSTAIN()) {
                    (d3 >= 64) => route.sustainHeld;
                }
                target.sendLiveCC(d2, d3);
            }
        } else if (status == 0xE0) {
            target.sendLivePitchBend(d2, d3);
        } else if (status == 0xD0) {
            target.sendLiveChannelPressure(d2);
        } else if (status == 0xA0) {
            target.sendLivePolyPressure(d2, d3);
        }
    }

    fun void onBeforeDeviceChange(int devIdx0)
    {
        findRouteByDevice(devIdx0) @=> KeyboardRoute @ r;
        if (r != null) {
            releaseHeldNotes(r);
        }
    }

    fun void onAfterDeviceChange(int devIdx0)
    {
        findRouteByDevice(devIdx0) @=> KeyboardRoute @ r;
        if (r != null && song != null && devIdx0 >= 0 && devIdx0 < song.devices.cap() && song.devices[devIdx0] != null) {
            song.devices[devIdx0] @=> r.activePatch;
            song.devices[devIdx0].midiChannel => r.activeChannel;
        }
    }

    fun void shutdown()
    {
        for (0 => int i; i < routes.cap(); i++) {
            routes[i] @=> KeyboardRoute @ route;
            if (route == null) continue;
            releaseHeldNotes(route);
            0 => route.running;
            -1 => route.targetDevIdx;
            null @=> route.activePatch;
            if (route.listenerShred != null) {
                route.listenerShred.exit();
                null @=> route.listenerShred;
            }
        }
    }
}
