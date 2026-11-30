pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    property double lastSuccess: 0
    signal indicatorRequested(string kind, int value, bool muted, string label)
    property bool monitoring: false
    property var indicatorBaselines: ({})
    property var silentDevices: ({})
    property var indicatorWrites: ({})
    onMonitoringChanged: {
        if (monitoring) {
            refresh();
            backlightWatcher.running = true;
        } else {
            backlightWatcher.running = false;
        }
    }

    function observeLevel(data, settleLocal, announce = true) {
        const previous = indicatorBaselines[data.id];
        const valid = !data.error && data.supported !== false && Number.isFinite(data.value);
        const keyboardWrite = settleLocal && indicatorWrites[data.id];
        if (monitoring && valid && (keyboardWrite || (announce && previous !== undefined && !silentDevices[data.id] && previous !== Math.round(data.value)))) {
            const entry = displays.find(item => item.deviceId === data.id);
            indicatorRequested("brightness", Math.round(data.value), false, data.name || entry?.name || "Brightness");
        }
        if (valid) {
            indicatorBaselines[data.id] = Math.round(data.value);
            if (settleLocal) {
                delete silentDevices[data.id];
                delete indicatorWrites[data.id];
            }
        } else {
            delete indicatorBaselines[data.id];
        }
    }

    property var displays: []
    property string errorMessage: ""
    property string statusError: ""
    property int openPanels: 0
    property var pending: ({})
    property bool refreshAgain: false
    property bool discoveryPending: false
    readonly property bool loading: statusProc.running && statusProc.discovery
    readonly property bool changing: actionProc.running || Object.keys(pending).length > 0
    readonly property string helper: Quickshell.shellPath("scripts/brightness/brightness.py")
    onOpenPanelsChanged: {
        if (openPanels > 0)
            refresh();
    }

    Component {
        id: displayEntry
        QtObject {
            property string deviceId
            property string name
            property string connection
            property bool supported
            property real value
            property string error
        }
    }
    function applySnapshot(snapshot, backlightOnly = false) {
        const previous = displays;
        const next = snapshot.map(data => {
            const entry = previous.find(item => item.deviceId === data.id) || displayEntry.createObject(root);
            if (!backlightOnly || data.id.startsWith("backlight:"))
                observeLevel(data, !backlightOnly && !changing, backlightOnly);
            entry.deviceId = data.id;
            entry.name = data.name;
            entry.connection = data.connection;
            entry.supported = data.supported;
            entry.error = data.error || "";
            if (!backlightOnly || !silentDevices[data.id])
                entry.value = Object.prototype.hasOwnProperty.call(pending, data.id) ? pending[data.id] : data.value;
            return entry;
        });
        if (previous.length !== next.length || previous.some((entry, i) => entry !== next[i]))
            displays = next;
        previous.forEach(entry => {
            if (!next.includes(entry)) {
                delete indicatorBaselines[entry.deviceId];
                delete silentDevices[entry.deviceId];
                delete indicatorWrites[entry.deviceId];
                entry.destroy();
            }
        });
    }

    // Readback only updates values/errors; discovery owns device membership.
    function applyLevels(levels) {
        levels.forEach(data => {
            const entry = displays.find(item => item.deviceId === data.id);
            if (!entry)
                return;
            observeLevel(data, !changing);
            entry.error = data.error || "";
            if (Number.isFinite(data.value) && !Object.prototype.hasOwnProperty.call(pending, data.id))
                entry.value = data.value;
        });
    }
    function refresh(discover = true) {
        discoveryPending = discoveryPending || discover;
        if (statusProc.running || changing) {
            refreshAgain = true;
            return;
        }
        refreshAgain = false;
        statusProc.discovery = discoveryPending || !displays.length;
        discoveryPending = false;
        const devices = displays.filter(d => d.supported);
        statusProc.command = statusProc.discovery ? ["python3", helper] : ["python3", helper, "levels", JSON.stringify(devices.map(d => d.deviceId))];
        statusProc.newerBacklights = null;
        statusProc.running = true;
    }
    function adjustForMonitor(delta, monitorName) {
        if (!Number.isInteger(delta) || delta === 0 || Math.abs(delta) > 100)
            return false;
        const supported = displays.filter(display => display.supported);
        let display = supported.find(item => item.connection === monitorName);
        if (!display && /^(eDP|LVDS|DSI)-/.test(monitorName))
            display = supported.find(item => item.deviceId.startsWith("backlight:"));
        if (!display) {
            errorMessage = "No brightness control found for the focused monitor.";
            return false;
        }
        setBrightness(display.deviceId, display.value + delta, true);
        return true;
    }
    IpcHandler {
        target: "brightness"
        function adjust(delta: int): bool {
            return root.adjustForMonitor(delta, Hyprland.focusedMonitor?.name || "");
        }
        function status(): string {
            return JSON.stringify({
                changing: root.changing,
                loading: root.loading,
                error: root.errorMessage || root.statusError,
                displays: root.displays.map(d => ({
                            id: d.deviceId,
                            connection: d.connection,
                            value: d.value,
                            supported: d.supported
                        }))
            });
        }
    }
    function setBrightness(id, value, showIndicator = false) {
        if (!Number.isFinite(value) || !displays.some(display => display.deviceId === id && display.supported))
            return;
        silentDevices[id] = true;
        indicatorWrites[id] = showIndicator;
        value = Math.max(0, Math.min(100, Math.round(value)));
        const next = Object.assign({}, pending);
        next[id] = value;
        pending = next;
        // Keep every screen's slider at the requested level while writes settle.
        displays.find(display => display.deviceId === id).value = value;
        errorMessage = "";
        writeNext();
    }
    function writeNext() {
        if (actionProc.running || statusProc.running)
            return;
        const ids = Object.keys(pending);
        if (!ids.length) {
            refresh(false);
            return;
        }
        const id = ids[0];
        const next = Object.assign({}, pending);
        actionProc.deviceId = id;
        actionProc.failed = false;
        actionProc.command = ["python3", helper, "set", id, String(next[id])];
        delete next[id];
        pending = next;
        actionProc.running = true;
    }
    Process {
        id: statusProc
        property bool discovery: true
        property var newerBacklights: null
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    root.statusError = result.error || "";
                    if (!root.statusError)
                        root.lastSuccess = Date.now();
                    // Watcher updates during this request supersede its older
                    // backlight readings, including device additions/removals.
                    const backlights = statusProc.newerBacklights;
                    if (result.displays) {
                        const snapshot = backlights === null ? result.displays : result.displays.filter(d => !d.id.startsWith("backlight:")).concat(backlights);
                        root.applySnapshot(snapshot);
                    }
                    if (result.levels) {
                        const levels = backlights === null ? result.levels : result.levels.map(d => d.id.startsWith("backlight:") ? backlights.find(b => b.id === d.id) : d).filter(d => d);
                        root.applyLevels(levels);
                    }
                } catch (error) {
                    root.indicatorBaselines = ({});
                    root.statusError = "Could not read monitor brightness.";
                }
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0)
                root.statusError = root.statusError || "Brightness discovery failed.";
            if (Object.keys(root.pending).length)
                Qt.callLater(root.writeNext);
            else if (root.refreshAgain)
                Qt.callLater(() => root.refresh(false));
        }
    }
    Process {
        id: actionProc
        property string deviceId: ""
        property bool failed: false
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    if (result.error) {
                        actionProc.failed = true;
                        root.errorMessage = result.error;
                    }
                } catch (error) {
                    actionProc.failed = true;
                    root.errorMessage = "Could not change monitor brightness.";
                }
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            if ((code !== 0 || failed) && !Object.prototype.hasOwnProperty.call(root.pending, deviceId))
                delete root.indicatorWrites[deviceId];
            if (code !== 0 && !root.errorMessage)
                root.errorMessage = "Brightness adjustment failed. Check device permissions.";
            Qt.callLater(root.writeNext);
        }
    }
    Process {
        id: backlightWatcher
        command: ["python3", root.helper, "watch"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const state = JSON.parse(line);
                    if (state.error)
                        throw new Error(state.error);
                    statusProc.newerBacklights = state.backlights;
                    const external = root.displays.filter(d => d.deviceId.startsWith("ddc:")).map(d => ({
                                id: d.deviceId,
                                name: d.name,
                                connection: d.connection,
                                supported: d.supported,
                                value: d.value,
                                error: d.error
                            }));
                    root.applySnapshot(external.concat(state.backlights), true);
                } catch (error) {
                    // A broken watcher must re-establish its baseline on restart.
                    root.displays.filter(d => d.deviceId.startsWith("backlight:")).forEach(d => delete root.indicatorBaselines[d.deviceId]);
                }
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0 && root.monitoring) {
                root.displays.filter(d => d.deviceId.startsWith("backlight:")).forEach(d => delete root.indicatorBaselines[d.deviceId]);
                watcherRetry.restart();
            }
        }
    }
    Timer {
        id: watcherRetry
        interval: 5000
        onTriggered: {
            if (root.monitoring)
                backlightWatcher.running = true;
        }
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (root.monitoring && ["monitoradded", "monitoraddedv2", "monitorremoved", "configreloaded"].includes(event.name))
                discoveryTimer.restart();
        }
    }
    Timer {
        id: discoveryTimer
        interval: 1000
        onTriggered: {
            root.refresh();
            if (!backlightWatcher.running)
                backlightWatcher.running = true;
        }
    }
    Timer {
        interval: 15000
        repeat: true
        running: root.openPanels > 0
        onTriggered: root.refresh(false)
    }
}
