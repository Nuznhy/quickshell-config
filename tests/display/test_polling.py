"""Measure display helper launches in an isolated shell with no hardware actions."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tests/runners'))
from design_test_support import prepare_service_dirs, prepare_script_dirs, qml_import_path


def run_shell(body, duration=13, responses=None):
    with tempfile.TemporaryDirectory(prefix='qs-display-polling-') as directory:
        base = Path(directory)
        prepare_service_dirs(base)
        prepare_script_dirs(base)
        (base / 'runtime').mkdir(mode=0o700)
        for name in ('DisplayHelper', 'DisplayMode', 'DesktopTv'):
            source = (ROOT / f'services/display/{name}.qml').read_text()
            (base / f'services/display/{name}.qml').write_text(
                source.replace('import Quickshell.Hyprland\n', ''))
        (base / 'services/display/Hyprland.qml').write_text('''pragma Singleton
import QtQuick
QtObject { signal rawEvent(var event) }
''')
        helper = '''import json, os, sys, time
from pathlib import Path
base = Path(os.environ['QS_DISPLAY_TEST'])
with (base / 'calls.jsonl').open('a') as stream:
    stream.write(json.dumps(dict(helper=Path(__file__).stem, action=sys.argv[1], time=time.monotonic())) + '\\n')
time.sleep(0.25)
state = json.loads((base / 'response.json').read_text())
if isinstance(state, list):
    calls = [json.loads(line) for line in (base / 'calls.jsonl').read_text().splitlines()]
    count = sum(call['helper'] == Path(__file__).stem for call in calls)
    state = state[min(count - 1, len(state) - 1)]
print(json.dumps(state))
'''
        for name in ('display-mode', 'desktop-tv'):
            (base / f'scripts/display/{name}.py').write_text(helper)
        (base / 'response.json').write_text(json.dumps(responses or dict(
            available=True, mode='desktop', pending=False, mirrored=False,
            laptop='eDP-1', outputs=['HDMI-A-1'], reason='', error='')))
        (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.services.display
ShellRoot {
    property bool displayAvailable: DisplayMode.available
    property bool tvAvailable: DesktopTv.available
''' + body + '\n}\n')
        qml_import_path(base)
        env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                   XDG_RUNTIME_DIR=str(base / 'runtime'), XDG_STATE_HOME=str(base / 'state'),
                   XDG_CACHE_HOME=str(base / 'cache'), HYPRLAND_INSTANCE_SIGNATURE='',
                   QS_DISPLAY_TEST=str(base))
        result = subprocess.run(['quickshell', '--path', str(base)], env=env,
                                text=True, capture_output=True, timeout=duration + 5)
        output = result.stdout + result.stderr
        assert result.returncode == 0 and 'POLLING_OK' in output, output
        for error in ('TypeError', 'ReferenceError', 'Unable to assign', 'POLLING_FAILED'):
            assert error not in output, output
        return [json.loads(line) for line in (base / 'calls.jsonl').read_text().splitlines()]


IDLE = '''
    Timer {
        interval: 12000; running: true
        onTriggered: { console.log("POLLING_OK"); Qt.quit(); }
    }
'''


class PollingTests(unittest.TestCase):
    def test_idle_does_not_refresh_every_five_seconds(self):
        calls = run_shell(IDLE)
        self.assertEqual(len(calls), 2, calls)

    def test_event_during_read_is_coalesced_and_not_lost(self):
        calls = run_shell('''
    Timer {
        interval: 50; running: true
        onTriggered: {
            for (let i = 0; i < 5; i++) Hyprland.rawEvent({name: "monitoradded"});
        }
    }
    Timer {
        interval: 650; running: true
        onTriggered: {
            DisplayMode.refresh(); DesktopTv.refresh();
            DisplayMode.refresh(); DesktopTv.refresh();
        }
    }
    Timer {
        interval: 1800; running: true
        onTriggered: {
            if (!DisplayMode.lastSuccess || !DesktopTv.lastSuccess)
                console.log("POLLING_FAILED: missing success timestamps");
            console.log("POLLING_OK"); Qt.quit();
        }
    }
''', 3)
        for helper in ('display-mode', 'desktop-tv'):
            self.assertEqual(len([call for call in calls if call['helper'] == helper]), 3, calls)

    def test_pending_tv_keeps_fast_checks_until_confirmed(self):
        calls = run_shell('''
    Timer {
        interval: 6500; running: true
        onTriggered: {
            if (DesktopTv.pending || DesktopTv.pollInterval !== 60000 || !DesktopTv.lastSuccess)
                console.log("POLLING_FAILED: confirmation state did not settle");
            console.log("POLLING_OK"); Qt.quit();
        }
    }
''', 7, [dict(available=True, mode='tv', pending=True),
          dict(available=True, mode='tv', pending=False)])
        self.assertEqual(sum(call['helper'] == 'desktop-tv' for call in calls), 2, calls)
        self.assertEqual(sum(call['helper'] == 'display-mode' for call in calls), 1, calls)

    def test_status_failure_recovers_with_fast_check(self):
        calls = run_shell('''
    Timer {
        interval: 1000; running: true
        onTriggered: {
            if (!DisplayMode.statusError || DisplayMode.lastSuccess || DisplayMode.pollInterval !== 5000)
                console.log("POLLING_FAILED: failure marked successful");
        }
    }
    Timer {
        interval: 6500; running: true
        onTriggered: {
            if (DisplayMode.errorMessage || DesktopTv.errorMessage || !DisplayMode.lastSuccess || !DesktopTv.lastSuccess)
                console.log("POLLING_FAILED: recovery failed");
            console.log("POLLING_OK"); Qt.quit();
        }
    }
''', 7, [dict(available=False, error='Temporarily unavailable'),
          dict(available=True, mode='desktop', pending=False)])
        self.assertEqual(len(calls), 4, calls)


if __name__ == '__main__':
    if '--measure' in sys.argv:
        calls = run_shell(IDLE)
        print(json.dumps({name: sum(call['helper'] == name for call in calls)
                          for name in ('display-mode', 'desktop-tv')}))
    else:
        unittest.main()
