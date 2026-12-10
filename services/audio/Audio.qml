pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services.audio

Singleton {
    id: root
    property double lastSuccess: 0
    signal indicatorRequested(string kind, int value, bool muted, string label)
    property var indicatorBaselines: ({})
    property var silentUntil: ({})

    readonly property var sink: AudioNodes.defaultSink
    readonly property var source: AudioNodes.defaultSource
    readonly property string defaultOutput: sink?.name ?? ""
    readonly property string defaultMicrophone: source?.name ?? ""
    property var outputs: []
    property var microphones: []
    property int volumeLevel: 0
    property bool volumeMuted: false
    property int microphoneVolume: 0
    property bool microphoneMuted: false
    property string errorMessage: ""
    property alias streams: streamModel
    property string pendingOutput: ""
    property string pendingMicrophone: ""
    readonly property bool switching: pendingOutput !== ""
    readonly property bool switchingMicrophone: pendingMicrophone !== ""
    readonly property bool commandsPending: switching || switchingMicrophone
    readonly property bool available: AudioNodes.ready && outputs.some(output => output.name === defaultOutput)
    readonly property bool microphoneAvailable: AudioNodes.ready && microphones.some(source => source.name === defaultMicrophone)

    // Show an indicator only for a change this shell did not make on an unchanged device.
    function observeIndicator(kind, device, value, muted, label) {
        const previous = indicatorBaselines[kind];
        // shortcut: local writes are recognised by time, not by matching echoes; revisit if the server answers slower than this.
        const local = Date.now() < (silentUntil[kind] || 0);
        if (device && previous && previous.device === device && !local && (previous.muted !== muted || (kind === "volume" && previous.value !== value)))
            indicatorRequested(kind, value, muted, label);
        indicatorBaselines[kind] = device ? {
            device: device,
            value: value,
            muted: muted
        } : null;
    }

    function usable(node) {
        return AudioNodes.ready && !!node && node.ready && !!node.audio;
    }

    function percent(node) {
        return Math.round(node.audio.volume * 100);
    }

    function syncOutput() {
        const ready = usable(sink);
        if (ready) {
            volumeLevel = percent(sink);
            volumeMuted = sink.audio.muted;
            lastSuccess = Date.now();
        }
        observeIndicator("volume", ready ? sink.name : "", volumeLevel, volumeMuted, "Volume");
        // Compare the node: the name binding may update after this handler.
        if (pendingOutput && pendingOutput === sink?.name) {
            pendingOutput = "";
            outputTimeout.stop();
        }
    }

    function syncMicrophone() {
        const ready = usable(source);
        if (ready) {
            microphoneVolume = percent(source);
            microphoneMuted = source.audio.muted;
        }
        observeIndicator("microphone", ready ? source.name : "", microphoneVolume, microphoneMuted, "Microphone");
        if (pendingMicrophone && pendingMicrophone === source?.name) {
            pendingMicrophone = "";
            microphoneTimeout.stop();
        }
    }

    function describe(nodes) {
        return nodes.map(node => ({
                    name: node.name,
                    description: node.description || node.nickname || node.name
                }));
    }

    function syncDevices() {
        // A starting or stopping stream republishes the node lists; keep device buttons.
        const sinks = describe(AudioNodes.sinks);
        if (JSON.stringify(sinks) !== JSON.stringify(outputs))
            outputs = sinks;
        const sources = describe(AudioNodes.sources);
        if (JSON.stringify(sources) !== JSON.stringify(microphones))
            microphones = sources;
    }

    ListModel {
        id: streamModel
    }

    function streamIndex(id) {
        for (let i = 0; i < streamModel.count; ++i) {
            if (streamModel.get(i).streamId === id)
                return i;
        }
        return -1;
    }

    function syncStreams() {
        const nodes = AudioNodes.streams.filter(node => node.audio);
        const ids = nodes.map(node => AudioNodes.streamId(node));
        for (let i = streamModel.count - 1; i >= 0; --i) {
            if (!ids.includes(streamModel.get(i).streamId))
                streamModel.remove(i);
        }
        nodes.forEach(node => {
            const properties = node.properties || {};
            const row = {
                streamId: AudioNodes.streamId(node),
                appName: properties["application.name"] || properties["application.process.binary"] || "Audio application",
                iconName: properties["application.icon_name"] || "",
                desktopId: properties["application.desktop"] || properties["application.id"] || "",
                binaryName: properties["application.process.binary"] || "",
                mediaName: properties["media.name"] || "",
                volume: percent(node),
                muted: node.audio.muted,
                writable: true
            };
            const index = streamIndex(AudioNodes.streamId(node));
            // Updating roles in place preserves sliders while a stream changes.
            if (index < 0)
                streamModel.append(row);
            else
                streamModel.set(index, row);
        });
    }

    function streamNode(id) {
        return AudioNodes.streams.find(node => AudioNodes.streamId(node) === id && node.audio) || null;
    }

    function setStreamVolume(id, value) {
        const node = streamNode(id);
        if (!node || !Number.isFinite(value))
            return;
        errorMessage = "";
        node.audio.volume = Math.round(Math.max(0, Math.min(150, value))) / 100;
    }

    function setStreamMuted(id, muted) {
        const node = streamNode(id);
        if (!node)
            return;
        errorMessage = "";
        node.audio.muted = muted;
    }

    function refresh() {
        syncDevices();
        syncOutput();
        syncMicrophone();
        syncStreams();
    }

    function markLocal(kind) {
        silentUntil[kind] = Date.now() + 500;
        errorMessage = "";
    }

    function adjustVolume(delta) {
        // Use the optimistic value so rapid scroll steps accumulate correctly.
        if (available)
            setOutputVolume(volumeLevel + (delta.startsWith("-") ? -5 : 5));
    }

    function toggleMute() {
        if (!available)
            return;
        markLocal("volume");
        sink.audio.muted = !sink.audio.muted;
    }

    function setOutputVolume(value) {
        if (!available || !Number.isFinite(value))
            return;
        markLocal("volume");
        volumeLevel = Math.round(Math.max(0, Math.min(150, value)));
        sink.audio.volume = volumeLevel / 100;
    }

    function setMicrophoneVolume(value) {
        if (!microphoneAvailable || !Number.isFinite(value))
            return;
        markLocal("microphone");
        microphoneVolume = Math.round(Math.max(0, Math.min(100, value)));
        source.audio.volume = microphoneVolume / 100;
    }

    function toggleMicrophoneMute() {
        if (!microphoneAvailable)
            return;
        markLocal("microphone");
        source.audio.muted = !source.audio.muted;
    }

    function selectOutput(name) {
        const node = AudioNodes.sinks.find(sink => sink.name === name);
        if (switching || !node || name === defaultOutput)
            return;
        errorMessage = "";
        pendingOutput = name;
        outputTimeout.restart();
        AudioNodes.setDefaultSink(node);
    }

    function selectMicrophone(name) {
        const node = AudioNodes.sources.find(source => source.name === name);
        if (switchingMicrophone || !node || name === defaultMicrophone)
            return;
        errorMessage = "";
        pendingMicrophone = name;
        microphoneTimeout.restart();
        AudioNodes.setDefaultSource(node);
    }

    function openControl() {
        volumeControlProc.running = true;
    }

    onSinkChanged: syncOutput()
    onSourceChanged: syncMicrophone()

    Connections {
        target: AudioNodes
        function onSinksChanged() {
            root.syncDevices();
        }
        function onSourcesChanged() {
            root.syncDevices();
        }
        function onStreamsChanged() {
            root.syncStreams();
        }
        function onReadyChanged() {
            if (AudioNodes.ready && root.errorMessage === "Audio server unavailable.")
                root.errorMessage = "";
            root.refresh();
        }
    }
    Connections {
        target: root.sink
        function onReadyChanged() {
            root.syncOutput();
        }
    }
    Connections {
        target: root.sink?.audio ?? null
        function onVolumesChanged() {
            root.syncOutput();
        }
        function onMutedChanged() {
            root.syncOutput();
        }
    }
    Connections {
        target: root.source
        function onReadyChanged() {
            root.syncMicrophone();
        }
    }
    Connections {
        target: root.source?.audio ?? null
        function onVolumesChanged() {
            root.syncMicrophone();
        }
        function onMutedChanged() {
            root.syncMicrophone();
        }
    }
    Instantiator {
        model: AudioNodes.streams
        QtObject {
            id: stream
            required property var modelData
            property Connections node: Connections {
                target: stream.modelData
                function onReadyChanged() {
                    root.syncStreams();
                }
                function onPropertiesChanged() {
                    root.syncStreams();
                }
            }
            property Connections audio: Connections {
                target: stream.modelData.audio
                function onVolumesChanged() {
                    root.syncStreams();
                }
                function onMutedChanged() {
                    root.syncStreams();
                }
            }
        }
    }

    Timer {
        // PipeWire connects within milliseconds; report only a lasting outage.
        interval: 2000
        running: !AudioNodes.ready
        onTriggered: root.errorMessage = "Audio server unavailable."
    }
    Timer {
        id: outputTimeout
        interval: 3000
        onTriggered: {
            root.pendingOutput = "";
            root.errorMessage = "Could not switch audio output. Check sound settings.";
        }
    }
    Timer {
        id: microphoneTimeout
        interval: 3000
        onTriggered: {
            root.pendingMicrophone = "";
            root.errorMessage = "Could not switch the microphone. Check sound settings.";
        }
    }
    Process {
        id: volumeControlProc
        command: Settings.volumeControlCommand
    }
    Component.onCompleted: refresh()
}
