pragma Singleton
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    // One bar per screen, supplied by the shell entry point.
    property var bars: []

    // The bar on the given monitor answers first; another takes over when it
    // is hidden or lacks the widget.
    function toggle(widget, monitor) {
        const all = Array.from(bars);
        const preferred = all.filter(bar => bar.screen?.name === monitor);
        return preferred.concat(all.filter(bar => !preferred.includes(bar))).some(bar => bar.togglePopup(widget));
    }
    IpcHandler {
        target: "bar"
        function toggle(widget: string): bool {
            return root.toggle(widget, Hyprland.focusedMonitor?.name || "");
        }
    }
}
