"""Exercise opt-in background fetching and reminder deduplication across restarts."""
import os
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tests/runners'))
from design_test_support import prepare_service_dirs, prepare_script_dirs, qml_import_path


class AgendaRuntimeTests(unittest.TestCase):
    def test_background_opt_in_reminders_and_restart(self):
        with tempfile.TemporaryDirectory(prefix='qs-agenda-') as directory:
            base = Path(directory)
            prepare_service_dirs(base)
            prepare_script_dirs(base)
            shutil.copytree(ROOT / 'services/calendar', base / 'services/calendar', dirs_exist_ok=True)
            shutil.copyfile(ROOT / 'tests/calendar/agenda_shell.qml', base / 'shell.qml')
            (base / 'services/notifications/Notifications.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property bool ready: true
    property var posted: []
    function postLocal(id, app, title, body, desktop, icon) {
        posted = posted.concat([{id: id, title: title}]);
        return true;
    }
}
''')
            (base / 'scripts/calendar/ical-calendar.py').write_text('''import json, os, sys, time
from pathlib import Path
if sys.argv[1] == 'manage':
    request = json.load(sys.stdin)
    print(json.dumps({'ok': True, 'error': ''}))
else:
    sources = json.load(sys.stdin)
    path = Path(os.environ['QS_CALENDAR_START'])
    if not path.exists(): path.write_text(str(int(time.time() * 1000) + 300000))
    start = int(path.read_text())
    events = []
    for source in sources:
        event = dict(id='shared-meeting', sourceId=source['id'], title='Planning sync', calendar=source['name'], location='Room 2', allDay=False, free=False, start=start, end=start+3600000)
        events += [event, dict(event, id='free', free=True), dict(event, id='past', start=start-7200000, end=start-3600000), dict(event, id='holiday', allDay=True, startDay=sys.argv[2], endDay=sys.argv[3])]
    print(json.dumps({'events': events, 'error': ''}))
''')
            qml_import_path(base)
            (base / 'runtime').mkdir(mode=0o700)
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                       XDG_RUNTIME_DIR=str(base / 'runtime'), XDG_STATE_HOME=str(base / 'state'),
                       XDG_CACHE_HOME=str(base / 'cache'), QS_CALENDAR_START=str(base / 'start'))
            for phase in ['initial', 'restart']:
                result = subprocess.run(['quickshell', '--path', str(base)], env=dict(env, QS_AGENDA_PHASE=phase),
                                        capture_output=True, text=True, timeout=12)
                output = result.stdout + result.stderr
                self.assertEqual(result.returncode, 0, output)
                self.assertIn('AGENDA_OK ' + phase, output)
                for error in ['AGENDA_FAILED', 'TypeError', 'ReferenceError', 'Binding loop', 'Unable to assign']:
                    self.assertNotIn(error, output)
            preferences = json.loads(next((base / 'state').rglob('calendar-feed.json')).read_text())
            self.assertEqual(len(preferences['feeds']), 2)
            self.assertTrue(preferences['remindersEnabled'])
            self.assertEqual(preferences['reminderMinutes'], 15)
            ledger = json.loads(next((base / 'state').rglob('calendar-reminders.json')).read_text())
            self.assertEqual(len(ledger['delivered']), 1)
            for path in (base / 'state').rglob('*.json'):
                self.assertNotIn('private-test-token', path.read_text())
                self.assertNotIn('Planning sync', path.read_text())


if __name__ == '__main__':
    unittest.main()
