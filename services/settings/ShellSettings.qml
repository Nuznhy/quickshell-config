pragma Singleton
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property bool opened: false
    // The settings window is built on first open and kept afterwards.
    property bool loaded: false
    // Page requested before the window existed; -1 when none.
    property int requestedPage: -1
    signal activateRequested
    signal notificationsRequested
    function openNotifications() {
        requestedPage = 6;
        notificationsRequested();
        open();
    }
    function open() {
        loaded = true;
        opened = true;
        activateRequested();
    }
    function close() {
        opened = false;
    }
    function toggle() {
        if (opened)
            close();
        else
            open();
    }
    IpcHandler {
        target: "settings"
        function open(): void {
            root.open();
        }
        function close(): void {
            root.close();
        }
        function toggle(): void {
            root.toggle();
        }
    }
}
