pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components.shared
import qs.components.ui as UI
import qs.config
import qs.services.notifications
import qs.services.notifications as NotificationScripts
import qs.services.settings

FocusScope {
    id: root
    property bool active: false
    property int maximumHeight: 540
    property alias searchText: search.text
    property var expandedGroups: ({})
    readonly property var groups: NotificationScripts.NotificationRules.groups(Notifications.history, search.text)
    readonly property int matchCount: groups.reduce((count, group) => count + group.entries.length, 0)
    implicitHeight: content.implicitHeight
    signal dismissed

    function clearAll() {
        if (Design.reducedMotion || groupList.count === 0) {
            Notifications.clearHistory();
            return;
        }
        let end = 0;
        for (let index = 0; index < groupList.count; index++) {
            end = Math.max(end, groupList.itemAt(index).swipeAway(Math.min(index, 4) * 60));
        }
        clearTimer.interval = end;
        clearTimer.restart();
    }
    function setExpanded(key, value) {
        expandedGroups = Object.assign({}, expandedGroups, {
            [key]: value
        });
    }
    onActiveChanged: {
        Notifications.openPanels += active ? 1 : -1;
        if (active) {
            Notifications.markRead();
            Notifications.hidePopups();
            forceActiveFocus();
        } else {
            search.clear();
            if (clearTimer.running) {
                clearTimer.stop();
                Notifications.clearHistory();
            }
        }
    }
    Timer {
        id: clearTimer
        onTriggered: Notifications.clearHistory()
    }
    Component.onDestruction: {
        if (active) {
            Notifications.openPanels--;
        }
    }
    Keys.onEscapePressed: {
        if (search.text.length) {
            search.clear();
        } else {
            dismissed();
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.ControlModifier)) {
            search.forceActiveFocus();
            search.selectAll();
            event.accepted = true;
        }
    }
    Connections {
        target: Notifications
        function onOpenRequested() {
            if (root.active) {
                root.dismissed();
            }
        }
    }
    UI.ColumnLayout {
        id: content
        width: parent.width
        spacing: Design.space12
        UI.ColumnLayout {
            id: header
            Layout.fillWidth: true
            spacing: Design.space8
            UI.RowLayout {
                Layout.fillWidth: true
                UI.Text {
                    Layout.fillWidth: true
                    text: "Notifications"
                    role: "panel"
                    font.bold: true
                }
                UI.IconButton {
                    objectName: "notification-rules-open"
                    iconName: "settings"
                    Accessible.name: "Notification rules"
                    onClicked: {
                        ShellSettings.openNotifications();
                        root.dismissed();
                    }
                }
                UI.Button {
                    text: "Clear all"
                    enabled: Notifications.history.length > 0
                    onClicked: root.clearAll()
                }
            }
            UI.Card {
                Layout.fillWidth: true
                implicitHeight: quietRow.implicitHeight + Design.space16
                UI.RowLayout {
                    id: quietRow
                    anchors.fill: parent
                    anchors.margins: Design.space8
                    UI.ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Design.space4
                        UI.Text {
                            text: "Do Not Disturb"
                            role: "body"
                        }
                        UI.Text {
                            visible: Notifications.quietHoursActive
                            text: "Quiet hours are active"
                            color: Design.accent
                            role: "caption"
                        }
                    }
                    ControlSwitch {
                        Accessible.name: "Manual Do Not Disturb"
                        value: Notifications.doNotDisturb
                        onChangeRequested: value => Notifications.setDoNotDisturb(value)
                    }
                }
            }
            UI.TextField {
                id: search
                objectName: "notification-search"
                Layout.fillWidth: true
                placeholderText: "Search notifications…"
                Accessible.name: "Search notification history"
                onTextChanged: scroll.contentItem.contentY = 0
            }
            UI.HelperText {
                Layout.fillWidth: true
                visible: Notifications.errorMessage.length > 0
                text: Notifications.errorMessage
                color: Design.danger
                wrapMode: Text.Wrap
            }
            UI.Text {
                text: (search.text.trim() ? "RESULTS" : "RECENT") + "  ·  " + root.matchCount
                color: Design.textMuted
                role: "caption"
                font.letterSpacing: 1
            }
        }
        Item {
            Layout.fillWidth: true
            implicitHeight: 110
            visible: root.groups.length === 0
            UI.Text {
                anchors.centerIn: parent
                text: search.text.trim() ? "No matching notifications" : "You're all caught up"
                color: Design.textSecondary
                role: "body"
            }
        }
        UI.ScrollView {
            id: scroll
            objectName: "notification-history-scroll"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(cards.implicitHeight, Math.max(100, root.maximumHeight - header.implicitHeight - Design.space12))
            visible: root.groups.length > 0
            contentWidth: availableWidth
            clip: true
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            Column {
                id: cards
                width: scroll.availableWidth
                spacing: Design.space16
                Repeater {
                    id: groupList
                    model: root.groups
                    NotificationGroup {
                        required property var modelData
                        objectName: "notification-group-" + modelData.key
                        width: cards.width
                        group: modelData
                        expanded: root.expandedGroups[group.key] === true
                        searching: search.text.trim().length > 0
                        onExpansionRequested: value => root.setExpanded(group.key, value)
                    }
                }
            }
        }
    }
}
