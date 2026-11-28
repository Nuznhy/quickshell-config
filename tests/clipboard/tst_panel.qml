import QtQuick
import QtTest
import qs.config
import qs.modules.clipboard
import qs.services.clipboard

Item {
    width: 440
    height: 600
    ClipboardPanel {
        id: panel
        width: parent.width
        active: true
        maximumHeight: 580
        onDismissed: active = false
    }
    TestCase {
        name: "ClipboardPanel"
        when: windowShown
        function find(item, name) {
            if (item.objectName === name)
                return item;
            for (const child of item.children || []) {
                const result = find(child, name);
                if (result)
                    return result;
            }
            return null;
        }
        function init() {
            panel.active = true;
            Clipboard.entries = [
                {
                    key: "history:1",
                    preview: "First entry",
                    kind: "text",
                    pinned: false
                },
                {
                    key: "history:2",
                    preview: "Second entry",
                    kind: "text",
                    pinned: false
                }
            ];
            Clipboard.lastAction = "";
            Clipboard.errorMessage = "";
            Clipboard.paused = false;
            Clipboard.busy = false;
            panel.width = 440;
            find(panel, "clipboard-search").forceActiveFocus();
        }
        function test_keyboard_selection_and_escape() {
            const search = find(panel, "clipboard-search");
            keyClick(Qt.Key_Down);
            compare(panel.selectedKey, "history:2");
            keyClick(Qt.Key_Return);
            compare(Clipboard.lastAction, "copy:history:2");
            verify(!panel.active);
            panel.active = true;
            search.forceActiveFocus();
            keyClick(Qt.Key_Escape);
            verify(!panel.active);
        }
        function test_search_pause_and_busy() {
            keyClick(Qt.Key_N);
            compare(Clipboard.query, "n");
            const pause = find(panel, "clipboard-pause");
            mouseClick(pause);
            compare(Clipboard.lastAction, "pause:");
            verify(Clipboard.paused);
            Clipboard.busy = true;
            verify(!pause.enabled);
        }
        function test_constrained_layout_and_kits() {
            for (const kit of ["default", "rounded", "minimal", "windowsxp", "windows7"]) {
                Theme.uiKit = kit;
                panel.width = 320;
                panel.maximumHeight = 480;
                wait(30);
                verify(panel.implicitHeight <= 480);
                const list = find(panel, "clipboard-list");
                verify(list.width <= 320);
                verify(list.height >= 60);
            }
        }
    }
}
