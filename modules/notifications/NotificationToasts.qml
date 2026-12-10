pragma ComponentBehavior: Bound
import QtQuick
import qs.components.ui as UI
import QtQuick.Controls
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

import qs.config
import qs.modules.notifications as ToastScripts
import qs.services.notifications

PanelWindow {
    id: root
    screen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
    anchors {
        top: true
        right: true
    }
    readonly property string barEdge: Theme.barEnabled(screen?.name || "") ? Theme.barPosition : ""
    readonly property int barDepth: Theme.barTopMargin + (Theme.verticalBar ? Theme.sideBarWidth : Settings.barHeight)
    readonly property var insets: ToastScripts.ToastPlacement.insets(barEdge, barDepth, Theme.barSideMargin)
    margins.top: insets.top
    margins.right: insets.right
    implicitWidth: Math.min(390, Math.max(1, (screen?.width || 800) - insets.right - insets.left))
    implicitHeight: Math.min(stack.implicitHeight, Math.max(1, (screen?.height || 800) - insets.top - insets.bottom))
    visible: Notifications.popups.length > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-notifications"
    // Keys already on screen, so only new toasts slide in when the list rebuilds.
    property var shownKeys: ({})
    Connections {
        target: Notifications
        function onPopupsChanged() {
            const shown = {};
            for (const entry of Notifications.popups) {
                if (root.shownKeys[entry.key]) {
                    shown[entry.key] = true;
                }
            }
            root.shownKeys = shown;
        }
    }
    UI.ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Column {
            id: stack
            width: scroll.availableWidth
            spacing: Design.space8
            Repeater {
                model: Notifications.popups
                NotificationCard {
                    required property var modelData
                    width: stack.width
                    entry: modelData
                    toast: true
                    onDismissed: {
                        Notifications.patch(entry.key, {
                            read: true,
                            popup: false
                        });
                        const watcher = Notifications.watchers[entry.key];
                        if (watcher)
                            watcher.notification.dismiss();
                    }
                    Component.onCompleted: {
                        if (!root.shownKeys[entry.key]) {
                            root.shownKeys[entry.key] = true;
                            swipeIn();
                        }
                    }
                }
            }
        }
    }
}
