import QtQuick
import QtTest
import qs.config
import qs.components.ui as UI
import qs.modules.notifications
import qs.services.notifications
import qs.services.notifications as Scripts
import qs.services.settings

Rectangle {
    id: root
    width: 1040
    height: 900
    color: Design.background
    NotificationCenter {
        id: center
        x: 16
        y: 16
        width: 420
        maximumHeight: 780
    }
    UI.ScrollView {
        id: settingsScroll
        x: 460
        y: 16
        width: 560
        height: 860
        contentWidth: availableWidth
        clip: true
        NotificationSettings {
            id: settings
            width: settingsScroll.availableWidth
        }
    }
    TestCase {
        name: "NotificationCenter"
        when: windowShown
        function notification(key, app, title, timestamp) {
            return {
                key: key,
                appName: app,
                desktopEntry: "org." + app.toLowerCase(),
                icon: "",
                summary: title,
                body: "A message from " + app,
                timestamp: timestamp,
                read: false,
                actions: [],
                urgency: 1
            };
        }
        function init() {
            failOnWarning(/.*/);
            Theme.uiKit = "default";
            Theme.reducedMotion = true;
            center.searchText = "";
            center.expandedGroups = {};
            Notifications.rules = Scripts.NotificationRules.defaults();
            Notifications.entries = [notification("3", "Chat", "New message", 3000), notification("2", "Mail", "Weekly report", 2000), notification("1", "Chat", "Earlier message", 1000)];
            wait(50);
        }
        function group(key) {
            return findChild(center, "notification-group-desktop:org." + key);
        }
        function test_stacks_expand_keyboard_and_keep_state() {
            compare(center.groups.length, 2);
            verify(group("chat").collapsed);
            const top = findChild(group("chat"), "notification-group-top");
            compare(top.entry.key, "3");
            mouseClick(top, top.width / 2, top.height / 2);
            verify(!group("chat").collapsed);
            Notifications.entries = [notification("4", "Chat", "Newest", 4000)].concat(Notifications.entries);
            wait(50);
            verify(!group("chat").collapsed);
            mouseClick(findChild(group("chat"), "notification-group-collapse"));
            verify(group("chat").collapsed);
            const next = findChild(group("chat"), "notification-group-top");
            next.forceActiveFocus();
            keyClick(Qt.Key_Return);
            verify(!group("chat").collapsed);
        }
        function test_search_clear_group_and_mute() {
            center.searchText = "chat message";
            wait(50);
            compare(center.matchCount, 2);
            verify(!group("chat").collapsed);
            mouseClick(findChild(group("chat"), "notification-group-mute"));
            verify(Notifications.isAppMuted("desktop:org.chat"));
            compare(Notifications.history.length, 3);
            center.searchText = "earlier";
            wait(50);
            compare(center.matchCount, 1);
            mouseClick(findChild(group("chat"), "notification-group-clear"));
            compare(Notifications.history.length, 1);
            verify(Notifications.isAppMuted("desktop:org.chat"));
            compare(Notifications.applications.length, 2);
            compare(center.groups.length, 0);
            center.searchText = "";
            compare(center.groups[0].name, "Mail");
        }
        function test_motion_fans_stack_and_swipes_cards_away() {
            Theme.reducedMotion = false;
            const top = findChild(group("chat"), "notification-group-top");
            mouseClick(top, top.width / 2, top.height / 2);
            verify(!group("chat").collapsed);
            verify(group("chat").reveal < 1);
            tryCompare(group("chat"), "reveal", 1);
            mouseClick(findChild(group("chat"), "notification-group-collapse"));
            verify(!group("chat").collapsed);
            tryVerify(() => group("chat").collapsed);
            mouseClick(findChild(group("chat"), "notification-group-clear"));
            compare(Notifications.history.length, 3);
            tryCompare(Notifications, "history", [Notifications.entries[1]]);
            center.clearAll();
            compare(Notifications.history.length, 1);
            tryVerify(() => Notifications.history.length === 0);
        }
        function test_rules_controls_and_navigation() {
            mouseClick(findChild(settings, "notification-allow-urgent"));
            verify(Notifications.rules.allowUrgent);
            mouseClick(findChild(settings, "notification-quiet-enabled"));
            verify(Notifications.rules.quietHours.enabled);
            const start = findChild(settings, "notification-quiet-start");
            start.text = "21:15";
            start.editingFinished();
            compare(Notifications.rules.quietHours.start, 1275);
            start.text = "99:00";
            start.commit();
            compare(start.text, "21:15");
            mouseClick(findChild(settings, "notification-quiet-day-1"));
            verify(!Notifications.rules.quietHours.days.includes(1));
            const requests = ShellSettings.requests;
            mouseClick(findChild(center, "notification-rules-open"));
            compare(ShellSettings.requests, requests + 1);
        }
        function test_kit_layout_data() {
            return ["default", "minimal", "rounded", "windows7", "windowsxp"].map(kit => ({
                        tag: kit,
                        kit: kit
                    }));
        }
        function test_kit_layout(data) {
            Theme.uiKit = data.kit;
            Notifications.entries = [notification("4", "Chat", "Newest", 4000)].concat(Notifications.entries);
            wait(100);
            verify(center.implicitHeight <= center.maximumHeight + 1);
            const top = findChild(group("chat"), "notification-group-top");
            compare(top.width, center.width);
            verify(top.height > 50);
            grabImage(root).save("/tmp/quickshell-notifications-" + data.kit + ".png");
        }
    }
}
