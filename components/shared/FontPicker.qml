pragma ComponentBehavior: Bound
import QtQuick
import qs.components.ui as UI
import QtQuick.Controls
import QtQuick.Layouts
import qs.config

UI.ColumnLayout {
    id: root
    spacing: Design.space8
    required property string label
    required property string family
    property string resetFamily: ""
    property string controlName: "font"
    property int previewSize: 20
    property bool editable: true
    readonly property string displayFamily: family || "Use existing fonts"
    signal familySelected(string family)
    property bool expanded: false
    onVisibleChanged: {
        if (!visible)
            expanded = false;
    }
    readonly property var families: Qt.fontFamilies().sort((a, b) => a.localeCompare(b))
    readonly property var matches: families.filter(name => name.toLowerCase().includes(search.text.trim().toLowerCase()))

    UI.RowLayout {
        Layout.fillWidth: true
        UI.Text {
            Layout.fillWidth: true
            text: root.label
            color: Design.textSecondary
            font.family: Design.fontFamily
            role: "label"
        }
        NotificationButton {
            objectName: root.controlName + "-reset"
            text: "Reset"
            enabled: root.editable && root.family !== root.resetFamily
            onClicked: root.familySelected(root.resetFamily)
        }
    }
    UI.Button {
        id: trigger
        highlighted: root.expanded
        background: UI.SelectTriggerSurface {
            control: trigger
            selected: trigger.highlighted
            reveal: menu.reveal
        }
        objectName: root.controlName + "-picker"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        implicitHeight: Math.max(80, Design.sectionHeadingSize + root.previewSize + Design.space8 + Design.space12 * 2)
        leftPadding: Design.space12
        rightPadding: Design.space12
        topInset: 0
        bottomInset: 0
        enabled: root.editable
        Accessible.name: root.label + ": " + root.displayFamily
        onClicked: root.expanded = !root.expanded

        contentItem: UI.RowLayout {
            UI.ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                spacing: Design.space8
                UI.Text {
                    Layout.fillWidth: true
                    text: root.displayFamily
                    textFormat: Text.PlainText
                    color: trigger.foreground
                    font.family: Design.fontFamily
                    role: "section"
                    font.bold: true
                    elide: Text.ElideRight
                }
                UI.Text {
                    role: "bar"
                    Layout.fillWidth: true
                    text: "The quick brown fox · 12:34 · 100%"
                    color: Design.textSecondary
                    font.family: root.family || Design.fontFamily
                    font.pixelSize: root.previewSize
                    elide: Text.ElideRight
                    Accessible.name: root.label + " preview"
                }
            }
            UI.Text {
                text: root.expanded ? "▴" : "▾"
                color: trigger.foreground
                role: "panel"
            }
        }
        UI.SelectPopup {
            id: menu
            parent: trigger
            x: 0
            y: trigger.height - Design.borderWidth
            width: trigger.width
            height: search.implicitHeight + Design.space16 + Math.min(Math.max(Design.controlHeight, choices.contentHeight), 160) + padding * 2
            visible: root.expanded

            onOpened: {
                search.clear();
                choices.currentIndex = root.matches.indexOf(root.family);
                choices.positionViewAtIndex(Math.max(0, choices.currentIndex), ListView.Contain);
                search.forceActiveFocus();
            }
            onClosed: {
                root.expanded = false;
                if (root.visible)
                    trigger.forceActiveFocus();
            }

            contentItem: UI.ColumnLayout {
                spacing: 0
                UI.TextField {
                    id: search
                    objectName: root.controlName + "-search"
                    Layout.margins: Design.space8
                    Layout.fillWidth: true
                    placeholderText: "Search installed fonts…"
                    Accessible.name: "Search " + root.label.toLowerCase() + " families"
                    onTextChanged: choices.currentIndex = root.matches.length ? 0 : -1
                    Keys.onDownPressed: {
                        if (choices.count) {
                            choices.currentIndex = Math.max(0, choices.currentIndex);
                            choices.forceActiveFocus();
                        }
                    }
                    onAccepted: {
                        if (choices.currentIndex >= 0)
                            root.choose(root.matches[choices.currentIndex]);
                    }
                }
                ListView {
                    id: choices
                    objectName: root.controlName + "-choices"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    model: root.matches
                    spacing: 0
                    keyNavigationEnabled: true
                    highlightMoveDuration: 0
                    ScrollBar.vertical: UI.ScrollBar {}
                    Keys.onReturnPressed: {
                        if (currentIndex >= 0)
                            root.choose(root.matches[currentIndex]);
                    }
                    Keys.onEnterPressed: {
                        if (currentIndex >= 0)
                            root.choose(root.matches[currentIndex]);
                    }
                    delegate: UI.MenuItem {
                        id: option
                        required property string modelData
                        required property int index
                        width: choices.width
                        readonly property bool selectedFont: modelData === root.family
                        height: Design.controlHeight
                        leftPadding: Design.space8
                        rightPadding: Design.space8
                        highlighted: selectedFont || (choices.activeFocus && choices.currentIndex === index)
                        hoverEnabled: true
                        Accessible.name: modelData
                        Accessible.checkable: true
                        Accessible.checked: modelData === root.family
                        onClicked: root.choose(modelData)

                        contentItem: UI.Text {
                            text: option.modelData
                            textFormat: Text.PlainText
                            color: option.foreground
                            font.family: Design.fontFamily
                            role: "body"
                            font.bold: option.selectedFont
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                    }
                    UI.Text {
                        anchors.centerIn: parent
                        visible: choices.count === 0
                        text: "No matching fonts"
                        color: Design.textSecondary
                        font.family: Design.fontFamily
                        role: "body"
                    }
                }
            }
        }
    }
    function choose(family) {
        root.familySelected(family);
        root.expanded = false;
        trigger.forceActiveFocus();
    }
}
