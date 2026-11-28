pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.config
import qs.services.osd
import qs.modules.osd as OsdScripts

PanelWindow {
    id: root
    property string monitorName: ""
    readonly property var selectedScreen: Quickshell.screens.find(item => item.name === monitorName)
    screen: selectedScreen || Quickshell.screens[0]
    readonly property string edge: Theme.barEnabled(screen?.name || "") ? Theme.barPosition : ""
    readonly property var placement: OsdScripts.OsdPlacement.geometry(screen?.width || 800, screen?.height || 600, edge, Theme.barTopMargin + (Theme.verticalBar ? Theme.sideBarWidth : Settings.barHeight))
    anchors {
        left: true
        bottom: true
    }
    margins.left: placement.left
    margins.bottom: placement.bottom
    implicitWidth: placement.width
    implicitHeight: Math.min(card.implicitHeight, Math.max(1, (screen?.height || 600) - placement.bottom))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "quickshell-osd"
    mask: Region {}
    visible: !!selectedScreen && (Osd.active || card.opacity > 0)
    onSelectedScreenChanged: {
        if (!selectedScreen)
            Osd.dismiss();
    }
    Connections {
        target: Osd
        function onPresented() {
            root.monitorName = Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "";
        }
    }
    OsdCard {
        id: card
        anchors.fill: parent
        clip: true
        kind: Osd.kind
        value: Osd.value
        muted: Osd.muted
        label: Osd.label
        opacity: Osd.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Osd.active ? Design.durationNormal : Design.durationFast
            }
        }
    }
}
