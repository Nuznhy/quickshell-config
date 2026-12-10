pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import qs.config

Singleton {
    id: root
    property double lastSuccess: 0
    property var batteries: []
    property var powerProfiles: ({
            available: false,
            current: "",
            profiles: []
        })
    property int openPanels: 0
    property string errorMessage: ""
    property string statusError: ""
    property string message: ""
    property string actionKind: ""
    readonly property bool changing: action.running
    readonly property bool active: openPanels > 0 || (BarLayout.ready && BarLayout.isEnabled("battery"))
    readonly property bool upowerReady: UPower.displayDevice.ready
    readonly property bool present: batteries.length > 0
    readonly property bool charging: batteries.some(b => b.status === "Charging")
    readonly property real percent: {
        const known = batteries.filter(b => b.percent !== null);
        if (!known.length)
            return -1;
        if (known.every(b => b.unit === "Wh" && b.full > 0))
            return known.reduce((sum, b) => sum + b.percent * b.full, 0) / known.reduce((sum, b) => sum + b.full, 0);
        return known.reduce((sum, b) => sum + b.percent, 0) / known.length;
    }
    readonly property string icon: charging ? "󰂄" : percent < 0 ? "󰂑" : percent <= 15 ? "󰁺" : percent <= 35 ? "󰁼" : percent <= 60 ? "󰁿" : percent <= 85 ? "󰂁" : "󰁹"
    readonly property string helper: Quickshell.shellPath("scripts/battery/battery.py")
    function refresh() {
        if (!status.running && !changing)
            status.running = true;
    }
    function handleUpowerChange() {
        if (active)
            upowerDebounce.restart();
    }
    function setLimit(id, value) {
        if (changing)
            return;
        errorMessage = "";
        message = "";
        actionKind = "limit";
        action.command = ["python3", helper, "set", id, String(Math.round(value))];
        action.running = true;
    }
    function setProfile(profile) {
        if (changing || !powerProfiles.available || !powerProfiles.profiles.some(p => p.id === profile))
            return;
        errorMessage = "";
        message = "";
        actionKind = "profile";
        action.command = ["python3", helper, "profile", profile];
        action.running = true;
    }
    function accept(text, mutation) {
        try {
            const data = JSON.parse(text);
            statusError = data.error || "";
            if (JSON.stringify(batteries) !== JSON.stringify(data.batteries || []))
                batteries = data.batteries || [];
            const profiles = data.powerProfiles || {
                available: false,
                current: "",
                profiles: []
            };
            if (JSON.stringify(powerProfiles) !== JSON.stringify(profiles))
                powerProfiles = profiles;
            if (!data.error)
                lastSuccess = Date.now();
            if (mutation) {
                errorMessage = data.error || "";
                message = data.message || "";
            }
        } catch (error) {
            statusError = "Could not read battery information.";
        }
    }
    onOpenPanelsChanged: {
        if (openPanels > 0)
            refresh();
    }
    Component.onCompleted: refresh()
    Process {
        id: status
        command: ["python3", root.helper]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!root.changing)
                    root.accept(text, false);
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0)
                root.statusError = "Could not read battery information.";
        }
    }
    Process {
        id: action
        stdout: StdioCollector {
            onStreamFinished: root.accept(text, true)
        }
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0)
                root.errorMessage = root.errorMessage || "Could not apply the battery setting.";
            Qt.callLater(root.refresh);
        }
    }
    Connections {
        target: UPower
        function onOnBatteryChanged() {
            root.handleUpowerChange();
        }
    }
    Connections {
        target: UPower.displayDevice
        function onStateChanged() {
            root.handleUpowerChange();
        }
        function onPercentageChanged() {
            root.handleUpowerChange();
        }
    }
    Timer {
        id: upowerDebounce
        interval: 500
        onTriggered: root.refresh()
    }
    Timer {
        // UPower pushes plug and charge changes; polling still catches estimates, limits, and profiles.
        interval: root.openPanels > 0 ? 10000 : root.upowerReady ? 120000 : 30000
        running: root.active
        repeat: true
        onTriggered: root.refresh()
    }
}
