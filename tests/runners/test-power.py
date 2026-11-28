#!/usr/bin/env python3
"""Exercise power UI and session routing using isolated state and fake commands."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
from design_test_support import install_design, prepare_service_dirs, prepare_script_dirs, qml_import_path

root = Path(__file__).resolve().parents[2]
subprocess.run(['python3', '-m', 'unittest', 'discover', '-s', str(root / 'tests/power'), '-v'], check=True)
with tempfile.TemporaryDirectory(prefix='qs-power-') as directory:
    base = Path(directory)
    prepare_service_dirs(base)
    prepare_script_dirs(base)
    (base / 'config').mkdir()
    (base / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
    (base / 'config/Theme.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property string fontFamily: "Sans"; property int fontSize: 14 }\n')
    install_design(base)
    shutil.copytree(root / 'modules/power', base / 'modules/power', dirs_exist_ok=True)
    for path in (root / 'tests/power').glob('tst_*.qml'):
        shutil.copyfile(path, base / path.name)
    (base / 'config/Settings.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property int barHeight: 42 }\n')
    widget = (root / 'modules/bar/widgets/PowerWidget.qml').read_text().replace('import Quickshell\n', '').replace('barWindow: root.QsWindow.window', 'barWindow: null')
    (base / 'modules/bar/widgets/PowerWidget.qml').write_text(widget)
    (base / 'components/popup/DropdownWidget.qml').write_text('''import QtQuick
Item {
    property var barWindow
    property int popupWidth: 0
    property bool sizeToContent: false
    property bool showStem: false
    property string stemAlignment: ""
    property bool dropdownOpen: false
    property Component popupContent
    Loader { width: parent.width; sourceComponent: parent.popupContent; visible: parent.dropdownOpen }
}
''')
    (base / 'services/power/PowerActions.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property string currentAction: ""
    readonly property bool busy: currentAction !== ""
    property string failedAction: ""
    property string errorMessage: ""
    signal completed(string action)
    function clearError() { errorMessage = ""; failedAction = ""; }
    function request(action) {
        if (busy) return false;
        clearError(); currentAction = action; return true;
    }
    function finish(success) {
        const action = currentAction;
        if (!success) { failedAction = action; errorMessage = "Mock power failure"; }
        currentAction = "";
        if (success) completed(action);
    }
}
''')
    runtime = base / 'runtime'
    runtime.mkdir(mode=0o700)
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
               XDG_RUNTIME_DIR=str(runtime), XDG_STATE_HOME=str(base / 'state'), XDG_CACHE_HOME=str(base / 'cache'))
    env.pop('WAYLAND_DISPLAY', None)
    subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'),
                    '-import', str(qml_import_path(base)), '-input', str(base)], env=env, check=True)

    shutil.copytree(root / 'services/power', base / 'services/power', dirs_exist_ok=True)
    shutil.copyfile(root / 'tests/power/service.qml', base / 'shell.qml')
    (base / 'scripts/power/power-action.py').write_text('''import json, os, sys, time
from pathlib import Path
with Path(os.environ['QS_POWER_CALLS']).open('a') as log:
    log.write(json.dumps(sys.argv[1:]) + "\\n")
time.sleep(.15)
if sys.argv[1] == 'sleep':
    print('Mock sleep blocked', file=sys.stderr)
    sys.exit(1)
''')
    env['QS_POWER_CALLS'] = str(base / 'calls.jsonl')
    for phase in ('actions', 'missing-python'):
        phase_env = dict(env, QS_POWER_PHASE=phase)
        if phase == 'missing-python':
            phase_env['PATH'] = str(base / 'no-executables')
        result = subprocess.run([shutil.which('quickshell'), '--path', str(base)], env=phase_env,
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10)
        assert result.returncode == 0 and f'POWER_OK: {phase}' in result.stdout, result.stdout
        for error in ('POWER_FAILED', 'ReferenceError', 'TypeError', 'Binding loop', 'Failed to load configuration'):
            assert error not in result.stdout, result.stdout
        print(f'PASS: shared power service / {phase}', flush=True)
    calls = [json.loads(line) for line in (base / 'calls.jsonl').read_text().splitlines()]
    assert calls == [['sleep'], ['shutdown']], calls
