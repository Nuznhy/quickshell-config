import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components.shared
import qs.components.popup
import qs.services.liquidctl
import qs.modules.liquidctl

DropdownWidget {
    id: root
    barWindow: root.QsWindow.window
    visible: Liquidctl.installed
    implicitWidth: cell.implicitWidth
    implicitHeight: Theme.verticalBar ? cell.implicitHeight : Settings.barHeight
    Layout.preferredHeight: implicitHeight
    popupWidth: Math.min(420, (barWindow?.screen?.width || 800) - 32)
    sizeToContent: true
    showStem: false
    onVisibleChanged: {
        if (!visible)
            dropdownOpen = false;
    }
    Accessible.name: "Water cooler"
    Accessible.description: Liquidctl.errorMessage || Liquidctl.format(Liquidctl.reading("Liquid temperature"))
    MonitoringBarCell {
        id: cell
        objectName: "cooler-temperature"
        readonly property var temperature: Liquidctl.reading("Liquid temperature")
        icon: "󰖌"
        text: Liquidctl.format(temperature)
        widthText: "100.0 °C"
        verticalWidth: 60
        available: temperature !== undefined && typeof temperature.value === "number" && Number.isFinite(temperature.value)
        value: available ? temperature.value : 0
        maximum: 100
    }
    popupContent: LiquidctlCenter {
        active: root.dropdownOpen
        maximumHeight: Math.max(100, Math.min(600, (root.barWindow?.screen?.height || 800) - 110))
        onDismissed: root.dropdownOpen = false
    }
}
