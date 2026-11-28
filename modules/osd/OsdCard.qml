pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui as UI

UI.MenuSurface {
    id: root
    property string kind: "volume"
    property int value: 0
    property bool muted: false
    property string label: "Volume"
    implicitWidth: 300
    implicitHeight: content.implicitHeight + Design.panelPadding * 2

    UI.ColumnLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Design.panelPadding
        spacing: Design.space4
        UI.RowLayout {
            Layout.fillWidth: true
            spacing: Design.space12
            UI.Icon {
                name: root.kind === "brightness" ? "brightness" : root.kind === "microphone" ? (root.muted ? "microphone-muted" : "microphone") : root.muted ? "volume-muted" : "volume-high"
                size: Design.iconLarge
                color: root.muted ? Design.textMuted : Design.accent
            }
            UI.Text {
                Layout.fillWidth: true
                text: root.label
                elide: Text.ElideRight
            }
            UI.Text {
                objectName: "osd-value"
                text: root.muted ? "Muted" : root.kind === "microphone" ? "On" : root.value + "%"
                color: root.muted ? Design.textMuted : Design.text
            }
        }
        UI.Slider {
            objectName: "osd-level"
            Layout.fillWidth: true
            from: 0
            to: 100
            value: root.muted ? 0 : Math.max(0, Math.min(100, root.value))
            showHandle: false
            focusPolicy: Qt.NoFocus
            hoverEnabled: false
            // The enclosing layer has an empty input region; this is display-only.
            Accessible.name: root.label
        }
    }
}
