pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.ui as UI

UI.ColumnLayout {
    id: root
    property string highlightedWidget: ""
    readonly property string monitor: Theme.connectedScreens[monitors.currentIndex]?.name || ""
    spacing: Design.space4
    UI.RowLayout {
        Layout.fillWidth: true
        UI.Text {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            text: root.highlightedWidget ? "Preview · " + BarLayout.entry(root.highlightedWidget).label : "Live bar preview · " + Theme.barPosition
            role: "label"
            color: Design.textSecondary
            elide: Text.ElideRight
        }
        UI.ComboBox {
            id: monitors
            Layout.preferredWidth: 160
            model: Theme.connectedScreens.map(screen => screen.name)
            Accessible.name: "Preview monitor"
        }
    }
    Rectangle {
        id: preview
        objectName: "appearance-bar-preview"
        Layout.fillWidth: true
        implicitHeight: 96
        radius: Design.radiusCard
        color: Design.background
        border.color: Design.border
        clip: true
        readonly property bool vertical: Theme.verticalBar
        readonly property real edge: 8 + Theme.barTopMargin * 0.25
        readonly property real ends: 8 + Theme.barSideMargin * 0.25
        readonly property bool barVisible: !root.monitor || Theme.barEnabled(root.monitor)
        UI.Text {
            anchors.centerIn: parent
            text: preview.barVisible ? (preview.vertical ? "Vertical bar" : "Horizontal bar") : "Bar hidden on this display"
            color: Design.textSecondary
            role: "caption"
        }
        Rectangle {
            id: sampleBar
            visible: preview.barVisible
            x: preview.vertical ? (Theme.barPosition === "left" ? preview.edge : preview.width - width - preview.edge) : preview.ends
            y: preview.vertical ? preview.ends : (Theme.barPosition === "top" ? preview.edge : preview.height - height - preview.edge)
            width: preview.vertical ? 30 : preview.width - preview.ends * 2
            height: preview.vertical ? preview.height - preview.ends * 2 : 26
            color: Qt.rgba(Design.surfaceRaised.r, Design.surfaceRaised.g, Design.surfaceRaised.b, Theme.barOpacity)
            radius: Math.min(Theme.barRadius, 13)
            border.color: Design.border
            Repeater {
                model: ["start", "center", "end"]
                delegate: Item {
                    id: group
                    required property string modelData
                    required property int index
                    readonly property var ids: BarLayout.ids(modelData).filter(id => BarLayout.isEnabled(id))
                    readonly property real extent: preview.vertical ? sampleBar.height : sampleBar.width
                    readonly property real slot: Math.min(preview.vertical ? 5 : 24, (extent / 3 - 6) / Math.max(1, ids.length))
                    x: preview.vertical ? 5 : (index === 0 ? 5 : index === 1 ? (extent - ids.length * slot) / 2 : extent - ids.length * slot - 5)
                    y: preview.vertical ? (index === 0 ? 5 : index === 1 ? (extent - ids.length * slot) / 2 : extent - ids.length * slot - 5) : 5
                    Repeater {
                        model: group.ids
                        delegate: Rectangle {
                            id: widget
                            required property string modelData
                            required property int index
                            x: preview.vertical ? 0 : index * group.slot
                            y: preview.vertical ? index * group.slot : 0
                            width: preview.vertical ? 20 : Math.max(1, group.slot - 2)
                            height: preview.vertical ? Math.max(1, group.slot - 1) : 16
                            radius: 2
                            color: root.highlightedWidget === modelData ? Design.accent : Design.textSecondary
                            opacity: root.highlightedWidget === modelData ? 1 : 0.55
                            ToolTip.visible: hover.hovered
                            ToolTip.text: BarLayout.entry(modelData).label
                            HoverHandler {
                                id: hover
                            }
                        }
                    }
                }
            }
        }
    }
}
