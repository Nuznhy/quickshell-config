pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root
    property bool busy: false
    property bool pending: false
    property var fonts: []
    property string errorMessage: ""
    property var request: ({})
    readonly property var preferences: ({
            system: {
                family: Theme.systemFontFamily,
                size: Theme.systemFontSize
            },
            monospace: {
                family: Theme.monospaceFontFamily,
                size: Theme.monospaceFontSize
            }
        })
    onPreferencesChanged: schedule()

    function schedule() {
        if (!Theme.ready)
            return;
        pending = true;
        debounce.restart();
    }
    function pump() {
        if (!pending || busy || !Theme.ready || debounce.running)
            return;
        pending = false;
        request = preferences;
        errorMessage = "";
        busy = true;
        worker.running = true;
    }
    Component.onCompleted: schedule()
    Connections {
        target: Theme
        function onReadyChanged() {
            if (Theme.ready)
                root.schedule();
        }
    }
    Timer {
        id: debounce
        interval: 350
        onTriggered: root.pump()
    }
    Process {
        id: worker
        command: ["python3", Quickshell.shellPath("scripts/appearance/system_fonts.py"), "--state", Quickshell.statePath("app-themes")]
        stdinEnabled: true
        onStarted: {
            write(JSON.stringify(root.request));
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const response = JSON.parse(text);
                    root.fonts = response.fonts || [];
                    root.errorMessage = response.error || root.fonts.filter(font => font.state === "error").map(font => (font.id === "system" ? "Desktop: " : "Monospace: ") + font.message).join("\n");
                } catch (error) {
                    root.errorMessage = "Could not read system font status.";
                }
            }
        }
        stderr: StdioCollector {
            id: errors
        }
        onExited: code => {
            stdinEnabled = true;
            root.busy = false;
            if (code !== 0 && !root.errorMessage)
                root.errorMessage = errors.text.trim() || "Could not apply system fonts.";
            Qt.callLater(root.pump);
        }
    }
}
