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
    // Cameras and screen casts; the streams consuming them are untyped.
    readonly property var videoSources: Pipewire.nodes.values.filter(node => node.type === PwNodeType.VideoSource)
    // Connections between two nodes, each with a source and a target node.
    readonly property var links: Pipewire.linkGroups.values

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

    // Volume, mute, and properties are only live for tracked nodes.
    PwObjectTracker {
        objects: root.all.concat(root.videoSources, root.links.filter(link => link.target && root.videoSources.includes(link.source)).map(link => link.target))
    }
}
