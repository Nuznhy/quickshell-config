import QtQuick
import qs.config
import qs.kits.default as Default

Item {
    id: root
    readonly property var surface: parent.surface
    Rectangle {
        objectName: "widget-hover-background"
        anchors.fill: parent
        radius: root.surface.backgroundRadius
        color: root.surface.backgroundColor
        opacity: root.surface.backgroundOpacity
        border.color: root.surface.backgroundColor
        gradient: Gradient {
            orientation: root.surface.vertical ? Gradient.Horizontal : Gradient.Vertical
            GradientStop {
                position: 0
                color: Qt.tint(root.surface.backgroundColor, "#80ffffff")
            }
            GradientStop {
                position: 0.48
                color: root.surface.backgroundColor
            }
            GradientStop {
                position: 0.5
                color: Qt.tint(root.surface.backgroundColor, "#20000000")
            }
            GradientStop {
                position: 1
                color: root.surface.backgroundColor
            }
        }
    }
    Default.WidgetEdges {
        anchors.fill: parent
        surface: root.surface
    }
    Rectangle {
        objectName: "widget-focus-outline"
        anchors.fill: parent
        anchors.margins: Design.focusWidth / 2
        radius: root.surface.backgroundRadius
        color: "transparent"
        border.width: Design.focusWidth
        border.color: root.surface.hoverColor
        visible: root.surface.focused
    }
}
