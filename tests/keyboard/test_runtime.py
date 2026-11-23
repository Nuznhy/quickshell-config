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


class KeyboardTests(unittest.TestCase):
    def test_pin_disconnect_reconnect_and_automatic_selection(self):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            prepare_service_dirs(base)
            shutil.copyfile(service_path(ROOT, 'Keyboard.qml'), service_path(base, 'Keyboard.qml'))
            write_service_registry(base, 'singleton Keyboard 1.0 Keyboard.qml\n')
            for name in ('config', 'bin', 'runtime'):
                (base / name).mkdir(mode=0o700)
            (base / 'config/qmldir').write_text('singleton Settings 1.0 Settings.qml\n')
            (base / 'config/Settings.qml').write_text('''pragma Singleton
import QtQuick
QtObject { property string keyboardName: "dock"; property int keyboardInterval: 60000 }
''')
            helper = base / 'bin/hyprctl'
            helper.write_text("""#!/bin/sh
echo '{"keyboards":[]}'
""")
            helper.chmod(0o700)
            (base / 'shell.qml').write_text('''import Quickshell
import QtQuick
import qs.config
import qs.services.keyboard
ShellRoot {
    Component.onCompleted: {
        const laptop = {name: "laptop", active_keymap: "English", main: true};
        const dock = {name: "dock", active_keymap: "Ukrainian"};
        Keyboard.applyDevices({keyboards: [laptop, dock]});
        const pinned = Keyboard.kbName === "dock" && Keyboard.layoutName === "ua";
        Keyboard.applyDevices({keyboards: [laptop]});
        Keyboard.handleLayoutEvent("laptop,English");
        const absent = Keyboard.kbName === "" && Keyboard.layoutName === "--";
        Keyboard.applyDevices({keyboards: [laptop, dock]});
        const restored = Keyboard.kbName === "dock";
        Settings.keyboardName = "";
        Keyboard.applyDevices({keyboards: [laptop]});
        if (pinned && absent && restored && Keyboard.kbName === "laptop")
            console.log("KEYBOARD_OK");
        Qt.callLater(Qt.quit);
    }
}
''')
            env = dict(os.environ, PATH=str(base / 'bin') + os.pathsep + os.environ['PATH'],
                       QT_QPA_PLATFORM='offscreen', HYPRLAND_INSTANCE_SIGNATURE='', XDG_RUNTIME_DIR=str(base / 'runtime'),
                       XDG_STATE_HOME=str(base / 'state'), XDG_CACHE_HOME=str(base / 'cache'))
            result = subprocess.run(['quickshell', '--path', directory], env=env, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=5, check=True)
            self.assertIn('KEYBOARD_OK', result.stdout)
