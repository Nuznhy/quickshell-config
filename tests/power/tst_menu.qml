import QtQuick
import QtTest
import qs.config
import qs.modules.power

Rectangle {
    id: scene
    width: 430
    height: 740
    color: Design.background
    PowerMenu {
        id: menu
        x: 20
        y: 20
        width: 350
        active: true
        maximumHeight: 700
        onClearErrorRequested: errorMessage = ""
    }
    TestCase {
        name: "PowerMenu"
        when: windowShown
        SignalSpy {
            id: actions
            target: menu
            signalName: "actionRequested"
        }
        SignalSpy {
            id: dismissals
            target: menu
            signalName: "dismissed"
        }
        function control(name) {
            const result = findChild(menu, name);
            verify(result !== null, name);
            return result;
        }
        function init() {
            Theme.uiKit = "default";
            Theme.mode = "dark";
            menu.active = false;
            menu.busy = false;
            menu.currentAction = "";
            menu.failedAction = "";
            menu.errorMessage = "";
            menu.maximumHeight = 700;
            menu.active = true;
            actions.clear();
            dismissals.clear();
            wait(30);
        }
        function test_labels_and_immediate_actions() {
            for (const id of ["lock", "sleep", "reboot", "shutdown"])
                verify(control("power-" + id).text.length > 0);
            mouseClick(control("power-lock"));
            compare(actions.count, 1);
            compare(actions.signalArguments[0][0], "lock");
            mouseClick(control("power-sleep"));
            compare(actions.count, 2);
            compare(actions.signalArguments[1][0], "sleep");
        }
        function test_confirmation_requires_explicit_action() {
            mouseClick(control("power-shutdown"));
            compare(actions.count, 0);
            compare(menu.confirmation, "shutdown");
            tryVerify(() => control("power-cancel").activeFocus);
            mouseClick(control("power-confirm"));
            compare(actions.count, 1);
            compare(actions.signalArguments[0][0], "shutdown");
        }
        function test_keyboard_navigation_and_cancel() {
            tryVerify(() => control("power-lock").activeFocus);
            keyClick(Qt.Key_Down);
            verify(control("power-sleep").activeFocus);
            keyClick(Qt.Key_Down);
            verify(control("power-reboot").activeFocus);
            keyClick(Qt.Key_Return);
            compare(menu.confirmation, "reboot");
            compare(actions.count, 0);
            tryVerify(() => control("power-cancel").activeFocus);
            keyClick(Qt.Key_Escape);
            compare(menu.confirmation, "");
            compare(dismissals.count, 0);
            tryVerify(() => control("power-reboot").activeFocus);
            keyClick(Qt.Key_Escape);
            compare(dismissals.count, 1);
        }
        function test_enter_on_cancel_does_not_execute() {
            menu.choose("shutdown");
            tryVerify(() => control("power-cancel").activeFocus);
            keyClick(Qt.Key_Return);
            compare(actions.count, 0);
            compare(menu.confirmation, "");
        }
        function test_keyboard_explicit_confirmation() {
            menu.choose("reboot");
            tryVerify(() => control("power-cancel").activeFocus);
            keyClick(Qt.Key_Right);
            verify(control("power-confirm").activeFocus);
            keyClick(Qt.Key_Return);
            compare(actions.count, 1);
            compare(actions.signalArguments[0][0], "reboot");
        }
        function test_close_reopen_resets_confirmation() {
            menu.choose("reboot");
            menu.active = false;
            menu.active = true;
            compare(menu.confirmation, "");
            compare(actions.count, 0);
            tryVerify(() => control("power-lock").activeFocus);
        }
        function test_busy_blocks_actions_and_can_dismiss() {
            menu.choose("reboot");
            menu.currentAction = "reboot";
            menu.busy = true;
            compare(menu.confirmation, "");
            verify(control("power-progress").visible);
            menu.choose("lock");
            menu.choose("shutdown");
            compare(actions.count, 0);
            keyClick(Qt.Key_Escape);
            compare(dismissals.count, 1);
            verify(menu.busy);
        }
        function test_failed_destructive_action_reconfirms() {
            menu.failedAction = "shutdown";
            menu.errorMessage = "Another application is blocking shutdown.";
            wait(30);
            mouseClick(control("power-retry"));
            compare(menu.confirmation, "shutdown");
            compare(actions.count, 0);
            mouseClick(control("power-cancel"));
            mouseClick(control("power-dismiss-error"));
            compare(menu.errorMessage, "");
        }
        function test_layout_and_kit_previews_data() {
            return ["default", "rounded", "minimal", "windows7", "windowsxp"].map(kit => ({
                        tag: kit,
                        kit: kit
                    }));
        }
        function test_layout_and_kit_previews(data) {
            Theme.uiKit = data.kit;
            wait(80);
            verify(menu.height <= menu.maximumHeight);
            for (const id of ["lock", "sleep", "reboot", "shutdown"]) {
                const button = control("power-" + id);
                verify(button.width <= menu.width);
                verify(button.height >= 60);
            }
            grabImage(scene).save("/tmp/qs-power-" + data.kit + ".png");
            menu.choose("shutdown");
            wait(40);
            grabImage(scene).save("/tmp/qs-power-confirm-" + data.kit + ".png");
        }
        function test_long_error_and_short_screen_are_scrollable() {
            menu.errorMessage = "Power helper error. ".repeat(100);
            menu.failedAction = "sleep";
            menu.maximumHeight = 280;
            wait(30);
            compare(menu.height, 280);
            grabImage(scene).save("/tmp/qs-power-long-error.png");
            menu.choose("sleep");
            compare(actions.count, 1);
        }
    }
}
