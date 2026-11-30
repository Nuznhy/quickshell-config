pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui as UI
import qs.components.shared
import qs.services.diagnostics
import qs.services.display
import qs.services.audio
import qs.services.network
import qs.services.brightness
import qs.services.battery
import qs.services.quicksettings
import qs.services.monitoring
import qs.services.liquidctl
import qs.services.bluetooth
import qs.services.clipboard
import qs.services.notifications
import qs.services.appearance
import qs.services.calendar
import qs.services.power
import qs.services.wallpaper

UI.ColumnLayout {
    id: root
    spacing: Design.space16
    readonly property var serviceRows: [
        {
            name: "Display mirroring",
            available: DisplayMode.available,
            error: DisplayMode.errorMessage,
            detail: DisplayMode.reason,
            lastSuccess: DisplayMode.lastSuccess,
            refresh: () => DisplayMode.refresh()
        },
        {
            name: "Desktop / TV",
            available: DesktopTv.available,
            error: DesktopTv.errorMessage,
            detail: DesktopTv.reason,
            lastSuccess: DesktopTv.lastSuccess,
            refresh: () => DesktopTv.refresh()
        },
        {
            name: "Audio",
            available: Audio.available,
            error: Audio.errorMessage,
            lastSuccess: Audio.lastSuccess,
            refresh: () => Audio.refresh()
        },
        {
            name: "Network",
            available: NetworkState.available,
            error: NetworkState.statusError || NetworkState.errorMessage,
            lastSuccess: NetworkState.lastSuccess,
            refresh: () => NetworkState.refresh()
        },
        {
            name: "Brightness",
            available: Brightness.displays.some(display => display.supported),
            error: Brightness.statusError || Brightness.errorMessage,
            lastSuccess: Brightness.lastSuccess,
            refresh: () => Brightness.refresh()
        },
        {
            name: "Battery",
            available: BatteryState.present,
            error: BatteryState.statusError || BatteryState.errorMessage,
            lastSuccess: BatteryState.lastSuccess,
            refresh: () => BatteryState.refresh()
        },
        {
            name: "Night Shift",
            available: QuickControls.available,
            error: QuickControls.errorMessage || QuickControls.settingsError,
            lastSuccess: QuickControls.lastSuccess,
            refresh: () => QuickControls.refresh()
        },
        {
            name: "System information",
            available: Object.keys(SystemInfo.details).length > 0,
            error: SystemInfo.errorMessage || SystemInfo.updateError,
            lastSuccess: SystemInfo.lastSuccess,
            refresh: () => SystemInfo.refresh(false)
        },
        {
            name: "Monitoring",
            available: SystemStats.lastSuccess > 0,
            error: SystemStats.errorMessage || SystemStats.launchError,
            lastSuccess: SystemStats.lastSuccess,
            refresh: () => SystemStats.restart()
        },
        {
            name: "Water cooler",
            available: Liquidctl.installed,
            error: Liquidctl.errorMessage || Liquidctl.actionError,
            lastSuccess: Liquidctl.lastSuccess,
            detail: Liquidctl.enabled ? "" : "Widget disabled; only installation is checked.",
            refresh: () => Liquidctl.enabled ? Liquidctl.refresh() : Liquidctl.probe()
        },
        {
            name: "Bluetooth",
            available: BluetoothState.available,
            error: BluetoothState.errorMessage,
            detail: "Updated by device events."
        },
        {
            name: "Clipboard",
            available: Clipboard.ready,
            error: Clipboard.errorMessage,
            refresh: () => Clipboard.retry()
        },
        {
            name: "Notifications",
            available: Notifications.ready,
            error: Notifications.errorMessage
        },
        {
            name: "Application themes",
            available: AppTheming.ready,
            error: AppTheming.errorMessage || AppTheming.targets.filter(target => target.state === "error").map(target => target.name + ": " + (target.message || "Theme update failed.")).join("\n")
        },
        {
            name: "Fonts",
            error: SystemFonts.errorMessage
        },
        {
            name: "Calendar feeds and reminders",
            available: CalendarFeed.activeFeeds.length > 0,
            error: (CalendarFeed.failed ? CalendarFeed.message : "") || CalendarAgenda.errorMessage,
            lastSuccess: CalendarAgenda.lastSuccess,
            refresh: CalendarAgenda.active ? () => CalendarAgenda.refresh() : undefined,
            detail: !CalendarFeed.enabled ? "Calendars are disabled." : CalendarFeed.showNextMeeting || CalendarFeed.remindersEnabled ? "Enabled calendars refresh in the background every five minutes." : "Events refresh only while viewing the calendar."
        },
        {
            name: "Wallpaper colors",
            error: WallpaperTheme.errorMessage
        },
        {
            name: "Power actions",
            error: PowerActions.errorMessage
        },
        {
            name: "Saved preferences",
            available: Theme.ready && BarLayout.ready,
            error: [Theme.errorMessage, BarLayout.errorMessage, WorkspaceAppearance.errorMessage, Monitoring.errorMessage].filter(Boolean).join("\n")
        }
    ]
    readonly property int issueCount: serviceRows.filter(row => !!row.error).length

    function lastRead(value) {
        return value > 0 ? "Last successful read: " + Qt.formatDateTime(new Date(value), "yyyy-MM-dd hh:mm:ss") : "No successful read this session";
    }
    function refreshChecks() {
        Diagnostics.refresh();
        for (const row of serviceRows) {
            if (row.refresh)
                row.refresh();
        }
    }
    Component.onCompleted: Diagnostics.refresh()

    UI.RowLayout {
        Layout.fillWidth: true
        UI.Text {
            Layout.fillWidth: true
            text: "Diagnostics"
            role: "page"
            font.bold: true
        }
        UI.Button {
            objectName: "diagnostics-refresh"
            text: "Refresh checks"
            busy: Diagnostics.busy
            onClicked: root.refreshChecks()
        }
    }
    UI.Text {
        Layout.fillWidth: true
        text: root.issueCount ? root.issueCount + " services report an issue. Details and status checks are below." : "No reported service errors. Unavailable features may need hardware, configuration, or optional dependencies."
        wrapMode: Text.WordWrap
        color: root.issueCount ? Design.warning : Design.textSecondary
    }
    SettingsSection {
        title: "Services"
        description: "Current service state. Refresh checks reads status; it does not repeat failed device or power actions."
        Repeater {
            model: root.serviceRows.length
            delegate: UI.Card {
                id: serviceCard
                required property int index
                readonly property var modelData: root.serviceRows[index]
                objectName: "diagnostic-service-" + index
                Layout.fillWidth: true
                implicitHeight: serviceContent.implicitHeight + Design.space24
                UI.ColumnLayout {
                    id: serviceContent
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: Design.space12
                    spacing: Design.space4
                    UI.RowLayout {
                        Layout.fillWidth: true
                        UI.Text {
                            Layout.fillWidth: true
                            text: serviceCard.modelData.name
                            font.bold: true
                            wrapMode: Text.WordWrap
                        }
                        UI.Text {
                            text: serviceCard.modelData.error ? "Issue" : serviceCard.modelData.available === undefined ? "No reported errors" : serviceCard.modelData.available ? "Available" : "Unavailable"
                            color: serviceCard.modelData.error ? Design.warning : Design.textSecondary
                            role: "caption"
                        }
                        UI.Button {
                            visible: !!serviceCard.modelData.refresh
                            text: serviceCard.modelData.error ? "Retry check" : "Refresh"
                            Accessible.name: text + " · " + serviceCard.modelData.name
                            onClicked: serviceCard.modelData.refresh()
                        }
                    }
                    UI.Text {
                        Layout.fillWidth: true
                        visible: !!text
                        text: serviceCard.modelData.error || serviceCard.modelData.detail || ""
                        textFormat: Text.PlainText
                        wrapMode: Text.WordWrap
                        color: serviceCard.modelData.error ? Design.warning : Design.textSecondary
                    }
                    UI.Text {
                        Layout.fillWidth: true
                        visible: serviceCard.modelData.lastSuccess !== undefined
                        text: root.lastRead(serviceCard.modelData.lastSuccess)
                        role: "caption"
                        color: Design.textSecondary
                    }
                }
            }
        }
    }
    SettingsSection {
        title: "Dependencies"
        description: "Installed commands and Python modules. Missing optional tools only affect the features listed; installation does not confirm service or device access."
        UI.Text {
            Layout.fillWidth: true
            objectName: "diagnostics-dependency-status"
            text: Diagnostics.errorMessage || (Diagnostics.busy ? "Checking dependencies…" : root.lastRead(Diagnostics.lastSuccess))
            wrapMode: Text.WordWrap
            color: Diagnostics.errorMessage ? Design.warning : Design.textSecondary
        }
        Repeater {
            model: Diagnostics.dependencies
            delegate: UI.RowLayout {
                required property var modelData
                Layout.fillWidth: true
                UI.Text {
                    Layout.fillWidth: true
                    text: parent.modelData.name + " · " + parent.modelData.feature
                    wrapMode: Text.WordWrap
                }
                UI.Text {
                    text: parent.modelData.available ? "Installed" : "Missing"
                    color: parent.modelData.available ? Design.textSecondary : Design.warning
                    role: "caption"
                }
            }
        }
    }
}
