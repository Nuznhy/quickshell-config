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
    def run_shell(self, shell, keyboard_name='', hyprctl="echo '{\"keyboards\":[]}'"):
        with tempfile.TemporaryDirectory() as directory:
            base = Path(directory)
            prepare_service_dirs(base)
            shutil.copyfile(service_path(ROOT, 'Keyboard.qml'), service_path(base, 'Keyboard.qml'))
            write_service_registry(base, 'singleton Keyboard 1.0 Keyboard.qml\n')
            for name in ('config', 'bin', 'runtime'):
                (base / name).mkdir(mode=0o700)
            (base / 'config/qmldir').write_text('singleton Settings 1.0 Settings.qml\n')
            (base / 'config/Settings.qml').write_text(f'''pragma Singleton
import QtQuick
QtObject {{ property string keyboardName: "{keyboard_name}"; property int keyboardInterval: 60000 }}
''')
            helper = base / 'bin/hyprctl'
            helper.write_text('#!/bin/sh\n' + hyprctl.replace('STATE', str(base / 'runtime/count')) + '\n')
            helper.chmod(0o700)
            (base / 'shell.qml').write_text('''import Quickshell
import QtQuick
import qs.config
import qs.services.keyboard
''' + shell)
            env = dict(os.environ, PATH=str(base / 'bin') + os.pathsep + os.environ['PATH'],
                       QT_QPA_PLATFORM='offscreen', HYPRLAND_INSTANCE_SIGNATURE='', XDG_RUNTIME_DIR=str(base / 'runtime'),
                       XDG_STATE_HOME=str(base / 'state'), XDG_CACHE_HOME=str(base / 'cache'))
            result = subprocess.run(['quickshell', '--path', directory], env=env, text=True,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=5, check=True)
            return result.stdout

    def test_pin_disconnect_reconnect_and_automatic_selection(self):
        output = self.run_shell('''ShellRoot {
    Component.onCompleted: {
        const laptop = {name: "laptop", layout: "us,ua", active_layout_index: 0, active_keymap: "English (US)", main: true};
        const dock = {name: "dock", layout: "us,ua", active_layout_index: 1, active_keymap: "Ukrainian"};
        Keyboard.applyDevices({keyboards: [laptop, dock]});
        const pinned = Keyboard.kbName === "dock" && Keyboard.layoutName === "ua";
        Keyboard.applyDevices({keyboards: [laptop]});
        Keyboard.handleLayoutEvent("laptop,English (US)");
        const absent = Keyboard.kbName === "" && Keyboard.layoutName === "--";
        Keyboard.applyDevices({keyboards: [laptop, dock]});
        const restored = Keyboard.kbName === "dock";
        Settings.keyboardName = "";
        Keyboard.applyDevices({keyboards: [laptop]});
        if (pinned && absent && restored && Keyboard.kbName === "laptop" && Keyboard.layoutName === "us")
            console.log("KEYBOARD_OK");
        Qt.callLater(Qt.quit);
    }
}
''', keyboard_name='dock')
        self.assertIn('KEYBOARD_OK', output)

    def test_layout_code_and_fallback(self):
        output = self.run_shell('''ShellRoot {
    Component.onCompleted: {
        const codes = [];
        for (const keyboard of [
            {name: "kb", layout: "us, de", active_layout_index: 1, active_keymap: "German"},
            {name: "kb", active_keymap: "German"},
            {name: "kb", layout: "us", active_layout_index: 3, active_keymap: "English (US)"},
            {name: "kb"}]) {
            Keyboard.applyDevices({keyboards: [keyboard]});
            codes.push(Keyboard.layoutName);
        }
        console.log("CODES " + codes.join(","));
        Qt.callLater(Qt.quit);
    }
}
''')
        self.assertIn('CODES de,ge,en,--', output)

    def test_event_during_fetch_refreshes_again(self):
        # The first snapshot predates the event and must be replaced by a second fetch.
        output = self.run_shell('''ShellRoot {
    property string seen: ""
    Connections {
        target: Keyboard
        function onLayoutNameChanged() {
            seen += Keyboard.layoutName + ";";
        }
    }
    Timer {
        interval: 100
        running: true
        onTriggered: Keyboard.handleLayoutEvent("kb,German")
    }
    Timer {
        interval: 1500
        running: true
        onTriggered: {
            console.log("SEEN " + seen);
            Qt.quit();
        }
    }
}
''', hyprctl='''count=$(cat STATE 2>/dev/null || echo 0)
echo $((count + 1)) > STATE
sleep 0.3
echo "{\\"keyboards\\":[{\\"name\\":\\"kb\\",\\"layout\\":\\"us,de\\",\\"active_layout_index\\":$((count > 0)),\\"main\\":true}]}"''')
        self.assertIn('SEEN de;', output)
