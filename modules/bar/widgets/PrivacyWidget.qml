import QtQuick
import QtQuick.Controls as Controls
import qs.components.ui as UI
import qs.config
import qs.services.audio

// Shown only while an application captures the microphone, a camera, or the screen.
Item {
    id: root
    visible: Privacy.active
    implicitWidth: Math.max(30, icons.implicitWidth + 8)
    implicitHeight: Theme.verticalBar ? Math.max(Settings.barHeight, icons.implicitHeight + 8) : Settings.barHeight
    Accessible.role: Accessible.Indicator
    Accessible.name: Privacy.summary
    HoverHandler {
        id: hover
    }
    Controls.ToolTip.visible: hover.hovered
    Controls.ToolTip.text: Privacy.summary

    Grid {
        id: icons
        anchors.centerIn: parent
        columns: Theme.verticalBar ? 1 : 3
        spacing: Design.space8
        UI.Icon {
            visible: Privacy.microphoneApps.length > 0
            name: "microphone"
            size: Theme.fontSize
            color: Design.barColor("warning")
        }
        UI.Icon {
            visible: Privacy.cameraApps.length > 0
            name: "camera"
            size: Theme.fontSize
            color: Design.barColor("warning")
        }
        UI.Icon {
            visible: Privacy.screenApps.length > 0
            name: "display"
            size: Theme.fontSize
            color: Design.barColor("warning")
        }
    }
}
