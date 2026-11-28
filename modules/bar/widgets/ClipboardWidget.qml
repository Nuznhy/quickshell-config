import QtQuick
import Quickshell
import qs.config
import qs.components.ui as UI
import qs.components.popup
import qs.modules.clipboard
import qs.services.clipboard

DropdownWidget {
    id: root
    barWindow: root.QsWindow.window
    popupWidth: Math.min(440, (barWindow?.screen?.width || 800) - 32)
    sizeToContent: true
    showStem: false
    stemAlignment: "right"
    Item {
        width: 30
        height: parent.height
        UI.Icon {
            anchors.centerIn: parent
            name: "clipboard"
            size: Math.round(Theme.fontSize * 1.05)
            color: Clipboard.paused ? Design.barColor("warning") : Design.barColor("text")
        }
        UI.Text {
            anchors.right: parent.right
            anchors.top: parent.top
            text: "Ⅱ"
            visible: Clipboard.paused
            role: "caption"
            color: Design.barColor("warning")
        }
    }
    popupContent: ClipboardPanel {
        active: root.dropdownOpen
        maximumHeight: Math.max(240, Math.min(580, (root.barWindow?.screen?.height || 800) - 120))
        onDismissed: root.dropdownOpen = false
    }
}
