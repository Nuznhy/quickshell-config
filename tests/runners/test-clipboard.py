#!/usr/bin/env python3
"""Clipboard integration checks with a private database and mocked clipboard writes."""
from pathlib import Path
from design_test_support import prepare_script_dirs, prepare_service_dirs
import base64
import json
import os
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]
subprocess.run(['python3', '-m', 'unittest', 'discover', '-s', str(ROOT / 'tests/clipboard'), '-v'], check=True)
with tempfile.TemporaryDirectory(prefix='qs-clipboard-') as directory:
    base = Path(directory)
    prepare_script_dirs(base)
    prepare_service_dirs(base)
    for folder in ('config', 'kits', 'components/ui', 'modules/clipboard', 'services/clipboard', 'scripts/clipboard'):
        shutil.copytree(ROOT / folder, base / folder, dirs_exist_ok=True)
    shutil.copyfile(ROOT / 'tests/clipboard/shell.qml', base / 'shell.qml')
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', CLIPHIST_DB_PATH=str(base / 'db'))
    for key in ('XDG_RUNTIME_DIR', 'XDG_STATE_HOME', 'XDG_CACHE_HOME', 'XDG_CONFIG_HOME'):
        target = base / key.lower()
        target.mkdir(mode=0o700)
        env[key] = str(target)
    env.pop('WAYLAND_DISPLAY', None)
    (base / 'bin').mkdir()
    copy = base / 'bin/wl-copy'
    copy.write_text('#!/usr/bin/env python3\nimport sys\nfrom pathlib import Path\nPath(' + repr(str(base / 'copied')) + ').write_bytes(sys.stdin.buffer.read())\n')
    copy.chmod(0o700)
    env['PATH'] = str(base / 'bin') + os.pathsep + os.environ['PATH']
    text = ('  Привіт\n' + 'x' * 250 + '\nneedle-beyond-preview\t\n').encode()
    image = base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC')
    def store(data):
        subprocess.run(['cliphist', 'store'], input=data, env=env, check=True)
    store(text)
    store(image)
    def ipc(method, *args):
        return subprocess.check_output(['quickshell', 'ipc', '-p', str(base), 'call', 'test', method, *map(str, args)], env=env, text=True, stderr=subprocess.STDOUT).strip()
    def snapshot():
        return json.loads(ipc('snapshot'))
    def wait_for(predicate, timeout=8):
        end = time.monotonic() + timeout
        last = None
        while time.monotonic() < end:
            try:
                last = snapshot()
                if predicate(last):
                    return last
            except (subprocess.CalledProcessError, json.JSONDecodeError):
                pass
            time.sleep(.05)
        raise AssertionError(f'Timeout: {last}\n{(base / "run.log").read_text()}')
    with (base / 'run.log').open('w') as log:
        process = subprocess.Popen(['quickshell', '-p', str(base), '--no-color'], env=env, stdout=log, stderr=log)
        try:
            state = wait_for(lambda s: s['ready'] and not s['searching'] and len(s['entries']) == 2)
            assert state['height'] <= 580, state
            ipc('search', 'needle-beyond-preview')
            ipc('search', 'no-such-entry')
            wait_for(lambda s: not s['searching'] and not s['entries'])
            ipc('search', 'needle-beyond-preview')
            state = wait_for(lambda s: not s['searching'] and len(s['entries']) == 1)
            key = state['entries'][0]['key']
            ipc('action', 'copy', key)
            wait_for(lambda s: not s['opened'] and not s['busy'])
            assert (base / 'copied').read_bytes() == text
            ipc('open')
            wait_for(lambda s: not s['searching'] and len(s['entries']) == 2)
            ipc('action', 'pin', key)
            state = wait_for(lambda s: not s['searching'] and not s['busy'] and any(e['pinned'] for e in s['entries']))
            assert len(state['entries']) == 2, state
            ipc('pause', 'true')
            wait_for(lambda s: s['paused'] and not s['busy'])
            subprocess.run(['python3', str(base / 'scripts/clipboard/clipboard.py'), 'collect'], input=b'not retained', env=env, check=True)
            ipc('action', 'clear', '')
            state = wait_for(lambda s: not s['searching'] and not s['busy'] and len(s['entries']) == 1)
            assert state['entries'][0]['pinned']
            ipc('action', 'unpin', state['entries'][0]['key'])
            state = wait_for(lambda s: not s['searching'] and not s['busy'] and len(s['entries']) == 1 and not s['entries'][0]['pinned'])
            ipc('pause', 'false')
            wait_for(lambda s: not s['paused'] and not s['busy'])
            store(image)
            wait_for(lambda s: not s['searching'] and len(s['entries']) == 2)
            ipc('filter', 'image')
            state = wait_for(lambda s: not s['searching'] and len(s['entries']) == 1 and s['entries'][0]['kind'] == 'image')
            ipc('action', 'copy', state['entries'][0]['key'])
            wait_for(lambda s: not s['opened'])
            assert (base / 'copied').read_bytes() == image
            ipc('open')
            wait_for(lambda s: not s['searching'] and len(s['entries']) == 2)
            for kit in ('default', 'rounded', 'minimal', 'windowsxp', 'windows7'):
                ipc('kit', kit)
                state = wait_for(lambda s: s['kit'] == kit)
                assert state['height'] <= 580, state
            print('PASS: full-text search, exact copy, pin merge, pause, clear, unpin, image filter, all kits')
        finally:
            process.terminate()
            process.wait(timeout=5)
    output = (base / 'run.log').read_text()
    for error in ('ReferenceError', 'TypeError', 'Binding loop', 'Unable to assign', 'is not a type'):
        assert error not in output, output
