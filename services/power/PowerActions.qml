pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string currentAction: ""
    property string failedAction: ""
    property string errorMessage: ""
    readonly property bool busy: currentAction !== ""
    signal completed(string action)

    function clearError() {
        if (busy)
            return;
        failedAction = "";
        errorMessage = "";
    }
    function request(action) {
        if (busy || !["lock", "sleep", "reboot", "shutdown"].includes(action))
            return false;
        clearError();
        currentAction = action;
        worker.command = ["python3", Quickshell.shellPath("scripts/power/power-action.py"), action];
        startGuard.restart();
        worker.running = true;
        return true;
    }
    function finish(success, message) {
        if (!busy)
            return;
        startGuard.stop();
        const action = currentAction;
        if (!success) {
            failedAction = action;
            errorMessage = message || "The power action could not be completed. Try again.";
        }
        currentAction = "";
        if (success)
            completed(action);
    }

    // A failed process start may not emit exited. Do not leave the UI busy.
    Timer {
        id: startGuard
        interval: 1500
        onTriggered: {
            if (root.busy && !worker.running)
                root.finish(false, "Could not start the power helper. Check that Python 3 is installed and try again.");
        }
    }
    Process {
        id: worker
        stdout: StdioCollector {}
        stderr: StdioCollector {
            id: errors
        }
        onStarted: startGuard.stop()
        onExited: (code, status) => root.finish(code === 0 && status === 0, errors.text.trim())
    }
}
