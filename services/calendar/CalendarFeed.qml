pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.calendar as CalendarScripts

Singleton {
    id: root
    // Only labels and preferences are persisted here; addresses stay in Secret Service.
    property bool enabled: false
    property bool ready: false
    property var feeds: []
    property bool showNextMeeting: false
    property bool remindersEnabled: false
    property int reminderMinutes: 10
    readonly property var activeFeeds: enabled ? feeds.filter(feed => feed.enabled) : []
    readonly property bool busy: writer.running
    property string message: ""
    property bool failed: false
    property bool preferencesFailed: false
    property string pendingUrl: ""
    property string pendingId: ""
    property string pendingName: ""
    property string operation: ""
    property var result: null
    readonly property string helper: Quickshell.shellPath("scripts/calendar/ical-calendar.py")

    function save(url, name = "Calendar", id = "") {
        if (busy || !ready || (!id && feeds.length >= 8)) {
            return false;
        }
        if (!url.length && id) {
            feeds = feeds.map(feed => feed.id === id ? Object.assign({}, feed, {
                    name: name.trim().slice(0, 100) || "Calendar"
                }) : feed);
            return true;
        }
        pendingUrl = url;
        pendingId = id || (feeds.length ? "feed-" + Date.now() + "-" + Math.floor(Math.random() * 100000) : "default");
        pendingName = name.trim().slice(0, 100) || "Calendar";
        run("store");
        return true;
    }
    function forget(id = "default") {
        if (busy || !ready) {
            return;
        }
        pendingId = id;
        run("forget");
    }
    function setFeedEnabled(id, value) {
        if (!ready || busy) {
            return;
        }
        feeds = feeds.map(feed => feed.id === id ? Object.assign({}, feed, {
                enabled: value
            }) : feed);
    }
    function persist() {
        if (ready) {
            preferenceSave.restart();
        }
    }
    function run(action) {
        operation = action;
        result = null;
        message = "";
        failed = false;
        writer.stdinEnabled = true;
        writer.running = true;
    }
    Process {
        id: writer
        command: ["python3", root.helper, "manage"]
        onStarted: {
            write(JSON.stringify({
                action: root.operation,
                url: root.pendingUrl,
                slot: root.pendingId
            }));
            root.pendingUrl = "";
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: data => {
                try {
                    root.result = JSON.parse(data);
                } catch (error) {
                    root.result = null;
                }
            }
        }
        stderr: SplitParser {
            onRead: data => {}
        }
        onExited: code => {
            root.pendingUrl = "";
            const success = code === 0 && root.result && root.result.ok === true;
            root.failed = !success;
            if (success) {
                if (root.operation === "store") {
                    const next = {
                        id: root.pendingId,
                        name: root.pendingName,
                        enabled: true
                    };
                    root.feeds = root.feeds.some(feed => feed.id === root.pendingId) ? root.feeds.map(feed => feed.id === root.pendingId ? next : feed) : root.feeds.concat([next]);
                    root.enabled = true;
                    root.message = "Calendar address saved securely in your keyring.";
                } else {
                    root.feeds = root.feeds.filter(feed => feed.id !== root.pendingId);
                    if (!root.feeds.length) {
                        root.enabled = false;
                    }
                    root.message = "Saved calendar removed. Revoke its address at the provider if needed.";
                }
                root.persist();
            } else {
                root.message = (root.result && root.result.error) || "Could not update the calendar. Unlock your keyring and try again.";
            }
            root.result = null;
        }
    }
    Timer {
        interval: 90000
        running: writer.running
        onTriggered: {
            root.result = {
                ok: false,
                error: "Keyring request timed out. Unlock your keyring and try again."
            };
            writer.signal(9);
        }
    }
    onEnabledChanged: persist()
    onFeedsChanged: persist()
    onShowNextMeetingChanged: persist()
    onRemindersEnabledChanged: persist()
    onReminderMinutesChanged: persist()
    Timer {
        id: preferenceSave
        interval: 150
        onTriggered: preferences.setText(JSON.stringify({
            version: 2,
            enabled: root.enabled,
            feeds: root.feeds,
            showNextMeeting: root.showNextMeeting,
            remindersEnabled: root.remindersEnabled,
            reminderMinutes: root.reminderMinutes
        }))
    }
    FileView {
        id: preferences
        path: Quickshell.statePath("calendar-feed.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (root.ready) {
                return;
            }
            try {
                const saved = JSON.parse(text());
                root.enabled = saved.enabled === true;
                root.feeds = CalendarScripts.CalendarData.feeds(saved.feeds);
                root.showNextMeeting = saved.showNextMeeting === true;
                root.remindersEnabled = saved.remindersEnabled === true;
                root.reminderMinutes = [1, 5, 10, 15, 30, 60].includes(saved.reminderMinutes) ? saved.reminderMinutes : 10;
            } catch (error) {
                root.message = "Could not read saved calendar preferences.";
                root.failed = true;
            }
            root.ready = true;
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound) {
                root.message = "Could not read saved calendar preferences.";
                root.failed = true;
            }
            root.ready = true;
        }
        onSaveFailed: error => {
            root.preferencesFailed = true;
            root.message = "Calendar preferences could not be saved. Retry saving.";
            root.failed = true;
        }
        onSaved: {
            if (root.preferencesFailed) {
                root.preferencesFailed = false;
                root.failed = false;
                root.message = "Calendar preferences saved.";
            }
        }
    }
}
