pragma Singleton
import QtQuick

DisplayHelper {
    id: root
    property bool mirrored: false
    property string laptop: ""
    property var outputs: []
    helperName: "display-mode.py"
    reason: "Checking connected displays…"
    function toggle() {
        act("toggle");
    }
    onStateReceived: state => {
        mirrored = !!state.mirrored;
        laptop = state.laptop || "";
        outputs = state.outputs || [];
    }
}
