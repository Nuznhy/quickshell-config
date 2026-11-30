pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.ui as UI
import qs.components.shared
import qs.modules.appearance

UI.ColumnLayout {
    id: root
    property string highlightKey: ""
    spacing: Design.space16
    component Label: UI.Text {
        Layout.fillWidth: true
        color: Design.text
        font.family: Design.fontFamily
        role: "body"
        wrapMode: Text.WordWrap
    }
    component Choice: UI.Button {
        id: choice
        highlighted: selected
        property bool selected: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        implicitHeight: Design.controlHeight
        padding: Design.space8
        topInset: 0
        bottomInset: 0
        enabled: Theme.ready
        Accessible.checkable: true
        Accessible.checked: selected
    }

    SettingsSection {
        objectName: "geometry"
        highlighted: root.highlightKey === "geometry"
        title: "Bar style"
        description: "Position, transparency, and space around your bar."
        UI.RowLayout {
            Layout.fillWidth: true
            spacing: Design.space4
            Repeater {
                model: ["top", "left", "bottom", "right"]
                Choice {
                    required property string modelData
                    objectName: "appearance-position-" + modelData
                    text: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                    Accessible.name: "Bar position: " + text
                    selected: Theme.barPosition === modelData
                    onClicked: Theme.setBarPosition(modelData)
                }
            }
        }
        UI.GridLayout {
            Layout.fillWidth: true
            Layout.maximumWidth: 680
            columns: width >= 480 ? 2 : 1
            columnSpacing: Design.space24
            rowSpacing: Design.space12
            AppearanceSlider {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                label: "Opacity"
                minimum: 20
                maximum: 100
                suffix: "%"
                value: Theme.barOpacity * 100
                onValueEdited: value => Theme.setBarOpacity(value / 100)
                onEditingFinished: Theme.save()
            }
            AppearanceSlider {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                label: "Corner rounding"
                maximum: Theme.maximumBarRadius
                value: Theme.barRadius
                onValueEdited: value => Theme.setBarGeometry("barRadius", value)
                onEditingFinished: Theme.save()
            }
            AppearanceSlider {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                label: "Space from screen edge"
                value: Theme.barTopMargin
                onValueEdited: value => Theme.setBarGeometry("barTopMargin", value)
                onEditingFinished: Theme.save()
            }
            AppearanceSlider {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.minimumWidth: 0
                label: "Space at bar ends"
                value: Theme.barSideMargin
                onValueEdited: value => Theme.setBarGeometry("barSideMargin", value)
                onEditingFinished: Theme.save()
            }
        }
        UI.Button {
            text: "Reset bar style"
            onClicked: Theme.resetSection("geometry")
        }
    }

    SettingsSection {
        objectName: "widget-style"
        highlighted: root.highlightKey === "widget-style"
        title: "Button effects"
        description: "Customize hover, active, and focus effects for bar buttons on every monitor."
        WidgetStyleSettings {
            Layout.fillWidth: true
        }
    }

    SettingsSection {
        objectName: "displays"
        highlighted: root.highlightKey === "displays"
        title: "Displays"
        description: "Choose where the bar appears. At least one display stays enabled."
        UI.GridLayout {
            Layout.fillWidth: true
            columns: width >= 560 ? 2 : 1
            columnSpacing: Design.space12
            rowSpacing: Design.space8
            Repeater {
                model: Theme.connectedScreens
                delegate: Rectangle {
                    id: monitorCard
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.minimumWidth: 0
                    implicitHeight: 48
                    color: Design.surfaceRaised
                    radius: Design.radiusControl
                    UI.RowLayout {
                        anchors.fill: parent
                        anchors.margins: Design.panelPadding
                        Label {
                            Layout.minimumWidth: 0
                            text: monitorCard.modelData.name
                            wrapMode: Text.NoWrap
                            elide: Text.ElideRight
                        }
                        ControlSwitch {
                            value: Theme.barEnabled(monitorCard.modelData.name)
                            enabled: Theme.ready && (!value || Theme.enabledBarScreens.length > 1)
                            Accessible.name: "Show bar on " + monitorCard.modelData.name
                            onChangeRequested: value => Theme.setBarEnabled(monitorCard.modelData.name, value)
                        }
                    }
                }
            }
        }
    }
}
