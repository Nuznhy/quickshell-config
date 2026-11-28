pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property int openPanels: 0
    property bool ready: false
    property bool paused: false
    property bool busy: false
    property bool searching: false
    property int indexed: 0
    property int total: 0
    property string query: ""
    property string filter: "all"
    property string errorMessage: ""
    property var entries: []
    property var thumbnails: ({})
    property var requestedThumbnails: ({})
    property int revision: 0
    property int serial: 0
    signal copied

    function send(message) {
        if (!worker.running || !ready)
            return;
        worker.write(JSON.stringify(message) + "\n");
    }
    function search() {
        if (!ready || openPanels === 0)
            return;
        revision = ++serial;
        searching = true;
        send({
            action: "search",
            id: revision,
            query: query,
            filter: filter
        });
    }
    function act(action, key = "", value = false) {
        if (!ready || busy)
            return;
        busy = true;
        errorMessage = "";
        send({
            action: action,
            key: key,
            paused: value,
            id: ++serial
        });
    }
    function thumbnail(key) {
        if (!ready || requestedThumbnails[key])
            return;
        requestedThumbnails[key] = true;
        send({
            action: "thumbnail",
            key: key
        });
    }
    function retry() {
        errorMessage = "";
        if (!worker.running)
            worker.running = true;
        else
            search();
    }
    onQueryChanged: searchDelay.restart()
    onFilterChanged: search()
    onOpenPanelsChanged: {
        if (openPanels > 0) {
            query = "";
            filter = "all";
            retry();
        } else {
            searchDelay.stop();
            revision = ++serial;
            searching = false;
            entries = [];
            thumbnails = ({});
            requestedThumbnails = ({});
            send({
                action: "idle"
            });
        }
    }
    Process {
        id: worker
        command: ["python3", Quickshell.shellPath("scripts/clipboard/clipboard.py"), "worker"]
        running: true
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const message = JSON.parse(line);
                    if (message.type === "ready") {
                        root.ready = true;
                        root.paused = message.paused;
                        root.errorMessage = "";
                        root.search();
                    } else if (message.type === "state") {
                        root.paused = message.paused;
                    } else if (message.type === "results" && message.id === root.revision && root.openPanels > 0) {
                        root.entries = message.entries;
                        root.indexed = message.indexed;
                        root.total = message.total;
                        root.searching = !message.complete;
                    } else if (message.type === "thumbnail") {
                        root.thumbnails = Object.assign({}, root.thumbnails, {
                            [message.key]: message.url
                        });
                    } else if (message.type === "done") {
                        root.busy = false;
                        if (message.action !== "copy") {
                            root.thumbnails = ({});
                            root.requestedThumbnails = ({});
                        }
                        if (message.action === "copy")
                            root.copied();
                        root.search();
                    } else if (message.type === "error") {
                        root.busy = false;
                        root.searching = false;
                        root.errorMessage = message.error;
                    }
                } catch (error) {
                    root.errorMessage = "Could not read clipboard history.";
                }
            }
        }
        stderr: StdioCollector {}
        onExited: {
            root.ready = false;
            root.busy = false;
            root.searching = false;
            root.requestedThumbnails = ({});
            root.thumbnails = ({});
            root.errorMessage = root.errorMessage || "Clipboard helper stopped. Retry to reconnect.";
        }
    }
    Timer {
        id: searchDelay
        interval: 150
        onTriggered: root.search()
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.openPanels > 0 && root.ready && !root.busy
        onTriggered: root.send({
            action: "check",
            id: root.revision,
            query: root.query,
            filter: root.filter
        })
    }
}
