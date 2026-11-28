pragma Singleton
import QtQuick
import Quickshell
import qs.services.audio
import qs.services.brightness

Singleton {
    id: root
    property bool active: false
    property string kind: "volume"
    property int value: 0
    property bool muted: false
    property string label: "Volume"
    signal presented

    function show(category, level, isMuted, title) {
        kind = category;
        value = level;
        muted = isMuted;
        label = title;
        presented();
        active = true;
        hideTimer.restart();
    }
    function dismiss() {
        hideTimer.stop();
        active = false;
    }
    Component.onCompleted: Brightness.monitoring = true
    Connections {
        target: Audio
        function onIndicatorRequested(kind, value, muted, label) {
            root.show(kind, value, muted, label);
        }
    }
    Connections {
        target: Brightness
        function onIndicatorRequested(kind, value, muted, label) {
            root.show(kind, value, muted, label);
        }
    }
    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.active = false
    }
}
