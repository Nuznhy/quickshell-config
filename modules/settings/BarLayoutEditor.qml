pragma ComponentBehavior: Bound
import QtQuick
import qs.components.ui as UI
import QtQuick.Controls
import QtQuick.Layouts
import qs.config
import qs.components.shared
import qs.services.liquidctl

FocusScope {
    id: root
    signal settingsRequested(string widgetId)
    property string selectedId: ""
    property string hoveredId: ""
    readonly property var sectionNames: Theme.verticalBar ? ["Top", "Middle", "Bottom"] : ["Left", "Center", "Right"]
    readonly property var shownIds: ["start", "center", "end"].reduce((ids, section) => ids.concat(root.visibleIds(section)), [])
    readonly property var hiddenIds: BarLayout.state.disabled.filter(id => root.available(id))
    readonly property string hiddenId: hiddenIds[hiddenPicker.currentIndex] || ""
    readonly property string selectedSection: ["start", "center", "end"].find(section => BarLayout.ids(section).includes(selectedId)) || ""
    readonly property int selectedIndex: selectedSection ? visibleIds(selectedSection).indexOf(selectedId) : -1
    property string dragId: ""
    property bool dragCanceled: false
    property point pointer: Qt.point(0, 0)
    property string destination: ""
    property int insertionIndex: -1
    readonly property bool dragging: dragId !== ""
    implicitWidth: 840
    implicitHeight: 520
    onVisibleChanged: {
        if (visible)
            Liquidctl.probe();
        if (!visible)
            cancelDrag();
    }
    Component.onCompleted: Liquidctl.probe()
    function available(id) {
        return id !== "liquidctl" || Liquidctl.installed;
    }
    Keys.onEscapePressed: event => {
        if (dragging) {
            cancelDrag();
            event.accepted = true;
        } else
            event.accepted = false;
    }

    function cancelDrag() {
        dragCanceled = true;
        dragId = "";
        destination = "";
        insertionIndex = -1;
    }
    function updateTarget(point) {
        pointer = point;
        destination = "";
        insertionIndex = -1;
        for (let i = 0; i < lanes.count; ++i) {
            const lane = lanes.itemAt(i);
            const p = lane.viewport.mapFromItem(root, point.x, point.y);
            if (p.x < 0 || p.x > lane.viewport.width || p.y < 0 || p.y > lane.viewport.height)
                continue;
            destination = lane.section;
            insertionIndex = Math.max(0, Math.min(lane.count, Math.floor((p.y + lane.viewport.contentY + 26) / 58)));
            break;
        }
    }
    function visibleIds(section) {
        return BarLayout.ids(section).filter(id => BarLayout.isEnabled(id) && root.available(id));
    }
    // Drag targets are visible boundaries; hidden widgets keep their saved slots.
    function moveVisible(id, section, index) {
        const visible = visibleIds(section);
        const all = BarLayout.ids(section);
        BarLayout.move(id, section, index < visible.length ? all.indexOf(visible[index]) : all.length);
    }
    function moveSelected(offset) {
        if (selectedIndex < 0)
            return;
        moveVisible(selectedId, selectedSection, selectedIndex + (offset > 0 ? 2 : -1));
    }
    function finishDrag() {
        const id = dragId, section = destination, index = insertionIndex;
        cancelDrag();
        if (id && section && index >= 0)
            moveVisible(id, section, index);
    }

    Timer {
        interval: 30
        running: root.dragging
        repeat: true
        onTriggered: {
            for (let i = 0; i < lanes.count; ++i) {
                const lane = lanes.itemAt(i);
                if (lane.section !== root.destination)
                    continue;
                const view = lane.viewport;
                const p = view.mapFromItem(root, root.pointer.x, root.pointer.y);
                const delta = p.y < 28 ? -8 : p.y > view.height - 28 ? 8 : 0;
                view.contentY = Math.max(0, Math.min(Math.max(0, view.contentHeight - view.height), view.contentY + delta));
            }
            root.updateTarget(root.pointer);
        }
    }

    UI.ColumnLayout {
        anchors.fill: parent
        spacing: Design.space16
        UI.RowLayout {
            Layout.fillWidth: true
            UI.ComboBox {
                objectName: "selected-widget"
                Layout.fillWidth: true
                Layout.minimumWidth: 100
                model: ["Select widget…"].concat(root.shownIds.map(id => BarLayout.entry(id).label))
                currentIndex: root.shownIds.indexOf(root.selectedId) + 1
                Accessible.name: "Widget to move"
                onActivated: index => root.selectedId = root.shownIds[index - 1] || ""
            }
            UI.Button {
                objectName: "move-earlier"
                text: "Earlier"
                enabled: root.selectedIndex > 0 && !root.dragging
                onClicked: root.moveSelected(-1)
            }
            UI.Button {
                objectName: "move-later"
                text: "Later"
                enabled: root.selectedIndex >= 0 && root.selectedIndex < root.visibleIds(root.selectedSection).length - 1 && !root.dragging
                onClicked: root.moveSelected(1)
            }
            UI.ComboBox {
                objectName: "move-section"
                Layout.preferredWidth: 112
                model: root.sectionNames
                currentIndex: ["start", "center", "end"].indexOf(root.selectedSection)
                displayText: currentIndex >= 0 ? "To " + currentText : "Move to…"
                enabled: root.selectedId !== "" && !root.dragging
                Accessible.name: "Move selected widget to section"
                onActivated: index => BarLayout.move(root.selectedId, ["start", "center", "end"][index], BarLayout.ids(["start", "center", "end"][index]).length)
            }
            UI.Button {
                objectName: "undo-layout"
                text: "Undo"
                enabled: BarLayout.canUndo && !root.dragging
                onClicked: BarLayout.undo()
            }
            NotificationButton {
                objectName: "resetLayout"
                text: "Reset layout"
                enabled: BarLayout.ready && !root.dragging
                onClicked: BarLayout.reset()
            }
        }
        UI.RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Design.space12
            Repeater {
                id: lanes
                model: ["start", "center", "end"]
                delegate: UI.Card {
                    id: lane
                    required property string modelData
                    required property int index
                    property string section: modelData
                    property alias viewport: scroll
                    readonly property int count: cards.count
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1

                    border.color: root.destination === section ? Design.accent : Design.border
                    UI.Text {
                        x: Design.panelPadding
                        y: 14
                        text: root.sectionNames[lane.index]
                        color: Design.text
                        font.family: Design.fontFamily
                        role: "section"
                        font.bold: true
                    }
                    Flickable {
                        id: scroll
                        objectName: "lane-" + lane.section
                        anchors.fill: parent
                        anchors.margins: Design.space8
                        anchors.topMargin: Design.controlHeight + Design.space16
                        contentWidth: width
                        contentHeight: Math.max(height, cards.count * 58 + 4)
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        interactive: !root.dragging
                        ScrollBar.vertical: UI.ScrollBar {}
                        UI.Text {
                            visible: cards.count === 0
                            anchors.centerIn: parent
                            text: "Drop widgets here"
                            color: Design.textSecondary
                            font.family: Design.fontFamily
                            role: "label"
                        }
                        Repeater {
                            id: cards
                            model: root.visibleIds(lane.section)
                            delegate: Rectangle {
                                id: card
                                required property string modelData
                                required property int index
                                objectName: "card-" + modelData
                                x: 2
                                y: 2 + index * 58
                                width: scroll.width - 4
                                height: 50
                                radius: Design.radiusControl
                                color: handle.containsMouse ? Design.border : Design.surfaceRaised
                                opacity: root.dragId === modelData ? 0.3 : BarLayout.isEnabled(modelData) ? 1 : 0.55
                                border.color: root.selectedId === modelData ? Design.accent : "transparent"
                                MouseArea {
                                    id: handle
                                    objectName: "drag-" + card.modelData
                                    anchors.fill: parent
                                    anchors.rightMargin: BarLayout.entry(card.modelData).settings ? 88 : 54
                                    hoverEnabled: true
                                    enabled: BarLayout.ready
                                    cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    property point start
                                    onPressed: event => {
                                        root.selectedId = card.modelData;
                                        start = mapToItem(root, event.x, event.y);
                                        root.dragCanceled = false;
                                        root.forceActiveFocus();
                                    }
                                    onPositionChanged: event => {
                                        if (!pressed || root.dragCanceled)
                                            return;
                                        const p = mapToItem(root, event.x, event.y);
                                        if (!root.dragging && Math.abs(p.x - start.x) + Math.abs(p.y - start.y) > 8)
                                            root.dragId = card.modelData;
                                        if (root.dragging)
                                            root.updateTarget(p);
                                    }
                                    onContainsMouseChanged: root.hoveredId = containsMouse ? card.modelData : ""
                                    onReleased: {
                                        const wasDragging = root.dragging || root.dragCanceled;
                                        root.finishDrag();
                                        if (!wasDragging && BarLayout.entry(card.modelData).settings)
                                            root.settingsRequested(card.modelData);
                                    }
                                    onCanceled: root.cancelDrag()
                                    UI.Text {
                                        anchors.fill: parent
                                        anchors.leftMargin: Design.space8
                                        anchors.rightMargin: Design.space4
                                        text: "⠿  " + BarLayout.entry(card.modelData).label + (BarLayout.entry(card.modelData).settings ? "   ›" : "")
                                        color: Design.text
                                        font.family: Design.fontFamily
                                        role: "body"
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                    }
                                }
                                UI.IconButton {
                                    id: configureButton
                                    objectName: "settings-" + card.modelData
                                    visible: !!BarLayout.entry(card.modelData).settings
                                    anchors.right: parent.right
                                    anchors.rightMargin: 54
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 28
                                    height: 28
                                    text: "󰒓"
                                    enabled: BarLayout.ready && !root.dragging
                                    Accessible.name: "Configure " + BarLayout.entry(card.modelData).label
                                    ToolTip.visible: hovered || activeFocus
                                    ToolTip.text: configureButton.Accessible.name
                                    onClicked: root.settingsRequested(card.modelData)
                                }
                                ControlSwitch {
                                    objectName: "toggle-" + card.modelData
                                    anchors.right: parent.right
                                    anchors.rightMargin: Design.space8
                                    anchors.verticalCenter: parent.verticalCenter
                                    value: BarLayout.isEnabled(card.modelData)
                                    enabled: BarLayout.ready && !root.dragging
                                    Accessible.name: "Show " + BarLayout.entry(card.modelData).label
                                    onChangeRequested: value => {
                                        BarLayout.setEnabled(card.modelData, value);
                                        if (!value)
                                            hiddenPicker.currentIndex = root.hiddenIds.indexOf(card.modelData);
                                    }
                                }
                            }
                        }
                        Rectangle {
                            visible: root.dragging && root.destination === lane.section
                            x: 2
                            y: root.insertionIndex * 58
                            width: scroll.width - 4
                            height: 3
                            radius: Design.radiusSmall
                            color: Design.accent
                        }
                    }
                }
            }
        }
        UI.RowLayout {
            Layout.fillWidth: true
            visible: root.hiddenIds.length > 0
            UI.ColumnLayout {
                Layout.fillWidth: true
                UI.Text {
                    text: "Hidden widgets (" + root.hiddenIds.length + ")"
                    role: "label"
                    color: Design.text
                }
                UI.Text {
                    text: "Their saved positions are kept."
                    role: "caption"
                    color: Design.textSecondary
                }
            }
            UI.ComboBox {
                id: hiddenPicker
                objectName: "hidden-widgets"
                Layout.preferredWidth: 160
                model: root.hiddenIds.map(id => BarLayout.entry(id).label)
                Accessible.name: "Hidden widgets"
            }
            UI.IconButton {
                id: configureHidden
                objectName: "settings-" + root.hiddenId
                text: "󰒓"
                visible: !!root.hiddenId && !!BarLayout.entry(root.hiddenId).settings
                Accessible.name: "Configure " + (root.hiddenId ? BarLayout.entry(root.hiddenId).label : "widget")
                ToolTip.visible: hovered || activeFocus
                ToolTip.text: configureHidden.Accessible.name
                onClicked: root.settingsRequested(root.hiddenId)
            }
            UI.Button {
                objectName: "toggle-" + root.hiddenId
                text: "Show"
                enabled: !!root.hiddenId && BarLayout.ready
                onClicked: BarLayout.setEnabled(root.hiddenId, true)
            }
        }
    }
    Rectangle {
        visible: root.dragging
        x: Math.max(0, Math.min(root.width - width, root.pointer.x + 12))
        y: Math.max(0, Math.min(root.height - height, root.pointer.y + 12))
        width: 180
        height: 42
        z: 10
        radius: Design.radiusControl
        color: Design.accent
        UI.Text {
            anchors.centerIn: parent
            text: root.dragId ? BarLayout.entry(root.dragId).label : ""
            color: Design.background
            font.family: Design.fontFamily
            role: "body"
        }
    }
}
