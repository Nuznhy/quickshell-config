pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.services.settings
import qs.components.ui as UI
import qs.components.shared
import qs.modules.settings as SettingsModules
import qs.modules.appearance
import qs.modules.bar
import qs.modules.calendar
import qs.modules.monitoring
import qs.modules.notifications
import qs.modules.wallpaper
import qs.modules.workspaces

FloatingWindow {
    id: root
    property string widgetSettings: ""
    property int selectedPage: 1
    property int barTab: 0
    property string highlightKey: ""
    readonly property var pageNames: ["Appearance", "Bar & widgets", "Wallpapers", "Application themes", "Lock screen", "Diagnostics", "Notifications"]
    readonly property var searchResults: SettingsModules.SettingsSearch.search(search.text)
    readonly property bool compact: width < 850
    readonly property string saveError: [BarLayout.errorMessage, Theme.errorMessage].filter(Boolean).join("\n")
    onWidgetSettingsChanged: {
        if (widgetSettings)
            selectedPage = 1;
    }
    title: "Quickshell Settings"
    implicitWidth: 1040
    implicitHeight: 800
    minimumSize: Qt.size(640, 600)
    color: Design.background
    visible: ShellSettings.opened && Theme.ready
    onClosed: ShellSettings.close()
    Component.onCompleted: {
        if (ShellSettings.requestedPage >= 0)
            selectedPage = ShellSettings.requestedPage;
        ShellSettings.requestedPage = -1;
        if (visible)
            Qt.callLater(activate);
    }
    onVisibleChanged: {
        if (visible)
            Qt.callLater(activate);
        else
            editor.cancelDrag();
    }
    function activate() {
        if (!visible)
            return;
        minimized = false;
        contentItem.Window.window?.raise();
        contentItem.Window.window?.requestActivate();
    }
    function revealSection(content, scroll, name) {
        if (!name)
            return;
        const section = content.children.find(child => child.objectName === name);
        if (section) {
            const y = section.mapToItem(content, 0, 0).y;
            scroll.contentItem.contentY = Math.max(0, Math.min(y, content.height - scroll.availableHeight));
        }
    }
    function openResult(index) {
        const entry = searchResults[index];
        if (!entry)
            return;
        selectedPage = entry.page;
        widgetSettings = entry.widget || "";
        barTab = entry.tab || 0;
        highlightKey = entry.section || "";
        search.clear();
        Qt.callLater(() => {
            if (selectedPage === 0)
                revealSection(appearance, appearanceScroll, highlightKey);
            else if (selectedPage === 1 && barTab === 1)
                revealSection(barAppearance, barStyleScroll, highlightKey);
        });
        highlightTimer.restart();
    }
    Timer {
        id: highlightTimer
        interval: 3000
        onTriggered: root.highlightKey = ""
    }
    Connections {
        target: ShellSettings
        function onActivateRequested() {
            Qt.callLater(root.activate);
        }
        function onNotificationsRequested() {
            root.selectedPage = 6;
            ShellSettings.requestedPage = -1;
        }
    }
    Shortcut {
        sequence: "Ctrl+F"
        enabled: root.visible
        onActivated: {
            search.forceActiveFocus();
            search.selectAll();
        }
    }
    component PageScroll: UI.ScrollView {
        clip: true
        contentWidth: availableWidth
        rightPadding: Design.space12
        bottomPadding: Design.space12
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    }
    UI.ColumnLayout {
        objectName: "settings-content"
        anchors.fill: parent
        anchors.margins: Design.space20
        spacing: Design.space12
        UI.RowLayout {
            Layout.fillWidth: true
            UI.Text {
                text: "Settings"
                color: Design.text
                role: "page"
                font.bold: true
            }
            UI.TextField {
                id: search
                objectName: "settings-search"
                Layout.fillWidth: true
                Layout.leftMargin: Design.space16
                placeholderText: "Search settings…  Ctrl+F"
                Accessible.name: "Search settings"
                onTextChanged: results.currentIndex = 0
                Keys.onDownPressed: results.currentIndex = Math.min(root.searchResults.length - 1, results.currentIndex + 1)
                Keys.onUpPressed: results.currentIndex = Math.max(0, results.currentIndex - 1)
                Keys.onReturnPressed: root.openResult(results.currentIndex)
                Keys.onEnterPressed: root.openResult(results.currentIndex)
                Keys.onEscapePressed: clear()
            }
            UI.IconButton {
                text: "×"
                Accessible.name: "Close settings"
                onClicked: ShellSettings.close()
            }
        }
        UI.Card {
            Layout.fillWidth: true
            Layout.preferredHeight: root.searchResults.length ? Math.min(4, root.searchResults.length) * Design.controlHeight + Design.space8 : 44
            visible: search.text.trim() !== ""
            ListView {
                id: results
                objectName: "settings-search-results"
                anchors.fill: parent
                anchors.margins: Design.space4
                clip: true
                model: root.searchResults
                currentIndex: 0
                highlightMoveDuration: 0
                delegate: UI.Button {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: Design.controlHeight
                    text: modelData.title + "  ·  " + root.pageNames[modelData.page]
                    highlighted: ListView.isCurrentItem
                    onClicked: root.openResult(index)
                }
                UI.Text {
                    visible: root.searchResults.length === 0
                    anchors.centerIn: parent
                    text: "No matching settings"
                    color: Design.textSecondary
                    role: "label"
                }
            }
        }
        UI.ComboBox {
            objectName: "settings-page-selector"
            Layout.fillWidth: true
            visible: root.compact
            model: root.pageNames
            currentIndex: root.selectedPage
            Accessible.name: "Settings page"
            onActivated: index => root.selectedPage = index
        }
        UI.RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Design.space20
            UI.ColumnLayout {
                Layout.preferredWidth: 176
                Layout.alignment: Qt.AlignTop
                visible: !root.compact
                spacing: Design.space4
                Repeater {
                    model: root.pageNames
                    delegate: UI.Button {
                        required property string modelData
                        required property int index
                        objectName: "settings-page-" + index
                        Layout.fillWidth: true
                        text: modelData
                        highlighted: root.selectedPage === index
                        onClicked: root.selectedPage = index
                    }
                }
            }
            StackLayout {
                id: pages
                Layout.fillWidth: true
                Layout.fillHeight: true
                currentIndex: root.selectedPage
                PageScroll {
                    id: appearanceScroll
                    ThemePicker {
                        id: appearance
                        width: appearanceScroll.availableWidth
                        highlightKey: root.highlightKey
                        onDismissed: ShellSettings.close()
                    }
                }
                UI.ColumnLayout {
                    spacing: Design.space12
                    BarPreview {
                        Layout.fillWidth: true
                        highlightedWidget: editor.hoveredId || editor.selectedId
                    }
                    UI.RowLayout {
                        Layout.fillWidth: true
                        UI.Button {
                            text: "Bar & widgets"
                            highlighted: !root.widgetSettings && root.barTab === 0
                            onClicked: {
                                root.widgetSettings = "";
                                root.barTab = 0;
                            }
                        }
                        UI.Button {
                            visible: !root.widgetSettings
                            text: "Style & displays"
                            highlighted: root.barTab === 1
                            onClicked: root.barTab = 1
                        }
                        UI.Text {
                            visible: !!root.widgetSettings
                            text: "› " + (root.widgetSettings === "clock" ? "Clock & calendar" : root.widgetSettings === "monitoring" ? "PC monitoring" : "Workspaces")
                            color: Design.text
                            role: "label"
                        }
                    }
                    StackLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        currentIndex: root.widgetSettings === "monitoring" ? 2 : root.widgetSettings === "workspaces" ? 3 : root.widgetSettings === "clock" ? 4 : root.barTab
                        BarLayoutEditor {
                            id: editor
                            onSettingsRequested: widgetId => root.widgetSettings = widgetId
                        }
                        PageScroll {
                            id: barStyleScroll
                            BarAppearanceSettings {
                                id: barAppearance
                                width: barStyleScroll.availableWidth
                                highlightKey: root.highlightKey
                            }
                        }
                        PageScroll {
                            id: monitoringScroll
                            MonitoringSettings {
                                width: monitoringScroll.availableWidth
                                active: root.visible && root.selectedPage === 1 && root.widgetSettings === "monitoring"
                                onBackRequested: root.widgetSettings = ""
                            }
                        }
                        PageScroll {
                            id: workspaceScroll
                            WorkspaceSettingsPanel {
                                width: workspaceScroll.availableWidth
                                onBackRequested: root.widgetSettings = ""
                            }
                        }
                        PageScroll {
                            id: calendarScroll
                            CalendarSettingsPanel {
                                objectName: "calendar-settings-panel"
                                width: calendarScroll.availableWidth
                                active: root.visible && root.selectedPage === 1 && root.widgetSettings === "clock"
                                onBackRequested: root.widgetSettings = ""
                            }
                        }
                    }
                }
                PageScroll {
                    id: wallpaperScroll
                    WallpaperPage {
                        width: wallpaperScroll.availableWidth
                        onDismissed: ShellSettings.close()
                    }
                }
                PageScroll {
                    id: appsScroll
                    ApplicationThemes {
                        width: appsScroll.availableWidth
                    }
                }
                PageScroll {
                    id: lockScroll
                    LockScreenSettings {
                        width: lockScroll.availableWidth
                    }
                }
                PageScroll {
                    id: diagnosticsScroll
                    Loader {
                        width: diagnosticsScroll.availableWidth
                        active: root.visible && root.selectedPage === 5
                        sourceComponent: SettingsModules.DiagnosticsPage {}
                    }
                }
                PageScroll {
                    id: notificationsScroll
                    Loader {
                        width: notificationsScroll.availableWidth
                        active: root.visible && root.selectedPage === 6
                        sourceComponent: NotificationSettings {}
                    }
                }
            }
        }
        UI.RowLayout {
            Layout.fillWidth: true
            UI.Text {
                objectName: "settings-save-status"
                Layout.fillWidth: true
                text: root.saveError || (Theme.saving || BarLayout.saving ? "Saving…" : Theme.saved || BarLayout.saved ? "Saved" : "Changes save automatically")
                color: root.saveError ? Design.danger : Design.textSecondary
                role: "caption"
                wrapMode: Text.WordWrap
            }
            UI.Button {
                visible: !!Theme.resetUndo
                text: "Undo reset"
                onClicked: Theme.undoReset()
            }
            UI.Button {
                visible: !!root.saveError
                text: "Retry saving"
                onClicked: {
                    if (Theme.errorMessage)
                        Theme.save();
                    if (BarLayout.errorMessage)
                        BarLayout.save();
                }
            }
        }
    }
}
