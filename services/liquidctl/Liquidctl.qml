pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root
    property double lastSuccess: 0
    property bool installed: false
    property bool ready: false
    property var devices: []
    property string selectedId: ""
    property var readings: []
    property string sensorKeys: "[]"
    property var temperatureHistory: []
    property string errorMessage: ""
    property string actionError: ""
    property string message: ""
    property bool refreshQueued: false
    property var pendingAction: null
    property string operation: ""
    property string requestedDeviceId: ""
    property bool foregroundRefresh: false
    property bool busy: false
    readonly property bool enabled: BarLayout.ready && BarLayout.isEnabled("liquidctl")
    readonly property bool changing: (busy && operation === "set") || pendingAction !== null
    readonly property bool refreshing: busy && foregroundRefresh
    readonly property var selectedDevice: devices.find(device => device.id === selectedId) || null
    readonly property var channels: selectedDevice?.channels || []
    readonly property bool canControl: installed && !changing && !errorMessage && readings.length > 0
    readonly property string helper: Quickshell.shellPath("scripts/liquidctl/cooler.py")
    signal applied(string deviceId, string channel, int duty)

    function reading(key) {
        return readings.find(entry => entry.key.toLowerCase() === key.toLowerCase());
    }
    function format(entry) {
        if (!entry)
            return "—";
        const value = typeof entry.value === "number" ? (entry.unit === "°C" ? entry.value.toFixed(1) : Math.round(entry.value)) : String(entry.value);
        return value + (entry.unit ? " " + entry.unit : "");
    }
    function recordTemperature(time) {
        const temperature = reading("Liquid temperature")?.value;
        const value = typeof temperature === "number" && Number.isFinite(temperature) ? temperature : null;
        temperatureHistory = temperatureHistory.filter(point => point.time >= time - 600000).concat([
            {
                time: time,
                value: value
            }
        ]).slice(-301);
    }
    function invalidate(message) {
        errorMessage = message;
        readings = [];
        staleTimer.stop();
        recordTemperature(Date.now());
    }
    function start(kind, args, foreground = false) {
        if (busy)
            return;
        busy = true;
        operation = kind;
        requestedDeviceId = selectedId;
        foregroundRefresh = foreground;
        worker.command = ["python3", helper, kind].concat(args);
        worker.running = true;
    }
    function probe() {
        if (!busy)
            start("probe", []);
    }
    function refresh() {
        if (busy) {
            refreshQueued = true;
            return;
        }
        refreshQueued = false;
        start("snapshot", [selectedId], true);
    }
    function poll() {
        // A slow read must not build up a queue of background refreshes.
        if (!busy && !changing)
            start(errorMessage || !selectedId || !devices.length ? "snapshot" : "status", [selectedId]);
    }
    function selectDevice(id) {
        if (changing || id === selectedId)
            return;
        selectedId = id;
        readings = [];
        sensorKeys = "[]";
        temperatureHistory = [];
        staleTimer.stop();
        errorMessage = "";
        actionError = "";
        message = "";
        refresh();
    }
    function setSpeed(id, channel, duty) {
        const capability = channels.find(entry => entry.id === channel);
        if (!canControl || id !== selectedId || !capability || !Number.isInteger(duty) || duty < capability.minimum || duty > capability.maximum)
            return false;
        actionError = "";
        message = "";
        if (busy)
            pendingAction = {
                id: id,
                channel: channel,
                duty: duty
            };
        else
            start("set", [id, channel, String(duty)]);
        return true;
    }
    function continueWork() {
        if (busy)
            return;
        if (pendingAction) {
            const action = pendingAction;
            pendingAction = null;
            if (setSpeed(action.id, action.channel, action.duty))
                return;
            actionError = "Speed was not applied because the selected device is unavailable. Refresh and retry.";
        }
        if (refreshQueued)
            refresh();
    }
    onEnabledChanged: {
        if (enabled)
            refresh();
    }
    Component.onCompleted: probe()
    Timer {
        interval: 5000
        running: root.enabled
        repeat: true
        onTriggered: root.poll()
    }
    Timer {
        id: staleTimer
        interval: 15000
        onTriggered: root.invalidate("Cooler readings are stale. Refresh to reconnect.")
    }
    Process {
        id: worker
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => {
            try {
                const result = JSON.parse(stdout.text);
                if (code === 0 && !result.error)
                    root.lastSuccess = Date.now();
                if (code !== 0 || typeof result.installed !== "boolean" || typeof result.error !== "string")
                    throw new Error("Invalid response");
                root.installed = result.installed;
                root.ready = true;
                if (root.operation === "set") {
                    root.actionError = result.error || (result.success ? "" : "Could not apply cooler speed.");
                    if (!root.actionError) {
                        root.message = "Speed command applied.";
                        root.applied(worker.command[3], worker.command[4], Number(worker.command[5]));
                    }
                    root.refreshQueued = true;
                } else if (root.operation === "snapshot" || root.operation === "status") {
                    // Selection can change during a read; never display that old device's result.
                    if (root.requestedDeviceId === root.selectedId) {
                        if (result.devices && JSON.stringify(result.devices) !== JSON.stringify(root.devices))
                            root.devices = result.devices;
                        root.selectedId = result.selectedId || root.selectedId;
                        if (result.error) {
                            root.invalidate(result.error);
                        } else {
                            root.errorMessage = "";
                            root.readings = result.readings || [];
                            root.sensorKeys = JSON.stringify(root.readings.map(entry => entry.key));
                            root.recordTemperature(Date.now());
                            staleTimer.restart();
                        }
                    }
                } else if (root.enabled && root.installed) {
                    root.refreshQueued = true;
                }
                if (!root.installed) {
                    root.devices = [];
                    root.invalidate(result.error);
                }
            } catch (error) {
                root.invalidate("Could not read liquidctl response. Retry to reconnect.");
            }
            root.busy = false;
            Qt.callLater(root.continueWork);
        }
    }
}
