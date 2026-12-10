import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tests/runners'))
from design_test_support import prepare_service_dirs, service_path, write_service_registry


class BatteryServiceTests(unittest.TestCase):
    def test_upower_triggers_are_gated_debounced_and_skip_writes(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            prepare_service_dirs(base)
            shutil.copyfile(service_path(ROOT, 'BatteryState.qml'), service_path(base, 'BatteryState.qml'))
            write_service_registry(base, 'singleton BatteryState 1.0 BatteryState.qml\n')
            for name in ('config', 'scripts/battery', 'runtime'):
                (base / name).mkdir(parents=True, mode=0o700)
            (base / 'config/qmldir').write_text('singleton BarLayout 1.0 BarLayout.qml\n')
            (base / 'config/BarLayout.qml').write_text('''pragma Singleton
import QtQuick
QtObject { property bool ready: true; property bool enabled: false; function isEnabled(id) { return enabled; } }
''')
            calls = base / 'calls.jsonl'
            (base / 'scripts/battery/battery.py').write_text(f'''import json, sys, time
with open({str(calls)!r}, 'a') as log: log.write(json.dumps(sys.argv[1:]) + '\\n')
if sys.argv[1:2] == ['set']: time.sleep(1)
print(json.dumps(dict(batteries=[dict(id="BAT0", percent=50, status="Discharging", full=40, unit="Wh")], error="")))
''')
            (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.config
import qs.services.battery
ShellRoot {
    property int runs: 0
    property int ticks: 0
    property bool gated: false
    property bool debounced: false
    Connections {
        target: BatteryState
        function onLastSuccessChanged() { runs++; }
    }
    Timer {
        interval: 200; repeat: true; running: true
        onTriggered: {
            ticks++;
            if (ticks === 1 || ticks === 2) BatteryState.handleUpowerChange();
            if (ticks === 6) { gated = runs === 1; BarLayout.enabled = true; }
            if (ticks >= 6 && ticks <= 8) BatteryState.handleUpowerChange();
            if (ticks === 12) { debounced = runs === 2; BatteryState.setLimit("BAT0", 80); BatteryState.handleUpowerChange(); }
            if (ticks === 20) {
                console.log("BATTERY gated=" + gated + " debounced=" + debounced + " upower=" + BatteryState.upowerReady + " changing=" + BatteryState.changing);
                Qt.quit();
            }
        }
    }
}
''')
            # An unreachable system bus keeps real UPower out, exercising the fallback path deterministically.
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen', XDG_RUNTIME_DIR=str(base / 'runtime'),
                       XDG_STATE_HOME=str(base / 'state'), XDG_CACHE_HOME=str(base / 'cache'),
                       DBUS_SYSTEM_BUS_ADDRESS='unix:path=' + str(base / 'no-system-bus'))
            result = subprocess.run(['quickshell', '--path', directory], env=env, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=10, check=True)
            self.assertIn('BATTERY gated=true debounced=true upower=false changing=false', result.stdout)
            # Startup, one debounced burst, the write, then the refresh after it; none during the write.
            requests = [json.loads(line) for line in calls.read_text().splitlines()]
            self.assertEqual(requests, [[], [], ['set', 'BAT0', '80'], []])


if __name__ == '__main__':
    unittest.main()
