pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import qs.components.ui as UI
import qs.config

UI.Popup {
    id: root
    objectName: "wallpaper-preview"
    property string imageSource: ""
    property string imageTitle: ""
    property Item returnFocus: null
    parent: Overlay.overlay
    width: Math.max(0, Math.min(1200, (parent?.width || 0) - Design.space20 * 2))
    height: Math.max(0, Math.min(900, (parent?.height || 0) - Design.space20 * 2))
    x: ((parent?.width || 0) - width) / 2
    y: ((parent?.height || 0) - height) / 2
    padding: Design.space16
    modal: true
    dim: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    Overlay.modal: Rectangle {
        color: "#b3000000"
    }

    function show(source, title, origin) {
        if (!source)
            return;
        imageSource = source.toString();
        imageTitle = title || "Wallpaper preview";
        returnFocus = origin;
        open();
    }
    onOpened: closeButton.forceActiveFocus(Qt.PopupFocusReason)
    onClosed: {
        imageSource = "";
        if (returnFocus?.visible && returnFocus.enabled)
            returnFocus.forceActiveFocus(Qt.PopupFocusReason);
        returnFocus = null;
    }
    contentItem: UI.ColumnLayout {
        spacing: Design.space12
        UI.RowLayout {
            Layout.fillWidth: true
            UI.Text {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.imageTitle
                textFormat: Text.PlainText
                role: "section"
                elide: Text.ElideMiddle
            }
            UI.IconButton {
                id: closeButton
                objectName: "wallpaper-preview-close"
                text: "×"
                Accessible.name: "Close wallpaper preview"
                onClicked: root.close()
                Keys.onReturnPressed: root.close()
                Keys.onEnterPressed: root.close()
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 0
            color: Design.background
            radius: Design.radiusControl
            Image {
                id: picture
                objectName: "wallpaper-preview-image"
                anchors.fill: parent
                anchors.margins: Design.space8
                source: root.visible ? root.imageSource : ""
                // Decode for the viewing area, using the original rather than its thumbnail.
                sourceSize: Qt.size(Math.max(1, Math.ceil(width * Screen.devicePixelRatio)), Math.max(1, Math.ceil(height * Screen.devicePixelRatio)))
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                Accessible.name: root.imageTitle
            }
            UI.Text {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - Design.space32)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: picture.status !== Image.Ready
                text: picture.status === Image.Error ? "Could not load this image. Close the preview and try again." : "Loading full image…"
                color: picture.status === Image.Error ? Design.danger : Design.textSecondary
                role: "body"
            }
        }
        UI.Text {
            Layout.fillWidth: true
            text: "Esc to close"
            horizontalAlignment: Text.AlignHCenter
            color: Design.textSecondary
            role: "caption"
        }
    }
}
