pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property var dependencies: []
    property string errorMessage: ""
    property double lastSuccess: 0
    property bool requestPending: false
    readonly property bool busy: requestPending || worker.running

    function refresh() {
        if (busy)
            return;
        errorMessage = "";
        requestPending = true;
        worker.running = true;
    }

    Process {
        id: worker
        command: ["python3", Quickshell.shellPath("scripts/diagnostics/dependencies.py")]
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            try {
                const result = JSON.parse(stdout.text);
                if (code !== 0 || !Array.isArray(result.dependencies) || !result.dependencies.every(entry => typeof entry.name === "string" && typeof entry.feature === "string" && typeof entry.kind === "string" && typeof entry.available === "boolean"))
                    throw new Error("Invalid dependency report");
                root.dependencies = result.dependencies;
                root.lastSuccess = Date.now();
                root.errorMessage = "";
            } catch (error) {
                root.errorMessage = "Could not check dependencies. Try refreshing.";
            }
            root.requestPending = false;
        }
    }
    Timer {
        interval: 10000
        running: worker.running
        onTriggered: worker.signal(9)
    }
}
