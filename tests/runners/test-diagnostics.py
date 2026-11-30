#!/usr/bin/env python3
"""Exercise dependency failures, retries, and on-demand service lifetime."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
from design_test_support import prepare_script_dirs, prepare_service_dirs, qml_import_path, install_design, component_path
from diagnostics_test_support import install_diagnostic_mocks

ROOT = Path(__file__).resolve().parents[2]
subprocess.run([sys.executable, '-m', 'unittest', 'discover', '-s', str(ROOT / 'tests/diagnostics'), '-v'], check=True)
with tempfile.TemporaryDirectory(prefix='qs-diagnostics-') as directory:
    base = Path(directory)
    prepare_service_dirs(base)
    prepare_script_dirs(base)
    (base / 'runtime').mkdir(mode=0o700)
    shutil.copyfile(ROOT / 'services/diagnostics/Diagnostics.qml', base / 'services/diagnostics/Diagnostics.qml')
    (base / 'scripts/diagnostics/dependencies.py').write_text('''import json, os
from pathlib import Path
path = Path(os.environ['QS_DIAGNOSTICS_CALLS'])
count = int(path.read_text()) if path.exists() else 0
path.write_text(str(count + 1))
print('invalid' if count == 0 else json.dumps(dict(dependencies=[dict(name='pactl', feature='Audio', kind='Command', available=True)])))
''')
    (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.services.diagnostics
ShellRoot {
    property int phase: 0
    property double success: 0
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            if (phase === 0) {
                if (Diagnostics.busy || Diagnostics.lastSuccess) console.log("DIAGNOSTICS_FAILED: eager check");
                Diagnostics.refresh(); Diagnostics.refresh();
                phase = 1;
            } else if (phase === 1 && !Diagnostics.busy) {
                if (!Diagnostics.errorMessage || Diagnostics.lastSuccess || Diagnostics.dependencies.length)
                    console.log("DIAGNOSTICS_FAILED: error state");
                Diagnostics.refresh();
                phase = 2;
            } else if (phase === 2 && !Diagnostics.busy) {
                if (Diagnostics.errorMessage || !Diagnostics.lastSuccess || Diagnostics.dependencies.length !== 1)
                    console.log("DIAGNOSTICS_FAILED: recovery state");
                success = Diagnostics.lastSuccess;
                phase = 3;
            }
        }
    }
    Timer {
        interval: 1800; running: true
        onTriggered: {
            if (phase !== 3 || Diagnostics.lastSuccess !== success) console.log("DIAGNOSTICS_FAILED: unexpected background check");
            console.log("DIAGNOSTICS_OK"); Qt.quit();
        }
    }
}
''')
    qml_import_path(base)
    calls = base / 'calls'
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
               XDG_RUNTIME_DIR=str(base / 'runtime'), XDG_STATE_HOME=str(base / 'state'),
               XDG_CACHE_HOME=str(base / 'cache'), QS_DIAGNOSTICS_CALLS=str(calls))
    result = subprocess.run(['quickshell', '--path', str(base)], env=env,
                            text=True, capture_output=True, timeout=8)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and 'DIAGNOSTICS_OK' in output, output
    for error in ('DIAGNOSTICS_FAILED', 'ReferenceError', 'TypeError', 'Unable to assign'):
        assert error not in output, output
    assert calls.read_text() == '2', calls.read_text()
    print('PASS: diagnostics remains idle, coalesces checks, and recovers after failure')

    install_diagnostic_mocks(base)
    (base / 'config').mkdir()
    (base / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
    (base / 'config/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property bool ready: true
    property string errorMessage: ""
    property string fontFamily: "sans-serif"
}
''')
    for name in ('BarLayout', 'WorkspaceAppearance', 'Monitoring'):
        (base / f'config/{name}.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool ready: true; property string errorMessage: "" }\n')
    install_design(base)
    for name in ('DiagnosticsPage.qml', 'SettingsSection.qml'):
        shutil.copyfile(component_path(ROOT, name), component_path(base, name))
    shutil.copyfile(ROOT / 'tests/diagnostics/tst_page.qml', base / 'tst_page.qml')
    subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'),
                    '-import', str(qml_import_path(base)), '-input', str(base)], env=env, check=True)
