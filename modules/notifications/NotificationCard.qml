pragma ComponentBehavior: Bound
import QtQuick
import qs.components.shared
import qs.components.ui as UI
import QtQuick.Layouts
import Quickshell.Widgets
import qs.config
import qs.services.notifications

UI.Card {
    id: root
    required property var entry
    property bool toast: false
    property bool compact: false
    property bool stacked: false
    property int groupCount: 1
    // 0 tucks the card under its group's stack, 1 leaves it in place.
    property real reveal: 1
    property real revealOffset: 0
    property real swipeProgress: 0
    property bool dismissAfterSwipe: false
    readonly property real swipeX: swipeProgress * (width + Design.space24)
    readonly property int swipeDuration: Design.motionDuration(220)
    implicitHeight: content.implicitHeight + Design.panelPadding * 2

    border.color: entry.urgency === 2 ? Design.danger : Design.border
    opacity: reveal * (1 - swipeProgress)
    scale: 0.94 + 0.06 * reveal
    transform: Translate {
        x: root.swipeX
        y: root.revealOffset * (1 - root.reveal)
    }
    signal dismissed
    signal expandRequested
    signal swipedAway

    function swipeAway(delay) {
        swipeDelay.duration = delay;
        swipeOut.restart();
    }
    function swipeIn() {
        swipeProgress = 1;
        swipeBack.restart();
    }
    function dismiss() {
        if (Design.reducedMotion) {
            dismissed();
            return;
        }
        dismissAfterSwipe = true;
        swipeAway(0);
    }
    onSwipedAway: {
        if (dismissAfterSwipe) {
            dismissed();
        }
    }
    activeFocusOnTab: stacked || activeFocus
    Accessible.role: stacked ? Accessible.Button : Accessible.Grouping
    Accessible.name: stacked ? entry.appName + ", " + groupCount + " notifications. Expand group" : entry.summary
    Accessible.onPressAction: if (stacked)
        expandRequested()
    Keys.onReturnPressed: if (stacked)
        expandRequested()
    Keys.onSpacePressed: if (stacked)
        expandRequested()
    border.width: activeFocus ? Design.focusWidth : Design.borderWidth

    SequentialAnimation {
        id: swipeOut
        PauseAnimation {
            id: swipeDelay
        }
        NumberAnimation {
            target: root
            property: "swipeProgress"
            to: 1
            duration: root.swipeDuration
            easing.type: Easing.InCubic
        }
        ScriptAction {
            script: root.swipedAway()
        }
    }
    NumberAnimation {
        id: swipeBack
        target: root
        property: "swipeProgress"
        to: 0
        duration: root.swipeDuration
        easing.type: Easing.OutCubic
    }
    MouseArea {
        anchors.fill: parent
        enabled: root.stacked
        cursorShape: Qt.PointingHandCursor
        onClicked: root.expandRequested()
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.toast)
                Notifications.setHovered(root.entry.key, hovered);
        }
    }
    Component.onDestruction: {
        if (toast)
            Notifications.setHovered(entry.key, false);
    }
    UI.ColumnLayout {
        id: content
        x: Design.panelPadding
        y: Design.panelPadding
        width: parent.width - Design.panelPadding * 2
        spacing: Design.space8
        UI.RowLayout {
            Layout.fillWidth: true
            spacing: Design.space8
            IconImage {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                source: Notifications.iconSource(root.entry.icon, root.entry.desktopEntry, root.entry.appName)
            }
            UI.Text {
                Layout.fillWidth: true
                text: root.entry.appName
                textFormat: Text.PlainText
                color: Design.textSecondary
                font.family: Design.fontFamily
                role: "label"
                elide: Text.ElideRight
            }
            Rectangle {
                visible: !root.entry.read && !root.toast
                implicitWidth: 6
                implicitHeight: 6
                radius: Design.radiusSmall
                color: Design.accent
            }
            UI.Text {
                text: Qt.formatDateTime(new Date(root.entry.timestamp), "d MMM, hh:mm")
                color: Design.textMuted
                font.family: Design.fontFamily
                role: "caption"
            }
            UI.IconButton {
                visible: !root.stacked
                text: "×"
                implicitWidth: 24
                implicitHeight: Design.compactHeight
                leftPadding: 0
                rightPadding: 0
                Accessible.name: root.toast ? "Dismiss notification" : "Remove from history"
                onClicked: root.dismiss()
            }
        }
        UI.Text {
            Layout.fillWidth: true
            text: root.entry.summary
            textFormat: Text.PlainText
            color: Design.text
            font.family: Design.fontFamily
            role: "body"
            font.bold: true
            wrapMode: Text.Wrap
            maximumLineCount: root.toast || root.compact ? 2 : 8
            elide: Text.ElideRight
        }
        UI.Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.entry.body
            textFormat: Text.PlainText
            color: Design.textSecondary
            font.family: Design.fontFamily
            role: "body"
            wrapMode: Text.Wrap
            maximumLineCount: root.compact ? 2 : root.toast ? 4 : 100
            elide: Text.ElideRight
        }
        Flow {
            Layout.fillWidth: true
            visible: !root.stacked && root.entry.actions.length > 0
            spacing: Design.space4
            Repeater {
                model: root.entry.actions
                NotificationButton {
                    required property var modelData
                    text: modelData.identifier === "default" ? "Open" : modelData.text
                    width: Math.min(implicitWidth, content.width)
                    onClicked: Notifications.invoke(root.entry.key, modelData.identifier)
                }
            }
        }
        UI.Text {
            visible: root.stacked
            text: root.groupCount + " notifications  ·  Click to expand"
            color: Design.accent
            role: "caption"
        }
    }
}
