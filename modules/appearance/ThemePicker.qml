pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.wallpaper
import qs.components.shared
import qs.components.ui as UI
import QtQuick.Controls
import QtQuick.Layouts
import qs.config

UI.ColumnLayout {
    id: root
    property string highlightKey: ""
    spacing: Design.space16
    focus: true
    signal dismissed
    Keys.onEscapePressed: dismissed()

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
        objectName: "kit"
        highlighted: root.highlightKey === "kit"
        title: "UI kit"
        description: "Choose the look of the bar and controls."
        UiKitPicker {
            Layout.fillWidth: true
        }
    }

    SettingsSection {
        objectName: "colors"
        highlighted: root.highlightKey === "colors"
        title: "Colors"
        description: Theme.presets.some(preset => preset.kit === Theme.uiKit) ? "Choose a palette, including this kit's native colors, and a light or dark look." : "Choose a palette and a light or dark look."
        UI.GridLayout {
            Layout.fillWidth: true
            columns: width >= 560 ? 2 : 1
            columnSpacing: Design.space20
            rowSpacing: Design.space12
            ThemeDropdown {
                Layout.fillWidth: true
                Layout.preferredWidth: 3
                Layout.minimumWidth: 0
            }
            UI.ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 2
                Layout.minimumWidth: 0
                spacing: Design.space8
                Label {
                    text: "Color mode"
                    color: Design.textSecondary
                    role: "label"
                }
                UI.RowLayout {
                    Layout.fillWidth: true
                    spacing: Design.space4
                    Choice {
                        text: "Dark"
                        selected: Theme.mode === "dark"
                        onClicked: Theme.selectMode("dark")
                    }
                    Choice {
                        text: "Light"
                        selected: Theme.mode === "light"
                        onClicked: Theme.selectMode("light")
                    }
                }
            }
        }
        WallpaperThemeSettings {}
    }

    SettingsSection {
        objectName: "motion"
        highlighted: root.highlightKey === "motion"
        title: "Motion"
        description: "Show changes immediately and use still loading indicators across all UI kits."
        UI.RowLayout {
            Layout.fillWidth: true
            Label {
                text: "Reduce motion"
            }
            UI.Switch {
                objectName: "reduced-motion"
                Accessible.name: "Reduce motion"
                checked: Theme.reducedMotion
                enabled: Theme.ready
                onToggled: Theme.setReducedMotion(checked)
            }
        }
    }

    SettingsSection {
        objectName: "typography"
        highlighted: root.highlightKey === "typography"
        title: "Text & icon"
        description: "Choose desktop and bar fonts, adjust text sizes, and pick your settings button."
        SystemFontSettings {
            Layout.fillWidth: true
        }
        BarFontPicker {
            Layout.fillWidth: true
        }
        AppearanceSlider {
            Layout.fillWidth: true
            Layout.maximumWidth: 340
            label: "Bar text size"
            minimum: 12
            maximum: 28
            value: Theme.fontSize
            onValueEdited: value => Theme.setFontSize(value)
            onEditingFinished: Theme.save()
        }
        SettingsIconEditor {
            Layout.fillWidth: true
        }
        UI.Button {
            text: "Reset bar text and icon"
            onClicked: Theme.resetSection("typography")
        }
    }
}
