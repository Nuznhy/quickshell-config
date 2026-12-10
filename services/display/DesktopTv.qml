pragma Singleton
import QtQuick

DisplayHelper {
    id: root
    property string mode: "unavailable"
    property bool pending: false
    helperName: "desktop-tv.py"
    reason: "Checking display layout…"
    pollInterval: pending || mode === "transition" || statusError ? 5000 : 60000
    busy: working || mode === "transition"
    changing: acting || mode === "transition"
    function toggle() {
        act(pending ? "confirm" : "toggle");
    }
    onStateReceived: state => {
        mode = state.mode || "unavailable";
        pending = !!state.pending;
    }
}
