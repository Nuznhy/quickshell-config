pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.components.shared
import qs.components.ui as UI
import qs.config
import qs.config as ConfigScripts

UI.ColumnLayout {
    id: root
    spacing: Design.space12
    enabled: Theme.ready
    property string previewState: "interactive"
    property int editorTab: 0
    readonly property var style: ConfigScripts.WidgetStyle.normalize(Theme.widgetStyle)
    readonly property bool animated: style.lines === "animated" || style.background === "animated"
    readonly property var modes: ["off", "instant", "animated"]

    function colorValue(value) {
        return value.startsWith("#") ? value : Design.barColor(value);
    }
    function hexColor(value) {
        const color = Qt.tint(value, "transparent");
        return "#" + [color.r, color.g, color.b].map(channel => Math.round(channel * 255).toString(16).padStart(2, "0")).join("");
    }

    component ChoiceField: UI.ColumnLayout {
        id: choice
        required property string label
        required property string setting
        required property var labels
        required property var values
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        spacing: Design.space4
        UI.FieldLabel {
            text: choice.label
        }
        UI.ComboBox {
            objectName: "widget-style-" + choice.setting
            Layout.fillWidth: true
            model: choice.labels
            currentIndex: choice.values.indexOf(root.style[choice.setting])
            Accessible.name: choice.label
            onActivated: index => Theme.setWidgetStyle(choice.setting, choice.values[index])
        }
    }
    component ValueField: AppearanceSlider {
        id: field
        required property string setting
        objectName: "widget-style-" + setting
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        value: root.style[setting]
        onValueEdited: value => Theme.setWidgetStyle(field.setting, value)
        onEditingFinished: Theme.save()
    }
    component ColorField: UI.ColumnLayout {
        id: field
        required property string label
        required property string setting
        readonly property var roles: ["accent", "text", "success", "warning", "danger"]
        readonly property string value: root.style[setting]
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.minimumWidth: 0
        spacing: Design.space4
        UI.FieldLabel {
            text: field.label
        }
        UI.RowLayout {
            Layout.fillWidth: true
            Rectangle {
                Layout.preferredWidth: Design.controlHeight
                Layout.preferredHeight: Design.controlHeight
                radius: Design.radiusControl
                color: root.colorValue(field.value)
                border.width: Design.borderWidth
                border.color: Design.border
            }
            UI.ComboBox {
                objectName: "widget-style-" + field.setting
                Layout.fillWidth: true
                model: ["Accent", "Foreground", "Success", "Warning", "Danger", "Custom"]
                currentIndex: field.roles.includes(field.value) ? field.roles.indexOf(field.value) : 5
                Accessible.name: field.label
                onActivated: index => Theme.setWidgetStyle(field.setting, index < field.roles.length ? field.roles[index] : root.hexColor(root.colorValue(field.value)))
            }
        }
        UI.TextField {
            id: hexInput
            objectName: "widget-style-" + field.setting + "-hex"
            Layout.fillWidth: true
            visible: field.value.startsWith("#")
            text: field.value
            placeholderText: "#rrggbb"
            maximumLength: 7
            Accessible.name: field.label + " hex color"
            validator: RegularExpressionValidator {
                regularExpression: /#[0-9a-fA-F]{6}/
            }
            invalid: !acceptableInput
            onEditingFinished: {
                if (acceptableInput)
                    Theme.setWidgetStyle(field.setting, text);
                else
                    text = field.value;
            }
            Connections {
                target: field
                function onValueChanged() {
                    hexInput.text = field.value;
                }
            }
        }
    }

    UI.RowLayout {
        Layout.fillWidth: true
        UI.FieldLabel {
            text: "Preset"
        }
        UI.ComboBox {
            objectName: "widget-style-preset"
            Layout.fillWidth: true
            model: ConfigScripts.WidgetStyle.presets.map(entry => entry.label)
            currentIndex: ConfigScripts.WidgetStyle.presetIndex(root.style)
            displayText: currentIndex < 0 ? "Custom" : textAt(currentIndex)
            Accessible.name: "Bar button effect preset"
            onActivated: index => Theme.applyWidgetStylePreset(ConfigScripts.WidgetStyle.presets[index].id)
        }
    }
    UI.Card {
        Layout.fillWidth: true
        implicitHeight: Theme.verticalBar ? 140 : 82
        Item {
            id: sample
            objectName: "widget-style-preview"
            width: Theme.verticalBar ? 64 : 120
            height: Theme.verticalBar ? 110 : 42
            anchors.centerIn: parent
            property bool selected: false
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: "Bar button preview"
            Accessible.checkable: true
            Accessible.checked: selected
            Accessible.onPressAction: selected = !selected
            Keys.onSpacePressed: selected = !selected
            Keys.onReturnPressed: selected = !selected
            BarHoverIndicator {
                objectName: "widget-style-preview-indicator"
                anchors.fill: parent
                hovered: root.previewState === "hover" || (root.previewState === "interactive" && sampleMouse.containsMouse)
                focused: root.previewState === "focus" || (root.previewState === "interactive" && sample.activeFocus)
                active: root.previewState === "active" || (root.previewState === "interactive" && sample.selected)
            }
            UI.Text {
                anchors.centerIn: parent
                text: root.previewState === "interactive" ? sample.selected ? "Active" : "Preview" : root.previewState.charAt(0).toUpperCase() + root.previewState.slice(1)
                role: "body"
            }
            MouseArea {
                id: sampleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.previewState = "interactive";
                    sample.selected = !sample.selected;
                }
            }
        }
    }
    UI.SegmentedControl {
        objectName: "widget-style-preview-state"
        Layout.fillWidth: true
        model: ["Interactive", "Hover", "Active", "Focus"]
        currentIndex: ["interactive", "hover", "active", "focus"].indexOf(root.previewState)
        onSelected: index => root.previewState = ["interactive", "hover", "active", "focus"][index]
    }
    UI.HelperText {
        Layout.fillWidth: true
        text: Design.reducedMotion ? "Reduce motion is on. Effects appear immediately; your animation preferences are kept." : "Hover or click the preview, or choose a state to keep it visible while editing. Changes apply to every bar."
        wrapMode: Text.WordWrap
    }

    UI.SegmentedControl {
        objectName: "widget-style-tab"
        Layout.fillWidth: true
        model: ["Lines", "Background", "Active", "Timing"]
        currentIndex: root.editorTab
        onSelected: index => root.editorTab = index
    }
    StackLayout {
        Layout.fillWidth: true
        currentIndex: root.editorTab
        UI.ColumnLayout {
            spacing: Design.space12
            UI.FieldLabel {
                text: "Edge lines"
            }
            UI.SegmentedControl {
                objectName: "widget-style-lines"
                Layout.fillWidth: true
                model: ["Off", "Instant", "Animated"]
                currentIndex: root.modes.indexOf(root.style.lines)
                onSelected: index => Theme.setWidgetStyle("lines", root.modes[index])
            }
            UI.GridLayout {
                Layout.fillWidth: true
                visible: root.style.lines !== "off"
                columns: width >= 480 ? 2 : 1
                uniformCellWidths: true
                columnSpacing: Design.space24
                rowSpacing: Design.space12
                ChoiceField {
                    label: "Line animation"
                    setting: "lineAnimation"
                    labels: ["Fade", "Grow from center", "Slide in"]
                    values: ["fade", "grow", "slide"]
                    enabled: root.style.lines === "animated"
                }
                ChoiceField {
                    label: "Line placement"
                    setting: "linePlacement"
                    labels: ["Both edges", "Screen edge", "Inner edge"]
                    values: ["both", "outer", "inner"]
                }
                ValueField {
                    setting: "lineThickness"
                    label: "Line thickness"
                    minimum: 1
                    maximum: 6
                }
                ValueField {
                    setting: "lineLength"
                    label: "Line length"
                    minimum: 20
                    maximum: 100
                    suffix: "%"
                }
                ValueField {
                    setting: "lineInset"
                    label: "Distance from edge"
                    maximum: 12
                }
                UI.RowLayout {
                    Layout.fillWidth: true
                    UI.FieldLabel {
                        Layout.fillWidth: true
                        text: "Rounded line ends"
                    }
                    UI.Switch {
                        objectName: "widget-style-roundedLines"
                        checked: root.style.roundedLines
                        Accessible.name: "Rounded line ends"
                        onToggled: Theme.setWidgetStyle("roundedLines", checked)
                    }
                }
            }
        }
        UI.ColumnLayout {
            spacing: Design.space12
            UI.FieldLabel {
                text: "Background"
            }
            UI.SegmentedControl {
                objectName: "widget-style-background"
                Layout.fillWidth: true
                model: ["Off", "Instant", "Animated"]
                currentIndex: root.modes.indexOf(root.style.background)
                onSelected: index => Theme.setWidgetStyle("background", root.modes[index])
            }
            UI.GridLayout {
                Layout.fillWidth: true
                visible: root.style.background !== "off"
                columns: width >= 480 ? 2 : 1
                uniformCellWidths: true
                columnSpacing: Design.space24
                rowSpacing: Design.space12
                ValueField {
                    setting: "strength"
                    label: "Hover background strength"
                    maximum: 60
                    suffix: "%"
                    enabled: root.style.background !== "off"
                }
                ChoiceField {
                    label: "Background shape"
                    setting: "backgroundShape"
                    labels: ["Follow UI kit", "Square", "Rounded", "Pill"]
                    values: ["kit", "square", "rounded", "pill"]
                }
                ValueField {
                    setting: "cornerRadius"
                    label: "Corner rounding"
                    maximum: 24
                    visible: root.style.backgroundShape === "rounded"
                }
            }
        }
        UI.ColumnLayout {
            spacing: Design.space12
            UI.FieldLabel {
                text: "Active state and colors"
            }
            UI.HelperText {
                Layout.fillWidth: true
                text: "Active buttons use the modes selected in Lines and Background. Keyboard focus keeps its outline even when effects are off."
                wrapMode: Text.WordWrap
            }
            UI.GridLayout {
                Layout.fillWidth: true
                columns: width >= 480 ? 2 : 1
                uniformCellWidths: true
                columnSpacing: Design.space24
                rowSpacing: Design.space12
                ChoiceField {
                    label: "Active button effect"
                    setting: "activeStyle"
                    labels: ["None", "Lines", "Background", "Lines and background"]
                    values: ["off", "lines", "background", "both"]
                }
                ValueField {
                    setting: "activeStrength"
                    label: "Active background strength"
                    maximum: 60
                    suffix: "%"
                    enabled: root.style.background !== "off" && ["background", "both"].includes(root.style.activeStyle)
                }
                ColorField {
                    label: "Hover and focus color"
                    setting: "hoverColor"
                }
                ColorField {
                    label: "Active color"
                    setting: "activeColor"
                }
            }
        }
        UI.ColumnLayout {
            spacing: Design.space12
            UI.FieldLabel {
                text: "Timing"
            }
            UI.GridLayout {
                Layout.fillWidth: true
                columns: width >= 480 ? 2 : 1
                uniformCellWidths: true
                columnSpacing: Design.space24
                rowSpacing: Design.space12
                ValueField {
                    setting: "duration"
                    label: "Enter duration"
                    minimum: 60
                    maximum: 1000
                    stepSize: 20
                    suffix: " ms"
                    enabled: root.animated
                }
                ValueField {
                    setting: "exitDuration"
                    label: "Leave duration"
                    minimum: 60
                    maximum: 1000
                    stepSize: 20
                    suffix: " ms"
                    enabled: root.animated
                }
                ChoiceField {
                    label: "Easing"
                    setting: "easing"
                    labels: ["Linear", "Ease out", "Ease in and out", "Bounce"]
                    values: ["linear", "outCubic", "inOutCubic", "outBounce"]
                    enabled: root.animated
                }
            }
        }
    }
    UI.Button {
        objectName: "widget-style-reset"
        text: "Reset button effects"
        onClicked: Theme.resetWidgetStyle()
    }
}
