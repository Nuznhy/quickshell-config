import QtQuick
import Quickshell
import qs.services.power

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    property int successes: 0
    property bool missingPython: Quickshell.env("QS_POWER_PHASE") === "missing-python"
    function fail(message) {
        console.error("POWER_FAILED: " + message);
        Qt.quit();
    }
    Connections {
        target: PowerActions
        function onCompleted(action) {
            if (action !== "shutdown")
                root.fail("unexpected completion: " + action);
            root.successes++;
        }
    }
    Timer {
        interval: 25
        repeat: true
        running: true
        onTriggered: {
            root.ticks++;
            if (root.ticks > 240) {
                root.fail("timeout");
                return;
            }
            if (root.phase === 0) {
                if (PowerActions.request("invalid")) {
                    root.fail("invalid action accepted");
                    return;
                }
                if (!PowerActions.request("sleep") || !PowerActions.busy) {
                    root.fail("request did not become busy immediately");
                    return;
                }
                if (PowerActions.request("shutdown")) {
                    root.fail("duplicate request accepted");
                    return;
                }
                PowerActions.clearError();
                root.phase = 1;
            } else if (root.phase === 1 && !PowerActions.busy) {
                if (PowerActions.failedAction !== "sleep" || !PowerActions.errorMessage || root.successes !== 0) {
                    root.fail("failure state missing");
                    return;
                }
                if (root.missingPython) {
                    console.log("POWER_OK: missing-python");
                    Qt.quit();
                    return;
                }
                if (!PowerActions.errorMessage.includes("Mock sleep blocked")) {
                    root.fail("helper error missing");
                    return;
                }
                PowerActions.clearError();
                if (PowerActions.errorMessage || PowerActions.failedAction) {
                    root.fail("dismiss failed");
                    return;
                }
                PowerActions.request("shutdown");
                if (PowerActions.errorMessage || PowerActions.failedAction) {
                    root.fail("stale error on retry");
                    return;
                }
                root.phase = 2;
            } else if (root.phase === 2 && !PowerActions.busy) {
                if (PowerActions.errorMessage || root.successes !== 1) {
                    root.fail("completion state");
                    return;
                }
                console.log("POWER_OK: actions");
                Qt.quit();
            }
        }
    }
}
