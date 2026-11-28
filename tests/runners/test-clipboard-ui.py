#!/usr/bin/env python3
"""Keyboard and layout checks using production-path QtTest fixtures."""
from pathlib import Path
from design_test_support import install_design, qml_import_path
import os
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='qs-clipboard-ui-') as directory:
    base = Path(directory)
    (base / 'config').mkdir()
    (base / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
    (base / 'config/Theme.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property string fontFamily: "Sans"; property int fontSize: 14 }\n')
    install_design(base)
    shutil.copytree(ROOT / 'modules/clipboard', base / 'modules/clipboard', dirs_exist_ok=True)
    shutil.copyfile(ROOT / 'tests/clipboard/tst_panel.qml', base / 'tst_panel.qml')
    (base / 'services/clipboard').mkdir(parents=True)
    (base / 'services/clipboard/Clipboard.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property int openPanels: 0
    property bool ready: true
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
    property string lastAction: ""
    signal copied()
    function act(action, key = "", value = false) {
        lastAction = action + ":" + key;
        if (action === "copy") copied();
        if (action === "pause") paused = value;
    }
    function retry() {}
    function thumbnail(key) {}
}
''')
    runtime = base / 'runtime'
    runtime.mkdir(mode=0o700)
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=str(runtime))
    subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'),
                    '-import', str(qml_import_path(base)), '-input', str(base)], env=env, check=True)
