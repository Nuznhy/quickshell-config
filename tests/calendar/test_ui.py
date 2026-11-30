"""Render the calendar and exercise agenda controls using production module paths."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tests/runners'))
from design_test_support import install_design, prepare_service_dirs, qml_import_path


class CalendarUiTests(unittest.TestCase):
    def test_next_meeting_clock_geometry(self):
        with tempfile.TemporaryDirectory(prefix='qs-clock-agenda-') as directory:
            base = Path(directory)
            prepare_service_dirs(base)
            (base / 'config').mkdir()
            (base / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
            (base / 'config/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property bool ready: true
    property string fontFamily: "sans-serif"
    property string barFontFamily: "sans-serif"
    property int fontSize: 16
    property bool verticalBar: false
    property string barPosition: verticalBar ? "left" : "top"
    property int sideBarWidth: 64
    property var widgetStyle: null
}
''')
            install_design(base)
            for folder in ['components/shared', 'components/popup', 'modules/calendar']:
                shutil.copytree(ROOT / folder, base / folder, dirs_exist_ok=True)
            shutil.copyfile(ROOT / 'config/Settings.qml', base / 'config/Settings.qml')
            shutil.copyfile(ROOT / 'modules/bar/widgets/Clock.qml', base / 'modules/bar/widgets/Clock.qml')
            shutil.copyfile(ROOT / 'services/calendar/CalendarData.js', base / 'services/calendar/CalendarData.js')
            for source in (ROOT / 'tests/calendar/fixtures').glob('*.qml'):
                shutil.copyfile(source, base / 'services/calendar' / source.name)
            agenda = base / 'services/calendar/CalendarAgenda.qml'
            agenda.write_text(agenda.read_text().replace('property int openPanels:', 'property var nextMeeting: ({title: "Planning sync", calendar: "Work", start: Date.now() + 600000})\n    property string nextLabel: "in 10m"\n    property int openPanels:'))
            (base / 'services/calendar/Time.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property date date: new Date(2026, 10, 30, 9) }\n')
            (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.config
import qs.services.calendar
import qs.modules.bar.widgets
ShellRoot {
    property int phase: 0
    property real baseline: 0
    FloatingWindow {
        id: host
        signal closeAllPopups
        visible: true
        implicitWidth: 800
        implicitHeight: 80
        Clock { id: clock; barWindow: host; focusGrabEnabled: false; anchors.centerIn: parent; width: implicitWidth; height: implicitHeight }
    }
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            try {
                if (phase === 0) { CalendarFeed.showNextMeeting = true; phase++; }
                else if (phase === 1) {
                    if (!clock.hasMeeting) throw new Error("missing meeting");
                    baseline = clock.implicitWidth;
                    CalendarAgenda.nextLabel = "in 9m";
                    phase++;
                } else if (phase === 2) {
                    if (clock.implicitWidth !== baseline) throw new Error("countdown resized clock");
                    Theme.verticalBar = true;
                    phase++;
                } else {
                    if (!clock.hasMeeting || clock.implicitWidth >= baseline) throw new Error("vertical indicator layout");
                    console.log("CLOCK_AGENDA_OK"); Qt.quit();
                }
            } catch (error) { console.log("CLOCK_AGENDA_FAILED " + error); Qt.quit(); }
        }
    }
}
''')
            qml_import_path(base)
            (base / 'runtime').mkdir(mode=0o700)
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
                       XDG_RUNTIME_DIR=str(base / 'runtime'), XDG_STATE_HOME=str(base / 'state'), XDG_CACHE_HOME=str(base / 'cache'))
            result = subprocess.run(['quickshell', '--path', str(base)], env=env, capture_output=True, text=True, timeout=8)
            output = result.stdout + result.stderr
            self.assertEqual(result.returncode, 0, output)
            self.assertIn('CLOCK_AGENDA_OK', output)
            for error in ['CLOCK_AGENDA_FAILED', 'TypeError', 'ReferenceError', 'Binding loop', 'Unable to assign']:
                self.assertNotIn(error, output)

    def test_agenda_controls_and_reminder_selection(self):
        with tempfile.TemporaryDirectory(prefix='qs-calendar-ui-') as directory:
            base = Path(directory)
            prepare_service_dirs(base)
            (base / 'config').mkdir()
            (base / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
            (base / 'config/Theme.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property string fontFamily: "sans-serif"; property bool ready: true }\n')
            install_design(base)
            shutil.copytree(ROOT / 'modules/calendar', base / 'modules/calendar', dirs_exist_ok=True)
            shutil.copyfile(ROOT / 'components/shared/SettingsSection.qml', base / 'components/shared/SettingsSection.qml')
            shutil.copyfile(ROOT / 'services/calendar/CalendarData.js', base / 'services/calendar/CalendarData.js')
            for source in (ROOT / 'tests/calendar/fixtures').glob('*.qml'):
                shutil.copyfile(source, base / 'services/calendar' / source.name)
            shutil.copyfile(ROOT / 'tests/calendar/tst_agenda.qml', base / 'tst_agenda.qml')
            (base / 'runtime').mkdir(mode=0o700)
            env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=str(base / 'runtime'))
            subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'),
                            '-import', str(qml_import_path(base)), '-input', str(base)], env=env, check=True)
