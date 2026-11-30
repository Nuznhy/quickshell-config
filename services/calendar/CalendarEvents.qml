import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.calendar
import qs.services.calendar as CalendarScripts

Item {
    id: root
    property bool active: false
    property date firstDate
    property date endDate
    property var events: []
    property var feeds: CalendarFeed.activeFeeds
    property double lastSuccess: 0
    readonly property string feedKey: JSON.stringify(feeds)
    property string errorMessage: ""
    readonly property bool loading: reader.running || debounce.running
    readonly property string rangeKey: Qt.formatDate(firstDate, "yyyy-MM-dd") + "/" + Qt.formatDate(endDate, "yyyy-MM-dd")
    readonly property string helper: Quickshell.shellPath("scripts/calendar/ical-calendar.py")
    property int generation: 0
    property bool refreshPending: false

    function refresh() {
        if (!active || !feeds.length)
            return;
        if (reader.running) {
            refreshPending = true;
            return;
        }
        errorMessage = "";
        reader.requestGeneration = generation;
        reader.received = false;
        reader.sources = feeds;
        reader.stdinEnabled = true;
        reader.command = ["python3", helper, "events", Qt.formatDate(firstDate, "yyyy-MM-dd"), Qt.formatDate(endDate, "yyyy-MM-dd"), "--sources"];
        reader.running = true;
    }
    function invalidate() {
        generation++;
        events = [];
        errorMessage = "";
        refreshPending = false;
        debounce.stop();
        if (reader.running)
            reader.signal(9);
        if (active)
            debounce.restart();
    }
    function eventsOn(day) {
        return CalendarScripts.CalendarData.eventsOn(events, day);
    }
    onActiveChanged: invalidate()
    onRangeKeyChanged: invalidate()
    onFeedKeyChanged: invalidate()
    Timer {
        id: debounce
        interval: 120
        onTriggered: root.refresh()
    }
    Timer {
        interval: 300000
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }
    Timer {
        interval: 45000
        running: reader.running
        onTriggered: {
            root.generation++;
            root.events = [];
            root.errorMessage = "Calendar request timed out. Check your connection and keyring, then Refresh.";
            reader.signal(9);
        }
    }
    Process {
        id: reader
        property int requestGeneration: -1
        property bool received: false
        property var sources: []
        onStarted: {
            write(JSON.stringify(sources));
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: data => {
                if (!root.active || reader.requestGeneration !== root.generation)
                    return;
                reader.received = true;
                try {
                    const result = JSON.parse(data);
                    if (!Array.isArray(result.events))
                        throw new Error("invalid events");
                    root.events = result.events;
                    if (!result.error || result.events.length) {
                        root.lastSuccess = Date.now();
                    }
                    root.errorMessage = result.error || "";
                } catch (error) {
                    root.events = [];
                    root.errorMessage = "Could not read calendar events.";
                }
            }
        }
        // Consume diagnostics without forwarding account/backend details to logs.
        stderr: SplitParser {
            onRead: data => {}
        }
        onExited: code => {
            if (root.active && requestGeneration === root.generation && (code !== 0 || !received)) {
                root.events = [];
                root.errorMessage = "Calendar helper unavailable or resource limit reached. See docs/configuration.md#calendar.";
            }
            if (root.refreshPending && root.active) {
                root.refreshPending = false;
                debounce.restart();
            }
        }
    }
}
