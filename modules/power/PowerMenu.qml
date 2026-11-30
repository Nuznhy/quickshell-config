pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.components.ui as UI
import qs.config

FocusScope {
    id: root
    objectName: "power-menu"
    property bool active: false
    property bool busy: false
    property string currentAction: ""
    property string failedAction: ""
    property string errorMessage: ""
    property string confirmation: ""
    property string selectedAction: "lock"
    property int maximumHeight: 600
    readonly property var actions: [
        {
            action: "lock",
            label: "Lock",
            icon: "lock",
            description: "Keep your apps open and lock the screen.",
            progress: "Requesting screen lock…"
        },
        {
            action: "sleep",
            label: "Sleep",
            icon: "sleep",
            description: "Lock the screen and suspend the computer.",
            progress: "Preparing to sleep…"
        },
        {
            action: "reboot",
            label: "Restart",
            icon: "reboot",
            description: "Close apps and restart the computer.",
            progress: "Requesting restart…"
        },
        {
            action: "shutdown",
            label: "Shut down",
            icon: "power",
            description: "Close apps and turn off the computer.",
            progress: "Requesting shutdown…"
        }
    ]
    readonly property var pending: option(confirmation)
    readonly property bool choosing: !busy && !pending
    implicitWidth: 360
    implicitHeight: Math.min(maximumHeight, content.implicitHeight)
    signal actionRequested(string action)
    signal clearErrorRequested
    signal dismissed

    component ActionButton: UI.Button {
        id: control
        Keys.onReturnPressed: event => {
            if (!event.isAutoRepeat)
                control.clicked();
        }
        Keys.onEnterPressed: event => {
            if (!event.isAutoRepeat)
                control.clicked();
        }
    }

    function option(action) {
        return actions.find(entry => entry.action === action) || null;
    }
    function focusAction(action) {
        const index = actions.findIndex(entry => entry.action === action);
        if (active && choosing && index >= 0)
            buttons.itemAt(index).forceActiveFocus(Qt.TabFocusReason);
    }
    function choose(action) {
        if (!active || busy || !option(action))
            return;
        selectedAction = action;
        if (action === "reboot" || action === "shutdown") {
            confirmation = action;
            Qt.callLater(() => {
                if (active && pending && !busy)
                    cancel.forceActiveFocus(Qt.TabFocusReason);
            });
        } else {
            actionRequested(action);
        }
    }
    function cancelConfirmation() {
        const action = confirmation;
        confirmation = "";
        Qt.callLater(() => focusAction(action));
    }
    function navigate(delta) {
        const index = actions.findIndex(entry => entry.action === selectedAction);
        focusAction(actions[(index + delta + actions.length) % actions.length].action);
    }
    function focusCurrentView() {
        if (!active)
            return;
        if (busy)
            close.forceActiveFocus();
        else if (errorMessage && option(failedAction))
            retry.forceActiveFocus(Qt.TabFocusReason);
        else
            focusAction(selectedAction);
    }
    function ensureVisible(item) {
        const y = item.mapToItem(content, 0, 0).y;
        const view = scroll.contentItem;
        if (y < view.contentY)
            view.contentY = y;
        else if (y + item.height > view.contentY + scroll.height)
            view.contentY = Math.max(0, y + item.height - scroll.height);
    }
    onActiveChanged: {
        confirmation = "";
        selectedAction = "lock";
        if (active) {
            scroll.contentItem.contentY = 0;
            Qt.callLater(root.focusCurrentView);
        }
    }
    onBusyChanged: {
        confirmation = "";
        if (active) {
            scroll.contentItem.contentY = 0;
            Qt.callLater(root.focusCurrentView);
        }
    }
    Keys.onEscapePressed: {
        if (confirmation && !busy)
            cancelConfirmation();
        else
            dismissed();
    }

    UI.ScrollView {
        id: scroll
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        UI.ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: Design.space12
            UI.RowLayout {
                Layout.fillWidth: true
                UI.Icon {
                    name: "power"
                    size: Design.iconLarge
                    color: Design.accent
                }
                UI.ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Design.space2
                    UI.Text {
                        Layout.fillWidth: true
                        text: "Power"
                        role: "panel"
                        color: Design.text
                    }
                    UI.Text {
                        Layout.fillWidth: true
                        text: "Session and computer"
                        role: "caption"
                        color: Design.textSecondary
                    }
                }
                UI.IconButton {
                    id: close
                    objectName: "power-close"
                    text: "×"
                    Accessible.name: "Close power menu"
                    onClicked: root.dismissed()
                    Keys.onReturnPressed: root.dismissed()
                    Keys.onEnterPressed: root.dismissed()
                }
            }
            UI.Pane {
                objectName: "power-error"
                Layout.fillWidth: true
                visible: !!root.errorMessage && !root.busy && !root.pending
                padding: Design.space12
                background: UI.Card {
                    border.color: Design.danger
                }
                contentItem: UI.ColumnLayout {
                    spacing: Design.space8
                    UI.Text {
                        Layout.fillWidth: true
                        text: (root.option(root.failedAction)?.label || "Power action") + " failed"
                        color: Design.danger
                        role: "section"
                    }
                    UI.ScrollView {
                        id: errorScroll
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(120, errorText.implicitHeight)
                        contentWidth: availableWidth
                        clip: true
                        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                        UI.Text {
                            id: errorText
                            width: errorScroll.availableWidth
                            text: root.errorMessage
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            color: Design.text
                            role: "label"
                        }
                    }
                    UI.RowLayout {
                        Layout.fillWidth: true
                        ActionButton {
                            objectName: "power-dismiss-error"
                            text: "Dismiss"
                            onClicked: root.clearErrorRequested()
                        }
                        ActionButton {
                            id: retry
                            objectName: "power-retry"
                            text: "Try again"
                            visible: !!root.option(root.failedAction)
                            onClicked: root.choose(root.failedAction)
                        }
                    }
                }
            }
            UI.ColumnLayout {
                Layout.fillWidth: true
                visible: root.choosing
                spacing: Design.space8
                Repeater {
                    id: buttons
                    model: root.actions
                    delegate: ActionButton {
                        id: actionButton
                        required property var modelData
                        required property int index
                        objectName: "power-" + modelData.action
                        Layout.fillWidth: true
                        Layout.topMargin: index === 2 ? Design.space8 : 0
                        implicitHeight: Math.max(68, implicitContentHeight + Design.space16)
                        enabled: root.active && !root.busy
                        text: modelData.label
                        Accessible.description: modelData.description
                        onClicked: root.choose(modelData.action)
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                root.selectedAction = modelData.action;
                                root.ensureVisible(actionButton);
                            }
                        }
                        Keys.onDownPressed: root.navigate(1)
                        Keys.onUpPressed: root.navigate(-1)
                        contentItem: UI.RowLayout {
                            spacing: Design.space12
                            UI.Icon {
                                name: actionButton.modelData.icon
                                size: Design.iconLarge
                                color: actionButton.modelData.action === "shutdown" ? Design.danger : actionButton.foreground
                            }
                            UI.ColumnLayout {
                                Layout.fillWidth: true
                                spacing: Design.space2
                                UI.Text {
                                    Layout.fillWidth: true
                                    text: actionButton.modelData.label
                                    color: actionButton.foreground
                                    role: "body"
                                }
                                UI.Text {
                                    Layout.fillWidth: true
                                    text: actionButton.modelData.description
                                    color: actionButton.foreground
                                    opacity: 0.8
                                    role: "caption"
                                    wrapMode: Text.Wrap
                                }
                            }
                            UI.Text {
                                text: actionButton.index >= 2 ? "›" : ""
                                color: actionButton.foreground
                                role: "section"
                            }
                        }
                    }
                }
            }
            UI.ColumnLayout {
                objectName: "power-confirmation"
                Layout.fillWidth: true
                visible: !!root.pending && !root.busy
                spacing: Design.space12
                UI.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: Design.space8
                    name: root.pending?.icon || "power"
                    size: Design.iconDisplay
                    color: Design.danger
                }
                UI.Text {
                    Layout.fillWidth: true
                    text: root.confirmation === "reboot" ? "Restart this computer?" : "Shut down this computer?"
                    horizontalAlignment: Text.AlignHCenter
                    role: "section"
                    color: Design.text
                }
                UI.Text {
                    Layout.fillWidth: true
                    text: "Save your work before continuing. Open apps will close."
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    role: "body"
                    color: Design.textSecondary
                }
                UI.RowLayout {
                    Layout.fillWidth: true
                    spacing: Design.space8
                    ActionButton {
                        id: cancel
                        objectName: "power-cancel"
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: "Cancel"
                        enabled: root.active && !root.busy
                        onClicked: root.cancelConfirmation()
                        KeyNavigation.right: confirm
                    }
                    ActionButton {
                        id: confirm
                        objectName: "power-confirm"
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        text: root.pending?.label || "Continue"
                        variant: "primary"
                        accentColor: Design.danger
                        enabled: root.active && !!root.pending && !root.busy
                        onClicked: root.actionRequested(root.confirmation)
                        KeyNavigation.left: cancel
                    }
                }
            }
            UI.ColumnLayout {
                objectName: "power-progress"
                Layout.fillWidth: true
                visible: root.busy
                spacing: Design.space12
                UI.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    name: root.option(root.currentAction)?.icon || "power"
                    size: Design.iconDisplay
                    color: Design.accent
                    SequentialAnimation on opacity {
                        running: root.busy && root.active && !Design.reducedMotion
                        loops: Animation.Infinite
                        NumberAnimation {
                            to: 0.4
                            duration: 650
                        }
                        NumberAnimation {
                            to: 1
                            duration: 650
                        }
                    }
                }
                UI.Text {
                    Layout.fillWidth: true
                    text: root.option(root.currentAction)?.progress || "Working…"
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    role: "section"
                    color: Design.text
                }
                UI.Text {
                    Layout.fillWidth: true
                    text: "You can close this menu. The request will continue."
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    role: "label"
                    color: Design.textSecondary
                }
            }
            UI.Text {
                Layout.fillWidth: true
                visible: root.choosing && !root.errorMessage
                text: "↑ ↓ Choose   ·   Enter Select   ·   Esc Close"
                horizontalAlignment: Text.AlignHCenter
                color: Design.textSecondary
                role: "caption"
            }
        }
    }
}
