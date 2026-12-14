import QtQuick
import Quickshell
import qs.config
import qs.services.quicksettings
import qs.services.settings
import qs.components.popup
import qs.modules.quicksettings
import qs.modules.appearance

DropdownWidget {
    id: root
    barWindow: root.QsWindow.window
    popupWidth: 330
    sizeToContent: true
    showStem: false
    stemAlignment: "right"
    Item {
        width: 30
        height: parent.height
        SettingsIcon {
            anchors.centerIn: parent
            // Keep awake stays visible after the panel closes.
            color: QuickControls.keepAwake ? Design.barColor("warning") : root.dropdownOpen || ShellSettings.opened ? Design.barColor("accent") : Design.barColor("text")
        }
    }
    popupContent: QuickSettings {
        active: root.dropdownOpen
        onSettingsRequested: {
            root.dropdownOpen = false;
            Qt.callLater(ShellSettings.open);
        }
    }
}
