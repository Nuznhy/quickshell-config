pragma ComponentBehavior: Bound
import QtQuick
import qs.components.ui as UI
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Dialogs
import qs.config

UI.GridLayout {
    id: root
    columns: Math.max(1, Math.min(cards.count, Math.floor((width + columnSpacing) / 252)))
    columnSpacing: Design.space12
    rowSpacing: Design.space12
    readonly property bool choosingWallpaper: picker.visible
    signal previewRequested(url source, string title, Item origin)
    property string wallpaperMode: Theme.separateWallpapers ? Theme.mode : "shared"
    onWallpaperModeChanged: {
        // An image being decoded must never land in a newly selected mode.
        for (let index = 0; index < cards.count; ++index) {
            const card = cards.itemAt(index);
            if (card) {
                card.candidate = "";
                card.errorMessage = "";
            }
        }
    }

    function localImageUrl(urls) {
        if (!urls || urls.length !== 1)
            return "";
        const source = urls[0].toString();
        return source.startsWith("file:///") ? source : "";
    }
    function choose(monitorName, source) {
        for (let index = 0; index < cards.count; ++index) {
            const card = cards.itemAt(index);
            if (card && card.modelData.name === monitorName) {
                card.loadImage(source.toString());
                return;
            }
        }
    }
    function browse(monitorName) {
        picker.monitorName = monitorName;
        picker.wallpaperMode = root.wallpaperMode;
        picker.open();
    }
    FileDialog {
        id: picker
        property string monitorName: ""
        property string wallpaperMode: "shared"
        title: "Wallpaper for " + monitorName + (wallpaperMode === "shared" ? "" : " · " + wallpaperMode)
        fileMode: FileDialog.OpenFile
        nameFilters: ["Images (*.png *.jpg *.jpeg *.webp *.bmp *.avif *.svg)", "All files (*)"]
        onAccepted: {
            if (wallpaperMode === root.wallpaperMode)
                root.choose(monitorName, selectedFile);
        }
    }

    component IconButton: UI.IconButton {}

    Repeater {
        id: cards
        model: Theme.connectedScreens
        delegate: UI.Card {
            id: card
            required property var modelData
            objectName: "wallpaper-card-" + modelData.name
            readonly property string source: Theme.wallpaperFor(modelData.name, root.wallpaperMode)
            property string candidate: ""
            property string candidateMode: "shared"
            property string errorMessage: ""
            readonly property bool loading: probe.status === Image.Loading
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1
            Layout.minimumWidth: 0
            implicitHeight: content.implicitHeight + Design.panelPadding * 2

            border.color: dropArea.containsDrag ? Design.accent : Design.border
            border.width: dropArea.containsDrag ? 2 : 1
            Behavior on border.color {
                ColorAnimation {
                    duration: Design.durationFast
                }
            }

            function loadImage(value) {
                if (!Theme.ready)
                    return;
                candidate = "";
                errorMessage = "";
                if (!root.localImageUrl([value])) {
                    errorMessage = "Choose one image from your computer.";
                    return;
                }
                candidateMode = root.wallpaperMode;
                candidate = value;
            }
            function acceptDrop(drop) {
                const value = root.localImageUrl(drop.urls);
                if (!Theme.ready || !drop.hasUrls || !value || !(drop.supportedActions & Qt.CopyAction)) {
                    drop.accepted = false;
                    return;
                }
                // Never accept a file-manager Move action: the original stays put.
                drop.accept(Qt.CopyAction);
                loadImage(value);
            }
            Image {
                id: probe
                visible: false
                source: card.candidate
                asynchronous: true
                cache: false
                sourceSize: Qt.size(640, 360)
                onStatusChanged: {
                    if (!card.candidate)
                        return;
                    if (status === Image.Ready) {
                        if (card.candidateMode === root.wallpaperMode)
                            Theme.setWallpaper(card.modelData.name, card.candidate, card.candidateMode);
                        card.candidate = "";
                    } else if (status === Image.Error) {
                        card.errorMessage = "Could not open this image. Try another file.";
                        card.candidate = "";
                    }
                }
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
                    UI.Icon {
                        text: "󰍹"
                        size: Design.iconLarge
                        color: Design.accent
                    }
                    UI.Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: card.modelData.name
                        elide: Text.ElideRight
                        font.family: Design.fontFamily
                        role: "body"
                        font.bold: true
                        color: Design.text
                    }
                }
                UI.Button {
                    id: previewButton
                    objectName: "wallpaper-browse-" + card.modelData.name
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(140, Math.min(200, width * 9 / 16))
                    padding: 0
                    topInset: 0
                    bottomInset: 0
                    enabled: Theme.ready
                    Accessible.name: "Choose wallpaper for " + card.modelData.name
                    onClicked: root.browse(card.modelData.name)
                    Accessible.description: "Right-click to preview the current wallpaper."
                    TapHandler {
                        acceptedButtons: Qt.RightButton
                        enabled: card.source !== ""
                        onTapped: root.previewRequested(card.source, card.modelData.name + " wallpaper", previewButton)
                    }
                    Keys.onPressed: event => {
                        if (card.source && (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
                            root.previewRequested(card.source, card.modelData.name + " wallpaper", previewButton);
                            event.accepted = true;
                        }
                    }

                    contentItem: Item {
                        clip: true
                        Image {
                            id: preview
                            anchors.fill: parent
                            anchors.margins: Design.space4
                            source: card.source
                            sourceSize: Qt.size(800, 450)
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                        }
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Design.space4
                            color: Design.background
                            opacity: preview.status === Image.Ready ? 0.75 : 1
                            visible: dropArea.containsDrag || previewButton.hovered || preview.status !== Image.Ready || card.loading
                        }
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - Design.panelPadding * 2
                            spacing: Design.space8
                            visible: dropArea.containsDrag || previewButton.hovered || preview.status !== Image.Ready || card.loading
                            UI.Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: dropArea.containsDrag ? "󰇚" : "󰥶"
                                color: Design.accent
                                size: Design.iconDisplay
                            }
                            UI.Text {
                                width: parent.width
                                text: card.loading ? "Loading image…" : dropArea.containsDrag ? "Drop to set wallpaper" : preview.status === Image.Error ? "Choose another image" : card.source ? "Click to browse · Right-click to preview" : "Drop an image or click to browse"
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.WordWrap
                                color: Design.text
                                font.family: Design.fontFamily
                                role: "label"
                            }
                        }
                    }
                }
                UI.RowLayout {
                    Layout.fillWidth: true
                    spacing: Design.space4
                    UI.Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: {
                            if (!card.source)
                                return "No wallpaper";
                            const name = card.source.slice(card.source.lastIndexOf("/") + 1);
                            try {
                                return decodeURIComponent(name);
                            } catch (error) {
                                return name;
                            }
                        }
                        elide: Text.ElideMiddle
                        color: Design.textSecondary
                        font.family: Design.fontFamily
                        role: "caption"
                        textFormat: Text.PlainText
                    }
                    IconButton {
                        text: "󰉋"
                        enabled: Theme.ready
                        Accessible.name: "Browse wallpapers for " + card.modelData.name
                        onClicked: root.browse(card.modelData.name)
                    }
                    IconButton {
                        objectName: "wallpaper-clear-" + card.modelData.name
                        text: "󰆴"
                        enabled: Theme.ready && (card.source.length > 0 || card.loading)
                        Accessible.name: "Clear wallpaper for " + card.modelData.name
                        onClicked: {
                            card.candidate = "";
                            card.errorMessage = "";
                            Theme.setWallpaper(card.modelData.name, "", root.wallpaperMode);
                        }
                    }
                }
                UI.Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: card.errorMessage || (preview.status === Image.Error ? "Saved image is unavailable." : "")
                    color: Design.danger
                    font.family: Design.fontFamily
                    role: "label"
                    wrapMode: Text.WordWrap
                }
            }
            DropArea {
                id: dropArea
                anchors.fill: parent
                enabled: Theme.ready
                onEntered: drag => {
                    drag.accepted = drag.hasUrls && !!root.localImageUrl(drag.urls) && !!(drag.supportedActions & Qt.CopyAction);
                }
                onDropped: drop => card.acceptDrop(drop)
            }
        }
    }
}
