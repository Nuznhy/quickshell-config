pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    property bool available: false
    property string mode: "unavailable"
    property bool pending: false
    property string reason: "Checking display layout…"
    property string statusError: ""
    property string actionError: ""
    readonly property string errorMessage: statusError || actionError
    property double lastSuccess: 0
    property bool refreshQueued: false
    readonly property int pollInterval: pending || mode === "transition" || statusError ? 5000 : 60000
    property bool requestPending: false
    readonly property bool busy: requestPending || worker.running || mode === "transition"
    readonly property bool changing: ((requestPending || worker.running) && worker.action !== "status") || mode === "transition"
    readonly property string helper: Quickshell.shellPath("scripts/display/desktop-tv.py")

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
    function toggle() {
        if (!available || busy)
            return;
        actionError = "";
        run(pending ? "confirm" : "toggle");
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
                    root.mode = state.mode || "unavailable";
                    root.pending = !!state.pending;
                    root.reason = state.reason || "";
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
