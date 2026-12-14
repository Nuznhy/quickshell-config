import QtQuick
import qs.components.shared
import qs.components.ui as UI
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.config
import qs.components.popup as PopupScripts

Item {
    id: root
    implicitWidth: iconContainer.width
    implicitHeight: Settings.barHeight
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: Settings.barHeight

    required property var barWindow
    property int popupWidth: 200
    property int popupHeight: 150
    property bool sizeToContent: false
    property bool widthToContent: false
    property bool focusGrabEnabled: true
    property bool popupDismissEnabled: true
    property bool showStem: true
    property bool showHoverIndicator: true
    property int popupXOffset: 200
    property bool dropdownOpen: false
    property bool rightClickEnabled: false
    property bool wheelEnabled: false
    property string stemAlignment: "center"  // "left", "center", or "right"
    property alias popupContent: popupLoader.sourceComponent
    // Popup content is built on first open and kept afterwards.
    property bool popupLoaded: false
    // The first open waits for the native popup to take the content size.
    property bool popupSized: false
    readonly property real popupTargetWidth: widthToContent ? (popupLoader.item ? popupLoader.item.implicitWidth : 0) + Settings.popupPadding * 2 : popupWidth
    readonly property real popupTargetHeight: sizeToContent ? (popupLoader.item ? popupLoader.item.implicitHeight : 0) + cardRect.stemHeight + Settings.popupPadding * 2 : popupHeight

    // Layouts can publish intermediate sizes while removing delegates or
    // showing sections. Only the settled size reaches the popup.
    property real settledHeight: popupTargetHeight
    // Resizing a native popup redraws it visibly, so under a horizontal bar it
    // reserves the free screen height once and only the surface inside animates.
    // Elsewhere it is resized once per change: before growing and after shrinking.
    readonly property real reservedHeight: sizeToContent && !Theme.verticalBar ? Math.max(0, (barWindow?.screen?.height ?? 0) - (barWindow?.height ?? 0) - Theme.barTopMargin - 16) : 0
    property real surfaceHeight: popupTargetHeight
    property real nativeHeight: Math.max(popupTargetHeight, reservedHeight)

    signal opened
    signal rightClicked
    signal wheelScrolled(int delta)

    default property alias iconContent: iconContainer.data

    onDropdownOpenChanged: {
        if (dropdownOpen)
            popupLoaded = true;
    }
    // Shared by the trigger click and the bar's keyboard entry point.
    function togglePopup() {
        const shouldOpen = !dropdownOpen;
        barWindow.closeAllPopups();
        dropdownOpen = shouldOpen;
        if (shouldOpen)
            root.opened();
    }
    function resizePopup() {
        if (!popup.visible || !popupSized || Design.reducedMotion) {
            heightAnimation.stop();
            surfaceHeight = settledHeight;
            nativeHeight = Math.max(settledHeight, reservedHeight);
            settlePopupSize();
            return;
        }
        nativeHeight = Math.max(nativeHeight, settledHeight);
        heightAnimation.to = settledHeight;
        heightAnimation.restart();
    }
    onSettledHeightChanged: resizePopup()
    onReservedHeightChanged: resizePopup()
    Binding {
        target: root
        property: "settledHeight"
        value: root.popupTargetHeight
        delayed: true
    }
    NumberAnimation {
        id: heightAnimation
        target: root
        property: "surfaceHeight"
        duration: Design.durationNormal
        easing.type: Easing.OutCubic
        onFinished: root.nativeHeight = Math.max(root.settledHeight, root.reservedHeight)
    }
    function settlePopupSize() {
        if (popupLoader.status === Loader.Ready && Math.abs(popup.implicitWidth - popupTargetWidth) <= 1 && Math.abs(settledHeight - popupTargetHeight) <= 1 && Math.abs(popup.implicitHeight - nativeHeight) <= 1)
            popupSized = true;
    }
    Timer {
        interval: 150
        running: root.dropdownOpen && !root.popupSized
        onTriggered: root.popupSized = true
    }

    onXChanged: {
        if (dropdownOpen)
            popup.anchor.updateAnchor();
    }
    onYChanged: {
        if (dropdownOpen)
            popup.anchor.updateAnchor();
    }

    Connections {
        target: barWindow
        function onCloseAllPopups() {
            if (root.popupDismissEnabled)
                dropdownOpen = false;
        }
    }

    BarHoverIndicator {
        anchors.fill: parent
        hovered: root.showHoverIndicator && triggerMouse.containsMouse
        active: root.showHoverIndicator && root.dropdownOpen
    }

    Row {
        id: iconContainer
        anchors.centerIn: parent
        height: parent.height
    }

    MouseArea {
        id: triggerMouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.rightClickEnabled ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onWheel: wheel => {
            if (!root.wheelEnabled) {
                wheel.accepted = false;
                return;
            }
            root.wheelScrolled(wheel.angleDelta.y);
        }
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
                return;
            }
            root.togglePopup();
        }
    }

    HyprlandFocusGrab {
        id: focusGrab
        windows: [popup]
        active: dropdownOpen && popup.visible && root.focusGrabEnabled
        onCleared: {
            if (root.focusGrabEnabled)
                dropdownOpen = false;
        }
    }

    PopupWindow {
        id: popup
        visible: popupReveal.presented && root.popupSized
        onImplicitWidthChanged: root.settlePopupSize()
        onImplicitHeightChanged: root.settlePopupSize()
        anchor.window: root.barWindow
        anchor.adjustment: PopupAdjustment.SlideX | PopupAdjustment.SlideY
        anchor.onAnchoring: {
            if (!root.barWindow?.contentItem)
                return;
            const point = iconContainer.mapToItem(root.barWindow.contentItem, 0, 0);
            const placement = PopupScripts.PopupPlacement.position(Theme.barPosition, point.x, point.y, iconContainer.width, iconContainer.height, root.barWindow.width, root.barWindow.height, popup.width, popup.height, root.stemAlignment, cardRect.stemWidth, root.showStem);
            popup.anchor.rect = Qt.rect(placement.x, placement.y, 1, 1);
        }
        implicitHeight: root.nativeHeight
        // Clicks beside the surface fall through the reserved area.
        mask: Region {
            item: popupReveal
        }
        Binding {
            target: popup
            property: "implicitWidth"
            value: root.popupTargetWidth
            delayed: true
        }
        color: "transparent"

        PopupReveal {
            id: popupReveal
            // Stay attached to the bar edge while the native popup is taller.
            width: parent.width
            height: Math.min(parent.height, root.surfaceHeight)
            y: Theme.barPosition === "bottom" ? parent.height - height : Theme.verticalBar ? (parent.height - height) / 2 : 0
            // Content takes its new size before the surface does; never draw it outside.
            clip: true
            opened: root.dropdownOpen

            UI.MenuSurface {
                anchors.fill: parent
                visible: !root.showStem
            }

            Item {
                id: cardRect
                anchors.fill: parent
                readonly property bool showStem: root.showStem
                readonly property int triggerWidth: iconContainer.width
                readonly property string stemAlignment: root.stemAlignment
                readonly property int stemWidth: Math.min(triggerWidth + 16, width - 60)
                readonly property int stemHeight: showStem ? 12 : 0
                Loader {
                    anchors.fill: parent
                    visible: cardRect.showStem
                    readonly property var surface: cardRect
                    sourceComponent: UiKit.visual("dropdownSurface")
                }
            }

            MouseArea {
                anchors.fill: parent
            }

            Loader {
                id: popupLoader
                active: root.popupLoaded || root.dropdownOpen
                onLoaded: root.settlePopupSize()
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: root.sizeToContent ? undefined : parent.bottom
                height: root.sizeToContent && item ? item.implicitHeight : 0
                anchors.topMargin: cardRect.stemHeight + Settings.popupPadding
                anchors.leftMargin: Settings.popupPadding
                anchors.rightMargin: Settings.popupPadding
                anchors.bottomMargin: Settings.popupPadding
            }
        }

        onVisibleChanged: {
            if (!visible) {
                dropdownOpen = false;
                popupReveal.finishClosing();
            }
        }
    }
}
