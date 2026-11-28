pragma ComponentBehavior: Bound
import QtQuick
import qs.components.ui as UI
import QtQuick.Controls
import QtQuick.Layouts
import qs.config

UI.ColumnLayout {
    id: root
    required property string label
    required property real value
    property real minimum: 0
    property real maximum: 40
    property real stepSize: 1
    property string suffix: " px"
    signal valueEdited(real value)
    signal editingFinished
    spacing: Design.space4

    UI.RowLayout {
        Layout.fillWidth: true
        UI.FieldLabel {
            Layout.fillWidth: true
            text: root.label
            color: Design.textSecondary
            font.family: Design.fontFamily
            role: "label"
            wrapMode: Text.WordWrap
        }
        UI.TextField {
            id: number
            objectName: "appearance-number"
            Layout.preferredWidth: 76
            text: Math.round(root.value).toString()
            horizontalAlignment: TextInput.AlignRight
            selectByMouse: true
            enabled: Theme.ready
            validator: IntValidator {
                bottom: Math.ceil(root.minimum)
                top: Math.floor(root.maximum)
            }
            Accessible.name: root.label + " value"
            function commit() {
                if (!acceptableInput) {
                    text = Math.round(root.value).toString();
                    return;
                }
                const snapped = root.minimum + Math.round((Number(text) - root.minimum) / root.stepSize) * root.stepSize;
                const next = Math.max(root.minimum, Math.min(root.maximum, snapped));
                if (next !== root.value) {
                    root.valueEdited(next);
                    root.editingFinished();
                }
                text = Math.round(root.value).toString();
            }
            onEditingFinished: commit()
            onActiveFocusChanged: {
                if (!activeFocus)
                    commit();
            }
            Keys.onEscapePressed: {
                text = Math.round(root.value).toString();
                focus = false;
            }
            Connections {
                target: root
                function onValueChanged() {
                    if (!number.activeFocus)
                        number.text = Math.round(root.value).toString();
                }
            }
        }
        UI.Text {
            text: root.suffix.trim()
            color: Design.textSecondary
            role: "caption"
        }
    }
    UI.Slider {
        id: slider
        Layout.fillWidth: true
        from: root.minimum
        to: root.maximum
        stepSize: root.stepSize
        value: root.value
        enabled: Theme.ready
        wheelEnabled: false
        Accessible.name: root.label
        onMoved: root.valueEdited(value)
        onPressedChanged: {
            if (!pressed && Theme.ready)
                root.editingFinished();
        }
    }
}
