import QtQuick
import Quickshell
import qs.services.calendar
import qs.services.notifications

ShellRoot {
    id: root
    property int phase: 0
    property int ticks: 0
    property int pausedTicks: 0
    property double previousSuccess: 0
    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: {
            root.ticks++;
            if (root.ticks > 160) {
                console.log("AGENDA_FAILED timeout " + root.phase);
                Qt.quit();
                return;
            }
            try {
                if (!CalendarFeed.ready || !CalendarAgenda.ledgerReady)
                    return;
                if (Quickshell.env("QS_AGENDA_PHASE") === "restart") {
                    if (!CalendarAgenda.nextMeeting || CalendarAgenda.loading)
                        return;
                    if (Notifications.posted.length || Object.keys(CalendarAgenda.delivered).length !== 1)
                        throw new Error("replayed reminder on restart");
                    if (CalendarFeed.feeds.length !== 2 || CalendarFeed.activeFeeds.length !== 1 || CalendarFeed.reminderMinutes !== 15)
                        throw new Error("lost preferences");
                    console.log("AGENDA_OK restart");
                    Qt.quit();
                    return;
                }
                if (root.phase === 0 && root.ticks > 5) {
                    if (CalendarAgenda.active || CalendarAgenda.lastSuccess || CalendarFeed.enabled)
                        throw new Error("background enabled by default");
                    CalendarFeed.enabled = true;
                    if (CalendarFeed.feeds.length || CalendarFeed.activeFeeds.length)
                        throw new Error("enabling events created an unconfigured feed");
                    CalendarFeed.save("https://example.test/private-test-token.ics", "Work");
                    root.phase = 1;
                } else if (root.phase === 1 && !CalendarFeed.busy && CalendarFeed.feeds.length === 1) {
                    if (CalendarAgenda.active || CalendarAgenda.lastSuccess)
                        throw new Error("saving feed fetched in background");
                    if (CalendarFeed.feeds[0].id !== "default")
                        throw new Error("first saved feed did not use the default slot");
                    CalendarFeed.save("https://example.test/private-test-token.ics", "Personal");
                    root.phase = 2;
                } else if (root.phase === 2 && !CalendarFeed.busy && CalendarFeed.feeds.length === 2) {
                    CalendarFeed.showNextMeeting = true;
                    root.phase = 3;
                } else if (root.phase === 3 && !CalendarAgenda.loading && CalendarAgenda.nextMeeting) {
                    if (CalendarAgenda.nextMeeting.id !== "shared-meeting" || Notifications.posted.length)
                        throw new Error("next meeting or opt-in reminder");
                    CalendarFeed.reminderMinutes = 15;
                    CalendarFeed.remindersEnabled = true;
                    root.phase = 4;
                } else if (root.phase === 4 && Notifications.posted.length === 1) {
                    CalendarAgenda.checkReminders();
                    CalendarAgenda.tick();
                    if (Notifications.posted.length !== 1)
                        throw new Error("duplicated reminder across feeds/checks");
                    CalendarFeed.remindersEnabled = false;
                    CalendarFeed.showNextMeeting = false;
                    root.previousSuccess = CalendarAgenda.lastSuccess;
                    root.pausedTicks = root.ticks;
                    root.phase = 5;
                } else if (root.phase === 5 && root.ticks > root.pausedTicks + 8) {
                    CalendarAgenda.refresh();
                    if (CalendarAgenda.active || CalendarAgenda.events.length || CalendarAgenda.lastSuccess !== root.previousSuccess)
                        throw new Error("disabled agenda not idle");
                    CalendarFeed.remindersEnabled = true;
                    CalendarFeed.showNextMeeting = true;
                    root.phase = 6;
                } else if (root.phase === 6 && CalendarAgenda.nextMeeting && !CalendarAgenda.loading) {
                    if (Notifications.posted.length !== 1)
                        throw new Error("replayed on re-enable");
                    CalendarFeed.setFeedEnabled(CalendarFeed.feeds[0].id, false);
                    root.phase = 7;
                } else if (root.phase === 7 && CalendarAgenda.nextMeeting && !CalendarAgenda.loading) {
                    if (CalendarAgenda.nextMeeting.sourceId !== CalendarFeed.feeds[1].id || CalendarFeed.activeFeeds.length !== 1)
                        throw new Error("disabled feed retained");
                    root.pausedTicks = root.ticks;
                    root.phase = 8;
                } else if (root.phase === 8 && root.ticks > root.pausedTicks + 8) {
                    console.log("AGENDA_OK initial");
                    Qt.quit();
                }
            } catch (error) {
                console.log("AGENDA_FAILED " + error);
                Qt.quit();
            }
        }
    }
}
