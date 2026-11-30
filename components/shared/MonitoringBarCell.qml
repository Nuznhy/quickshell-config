import QtQuick
import qs.components.ui as UI
import qs.config

Item {
    id: root
    required property string icon
    required property string text
    property string verticalText: text
    property string widthText: "100 °C"
    property bool longMode: true
    property bool available: true
    property real value: 0
    property real maximum: 100
    property real verticalWidth: 48
    implicitWidth: Theme.verticalBar ? Math.max(26, longMode ? verticalWidth : 26) : longMode ? Math.max(74, labelMetrics.advanceWidth + 26) : 38
    implicitHeight: Theme.verticalBar ? (longMode ? Math.max(62, Theme.fontSize + 44) : Math.max(36, Theme.fontSize + 10)) : Settings.barHeight

    TextMetrics {
        id: labelMetrics
        font.family: Theme.barFontFamily
        font.pixelSize: Theme.fontSize
        text: root.widthText
    }
    UI.Icon {
        x: Theme.verticalBar ? (parent.width - width) / 2 : 0
        y: Theme.verticalBar ? 0 : (parent.height - height) / 2 - 3
        text: root.icon
        color: Design.barColor("text")
        size: Theme.fontSize
    }
    UI.Text {
        objectName: "monitoring-value"
        role: "bar"
        visible: root.longMode
        x: Theme.verticalBar ? 0 : 24
        y: Theme.verticalBar ? Math.max(23, Theme.fontSize + 5) : (parent.height - height) / 2 - 3
        width: Theme.verticalBar ? parent.width : parent.width - 24
        text: Theme.verticalBar ? root.verticalText : root.text
        horizontalAlignment: Theme.verticalBar ? Text.AlignHCenter : Text.AlignLeft
        color: root.available ? Design.barColor("text") : Design.barColor("textSecondary")
        font.family: Theme.barFontFamily
        font.pixelSize: Theme.verticalBar ? Math.min(12, Theme.fontSize) : Theme.fontSize
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.verticalBar ? 0 : 4
        width: parent.width
        height: 3
        radius: Design.radiusSmall
        color: Design.barColor("border")
        Rectangle {
            objectName: "monitoring-level"
            width: parent.width * (root.available ? Math.max(0, Math.min(1, root.value / Math.max(1, root.maximum))) : 0)
            height: parent.height
            radius: Design.radiusSmall
            color: Design.barColor("accent")
            Behavior on width {
                NumberAnimation {
                    duration: Design.motionDuration(180)
                }
            }
        }
    }
}
