import QtQuick
import QtQuick.Layouts
import qs.components.ui as UI
import qs.config

UI.Pane {
    id: root
    property string title: ""
    property bool highlighted: false
    property string description: ""
    default property alias items: sectionBody.data
    Layout.fillWidth: true
    padding: Design.panelPadding
    background: UI.Card {
        border.color: root.highlighted ? Design.accent : Design.border
        border.width: root.highlighted ? 2 : 1
    }
    contentItem: UI.ColumnLayout {
        id: sectionBody
        spacing: Design.space12
        UI.Text {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: Design.text
            visible: root.title !== ""
            text: root.title
            role: "section"
            font.bold: true
        }
        UI.Text {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            visible: root.description !== ""
            text: root.description
            color: Design.textSecondary
            role: "label"
            Layout.topMargin: -8
        }
    }
}
