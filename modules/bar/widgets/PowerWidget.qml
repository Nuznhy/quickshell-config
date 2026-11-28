import QtQuick
import qs.components.ui as UI
import Quickshell
import qs.config
import qs.components.popup
import qs.modules.power
import qs.services.power

DropdownWidget {
    id: root
    barWindow: root.QsWindow.window
    popupWidth: 390
    sizeToContent: true
    showStem: false
    stemAlignment: "right"
    Accessible.name: PowerActions.busy ? "Power action in progress" : PowerActions.errorMessage ? "Power action failed. Open for details." : "Power menu"
    UI.Icon {
        width: 30
        height: Settings.barHeight
        size: Theme.fontSize
        name: PowerActions.errorMessage ? "warning" : "power"
        color: Design.barColor(PowerActions.busy ? "accent" : "danger")
    }
    popupContent: PowerMenu {
        active: root.dropdownOpen
        maximumHeight: Math.max(180, (root.barWindow?.screen?.height || 800) - Settings.barHeight - 80)
        busy: PowerActions.busy
        currentAction: PowerActions.currentAction
        failedAction: PowerActions.failedAction
        errorMessage: PowerActions.errorMessage
        onActionRequested: action => PowerActions.request(action)
        onClearErrorRequested: PowerActions.clearError()
        onDismissed: root.dropdownOpen = false
    }
    Connections {
        target: PowerActions
        function onCompleted(action) {
            root.dropdownOpen = false;
        }
    }
}
