pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config as ConfigScripts

Singleton {
    id: root
    property var state: ConfigScripts.BarLayoutData.defaults()
    property bool ready: false
    property var undoStack: []
    property bool retryingSave: false
    property bool saveQueued: false
    property bool writing: false
    property bool saved: false
    readonly property bool saving: saveTimer.running || writing
    readonly property bool canUndo: undoStack.length > 0
    property string errorMessage: ""
    readonly property var registry: ConfigScripts.BarLayoutData.widgets
    signal aboutToChange

    function ids(section) {
        return state.sections[section] || [];
    }
    function isEnabled(id) {
        return !state.disabled.includes(id);
    }
    function entry(id) {
        return ConfigScripts.BarLayoutData.widget(id);
    }
    function commit(next) {
        if (!ready || (!errorMessage && JSON.stringify(next) === JSON.stringify(state)))
            return;
        undoStack = undoStack.concat([JSON.parse(JSON.stringify(state))]).slice(-20);
        aboutToChange();
        state = next;
        saveTimer.restart();
    }
    function move(id, section, index) {
        commit(ConfigScripts.BarLayoutData.move(state, id, section, index));
    }
    function setEnabled(id, enabled) {
        commit(ConfigScripts.BarLayoutData.setEnabled(state, id, enabled));
    }
    function reset() {
        commit(ConfigScripts.BarLayoutData.defaults());
    }
    function undo() {
        if (!ready || !canUndo)
            return;
        const previous = undoStack[undoStack.length - 1];
        undoStack = undoStack.slice(0, -1);
        aboutToChange();
        state = previous;
        saveTimer.restart();
    }
    function retryAfterReload() {
        if (!retryingSave)
            return false;
        retryingSave = false;
        writing = false;
        saveQueued = false;
        errorMessage = "";
        Qt.callLater(root.save);
        return true;
    }
    function save() {
        if (!ready)
            return;
        saveTimer.stop();
        if (writing) {
            saveQueued = true;
            return;
        }
        // FileView caches failed writes too; reload before retrying identical data.
        if (errorMessage) {
            retryingSave = true;
            writing = true;
            file.reload();
            return;
        }
        const serialized = JSON.stringify(state, null, 2) + "\n";
        if (file.text() === serialized) {
            saved = true;
            return;
        }
        writing = true;
        file.setText(serialized);
    }

    Timer {
        id: saveTimer
        interval: 250
        onTriggered: root.save()
    }
    FileView {
        id: file
        path: Quickshell.statePath("bar-layout.json")
        printErrors: false
        onLoaded: {
            if (root.retryAfterReload())
                return;
            if (root.ready)
                return;
            try {
                root.state = ConfigScripts.BarLayoutData.normalize(JSON.parse(text()));
            } catch (error) {
                root.errorMessage = "Could not read the bar layout. Default layout restored.";
            }
            root.ready = true;
        }
        onLoadFailed: error => {
            if (root.retryAfterReload())
                return;
            if (error !== FileViewError.FileNotFound)
                root.errorMessage = "Could not read the saved bar layout.";
            root.ready = true;
        }
        onSaved: {
            root.writing = false;
            root.saved = true;
            if (root.saveQueued) {
                root.saveQueued = false;
                Qt.callLater(root.save);
            }
            root.errorMessage = "";
        }
        onSaveFailed: error => {
            root.writing = false;
            root.saveQueued = false;
            root.errorMessage = "Layout applied, but could not save it.";
        }
    }
}
