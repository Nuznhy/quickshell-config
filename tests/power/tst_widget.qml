import QtQuick
import QtTest
import qs.modules.bar.widgets
import qs.services.power

Item {
    width: 820
    height: 760
    PowerWidget {
        id: first
        width: 390
        height: 720
    }
    PowerWidget {
        id: second
        x: 410
        width: 390
        height: 720
    }
    TestCase {
        name: "PowerWidget"
        when: windowShown
        function panel(widget) {
            return findChild(widget, "power-menu");
        }
        function init() {
            first.dropdownOpen = false;
            second.dropdownOpen = false;
            PowerActions.currentAction = "";
            PowerActions.clearError();
            wait(20);
        }
        function test_progress_shared_across_monitors_and_dismissal() {
            first.dropdownOpen = true;
            panel(first).choose("sleep");
            verify(PowerActions.busy);
            verify(first.dropdownOpen);
            verify(panel(first).busy);
            panel(first).dismissed();
            verify(!first.dropdownOpen);
            verify(PowerActions.busy);
            second.dropdownOpen = true;
            verify(panel(second).busy);
            PowerActions.finish(false);
            verify(!first.dropdownOpen);
            verify(second.dropdownOpen);
            compare(panel(second).errorMessage, "Mock power failure");
            first.dropdownOpen = true;
            compare(panel(first).errorMessage, "Mock power failure");
        }
        function test_success_closes_open_menus() {
            first.dropdownOpen = true;
            second.dropdownOpen = true;
            panel(first).choose("lock");
            PowerActions.finish(true);
            verify(!first.dropdownOpen);
            verify(!second.dropdownOpen);
        }
        function test_reopening_busy_menu_does_not_repeat_request() {
            first.dropdownOpen = true;
            panel(first).choose("lock");
            first.dropdownOpen = false;
            second.dropdownOpen = true;
            panel(second).choose("shutdown");
            compare(PowerActions.currentAction, "lock");
            compare(panel(second).confirmation, "");
            PowerActions.finish(true);
        }
    }
}
