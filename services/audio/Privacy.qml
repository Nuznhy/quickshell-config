pragma Singleton
import Quickshell
import qs.services.audio

// Which applications capture a microphone, a camera, or the screen right now.
Singleton {
    id: root
    readonly property var microphoneApps: apps(link => AudioNodes.sources.includes(link.source))
    // shortcut: every video source without the camera role counts as a screen cast; refine if virtual cameras appear here.
    readonly property var screenApps: apps(link => video(link, false))
    readonly property var cameraApps: apps(link => video(link, true))
    readonly property bool active: microphoneApps.length + cameraApps.length + screenApps.length > 0
    readonly property string summary: [describe("Microphone in use by ", microphoneApps), describe("Camera in use by ", cameraApps), describe("Screen captured by ", screenApps)].filter(text => text).join("; ")

    // A ready video source that is a camera, or one that is not.
    function video(link, camera) {
        return AudioNodes.videoSources.includes(link.source) && link.source.ready && (link.source.properties["media.role"] === "Camera") === camera;
    }

    // Names of the applications fed by the matching links. Level meters, the
    // only capture this shell can open itself, sample peaks and do not count.
    function apps(matches) {
        const targets = AudioNodes.links.filter(link => matches(link) && link.target?.ready).map(link => link.target.properties);
        const names = targets.filter(properties => properties["stream.monitor"] !== "true").map(properties => properties["application.name"] || properties["application.process.binary"] || "an application");
        return [...new Set(names)];
    }

    function describe(prefix, names) {
        return names.length ? prefix + names.join(", ") : "";
    }
}
