pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components.ui as UI
import qs.components.shared
import qs.config
import qs.services.calendar

UI.ColumnLayout {
    id: root
    property bool active: false
    property string editingId: ""
    signal backRequested
    spacing: Design.space16
    function clearEditor() {
        feedUrl.clear();
        feedName.clear();
        editingId = "";
    }
    onActiveChanged: if (!active)
        clearEditor()
    onVisibleChanged: if (!visible)
        clearEditor()

    UI.RowLayout {
        Layout.fillWidth: true
        UI.IconButton {
            text: "‹"
            Accessible.name: "Back to bar layout"
            onClicked: {
                root.clearEditor();
                root.backRequested();
            }
        }
        UI.Text {
            text: "Clock and calendar"
            role: "panel"
        }
    }
    UI.RowLayout {
        Layout.fillWidth: true
        UI.FieldLabel {
            Layout.fillWidth: true
            text: "Show iCalendar events"
        }
        UI.Switch {
            Accessible.name: "Show iCalendar events"
            checked: CalendarFeed.enabled
            enabled: CalendarFeed.ready && !CalendarFeed.busy
            onToggled: CalendarFeed.enabled = checked
        }
    }
    SettingsSection {
        title: "Calendars"
        description: "Combine up to eight calendars. Each private HTTPS address is stored separately in your keyring."
        Repeater {
            model: CalendarFeed.feeds
            UI.RowLayout {
                id: feedRow
                required property var modelData
                Layout.fillWidth: true
                UI.CheckBox {
                    Layout.fillWidth: true
                    text: feedRow.modelData?.name || "Calendar"
                    checked: feedRow.modelData?.enabled || false
                    enabled: !CalendarFeed.busy
                    Accessible.name: "Include " + text
                    onToggled: CalendarFeed.setFeedEnabled(feedRow.modelData.id, checked)
                }
                UI.Button {
                    text: "Edit"
                    enabled: !CalendarFeed.busy
                    Accessible.name: "Edit " + (feedRow.modelData?.name || "calendar")
                    onClicked: {
                        root.editingId = feedRow.modelData.id;
                        feedName.text = feedRow.modelData.name;
                        feedUrl.clear();
                        feedUrl.forceActiveFocus();
                    }
                }
                UI.Button {
                    objectName: "calendar-feed-remove"
                    text: "Remove"
                    enabled: CalendarFeed.ready && !CalendarFeed.busy
                    Accessible.name: "Remove " + (feedRow.modelData?.name || "calendar")
                    onClicked: {
                        root.clearEditor();
                        CalendarFeed.forget(feedRow.modelData.id);
                    }
                }
            }
        }
        UI.FieldLabel {
            text: root.editingId ? "Edit calendar" : "Add a calendar"
        }
        UI.TextField {
            id: feedName
            objectName: "calendar-feed-name"
            Layout.fillWidth: true
            placeholderText: "Calendar name, e.g. Work"
            maximumLength: 100
            enabled: !CalendarFeed.busy
            Accessible.name: "Calendar name"
        }
        UI.TextField {
            id: feedUrl
            objectName: "calendar-feed-url"
            Layout.fillWidth: true
            placeholderText: root.editingId ? "Leave blank to keep the saved address" : "Paste HTTPS iCal URL"
            echoMode: TextInput.Password
            passwordMaskDelay: 0
            maximumLength: 8192
            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
            enabled: !CalendarFeed.busy
            Accessible.name: "Private iCalendar address"
            onAccepted: saveFeed.clicked()
        }
        UI.RowLayout {
            Layout.fillWidth: true
            UI.Button {
                id: saveFeed
                objectName: "calendar-feed-save"
                text: root.editingId ? "Save calendar" : "Add calendar"
                enabled: CalendarFeed.ready && !CalendarFeed.busy && (feedUrl.length > 0 || !!root.editingId) && (!!root.editingId || CalendarFeed.feeds.length < 8)
                onClicked: {
                    if (CalendarFeed.save(feedUrl.text, feedName.text, root.editingId))
                        root.clearEditor();
                }
            }
            UI.Button {
                text: "Cancel"
                visible: !!root.editingId
                onClicked: root.clearEditor()
            }
        }
        UI.HelperText {
            Layout.fillWidth: true
            text: "Use a private HTTPS iCalendar subscription address. Stored addresses are never displayed again. Removing a calendar does not revoke its address at the provider."
            wrapMode: Text.WordWrap
        }
    }
    SettingsSection {
        title: "Agenda and reminders"
        description: "The clock popup includes the selected day and an upcoming agenda for the next 14 days."
        UI.RowLayout {
            Layout.fillWidth: true
            UI.FieldLabel {
                Layout.fillWidth: true
                text: "Show next meeting on the bar"
                wrapMode: Text.WordWrap
            }
            UI.Switch {
                objectName: "calendar-next-meeting"
                checked: CalendarFeed.showNextMeeting
                enabled: CalendarFeed.ready
                Accessible.name: "Show next meeting on the bar"
                onToggled: CalendarFeed.showNextMeeting = checked
            }
        }
        UI.RowLayout {
            Layout.fillWidth: true
            UI.FieldLabel {
                Layout.fillWidth: true
                text: "Meeting reminders"
            }
            UI.Switch {
                objectName: "calendar-reminders"
                checked: CalendarFeed.remindersEnabled
                enabled: CalendarFeed.ready
                Accessible.name: "Enable meeting reminders"
                onToggled: CalendarFeed.remindersEnabled = checked
            }
        }
        UI.ComboBox {
            objectName: "calendar-reminder-minutes"
            Layout.fillWidth: true
            model: ["1 minute before", "5 minutes before", "10 minutes before", "15 minutes before", "30 minutes before", "1 hour before"]
            currentIndex: [1, 5, 10, 15, 30, 60].indexOf(CalendarFeed.reminderMinutes)
            enabled: CalendarFeed.ready && CalendarFeed.remindersEnabled
            Accessible.name: "Remind me before meetings"
            onActivated: index => CalendarFeed.reminderMinutes = [1, 5, 10, 15, 30, 60][index]
        }
        UI.HelperText {
            Layout.fillWidth: true
            text: "Either option keeps enabled calendars updated every five minutes while the popup is closed. Turning off both returns to fetching only while viewing the calendar. Reminders follow DND and quiet hours; all-day events and events marked free do not trigger reminders."
            wrapMode: Text.WordWrap
        }
        UI.HelperText {
            Layout.fillWidth: true
            visible: !!CalendarAgenda.errorMessage
            text: CalendarAgenda.errorMessage
            color: Design.warning
            wrapMode: Text.WordWrap
        }
        UI.Button {
            text: "Refresh agenda"
            enabled: CalendarAgenda.active && !CalendarAgenda.loading
            onClicked: CalendarAgenda.refresh()
        }
    }
    UI.HelperText {
        Layout.fillWidth: true
        visible: CalendarFeed.busy || CalendarFeed.message.length > 0
        text: CalendarFeed.busy ? "Waiting for keyring… Unlock it if prompted." : CalendarFeed.message
        wrapMode: Text.WordWrap
        color: CalendarFeed.failed ? Design.warning : Design.textSecondary
    }
    UI.Button {
        text: "Retry saving preferences"
        visible: CalendarFeed.failed
        onClicked: CalendarFeed.persist()
    }
}
