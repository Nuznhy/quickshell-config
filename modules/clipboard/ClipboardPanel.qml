pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.ui as UI
import qs.services.clipboard

FocusScope {
    id: root
    property bool active: false
    property int maximumHeight: 580
    property bool confirmingClear: false
    property string selectedKey: ""
    implicitHeight: content.implicitHeight
    signal dismissed

    function navigate(delta) {
        const index = Clipboard.entries.findIndex(entry => entry.key === selectedKey);
        const next = Math.max(0, Math.min(Clipboard.entries.length - 1, index + delta));
        selectedKey = Clipboard.entries[next]?.key || "";
        list.positionViewAtIndex(next, ListView.Contain);
    }
    function copySelected() {
        if (selectedKey)
            Clipboard.act("copy", selectedKey);
    }
    onActiveChanged: {
        Clipboard.openPanels += active ? 1 : -1;
        confirmingClear = false;
        if (active)
            Qt.callLater(() => search.forceActiveFocus());
    }
    Component.onDestruction: {
        if (active)
            Clipboard.openPanels--;
    }
    Keys.onEscapePressed: dismissed()
    Connections {
        target: Clipboard
        function onCopied() {
            if (root.active)
                root.dismissed();
        }
        function onEntriesChanged() {
            if (!Clipboard.entries.some(entry => entry.key === root.selectedKey))
                root.selectedKey = Clipboard.entries[0]?.key || "";
        }
    }
    UI.ColumnLayout {
        id: content
        width: parent.width
        spacing: Design.space8
        UI.ColumnLayout {
            id: header
            Layout.fillWidth: true
            spacing: Design.space8
            UI.RowLayout {
                Layout.fillWidth: true
                UI.Text {
                    text: "Clipboard"
                    role: "panel"
                    Layout.fillWidth: true
                }
                UI.Button {
                    objectName: "clipboard-pause"
                    text: Clipboard.paused ? "Resume" : "Pause"
                    highlighted: Clipboard.paused
                    enabled: Clipboard.ready && !Clipboard.busy
                    onClicked: Clipboard.act("pause", "", !Clipboard.paused)
                }
            }
            UI.Text {
                text: Clipboard.paused ? "Collection paused until you resume" : "Collecting text and images"
                color: Clipboard.paused ? Design.warning : Design.textSecondary
                role: "caption"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            UI.TextField {
                id: search
                objectName: "clipboard-search"
                Layout.fillWidth: true
                placeholderText: "Search copied text…"
                text: Clipboard.query
                onTextEdited: Clipboard.query = text
                Keys.onDownPressed: root.navigate(1)
                Keys.onUpPressed: root.navigate(-1)
                onAccepted: root.copySelected()
            }
            UI.SegmentedControl {
                Layout.fillWidth: true
                model: ["All", "Text", "Images", "Pinned"]
                currentIndex: ["all", "text", "image", "pinned"].indexOf(Clipboard.filter)
                onSelected: index => Clipboard.filter = ["all", "text", "image", "pinned"][index]
            }
            UI.RowLayout {
                Layout.fillWidth: true
                UI.Text {
                    Layout.fillWidth: true
                    text: Clipboard.searching ? "Searching… " + Clipboard.indexed + "/" + Clipboard.total : Clipboard.entries.length + " entries"
                    role: "caption"
                    color: Design.textSecondary
                }
                UI.Button {
                    text: "Clear history"
                    size: "compact"
                    enabled: Clipboard.ready && !Clipboard.busy
                    onClicked: root.confirmingClear = !root.confirmingClear
                }
            }
            UI.RowLayout {
                visible: root.confirmingClear
                Layout.fillWidth: true
                UI.Text {
                    Layout.fillWidth: true
                    text: "Remove history? Pins will stay."
                    wrapMode: Text.Wrap
                    role: "caption"
                }
                UI.Button {
                    text: "Clear"
                    variant: "destructive"
                    enabled: !Clipboard.busy
                    onClicked: {
                        root.confirmingClear = false;
                        Clipboard.act("clear");
                    }
                }
                UI.Button {
                    text: "Cancel"
                    onClicked: root.confirmingClear = false
                }
            }
            UI.RowLayout {
                visible: Clipboard.errorMessage.length > 0
                Layout.fillWidth: true
                UI.Text {
                    text: Clipboard.errorMessage
                    color: Design.danger
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    role: "caption"
                }
                UI.Button {
                    text: "Retry"
                    onClicked: Clipboard.retry()
                }
            }
        }
        ListView {
            id: list
            objectName: "clipboard-list"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(60, Math.min(320, root.maximumHeight - header.implicitHeight - content.spacing))
            clip: true
            spacing: Design.space4
            model: Clipboard.entries
            reuseItems: true
            ScrollBar.vertical: UI.ScrollBar {}
            delegate: UI.Card {
                id: row
                required property var modelData
                required property int index
                width: list.width
                height: modelData.kind === "image" ? 100 : 82
                border.width: Design.borderWidth
                border.color: root.selectedKey === modelData.key ? Design.accent : Design.border
                function requestPreview() {
                    if (modelData.kind === "image")
                        Clipboard.thumbnail(modelData.key);
                }
                Component.onCompleted: requestPreview()
                onModelDataChanged: requestPreview()
                ListView.onReused: requestPreview()
                UI.RowLayout {
                    anchors.fill: parent
                    anchors.margins: Design.space8
                    spacing: Design.space8
                    Image {
                        visible: row.modelData.kind === "image"
                        Layout.preferredWidth: 72
                        Layout.fillHeight: true
                        source: Clipboard.thumbnails[row.modelData.key] || ""
                        sourceSize.width: 144
                        sourceSize.height: 144
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    UI.Button {
                        objectName: "clipboard-copy"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        variant: "ghost"
                        enabled: !Clipboard.busy
                        text: row.modelData.preview
                        Accessible.name: "Copy " + row.modelData.preview
                        contentItem: UI.Text {
                            text: row.modelData.preview
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            elide: Text.ElideRight
                            role: "caption"
                            verticalAlignment: Text.AlignVCenter
                        }
                        onActiveFocusChanged: {
                            if (activeFocus)
                                root.selectedKey = row.modelData.key;
                        }
                        onClicked: Clipboard.act("copy", row.modelData.key)
                        Keys.onReturnPressed: root.copySelected()
                        Keys.onEnterPressed: root.copySelected()
                        Keys.onDownPressed: root.navigate(1)
                        Keys.onUpPressed: root.navigate(-1)
                    }
                    UI.ColumnLayout {
                        UI.Button {
                            text: row.modelData.pinned ? "Unpin" : "Pin"
                            size: "compact"
                            highlighted: row.modelData.pinned
                            enabled: !Clipboard.busy
                            onClicked: Clipboard.act(row.modelData.pinned ? "unpin" : "pin", row.modelData.key)
                        }
                        UI.Button {
                            text: "Delete"
                            size: "compact"
                            enabled: !Clipboard.busy
                            onClicked: Clipboard.act("delete", row.modelData.key)
                        }
                    }
                }
            }
            UI.Text {
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                visible: !Clipboard.entries.length
                text: Clipboard.searching ? "Searching history…" : Clipboard.query ? "No matching entries" : "Copy text or an image to get started"
                color: Design.textSecondary
            }
        }
    }
}
