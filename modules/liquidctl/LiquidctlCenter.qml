import QtQuick
import QtQuick.Layouts
import qs.components.ui as UI
import qs.components.shared
import qs.config
import qs.services.liquidctl
import qs.modules.monitoring

FocusScope {
    id: root
    property bool active: false
    property int maximumHeight: 600
    property var drafts: ({})
    readonly property string channelIds: Liquidctl.channels.map(channel => channel.id).join(",")
    implicitHeight: Math.min(maximumHeight, content.implicitHeight)
    signal dismissed
    onActiveChanged: {
        if (active) {
            Liquidctl.refresh();
            forceActiveFocus();
        }
    }
    Keys.onEscapePressed: dismissed()
    function edit(channel, value) {
        const next = Object.assign({}, drafts);
        next[channel] = Math.round(value);
        drafts = next;
    }
    Connections {
        target: Liquidctl
        function onSelectedIdChanged() {
            root.drafts = {};
        }
        function onApplied(deviceId, channel, duty) {
            if (deviceId === Liquidctl.selectedId && root.drafts[channel] === duty) {
                const next = Object.assign({}, root.drafts);
                delete next[channel];
                root.drafts = next;
            }
        }
    }
    component Label: UI.Text {
        Layout.fillWidth: true
        color: Design.text
        role: "body"
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
    UI.ScrollView {
        anchors.fill: parent
        contentWidth: availableWidth
        clip: true
        UI.ColumnLayout {
            id: content
            width: parent.width
            spacing: Design.space12
            UI.RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "Water cooler"
                    role: "section"
                }
                UI.Button {
                    objectName: "cooler-refresh"
                    text: "Refresh"
                    enabled: !Liquidctl.refreshing && !Liquidctl.changing
                    onClicked: Liquidctl.refresh()
                }
            }
            UI.ComboBox {
                objectName: "cooler-device"
                Layout.fillWidth: true
                model: Liquidctl.devices.map(device => device.name)
                currentIndex: Liquidctl.devices.findIndex(device => device.id === Liquidctl.selectedId)
                enabled: !Liquidctl.changing
                Accessible.name: "Liquidctl device"
                onActivated: index => Liquidctl.selectDevice(Liquidctl.devices[index].id)
            }
            Label {
                visible: !Liquidctl.devices.length && !Liquidctl.errorMessage
                text: Liquidctl.busy ? "Looking for devices…" : "No liquidctl devices detected. Connect a cooler and refresh."
                color: Design.textSecondary
            }
            Repeater {
                model: JSON.parse(Liquidctl.sensorKeys)
                Label {
                    required property string modelData
                    objectName: "cooler-reading-" + modelData
                    text: modelData + ": " + Liquidctl.format(Liquidctl.reading(modelData))
                }
            }
            Label {
                visible: Liquidctl.channels.length > 0
                text: "Manual speed"
                font.bold: true
            }
            Repeater {
                // Stable delegates retain focus and drafts across sensor updates.
                model: root.channelIds.split(",").filter(id => id.length)
                UI.ColumnLayout {
                    id: control
                    required property string modelData
                    readonly property var channel: Liquidctl.channels.find(entry => entry.id === modelData)
                    Layout.fillWidth: true
                    spacing: Design.space4
                    AppearanceSlider {
                        objectName: "cooler-speed-" + control.modelData
                        Layout.fillWidth: true
                        label: control.channel?.label || ""
                        minimum: control.channel?.minimum || 0
                        maximum: 100
                        suffix: "%"
                        value: root.drafts[control.modelData] ?? Liquidctl.reading(control.modelData + " duty")?.value ?? minimum
                        enabled: Liquidctl.canControl
                        onValueEdited: value => root.edit(control.modelData, value)
                    }
                    UI.RowLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "Reported duty: " + Liquidctl.format(Liquidctl.reading(control.modelData + " duty"))
                            color: Design.textSecondary
                            role: "caption"
                        }
                        UI.Button {
                            objectName: "cooler-apply-" + control.modelData
                            text: "Apply"
                            enabled: Liquidctl.canControl && root.drafts[control.modelData] !== undefined
                            Accessible.name: "Apply " + control.modelData + " speed"
                            onClicked: Liquidctl.setSpeed(Liquidctl.selectedId, control.modelData, root.drafts[control.modelData])
                        }
                    }
                }
            }
            Label {
                visible: Liquidctl.devices.length > 0
                text: Liquidctl.channels.length ? "Apply changes the selected channel to a fixed duty. Speeds are not restored on startup or reconnect." : "This device is available for monitoring. Manual controls are supported for Kraken X3, Z3, and 2023 standard coolers."
                role: "caption"
                color: Design.textSecondary
            }
            Label {
                objectName: "cooler-error"
                visible: text.length > 0
                text: [Liquidctl.errorMessage, Liquidctl.actionError].filter(value => value).join("\n")
                color: Design.danger
            }
            Label {
                visible: text.length > 0 && !Liquidctl.actionError
                text: Liquidctl.changing ? "Applying speed…" : Liquidctl.message
                role: "caption"
                color: Design.textSecondary
            }
            UI.Card {
                objectName: "cooler-history-card"
                Layout.fillWidth: true
                implicitHeight: 180
                visible: Liquidctl.temperatureHistory.some(point => point.value !== null)
                UI.ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Design.space12
                    spacing: Design.space4
                    Label {
                        text: "Liquid temperature"
                        role: "label"
                    }
                    Label {
                        text: Liquidctl.format(Liquidctl.reading("Liquid temperature"))
                        role: "panel"
                        font.bold: true
                    }
                    MonitoringGraph {
                        objectName: "cooler-history"
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        points: Liquidctl.temperatureHistory
                        maximum: 100
                    }
                    UI.RowLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "−10m"
                            role: "caption"
                            color: Design.textSecondary
                        }
                        Label {
                            horizontalAlignment: Text.AlignHCenter
                            text: "0–100 °C"
                            role: "caption"
                            color: Design.textSecondary
                        }
                        Label {
                            horizontalAlignment: Text.AlignRight
                            text: "Now"
                            role: "caption"
                            color: Design.textSecondary
                        }
                    }
                }
            }
        }
    }
}
