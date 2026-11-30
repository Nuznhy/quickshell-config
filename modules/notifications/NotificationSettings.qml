pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components.shared
import qs.components.ui as UI
import qs.config
import qs.services.notifications
import qs.services.notifications as NotificationScripts

UI.ColumnLayout {
    id: root
    spacing: Design.space16
    enabled: Notifications.ready
    readonly property var hours: Notifications.rules.quietHours

    component TimeField: UI.ColumnLayout {
        id: field
        required property string label
        required property string setting
        readonly property int minutes: root.hours[setting]
        Layout.fillWidth: true
        UI.FieldLabel {
            text: field.label
        }
        UI.TextField {
            id: input
            objectName: "notification-quiet-" + field.setting
            Layout.fillWidth: true
            Accessible.name: field.label + " in 24-hour time"
            text: NotificationScripts.NotificationRules.timeText(field.minutes)
            placeholderText: "HH:MM"
            maximumLength: 5
            selectByMouse: true
            validator: RegularExpressionValidator {
                regularExpression: /([01]\d|2[0-3]):[0-5]\d/
            }
            invalid: !acceptableInput
            function commit() {
                const value = NotificationScripts.NotificationRules.parseTime(text);
                if (value >= 0) {
                    Notifications.setQuietHours(field.setting, value);
                }
                text = NotificationScripts.NotificationRules.timeText(field.minutes);
            }
            onEditingFinished: commit()
            onActiveFocusChanged: if (!activeFocus)
                commit()
            Connections {
                target: field
                function onMinutesChanged() {
                    if (!input.activeFocus) {
                        input.text = NotificationScripts.NotificationRules.timeText(field.minutes);
                    }
                }
            }
        }
    }

    UI.Text {
        text: "Notifications"
        role: "page"
        font.bold: true
    }
    UI.HelperText {
        Layout.fillWidth: true
        text: "History is stacked by application, newest first. Open a stack to see each notification, or search by app, title, or message."
        wrapMode: Text.WordWrap
    }
    SettingsSection {
        title: "Do Not Disturb"
        description: "Keep notifications in history without showing banners."
        UI.RowLayout {
            Layout.fillWidth: true
            UI.FieldLabel {
                Layout.fillWidth: true
                text: "Enable manually"
            }
            UI.Switch {
                objectName: "notification-manual-dnd"
                checked: Notifications.doNotDisturb
                Accessible.name: "Manual Do Not Disturb"
                onToggled: Notifications.setDoNotDisturb(checked)
            }
        }
        UI.RowLayout {
            Layout.fillWidth: true
            UI.FieldLabel {
                Layout.fillWidth: true
                text: "Allow urgent notifications"
                wrapMode: Text.WordWrap
            }
            UI.Switch {
                objectName: "notification-allow-urgent"
                checked: Notifications.rules.allowUrgent
                Accessible.name: "Allow urgent notifications through Do Not Disturb and quiet hours"
                onToggled: Notifications.setRules({
                    allowUrgent: checked
                })
            }
        }
        UI.HelperText {
            Layout.fillWidth: true
            text: "Applies to notifications an app marks as critical, during manual DND and quiet hours. Muted apps always stay silent."
            wrapMode: Text.WordWrap
        }
    }
    SettingsSection {
        title: "Quiet hours"
        description: "Use local time. Overnight schedules continue into the following morning."
        UI.RowLayout {
            Layout.fillWidth: true
            UI.FieldLabel {
                Layout.fillWidth: true
                text: Notifications.quietHoursActive ? "Schedule · active now" : "Enable schedule"
            }
            UI.Switch {
                objectName: "notification-quiet-enabled"
                checked: root.hours.enabled
                Accessible.name: "Schedule quiet hours"
                onToggled: Notifications.setQuietHours("enabled", checked)
            }
        }
        UI.GridLayout {
            Layout.fillWidth: true
            columns: width >= 400 ? 2 : 1
            uniformCellWidths: true
            columnSpacing: Design.space16
            enabled: root.hours.enabled
            TimeField {
                label: "From"
                setting: "start"
            }
            TimeField {
                label: "Until"
                setting: "end"
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: Design.space4
            enabled: root.hours.enabled
            Repeater {
                model: [
                    {
                        day: 1,
                        name: "Mon"
                    },
                    {
                        day: 2,
                        name: "Tue"
                    },
                    {
                        day: 3,
                        name: "Wed"
                    },
                    {
                        day: 4,
                        name: "Thu"
                    },
                    {
                        day: 5,
                        name: "Fri"
                    },
                    {
                        day: 6,
                        name: "Sat"
                    },
                    {
                        day: 0,
                        name: "Sun"
                    }
                ]
                UI.Button {
                    required property var modelData
                    objectName: "notification-quiet-day-" + modelData.day
                    text: modelData.name
                    highlighted: root.hours.days.includes(modelData.day)
                    Accessible.checkable: true
                    Accessible.checked: highlighted
                    Accessible.name: "Start quiet hours on " + modelData.name
                    onClicked: {
                        const days = root.hours.days.filter(day => day !== modelData.day);
                        if (!highlighted) {
                            days.push(modelData.day);
                        }
                        Notifications.setQuietHours("days", days);
                    }
                }
            }
        }
        UI.HelperText {
            Layout.fillWidth: true
            text: !root.hours.days.length ? "Choose at least one day to run the schedule." : root.hours.start === root.hours.end ? "Matching times silence a full 24 hours starting on each selected day." : "Days select when quiet hours begin. Manual DND stays on until you turn it off."
            wrapMode: Text.WordWrap
        }
    }
    SettingsSection {
        title: "Applications"
        description: "Mute banners from individual apps while keeping their history. You can also mute an app from its notification stack."
        UI.HelperText {
            visible: Notifications.applications.length === 0
            text: "Apps appear here after they send a notification."
        }
        Repeater {
            model: Notifications.applications
            UI.RowLayout {
                id: appRow
                required property var modelData
                Layout.fillWidth: true
                UI.Text {
                    Layout.fillWidth: true
                    text: appRow.modelData?.name || ""
                    textFormat: Text.PlainText
                    role: "body"
                    elide: Text.ElideRight
                }
                UI.Button {
                    text: Notifications.isAppMuted(appRow.modelData?.key || "") ? "Unmute" : "Mute"
                    Accessible.name: text + " " + (appRow.modelData?.name || "")
                    onClicked: Notifications.setAppMuted(appRow.modelData.key, appRow.modelData.name, !Notifications.isAppMuted(appRow.modelData.key))
                }
            }
        }
    }
    UI.HelperText {
        Layout.fillWidth: true
        visible: Notifications.errorMessage.length > 0
        text: Notifications.errorMessage
        color: Design.danger
        wrapMode: Text.WordWrap
    }
    UI.Button {
        text: "Retry saving"
        visible: Notifications.errorMessage.length > 0
        onClicked: Notifications.save()
    }
}
