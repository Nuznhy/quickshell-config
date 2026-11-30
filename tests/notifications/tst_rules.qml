import QtQuick
import QtTest
import qs.services.notifications as Scripts

TestCase {
    name: "NotificationRules"
    function entry(app, desktop, title, time) {
        return {
            appName: app,
            desktopEntry: desktop,
            summary: title,
            body: "Message body",
            timestamp: time
        };
    }
    function test_identity_group_order_and_search() {
        const entries = [entry("Editor", "org.editor.desktop", "Build passed", 10), entry("Chat", "org.chat", "Lunch", 20), entry("Editor renamed", "ORG.EDITOR", "Build failed", 30)];
        const groups = Scripts.NotificationRules.groups(entries, "");
        compare(groups.length, 2);
        compare(groups[0].key, "desktop:org.editor");
        compare(groups[0].entries.map(item => item.summary), ["Build failed", "Build passed"]);
        compare(Scripts.NotificationRules.groups(entries, "EDITOR body")[0].entries.length, 2);
        compare(Scripts.NotificationRules.groups(entries, "build failed")[0].entries.length, 1);
        compare(Scripts.NotificationRules.groups(entries, "unknown"), []);
        verify(Scripts.NotificationRules.appKey(entry("Editor", "", "", 0)) !== groups[0].key);
    }
    function test_overnight_days_and_boundaries() {
        const hours = {
            enabled: true,
            start: 1320,
            end: 480,
            days: [1]
        };
        const quiet = (day, hour, minute) => Scripts.NotificationRules.isQuietAt(hours, new Date(2026, 10, day, hour, minute));
        verify(!quiet(30, 21, 59)); // Monday
        verify(quiet(30, 22, 0));
        verify(quiet(31, 7, 59)); // Tuesday: previous day's schedule
        verify(!quiet(31, 8, 0));
        verify(!quiet(31, 22, 0));
        hours.start = 540;
        hours.end = 1020;
        verify(quiet(30, 9, 0));
        verify(!quiet(30, 17, 0));
        hours.start = hours.end = 540;
        verify(quiet(30, 9, 0));
        verify(quiet(31, 8, 59));
        verify(!quiet(31, 9, 0));
        hours.days = [];
        verify(!quiet(30, 10, 0));
        hours.days = [0];
        hours.start = 1320;
        hours.end = 480;
        verify(quiet(30, 7, 59)); // Sunday-to-Monday wrap
        hours.enabled = false;
        verify(!quiet(30, 7, 59));
    }
    function test_urgent_and_mute_precedence() {
        const rules = Scripts.NotificationRules.defaults();
        const item = entry("Chat", "org.chat", "Urgent", 0);
        item.urgency = 2;
        verify(!Scripts.NotificationRules.allowsPopup(item, rules, true));
        rules.allowUrgent = true;
        verify(Scripts.NotificationRules.allowsPopup(item, rules, true));
        item.urgency = 1;
        verify(!Scripts.NotificationRules.allowsPopup(item, rules, true));
        rules.mutedApps = [
            {
                key: "desktop:org.chat",
                name: "Chat"
            }
        ];
        item.urgency = 2;
        verify(!Scripts.NotificationRules.allowsPopup(item, rules, true));
        verify(!Scripts.NotificationRules.allowsPopup(item, rules, false));
        compare(Scripts.NotificationRules.applications([], rules), rules.mutedApps);
    }
    function test_validation_and_legacy_defaults() {
        compare(Scripts.NotificationRules.normalize(undefined), Scripts.NotificationRules.defaults());
        const rules = Scripts.NotificationRules.normalize({
            allowUrgent: "true",
            quietHours: {
                enabled: true,
                start: -1,
                end: 1440,
                days: [1, 1, 7, "2"]
            },
            mutedApps: [null,
                {
                    key: "name:chat",
                    name: "Chat"
                },
                {
                    key: "name:chat",
                    name: "Again"
                }
            ]
        });
        compare(rules.allowUrgent, false);
        compare(rules.quietHours, {
            enabled: true,
            start: 1320,
            end: 480,
            days: [1]
        });
        compare(rules.mutedApps.length, 1);
        compare(Scripts.NotificationRules.parseTime("24:00"), -1);
        compare(Scripts.NotificationRules.parseTime("08:30"), 510);
        compare(Scripts.NotificationRules.timeText(510), "08:30");
    }
}
