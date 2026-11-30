pragma Singleton
import QtQuick

QtObject {
    property int openPanels: 0
    property var events: []
    property bool active: true
    property bool loading: false
    property string errorMessage: ""
    function refresh() {
    }
}
