import QtQuick
import qs.components.ui as UI
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services.monitoring
import qs.components.shared
import qs.components.popup
import qs.modules.monitoring

DropdownWidget {
    id: root
    barWindow: root.QsWindow.window
    readonly property var entries: SystemStats.metrics.filter(entry => Monitoring.mode(entry.id) !== "off")
    // Keep delegates alive while sample values change.
    readonly property string entryIds: JSON.stringify(entries.map(entry => entry.id))
    implicitWidth: cells.implicitWidth
    implicitHeight: Theme.verticalBar ? cells.implicitHeight : Settings.barHeight
    Layout.preferredHeight: implicitHeight
    popupWidth: Math.min(580, (barWindow?.screen?.width || 800) - 32)
    sizeToContent: true
    showStem: false
    rightClickEnabled: true
    onRightClicked: SystemStats.openBtop()
    UI.GridLayout {
        id: cells
        rows: Theme.verticalBar ? -1 : 1
        columns: Theme.verticalBar ? 1 : -1
        rowSpacing: Settings.widgetSpacing
        columnSpacing: Settings.widgetSpacing
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: JSON.parse(root.entryIds)
            delegate: MonitoringBarCell {
                id: cell
                required property string modelData
                readonly property var metric: SystemStats.metric(modelData) || ({
                        id: modelData,
                        label: "",
                        available: false,
                        reason: ""
                    })
                objectName: "monitoring-cell-" + modelData
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                longMode: Monitoring.mode(modelData) === "long"
                icon: SystemStats.icon(metric)
                text: SystemStats.format(metric)
                verticalText: metric.unit === "B" && metric.available ? (metric.value / 1073741824).toFixed(1) + "G\n/" + (metric.total / 1073741824).toFixed(1) + "G" : text
                widthText: metric.unit === "B" ? ((metric.total || 0) / 1073741824).toFixed(1).replace(/[0-9]/g, "8") + "/" + ((metric.total || 0) / 1073741824).toFixed(1).replace(/[0-9]/g, "8") + " GiB" : metric.unit === "W" ? "888.8 W" : "100 °C"
                available: !!metric.available
                value: metric.value || 0
                maximum: SystemStats.maximum(metric)
                Accessible.name: cell.metric.label
                Accessible.description: cell.metric.available ? SystemStats.format(cell.metric) : cell.metric.reason
            }
        }
        UI.Icon {
            visible: root.entries.length === 0
            text: "󰍹"
            color: Design.barColor("text")
            size: Theme.fontSize
            Layout.preferredHeight: Settings.barHeight
        }
    }
    popupContent: MonitoringCenter {
        active: root.dropdownOpen
        maximumHeight: Math.max(100, Math.min(650, (root.barWindow?.screen?.height || 800) - 110))
        onDismissed: root.dropdownOpen = false
    }
}
