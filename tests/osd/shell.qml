import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.modules.osd
import qs.modules.osd as OsdScripts
import qs.services.osd
import qs.services.audio
import qs.services.brightness

ShellRoot {
    id: root
    property var events: []
    function find(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children || []) {
            const found = find(child, name);
            if (found)
                return found;
        }
        return null;
    }
    Connections {
        target: Osd
        function onPresented() {
            root.events.push({
                kind: Osd.kind,
                value: Osd.value,
                muted: Osd.muted,
                label: Osd.label
            });
        }
    }
    FloatingWindow {
        visible: true
        implicitWidth: 340
        implicitHeight: 130
        OsdCard {
            id: card
            anchors.centerIn: parent
            width: 300
            kind: Osd.kind
            value: Osd.value
            muted: Osd.muted
            label: Osd.label
        }
    }
    IpcHandler {
        target: "test"
        function snapshot(): string {
            return JSON.stringify({
                events: root.events,
                active: Osd.active,
                kind: Osd.kind,
                value: Osd.value,
                output: Audio.defaultOutput,
                volume: Audio.volumeLevel,
                microphoneMuted: Audio.microphoneMuted,
                audioError: Audio.errorMessage,
                brightnessError: Brightness.errorMessage,
                displays: Brightness.displays.map(d => ({
                            id: d.deviceId,
                            value: d.value,
                            error: d.error
                        })),
                busy: Audio.commandsPending || Brightness.changing || Brightness.loading,
                cardHeight: card.implicitHeight,
                sliderValue: root.find(card, "osd-level").value,
                sliderPosition: root.find(card, "osd-level").position,
                kit: UiKit.activeId
            });
        }
        function clear(): void {
            root.events = [];
            Osd.dismiss();
        }
        function refresh(): void {
            Audio.refresh();
            Brightness.refresh(false);
        }
        function discover(): void {
            Brightness.refresh();
        }
        function audio(patch: string): void {
            AudioNodes.apply(JSON.parse(patch));
        }
        function volume(value: int): void {
            Audio.setOutputVolume(value);
        }
        function mute(): void {
            Audio.toggleMute();
        }
        function microphone(): void {
            Audio.toggleMicrophoneMute();
        }
        function adjust(delta: int, monitor: string): bool {
            return Brightness.adjustForMonitor(delta, monitor);
        }
        function brightness(device: string, value: int): void {
            Brightness.setBrightness(device, value);
        }
        function kit(value: string): void {
            Theme.selectUiKit(value);
        }
        function present(kind: string, value: int, muted: bool): void {
            Osd.show(kind, value, muted, kind === "brightness" ? "External display" : "Volume");
        }
        function placement(width: int, height: int, edge: string): string {
            return JSON.stringify(OsdScripts.OsdPlacement.geometry(width, height, edge, 70));
        }
    }
}
