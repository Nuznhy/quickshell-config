pragma Singleton
import QtQuick
import Quickshell

// In-memory stand-in for the PipeWire nodes used by Audio.qml and Privacy.qml.
Singleton {
    id: root
    property bool ready: true
    property var sinks: []
    property var sources: []
    property var streams: []
    property var videoSources: []
    property var links: []
    property var defaultSink: null
    property var defaultSource: null
    property int nextId: 1

    function streamId(node) {
        return node.serial;
    }
    function setDefaultSink(node) {
        defaultSink = node;
    }
    function setDefaultSource(node) {
        defaultSource = node;
    }
    function find(name) {
        return sinks.concat(sources, streams, videoSources).find(node => node.name === name) || null;
    }
    function create(name, state) {
        return nodeComponent.createObject(root, {
            serial: nextId++,
            name: name,
            description: state.description || name,
            properties: state.properties || {}
        });
    }
    // Apply a patch: {ready, default, defaultSource, sinks: {name: {volume, muted}}, sources, streams, videoSources,
    // links: [{source: name, target: properties of the consuming node}]}. A null entry removes that node.
    function apply(patch) {
        for (const kind of ["sinks", "sources", "streams", "videoSources"]) {
            let nodes = root[kind].slice();
            for (const [name, state] of Object.entries(patch[kind] || {})) {
                let node = nodes.find(item => item.name === name);
                if (state === null) {
                    nodes = nodes.filter(item => item !== node);
                    continue;
                }
                if (!node)
                    nodes.push(node = create(name, state));
                if (state.volume !== undefined)
                    node.audio.volume = state.volume / 100;
                if (state.muted !== undefined)
                    node.audio.muted = state.muted;
            }
            if (nodes.length !== root[kind].length)
                root[kind] = nodes;
        }
        if (patch.links !== undefined)
            links = patch.links.map(link => ({
                        source: find(link.source),
                        target: create("", {
                            properties: link.target
                        })
                    }));
        if (patch.default !== undefined)
            defaultSink = find(patch.default);
        if (patch.defaultSource !== undefined)
            defaultSource = find(patch.defaultSource);
        if (patch.ready !== undefined)
            ready = patch.ready;
    }

    Component {
        id: nodeComponent
        QtObject {
            property int serial
            property string name
            property string description
            property string nickname
            property var properties: ({})
            property bool ready: true
            property QtObject audio: QtObject {
                property real volume: 1
                property bool muted: false
                signal volumesChanged
                onVolumeChanged: volumesChanged()
            }
        }
    }
}
