#!/usr/bin/env python3
"""Exercise the audio service against in-memory nodes instead of a PipeWire server."""
from pathlib import Path
from design_test_support import prepare_service_dirs
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='qs-audio-') as directory:
    base = Path(directory)
    prepare_service_dirs(base)
    for name in ['config', 'runtime']:
        (base / name).mkdir(mode=0o700)
    shutil.copyfile(ROOT / 'services/audio/Audio.qml', base / 'services/audio/Audio.qml')
    shutil.copyfile(ROOT / 'services/audio/Privacy.qml', base / 'services/audio/Privacy.qml')
    shutil.copyfile(ROOT / 'services/audio/qmldir', base / 'services/audio/qmldir')
    shutil.copyfile(ROOT / 'tests/audio/AudioNodes.qml', base / 'services/audio/AudioNodes.qml')
    (base / 'config/qmldir').write_text('singleton Settings 1.0 Settings.qml\n')
    (base / 'config/Settings.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property var volumeControlCommand: [] }\n')
    (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.services.audio
ShellRoot {
    id: root
    property var events: []
    function check(condition, message) { if (!condition) throw new Error(message); }
    function guarded(step) {
        try { step(); } catch (error) { console.error("AUDIO_FAILED", error); Qt.quit(); }
    }
    Connections {
        target: Audio
        function onIndicatorRequested(kind, value, muted, label) { root.events.push({kind: kind, value: value, muted: muted}); }
    }
    Component.onCompleted: guarded(() => {
        AudioNodes.apply({
            sinks: {speaker1: {volume: 45}, speaker2: {volume: 20}}, sources: {mic1: {volume: 50}, mic2: {}},
            default: "speaker1", defaultSource: "mic1"
        });
        check(Audio.available && Audio.microphoneAvailable && Audio.outputs.length === 2 && Audio.microphones.length === 2, "devices");
        check(Audio.defaultOutput === "speaker1" && Audio.volumeLevel === 45 && Audio.microphoneVolume === 50, "initial levels");
        check(events.length === 0, "startup must be silent");

        AudioNodes.apply({sinks: {speaker1: {volume: 55}}});
        check(Audio.volumeLevel === 55 && events.length === 1 && events[0].kind === "volume" && events[0].value === 55, "external volume");
        AudioNodes.apply({sources: {mic1: {muted: true}}});
        check(Audio.microphoneMuted && events.length === 2 && events[1].kind === "microphone" && events[1].muted, "external microphone mute");
        AudioNodes.apply({sources: {mic1: {volume: 60}}});
        check(Audio.microphoneVolume === 60 && events.length === 2, "microphone level changes are silent");

        Audio.setOutputVolume(200);
        check(Audio.volumeLevel === 150 && Math.round(AudioNodes.defaultSink.audio.volume * 100) === 150, "output volume clamp");
        Audio.adjustVolume("-5%");
        Audio.adjustVolume("-5%");
        check(Audio.volumeLevel === 140, "scroll steps accumulate");
        Audio.toggleMute();
        check(Audio.volumeMuted, "mute");
        Audio.setMicrophoneVolume(150);
        check(Audio.microphoneVolume === 100, "microphone clamp");
        Audio.toggleMicrophoneMute();
        check(!Audio.microphoneMuted && events.length === 2, "local writes must be silent");

        const outputs = Audio.outputs;
        AudioNodes.apply({streams: {player: {volume: 30, properties: {"application.name": "Player"}}}});
        check(Audio.outputs === outputs, "a new stream rebuilt the device list");
        check(Audio.streams.count === 1 && Audio.streams.get(0).appName === "Player" && Audio.streams.get(0).volume === 30, "stream row");
        const id = Audio.streams.get(0).streamId;
        Audio.setStreamVolume(id, 400);
        Audio.setStreamMuted(id, true);
        check(Audio.streams.get(0).volume === 150 && Audio.streams.get(0).muted, "stream writes");
        AudioNodes.apply({streams: {player: {volume: 70}}});
        check(Audio.streams.get(0).volume === 70, "external stream change");
        Audio.setStreamVolume(9999, 10);
        AudioNodes.apply({streams: {player: null}});
        check(Audio.streams.count === 0, "closed stream");

        check(!Privacy.active && Privacy.summary === "", "nothing captures at rest");
        AudioNodes.apply({links: [{source: "mic1", target: {"application.name": "Recorder"}}, {source: "mic2", target: {"application.name": "Recorder"}}]});
        check(Privacy.active && Privacy.microphoneApps.join() === "Recorder" && Privacy.screenApps.length === 0, "microphone capture");
        check(Privacy.summary === "Microphone in use by Recorder", "microphone summary");
        AudioNodes.apply({links: [{source: "speaker1", target: {"application.name": "Visualiser"}},
            {source: "mic1", target: {"application.name": "Quickshell Peak Detect", "stream.monitor": "true"}}]});
        check(!Privacy.active, "output monitors and level meters are not captures");
        AudioNodes.apply({videoSources: {camera: {properties: {"media.role": "Camera"}}, screencast: {}},
            links: [{source: "camera", target: {"application.name": "Camera app"}}, {source: "screencast", target: {"application.process.binary": "obs"}},
                {source: "mic1", target: {}}]});
        check(Privacy.screenApps.join() === "obs" && Privacy.cameraApps.join() === "Camera app" && Privacy.microphoneApps.join() === "an application", "camera and screen capture");
        check(Privacy.summary === "Microphone in use by an application; Camera in use by Camera app; Screen captured by obs", "combined summary");
        AudioNodes.apply({links: []});
        check(!Privacy.active, "captures ended");

        Audio.selectOutput("missing");
        check(!Audio.switching, "unknown device");
        Audio.selectOutput("speaker2");
        Audio.selectMicrophone("mic2");
        check(Audio.defaultOutput === "speaker2" && Audio.defaultMicrophone === "mic2" && !Audio.commandsPending, "switch");
        check(Audio.volumeLevel === 20 && events.length === 2, "device switch must be silent");
        later.start();
    })
    Timer {
        id: later
        interval: 700
        onTriggered: root.guarded(() => {
            AudioNodes.apply({sinks: {speaker2: {muted: true}}});
            root.check(root.events.length === 3 && root.events[2].muted, "external change after local writes");
            AudioNodes.apply({ready: false});
            root.check(!Audio.available && !Audio.errorMessage, "a short outage is not reported");
            outage.start();
        })
    }
    Timer {
        id: outage
        interval: 2300
        onTriggered: root.guarded(() => {
            root.check(Audio.errorMessage === "Audio server unavailable.", "outage");
            AudioNodes.apply({ready: true, sinks: {speaker2: {volume: 90}}});
            root.check(Audio.available && !Audio.errorMessage && Audio.volumeLevel === 90, "recovery");
            root.check(root.events.length === 3, "recovery must establish a silent baseline");
            console.log("AUDIO_OK");
            Qt.quit();
        })
    }
    Timer { interval: 8000; running: true; onTriggered: { console.error("AUDIO_FAILED timeout"); Qt.quit(); } }
}
''')
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=str(base / 'runtime'))
    result = subprocess.run(['quickshell', '--path', str(base)], env=env, capture_output=True, text=True, timeout=15)
    output = result.stdout + result.stderr
    assert 'AUDIO_OK' in output and 'AUDIO_FAILED' not in output, output
    for error in ['ReferenceError', 'TypeError', 'Binding loop', 'Unable to assign', 'no signal']:
        assert error not in output, output
    print('PASS: audio levels, indicators, local writes, streams, capture detection, device switch, outage and recovery')
