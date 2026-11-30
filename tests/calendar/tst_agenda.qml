import QtQuick
import QtTest
import qs.components.ui as UI
import qs.config
import qs.services.calendar
import qs.services.calendar as Scripts
import qs.modules.calendar

Rectangle {
    id: root
    width: 780
    height: 1050
    color: Design.background
    CalendarPanel {
        id: panel
        x: 20
        y: 20
        width: 740
        height: implicitHeight
        active: true
        today: new Date(2026, 10, 30, 9)
    }
    UI.ScrollView {
        id: scroll
        x: 20
        y: 400
        width: 740
        height: 630
        contentWidth: availableWidth
        clip: true
        CalendarSettingsPanel {
            id: settings
            width: scroll.availableWidth
            active: true
        }
    }
    TestCase {
        name: "CalendarAgenda"
        when: windowShown
        function timed(id, day, hour) {
            return {
                id: id,
                sourceId: "work",
                title: "Project sync",
                calendar: "Work",
                location: "Room 2",
                allDay: false,
                free: false,
                start: new Date(2026, 10, day, hour).getTime(),
                end: new Date(2026, 10, day, hour + 1).getTime()
            };
        }
        function init() {
            failOnWarning(/.*/);
            Theme.uiKit = "default";
            Theme.reducedMotion = true;
            CalendarFeed.enabled = true;
            CalendarFeed.showNextMeeting = false;
            CalendarFeed.remindersEnabled = false;
            CalendarFeed.feeds = [
                {
                    id: "work",
                    name: "Work",
                    enabled: true
                },
                {
                    id: "personal",
                    name: "Personal",
                    enabled: true
                }
            ];
            CalendarAgenda.events = [timed("meeting", 30, 10), timed("tomorrow", 31, 11),
                {
                    id: "holiday",
                    title: "Day off",
                    calendar: "Personal",
                    location: "",
                    allDay: true,
                    startDay: "2026-11-30",
                    endDay: "2026-12-01"
                }
            ];
            panel.upcoming = false;
            panel.reset();
            scroll.contentItem.contentY = 0;
            wait(100);
        }
        function test_agenda_and_day_navigation() {
            const list = findChild(panel, "calendar-event-list");
            compare(list.count, 2);
            findChild(panel, "calendar-agenda-mode").selected(1);
            tryCompare(list, "count", 3);
            compare(CalendarAgenda.openPanels, 1);
            panel.changeMonth(1);
            verify(!panel.upcoming);
            compare(CalendarAgenda.openPanels, 0);
        }
        function test_reminders_dedup_and_past_events() {
            const now = new Date(2026, 10, 30, 9, 50);
            const event = timed("meeting", 30, 10);
            const entries = [event, Object.assign({}, event, {
                    sourceId: "personal"
                }), Object.assign({}, event, {
                    id: "free",
                    free: true
                }), timed("past", 30, 8), CalendarAgenda.events[2]];
            compare(Scripts.CalendarData.due(entries, now, 10, {}).length, 1);
            compare(Scripts.CalendarData.due(entries, now, 5, {}).length, 0);
            const ledger = {
                [Scripts.CalendarData.reminderKey(event)]: event.start
            };
            compare(Scripts.CalendarData.due(entries, now, 30, ledger).length, 0);
            compare(Scripts.CalendarData.due([event], new Date(event.start), 10, {}).length, 0);
            compare(Scripts.CalendarData.nextMeeting(entries, now).id, "meeting");
            compare(Scripts.CalendarData.nextMeeting([CalendarAgenda.events[2]], now), null);
            compare(Scripts.CalendarData.feeds(undefined)[0].id, "default");
        }
        function test_settings_add_and_opt_in() {
            const input = findChild(settings, "calendar-feed-url");
            compare(input.echoMode, TextInput.Password);
            input.text = "https://example.test/private.ics";
            findChild(settings, "calendar-feed-name").text = "Family";
            findChild(settings, "calendar-feed-save").clicked();
            compare(input.text, "");
            compare(CalendarFeed.feeds.length, 3);
            const reminder = findChild(settings, "calendar-reminders");
            scroll.contentItem.contentY = reminder.mapToItem(settings, 0, 0).y - 150;
            wait(50);
            mouseClick(reminder);
            verify(CalendarFeed.remindersEnabled);
            findChild(settings, "calendar-reminder-minutes").activated(4);
            compare(CalendarFeed.reminderMinutes, 30);
            mouseClick(findChild(settings, "calendar-next-meeting"));
            verify(CalendarFeed.showNextMeeting);
        }
        function test_render_data() {
            return ["default", "minimal", "rounded", "windows7", "windowsxp"].map(kit => ({
                        tag: kit,
                        kit: kit
                    }));
        }
        function test_render(data) {
            Theme.uiKit = data.kit;
            panel.upcoming = true;
            wait(100);
            compare(findChild(panel, "calendar-event-list").count, 3);
            grabImage(root).save("/tmp/quickshell-calendar-" + data.kit + ".png");
        }
    }
}
