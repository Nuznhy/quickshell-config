pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

Singleton {
    id: root
    property var targets: []
    property bool ready: false
    property bool syncPending: false
    property bool discoverPending: false
    property var pending: ({})
    property var request: ({})
    property string errorMessage: ""
    // Saved appearance only: gallery previews must never regenerate app themes.
    readonly property var palette: applicationPalette(Theme.palette)
    readonly property var nvimPalette: applicationPalette(Theme.nvimPalette)
    onPaletteChanged: {
        if (ready)
            scheduleSync();
    }
    onNvimPaletteChanged: {
        if (ready)
            scheduleSync();
    }
    readonly property var kitTokens: Object.assign({}, UiKit.defaultKit.baseTokens, (UiKit.definitions[Theme.uiKit] || UiKit.defaultKit).tokens)
    readonly property var hyprlandAppearance: ({
            radius: Theme.barRadius,
            opacity: Theme.barOpacity,
            verticalGap: Theme.verticalBar ? Theme.barSideMargin : Theme.barTopMargin,
            horizontalGap: Theme.verticalBar ? Theme.barTopMargin : Theme.barSideMargin,
            innerGap: root.kitTokens.space8,
            borderWidth: root.kitTokens.borderWidth
        })
    onHyprlandAppearanceChanged: {
        if (root.ready)
            hyprlandDebounce.restart();
    }
    property bool busy: false
    readonly property string helper: Quickshell.shellPath("scripts/appearance/app-themes.py")

    function applicationPalette(base) {
        const resolved = UiKit.resolvePalette(base, Theme.mode, Theme.uiKit);
        const background = Qt.tint(base.bg, resolved.bg);
        const result = {};
        // Native app formats require opaque RGB even when a kit uses glass colors.
        for (const role of Object.keys(resolved))
            result[role] = Qt.tint(background, resolved[role]).toString();
        return result;
    }

    function refresh() {
        discoverPending = true;
        pump();
    }
    function setEnabled(id, enabled) {
        const next = Object.assign({}, pending);
        next[id] = {
            action: "set",
            target: id,
            enabled: enabled
        };
        pending = next;
        pump();
    }
    function retry(id) {
        const next = Object.assign({}, pending);
        next[id] = {
            action: "retry",
            target: id
        };
        pending = next;
        pump();
    }
    function scheduleSync() {
        syncPending = true;
        debounce.restart();
    }
    function isApplying(id) {
        return Object.prototype.hasOwnProperty.call(pending, id) || (busy && (request.target === id || (request.action === "sync" && targets.some(t => t.id === id && t.enabled))));
    }
    function pump() {
        if (busy || !Theme.ready)
            return;
        let next;
        const ids = Object.keys(pending);
        if (ids.length) {
            next = pending[ids[0]];
            const remaining = Object.assign({}, pending);
            delete remaining[ids[0]];
            pending = remaining;
        } else if (syncPending && !debounce.running) {
            syncPending = false;
            next = {
                action: "sync"
            };
        } else if (discoverPending || !ready) {
            discoverPending = false;
            next = {
                action: "discover"
            };
        } else
            return;
        request = Object.assign({}, next, {
            palette: root.palette,
            nvimPalette: root.nvimPalette,
            mode: Theme.mode,
            lockScreen: Theme.lockScreen,
            hyprlandAppearance: root.hyprlandAppearance
        });
        errorMessage = "";
        busy = true;
        worker.running = true;
    }
    Component.onCompleted: refresh()
    IpcHandler {
        target: "appThemes"
        function status(): string {
            return JSON.stringify({busy: root.busy, error: root.errorMessage, targets: root.targets});
        }
        function refresh(): void {
            root.refresh();
        }
        function retry(id: string): bool {
            if (!root.targets.some(target => target.id === id))
                return false;
            root.retry(id);
            return true;
        }
    }
    Connections {
        target: Theme
        function onReadyChanged() {
            if (Theme.ready)
                root.refresh();
        }
        function onUiKitChanged() {
            if (root.ready)
                root.scheduleSync();
        }
        function onLockScreenChanged() {
            // A queued toggle will read the latest options when it starts. Never
            // replace that toggle with a retry; also catch edits during enabling.
            if (!root.ready || root.pending.hyprlock?.action === "set")
                return;
            if (root.targets.some(t => t.id === "hyprlock" && t.enabled) || (root.busy && root.request.target === "hyprlock" && root.request.enabled === true))
                root.retry("hyprlock");
        }
    }
    Timer {
        id: hyprlandDebounce
        interval: 250
        onTriggered: {
            // Keep explicit toggles authoritative; they read the latest values.
            if (root.pending.hyprland?.action === "set")
                return;
            if (root.targets.some(t => t.id === "hyprland" && t.enabled) || (root.busy && root.request.target === "hyprland" && root.request.enabled === true))
                root.retry("hyprland");
        }
    }
    Timer {
        id: debounce
        interval: 250
        onTriggered: root.pump()
    }
    Process {
        id: worker
        command: ["python3", root.helper, "--state", Quickshell.statePath("app-themes")]
        stdinEnabled: true
        onStarted: {
            write(JSON.stringify(root.request));
            stdinEnabled = false;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const response = JSON.parse(text);
                    root.errorMessage = response.error || "";
                    if (response.targets) {
                        root.targets = response.targets;
                        if (!root.ready) {
                            root.ready = true;
                            root.scheduleSync();
                        }
                    }
                } catch (error) {
                    root.errorMessage = "Could not read application theme status.";
                }
            }
        }
        stderr: StdioCollector {
            id: errors
        }
        onExited: code => {
            stdinEnabled = true;
            root.busy = false;
            if (code !== 0 && !root.errorMessage)
                root.errorMessage = errors.text.trim() || "Application theming failed.";
            // A broken recovery file must not cause an endless startup retry.
            if (code !== 0 && !root.ready)
                root.ready = true;
            Qt.callLater(root.pump);
        }
    }
}
