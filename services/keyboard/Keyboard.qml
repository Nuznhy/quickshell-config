pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config

Singleton {
    id: root
    property string layoutName: "--"
    property string kbName: ""
    property int eventRevision: 0

    function handleLayoutEvent(data) {
        const separator = data.indexOf(",");
        if (separator < 1)
            return;
        const keyboard = data.substring(0, separator);
        const layout = data.substring(separator + 1);
        if (!layout || (Settings.keyboardName && keyboard !== Settings.keyboardName))
            return;
        // The event names the keymap, not the layout code, so read the code from a snapshot.
        eventRevision++;
        kbName = keyboard;
        refresh();
    }

    function applyDevices(devices) {
        const keyboards = devices.keyboards || [];
        const preferred = Settings.keyboardName || kbName;
        let keyboard = keyboards.find(kb => kb.name === preferred);
        if (!keyboard && !Settings.keyboardName) {
            keyboard = keyboards.find(kb => kb.main) || keyboards[0];
        }
        if (!keyboard) {
            kbName = "";
            layoutName = "--";
            return;
        }
        kbName = keyboard.name;
        const code = (keyboard.layout || "").split(",")[keyboard.active_layout_index];
        // Older Hyprland omits layout fields; use the keymap name instead.
        layoutName = (code || "").trim() || (keyboard.active_keymap || "--").substring(0, 2).toLowerCase();
    }

    function refresh() {
        if (fetchProc.running)
            return;
        fetchProc.revision = eventRevision;
        fetchProc.running = true;
    }

    function nextLayout() {
        if (kbName && !switchProc.running)
            switchProc.running = true;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout")
                root.handleLayoutEvent(event.data);
        }
    }

    Process {
        id: switchProc
        command: ["hyprctl", "switchxkblayout", root.kbName, "next"]
        onExited: root.refresh()
    }

    Process {
        id: fetchProc
        property int revision: 0
        command: ["hyprctl", "devices", "-j"]
        Component.onCompleted: root.refresh()
        // An event during this fetch skipped its own refresh; fetch again for it.
        onExited: {
            if (revision !== root.eventRevision)
                root.refresh();
        }
        stdout: StdioCollector {
            onStreamFinished: {
                // A snapshot started before an event must not overwrite the newer layout.
                if (fetchProc.revision !== root.eventRevision)
                    return;
                try {
                    root.applyDevices(JSON.parse(text));
                } catch (error) {
                    console.warn("Could not read keyboard layouts:", error);
                }
            }
        }
    }

    Timer {
        interval: Settings.keyboardInterval
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
