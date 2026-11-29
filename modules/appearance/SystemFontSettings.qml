pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components.shared
import qs.components.ui as UI
import qs.services.appearance

UI.ColumnLayout {
    id: root
    spacing: Design.space12
    UI.Text {
        Layout.fillWidth: true
        text: "Desktop fonts apply to shell menus, GTK and compatible Qt apps. Monospace applies to apps using the system default and existing Ghostty / Foot configs, including terminal editors. Apps with their own font settings may need separate changes."
        wrapMode: Text.WordWrap
        role: "caption"
        color: Design.textSecondary
    }
    Repeater {
        model: ["system", "monospace"]
        delegate: UI.ColumnLayout {
            id: group
            required property string modelData
            readonly property string family: Theme[modelData + "FontFamily"]
            readonly property int size: Theme[modelData + "FontSize"]
            Layout.fillWidth: true
            spacing: Design.space8
            FontPicker {
                Layout.fillWidth: true
                label: group.modelData === "system" ? "Desktop UI font" : "Monospace font"
                controlName: group.modelData + "-font"
                family: group.family
                previewSize: Math.round(group.size * 96 / 72)
                editable: Theme.ready
                onFamilySelected: family => Theme.setSystemFont(group.modelData, family, group.size)
            }
            AppearanceSlider {
                objectName: group.modelData + "-font-size"
                Layout.fillWidth: true
                Layout.maximumWidth: 340
                enabled: group.family.length > 0
                label: group.modelData === "system" ? "Desktop text size" : "Monospace text size"
                suffix: " pt"
                minimum: 8
                maximum: 24
                value: group.size
                onValueEdited: value => Theme.setSystemFont(group.modelData, group.family, value)
                onEditingFinished: Theme.save()
            }
        }
    }
    UI.Text {
        Layout.fillWidth: true
        text: SystemFonts.errorMessage || (SystemFonts.busy || SystemFonts.pending ? "Applying fonts…" : "Reopen apps to pick up font changes. Reset restores the settings from before your first change.")
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        role: "caption"
        color: SystemFonts.errorMessage ? Design.danger : Design.textSecondary
    }
    UI.Button {
        text: "Retry applying fonts"
        visible: SystemFonts.errorMessage.length > 0
        enabled: !SystemFonts.busy && !SystemFonts.pending
        onClicked: SystemFonts.schedule()
    }
}
