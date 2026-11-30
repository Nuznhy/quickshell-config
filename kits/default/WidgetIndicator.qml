import QtQuick
import qs.config

Item {
    id: visual
    readonly property var root: parent.surface
    Rectangle {
        objectName: "widget-hover-background"
        anchors.fill: parent
        radius: root.backgroundRadius
        color: root.backgroundColor
        opacity: root.backgroundOpacity
    }
    WidgetEdges {
        anchors.fill: parent
        surface: root
    }
    Rectangle {
        objectName: "widget-focus-outline"
        anchors.fill: parent
        anchors.margins: Design.focusWidth / 2
        radius: root.backgroundRadius
        color: "transparent"
        border.width: Design.focusWidth
        border.color: root.hoverColor
        visible: root.focused
    }
}
