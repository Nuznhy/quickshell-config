#!/usr/bin/env python3
"""Exercise the real font worker with private config, state and GSettings storage."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
import time

from design_test_support import qml_import_path

ROOT = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='qs-fonts-') as directory:
    base = Path(directory)
    app = base / 'shell'
    config = base / 'config'
    for path in (app / 'config', app / 'services/appearance', app / 'scripts/appearance', base / 'runtime', base / 'bin', config / 'ghostty'):
        path.mkdir(parents=True, mode=0o700)
    for name in ('system_fonts.py', 'app-themes.py', 'app_theme_formats.py'):
        shutil.copyfile(ROOT / 'scripts/appearance' / name, app / 'scripts/appearance' / name)
    shutil.copyfile(ROOT / 'services/appearance/SystemFonts.qml', app / 'services/appearance/SystemFonts.qml')
    (app / 'services/appearance/qmldir').write_text('singleton SystemFonts 1.0 SystemFonts.qml\n')
    (app / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\n')
    (app / 'config/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property bool ready: false
    property string systemFontFamily: ""
    property int systemFontSize: 11
    property string monospaceFontFamily: ""
    property int monospaceFontSize: 11
}
''')
    ghostty = config / 'ghostty/config'
    original = 'font-family = "Original Mono"\nfont-size = 16\ntheme = existing\n'
    ghostty.write_text(original)
    # Slow an actual settings operation to exercise edits while a worker runs.
    gsettings = shutil.which('gsettings')
    assert gsettings, 'gsettings is required for this integration test'
    wrapper = base / 'bin/gsettings'
    wrapper.write_text('#!/usr/bin/env python3\nimport os, sys, time\ntime.sleep(.08)\nos.execv(' + repr(gsettings) + ', ["gsettings", *sys.argv[1:]])\n')
    wrapper.chmod(0o700)
    env = dict(os.environ, HOME=str(base / 'home'), XDG_CONFIG_HOME=str(config),
               XDG_DATA_HOME=str(base / 'data'), XDG_STATE_HOME=str(base / 'state'),
               XDG_CACHE_HOME=str(base / 'cache'), XDG_RUNTIME_DIR=str(base / 'runtime'),
               QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
               GSETTINGS_BACKEND='keyfile', QT_QPA_PLATFORMTHEME='xdgdesktopportal',
               PATH=str(base / 'bin') + ':' + os.environ['PATH'])
    (app / 'shell.qml').write_text('''import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services.appearance
ShellRoot {
    property int requests: 0
    Connections {
        target: SystemFonts
        function onRequestChanged() { ++requests; }
    }
    Component.onCompleted: { SystemFonts.schedule(); Theme.ready = true; }
    IpcHandler {
        target: "test"
        function status(): string { return JSON.stringify({busy: SystemFonts.busy, pending: SystemFonts.pending,
            fonts: SystemFonts.fonts, error: SystemFonts.errorMessage, requests: requests}); }
        function change(family: string, mono: string, size: int): void {
            Theme.systemFontFamily = family; Theme.systemFontSize = size;
            Theme.monospaceFontFamily = mono; Theme.monospaceFontSize = size;
        }
        function retry(): void { SystemFonts.schedule(); }
    }
}
''')
    qml_import_path(app)
    with (base / 'runtime.log').open('w+') as log:
        process = subprocess.Popen(['quickshell', '--path', str(app)], env=env, stdout=log, stderr=subprocess.STDOUT)
        try:
            def ipc(action, *args):
                result = subprocess.run(['quickshell', 'ipc', '--path', str(app), 'call', 'test', action, *map(str, args)],
                                        env=env, capture_output=True, text=True, timeout=5)
                if result.returncode:
                    raise RuntimeError(result.stderr + result.stdout)
                return result.stdout.strip()

            def wait_for(predicate):
                deadline = time.monotonic() + 12
                while time.monotonic() < deadline:
                    try:
                        status = json.loads(ipc('status'))
                        if predicate(status):
                            return status
                    except (RuntimeError, json.JSONDecodeError):
                        pass
                    time.sleep(.04)
                log.seek(0)
                raise AssertionError(log.read())

            def settled():
                return wait_for(lambda s: not s['busy'] and not s['pending'] and len(s['fonts']) == 2)

            first = settled()
            assert not first['error'] and ghostty.read_text() == original, first
            assert not (config / 'gtk-3.0/settings.ini').exists()
            ipc('change', 'Noto Sans', 'DejaVu Sans Mono', 12)
            wait_for(lambda s: s['busy'])
            ipc('change', 'DejaVu Sans', 'Liberation Mono', 14)
            ipc('change', 'Noto Sans', 'DejaVu Sans Mono', 15)
            status = settled()
            assert not status['error'], status
            assert status['requests'] == first['requests'] + 2, status
            assert 'font-size=15' in ghostty.read_text()
            gtk = config / 'gtk-3.0/settings.ini'
            assert 'gtk-font-name=Noto Sans 15' in gtk.read_text()
            result = subprocess.check_output([gsettings, 'get', 'org.gnome.desktop.interface', 'font-name'], env=env, text=True)
            assert result.strip() == "'Noto Sans 15'", result
            # External edits surface as a conflict, then retry recovers once resolved.
            expected = ghostty.read_text()
            ghostty.write_text(expected.replace('font-size=15', 'font-size=17'))
            ipc('retry')
            assert settled()['error']
            assert 'font-size=17' in ghostty.read_text()
            ghostty.write_text(expected)
            ipc('retry')
            assert not settled()['error']
            ipc('change', '', '', 11)
            status = settled()
            assert not status['error'], status
            assert ghostty.read_text() == original
            assert 'gtk-font-name=' not in gtk.read_text()
            assert not list((config / 'fontconfig/conf.d').glob('*.conf'))
            assert not (config / 'environment.d').exists()
            log.flush()
            log.seek(0)
            output = log.read()
            assert not any(message in output for message in ['TypeError', 'ReferenceError', 'Binding loop']), output
            print('PASS: font worker startup, queued edits, real GSettings, conflict/retry and restore')
        finally:
            process.terminate()
            process.wait(timeout=5)
