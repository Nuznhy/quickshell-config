import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.modules.clipboard
import qs.services.clipboard

ShellRoot {
    id: root
    property bool opened: true
    function find(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children || []) {
            const found = find(child, name);
            if (found)
                return found;
        }
        return null;
    }
    FloatingWindow {
        visible: true
        implicitWidth: 440
        implicitHeight: 600
        ClipboardPanel {
            id: panel
            anchors.fill: parent
            active: root.opened
            maximumHeight: 580
            onDismissed: root.opened = false
        }
    }
    IpcHandler {
        target: "test"
        function snapshot(): string {
            return JSON.stringify({
                ready: Clipboard.ready,
                entries: Clipboard.entries,
                paused: Clipboard.paused,
                busy: Clipboard.busy,
                searching: Clipboard.searching,
                error: Clipboard.errorMessage,
                opened: root.opened,
                height: panel.implicitHeight,
                kit: UiKit.activeId,
                searchFocused: root.find(panel, "clipboard-search").activeFocus
            });
        }
        function search(value: string): void {
            Clipboard.query = value;
        }
        function filter(value: string): void {
            Clipboard.filter = value;
        }
        function action(action: string, key: string): void {
            Clipboard.act(action, key);
        }
        function pause(value: bool): void {
            Clipboard.act("pause", "", value);
        }
        function open(): void {
            root.opened = true;
        }
        function kit(value: string): void {
            Theme.selectUiKit(value);
        }
    }
}
