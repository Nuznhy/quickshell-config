pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services.calendar
import qs.services.calendar as CalendarScripts
import qs.services.notifications

Singleton {
    id: root
    property int openPanels: 0
    property date now: new Date()
    property bool ledgerReady: false
    property var delivered: ({})
    property string persistenceError: ""
    readonly property bool active: CalendarFeed.ready && CalendarFeed.enabled && !CalendarFeed.busy && CalendarFeed.activeFeeds.length > 0 && (openPanels > 0 || CalendarFeed.showNextMeeting || CalendarFeed.remindersEnabled)
    readonly property var events: CalendarScripts.CalendarData.upcoming(reader.events, now)
    readonly property var nextMeeting: CalendarScripts.CalendarData.nextMeeting(reader.events, now)
    readonly property bool loading: reader.loading
    readonly property string errorMessage: reader.errorMessage || persistenceError
    readonly property double lastSuccess: reader.lastSuccess
    readonly property string nextLabel: !nextMeeting ? "" : nextMeeting.start <= now.getTime() ? "Now" : nextMeeting.start - now.getTime() < 3600000 ? "in " + Math.ceil((nextMeeting.start - now.getTime()) / 60000) + "m" : Qt.formatDateTime(new Date(nextMeeting.start), "ddd hh:mm")

    function initialize() {
    }
    function refresh() {
        if (persistenceError && ledgerReady) {
            ledgerSave.restart();
        }
        reader.refresh();
    }
    function tick() {
        now = new Date();
        checkReminders();
    }
    function checkReminders() {
        if (!active || !CalendarFeed.remindersEnabled || !ledgerReady || !Notifications.ready || !lastSuccess || now.getTime() - lastSuccess > 600000) {
            return;
        }
        const next = Object.assign({}, delivered);
        for (const key of Object.keys(next)) {
            if (next[key] < now.getTime() - 7 * 86400000) {
                delete next[key];
            }
        }
        for (const event of CalendarScripts.CalendarData.due(reader.events, now, CalendarFeed.reminderMinutes, next)) {
            const key = CalendarScripts.CalendarData.reminderKey(event);
            const minutes = Math.max(1, Math.ceil((event.start - now.getTime()) / 60000));
            const body = "Starts in " + minutes + (minutes === 1 ? " minute" : " minutes") + " · " + Qt.formatDateTime(new Date(event.start), "hh:mm") + "\n" + event.calendar + (event.location ? " · " + event.location : "");
            if (Notifications.postLocal("calendar:" + key, "Calendar reminders", event.title, body, "quickshell-calendar", "x-office-calendar")) {
                next[key] = event.start;
            }
        }
        if (JSON.stringify(next) !== JSON.stringify(delivered)) {
            delivered = next;
            ledgerSave.restart();
        }
    }
    onActiveChanged: if (active)
        tick()
    onEventsChanged: Qt.callLater(checkReminders)
    onLedgerReadyChanged: Qt.callLater(checkReminders)
    Connections {
        target: CalendarFeed
        function onReminderMinutesChanged() {
            root.checkReminders();
        }
        function onRemindersEnabledChanged() {
            root.checkReminders();
        }
    }
    Connections {
        target: Notifications
        function onReadyChanged() {
            root.checkReminders();
        }
    }
    Timer {
        interval: 15000
        running: root.active
        repeat: true
        onTriggered: root.tick()
    }
    CalendarEvents {
        id: reader
        active: root.active
        firstDate: new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate())
        endDate: new Date(root.now.getFullYear(), root.now.getMonth(), root.now.getDate() + 14)
        onLastSuccessChanged: Qt.callLater(root.checkReminders)
    }
    Timer {
        id: ledgerSave
        interval: 150
        onTriggered: ledger.setText(JSON.stringify({
            version: 1,
            delivered: root.delivered
        }))
    }
    FileView {
        id: ledger
        path: Quickshell.statePath("calendar-reminders.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (root.ledgerReady)
                return;
            try {
                const saved = JSON.parse(text()).delivered;
                const next = {};
                if (saved && typeof saved === "object") {
                    for (const key of Object.keys(saved)) {
                        if (Number.isFinite(saved[key]) && saved[key] > Date.now() - 7 * 86400000)
                            next[key] = saved[key];
                    }
                }
                root.delivered = next;
            } catch (error) {
                root.persistenceError = "Could not read saved reminder delivery state.";
            }
            root.ledgerReady = true;
        }
        onLoadFailed: error => {
            if (error !== FileViewError.FileNotFound)
                root.persistenceError = "Could not read saved reminder delivery state.";
            root.ledgerReady = true;
        }
        onSaved: root.persistenceError = ""
        onSaveFailed: error => root.persistenceError = "Reminder delivery state could not be saved; reminders may repeat after restarting."
    }
}
