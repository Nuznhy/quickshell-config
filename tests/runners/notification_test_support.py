"""Stage notification UI tests without claiming the desktop notification bus."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from design_test_support import install_design, prepare_service_dirs, qml_import_path


def install_notification_mock(target):
    path = Path(target) / 'services/notifications/Notifications.qml'
    path.parent.mkdir(parents=True, exist_ok=True)
    root = Path(__file__).resolve().parents[2]
    shutil.copyfile(root / 'services/notifications/NotificationRules.js', path.parent / 'NotificationRules.js')
    path.write_text('''pragma Singleton
import QtQuick
import qs.services.notifications as Scripts
QtObject {
    property bool ready: true
    property bool doNotDisturb: false
    property bool quietHoursActive: false
    readonly property bool silenced: doNotDisturb || quietHoursActive
    property var rules: Scripts.NotificationRules.defaults()
    property var entries: []
    readonly property var history: entries
    readonly property var applications: Scripts.NotificationRules.applications(history, rules)
    property var watchers: ({})
    property int openPanels: 0
    property string errorMessage: ""
    signal openRequested
    function save() {}
    function iconSource(icon, desktop, name) { return ""; }
    function markRead() {}
    function hidePopups() {}
    function setDoNotDisturb(value) { doNotDisturb = value; }
    function setRules(value) { rules = Scripts.NotificationRules.normalize(Object.assign({}, rules, value)); }
    function setQuietHours(key, value) { setRules({quietHours: Object.assign({}, rules.quietHours, {[key]: value})}); }
    function isAppMuted(key) { return rules.mutedApps.some(app => app.key === key); }
    function setAppMuted(key, name, muted) {
        const apps = rules.mutedApps.filter(app => app.key !== key);
        if (muted) apps.push({key: key, name: name});
        setRules({mutedApps: apps});
    }
    function remove(key) { entries = entries.filter(entry => entry.key !== key); }
    function removeGroup(key) { entries = entries.filter(entry => Scripts.NotificationRules.appKey(entry) !== key); }
    function clearHistory() { entries = []; }
}
''')


def run_ui_tests(root):
    with tempfile.TemporaryDirectory(prefix='qs-notification-ui-') as directory:
        target = Path(directory)
        prepare_service_dirs(target)
        (target / 'config').mkdir()
        (target / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
        (target / 'config/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property bool ready: true
    property string fontFamily: "sans-serif"
    property int fontSize: 16
}
''')
        install_design(target)
        shutil.copytree(root / 'components/shared', target / 'components/shared', dirs_exist_ok=True)
        shutil.copytree(root / 'modules/notifications', target / 'modules/notifications', dirs_exist_ok=True)
        # IconImage is registered by the Quickshell executable, not QtTest.
        card = target / 'modules/notifications/NotificationCard.qml'
        card.write_text(card.read_text().replace('import Quickshell.Widgets\n', ''))
        (card.parent / 'IconImage.qml').write_text('import QtQuick\nItem { property url source }\n')
        install_notification_mock(target)
        (target / 'services/settings/ShellSettings.qml').write_text('''pragma Singleton
import QtQuick
QtObject { property int requests: 0; function openNotifications() { requests++; } }
''')
        for source in (root / 'tests/notifications').glob('tst_*.qml'):
            shutil.copyfile(source, target / source.name)
        runtime = target / 'runtime'
        runtime.mkdir(mode=0o700)
        env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=str(runtime))
        subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'),
                        '-import', str(qml_import_path(target)), '-input', str(target)], env=env, check=True)
