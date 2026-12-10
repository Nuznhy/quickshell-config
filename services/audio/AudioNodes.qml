pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// The only PipeWire consumer, so tests can replace it with in-memory nodes.
Singleton {
    id: root
    readonly property bool ready: Pipewire.ready
    readonly property var all: Pipewire.nodes.values.filter(node => node.audio)
    readonly property var sinks: all.filter(node => node.isSink && !node.isStream)
    readonly property var sources: all.filter(node => !node.isSink && !node.isStream)
    // Playback streams of applications.
    readonly property var streams: all.filter(node => node.isSink && node.isStream)
    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource

    // A function, because test nodes cannot declare a property named id.
    function streamId(node) {
        return node.id;
    }
    function setDefaultSink(node) {
        Pipewire.preferredDefaultAudioSink = node;
    }
    function setDefaultSource(node) {
        Pipewire.preferredDefaultAudioSource = node;
    }

    // Volume and mute are only live for tracked nodes.
    PwObjectTracker {
        objects: root.all
    }
}
