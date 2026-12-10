import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// Shared worker, polling, and error handling for the display helpers.
Singleton {
    id: root
    // Script under scripts/display/ that reports and changes the state.
    property string helperName: ""
    signal stateReceived(var state)
    property bool available: false
    property string reason: ""
    property string statusError: ""
    property string actionError: ""
    readonly property string errorMessage: statusError || actionError
    property double lastSuccess: 0
    property bool refreshQueued: false
    property int pollInterval: statusError ? 5000 : 60000
    property bool requestPending: false
    readonly property bool working: requestPending || worker.running
    readonly property bool acting: working && worker.action !== "status"
    property bool busy: working
    property bool changing: acting
    readonly property string helper: Quickshell.shellPath("scripts/display/" + helperName)

    function run(action) {
        if (requestPending || worker.running) {
            if (action === "status")
                refreshQueued = true;
            return;
        }
        requestPending = true;
        worker.received = false;
        worker.succeeded = false;
        worker.timedOut = false;
        worker.action = action;
        worker.command = ["python3", helper, action];
        worker.running = true;
    }
    function refresh() {
        refreshTimer.stop();
        run("status");
    }
    function act(action) {
        if (!available || busy)
            return;
        actionError = "";
        run(action);
    }
    Component.onCompleted: run("status")
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "configreloaded"].includes(event.name))
                refreshTimer.restart();
        }
    }
    Timer {
        id: refreshTimer
        interval: 500
        onTriggered: root.refresh()
    }
    Timer {
        interval: root.pollInterval
        repeat: true
        running: true
        onTriggered: root.refresh()
    }
    Timer {
        interval: worker.action === "status" ? 30000 : 90000
        running: worker.running
        onTriggered: {
            worker.timedOut = true;
            worker.signal(9);
        }
    }
    Process {
        id: worker
        property bool received: false
        property bool succeeded: false
        property bool timedOut: false
        property string action: "status"
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const state = JSON.parse(text);
                    if (!state || typeof state.available !== "boolean")
                        throw new Error("Invalid display status");
                    worker.received = true;
                    worker.succeeded = !state.error;
                    root.available = !!state.available;
                    root.reason = state.reason || "";
                    root.stateReceived(state);
                    root.statusError = worker.action === "status" ? state.error || "" : "";
                    if (worker.action !== "status")
                        root.actionError = state.error || "";
                } catch (error) {
                    root.available = false;
                    root.statusError = "Could not read display mode.";
                }
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            root.requestPending = false;
            if (code !== 0 || !received) {
                root.available = false;
                root.statusError = timedOut ? "Display mode helper timed out. Refresh to try again." : "Display mode helper failed.";
            } else if (succeeded) {
                root.lastSuccess = Date.now();
            }
            if (root.refreshQueued) {
                root.refreshQueued = false;
                Qt.callLater(root.refresh);
            }
        }
    }
}
