#!/usr/bin/env python3
"""Exercise confirmed OSD events using real services and mocked hardware commands."""
from pathlib import Path
from design_test_support import prepare_service_dirs, prepare_script_dirs
import json
import os
import shlex
import shutil
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[2]


def device(name, value):
    return dict(name=name, description=name, mute=False, volume={'mono': {'value_percent': f'{value}%'}})


with tempfile.TemporaryDirectory(prefix='qs-osd-') as directory:
    base = Path(directory)
    prepare_service_dirs(base)
    prepare_script_dirs(base)
    for folder in ('config', 'kits', 'components/ui', 'modules/osd', 'services/audio', 'services/brightness', 'services/osd'):
        shutil.copytree(ROOT / folder, base / folder, dirs_exist_ok=True)
    shutil.copyfile(ROOT / 'tests/osd/shell.qml', base / 'shell.qml')
    shutil.copyfile(ROOT / 'tests/osd/backend_mock.py', base / 'mock.py')
    (base / 'bin').mkdir()
    for path, mode in [('bin/pactl', 'pactl'), ('scripts/audio/audio-status.sh', 'audio')]:
        target = base / path
        target.write_text('#!/bin/sh\nexec python3 ' + shlex.quote(str(base / 'mock.py')) + ' ' + mode + ' "$@"\n')
        target.chmod(0o700)
    (base / 'scripts/brightness/brightness.py').write_text(
        'import runpy, sys\nsys.argv.insert(1, "brightness")\nrunpy.run_path(' + repr(str(base / 'mock.py')) + ', run_name="__main__")\n')
    env = dict(os.environ, QS_OSD_TEST_DIR=str(base), QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
               PATH=str(base / 'bin') + os.pathsep + os.environ['PATH'])
    for key in ('XDG_RUNTIME_DIR', 'XDG_STATE_HOME', 'XDG_CACHE_HOME'):
        location = base / key.lower()
        location.mkdir(mode=0o700)
        env[key] = str(location)
    env.pop('WAYLAND_DISPLAY', None)

    def save(name, state):
        target = base / (name + '.json')
        temporary = target.with_suffix('.test-tmp')
        temporary.write_text(json.dumps(state))
        temporary.replace(target)

    def load(name):
        return json.loads((base / (name + '.json')).read_text())

    audio = dict(default='speaker', defaultSource='mic', sinks=[device('speaker', 40), device('headphones', 20)], sources=[device('mic', 50)], inputs=[])
    brightness = dict(displays=[dict(id='ddc:1', name='External', connection='DP-1', supported=True, value=40),
                               dict(id='backlight:panel', name='Built-in', connection='panel', supported=True, value=50)])
    save('audio', audio)
    save('brightness', brightness)

    def ipc(method, *args):
        return subprocess.check_output(['quickshell', 'ipc', '-p', str(base), 'call', 'test', method, *map(str, args)],
                                       env=env, text=True, stderr=subprocess.STDOUT).strip()

    def snapshot():
        return json.loads(ipc('snapshot'))

    def wait_for(predicate, timeout=6):
        deadline = time.monotonic() + timeout
        last = None
        while time.monotonic() < deadline:
            try:
                last = snapshot()
                if predicate(last):
                    return last
            except (subprocess.CalledProcessError, json.JSONDecodeError):
                pass
            time.sleep(.06)
        raise AssertionError(f'Timed out: {last}\n{(base / "run.log").read_text()}')

    def changed(name, update):
        state = load(name)
        update(state)
        save(name, state)

    with (base / 'run.log').open('w') as log:
        process = subprocess.Popen(['quickshell', '-p', str(base), '--no-color'], env=env, stdout=log, stderr=log)
        try:
            wait_for(lambda s: s['output'] == 'speaker' and len(s['displays']) == 2 and not s['busy'])
            assert snapshot()['events'] == [], 'startup must be silent'
            changed('audio', lambda s: s['sinks'][0]['volume']['mono'].update(value_percent='55%'))
            wait_for(lambda s: len(s['events']) == 1 and s['events'][0]['value'] == 55)
            changed('audio', lambda s: s['sources'][0].update(mute=True))
            wait_for(lambda s: len(s['events']) == 2 and s['events'][-1]['kind'] == 'microphone' and s['events'][-1]['muted'])
            changed('audio', lambda s: s['sources'][0].update(mute=False))
            wait_for(lambda s: len(s['events']) == 3 and not s['events'][-1]['muted'])
            ipc('clear')
            ipc('volume', 75)
            wait_for(lambda s: s['volume'] == 75 and not s['busy'])
            ipc('mute')
            ipc('microphone')
            wait_for(lambda s: s['microphoneMuted'] and not s['busy'])
            time.sleep(.2)
            assert snapshot()['events'] == [], 'shell audio controls must be silent'
            changed('audio', lambda s: s.update(failWrite=True))
            ipc('volume', 80)
            wait_for(lambda s: s['audioError'] and s['volume'] == 75 and not s['busy'])
            assert snapshot()['events'] == [], 'failed write recovery must be silent'
            changed('audio', lambda s: s.update(failWrite=False, failRead=True))
            wait_for(lambda s: s['audioError'] == 'Audio server unavailable.')
            changed('audio', lambda s: (s.update(failRead=False), s['sinks'][0]['volume']['mono'].update(value_percent='90%')))
            wait_for(lambda s: s['volume'] == 90 and not s['audioError'])
            assert snapshot()['events'] == [], 'read recovery must establish a silent baseline'
            changed('audio', lambda s: s.update(default='headphones'))
            wait_for(lambda s: s['output'] == 'headphones')
            assert snapshot()['events'] == [], 'default device switch must be silent'
            print('PASS: audio external changes, microphone mute, local writes, failures and device switch')

            assert ipc('adjust', 5, 'DP-1') == 'true'
            wait_for(lambda s: s['events'] and s['events'][-1]['value'] == 45 and not s['busy'])
            ipc('adjust', '--', -5, 'DP-1')
            wait_for(lambda s: s['events'][-1]['value'] == 40 and not s['busy'])
            ipc('adjust', 5, 'DP-1')
            wait_for(lambda s: s['events'][-1]['value'] == 45 and not s['busy'])
            ipc('clear')
            assert ipc('adjust', 5, 'missing') == 'false'
            assert snapshot()['events'] == []
            ipc('adjust', 5, 'DP-1')
            ipc('adjust', 5, 'DP-1')
            wait_for(lambda s: s['events'] and s['events'][-1]['value'] == 55 and not s['busy'])
            ipc('clear')
            changed('brightness', lambda s: s.update(failWrite=True))
            ipc('adjust', 5, 'DP-1')
            wait_for(lambda s: s['brightnessError'] and not s['busy'] and any(d['id'] == 'ddc:1' and d['value'] == 55 for d in s['displays']))
            assert snapshot()['events'] == [], 'failed key adjustment must not show success'
            changed('brightness', lambda s: s.update(failWrite=False))
            print('PASS: focused-monitor key adjustments, repeated keys and failed writes')
            changed('brightness', lambda s: s['displays'][1].update(value=60))
            wait_for(lambda s: s['events'] and s['events'][-1]['kind'] == 'brightness' and s['events'][-1]['value'] == 60)
            ipc('clear')
            ipc('brightness', 'backlight:panel', 70)
            ipc('brightness', 'ddc:1', 65)
            wait_for(lambda s: not s['busy'] and sorted(d['value'] for d in s['displays']) == [65, 70])
            time.sleep(.2)
            assert snapshot()['events'] == [], ('shell brightness controls must be silent', snapshot())
            changed('brightness', lambda s: s.update(failWrite=True))
            ipc('brightness', 'ddc:1', 90)
            wait_for(lambda s: s['brightnessError'] and not s['busy'] and any(d['id'] == 'ddc:1' and d['value'] == 65 for d in s['displays']))
            assert snapshot()['events'] == [], 'failed brightness write must stay silent'
            changed('brightness', lambda s: s.update(failWrite=False))
            calls_before_idle = (base / 'brightness-calls.jsonl').read_text()
            changed('brightness', lambda s: s['displays'][0].update(value=80))
            time.sleep(3.3)
            assert (base / 'brightness-calls.jsonl').read_text() == calls_before_idle, 'closed panels must not poll DDC'
            assert snapshot()['events'] == [], 'unobserved monitor-button changes must wait for a refresh'
            ipc('refresh')
            wait_for(lambda s: s['events'] and s['events'][-1]['value'] == 80)
            calls = [json.loads(line) for line in (base / 'brightness-calls.jsonl').read_text().splitlines()]
            assert sum(c['action'] == 'discover' for c in calls) == 1, calls
            assert not any(c['action'] == 'background' for c in calls), calls
            ipc('clear')
            changed('brightness', lambda s: s['displays'][0].update(error='unavailable'))
            ipc('refresh')
            wait_for(lambda s: any(d['error'] for d in s['displays']))
            changed('brightness', lambda s: s['displays'][0].update(error='', value=85))
            ipc('refresh')
            wait_for(lambda s: any(d['value'] == 85 and not d['error'] for d in s['displays']))
            assert snapshot()['events'] == [], 'brightness recovery must be silent'

            # Hold a captured discovery/readback until the watcher publishes a
            # newer backlight value. Hardware keys must then use that value.
            for external_value, action in enumerate(('discover', 'refresh'), start=86):
                changed('brightness', lambda s: s['displays'][1].update(value=50))
                wait_for(lambda s: any(d['id'] == 'backlight:panel' and d['value'] == 50 for d in s['displays']))
                ipc('clear')
                changed('brightness', lambda s: (s.update(pauseRead=True), s['displays'][0].update(value=external_value)))
                ipc(action)
                gate = base / 'brightness-read-paused'
                wait_for(lambda s: gate.exists())
                changed('brightness', lambda s: s['displays'][1].update(value=60))
                wait_for(lambda s: any(d['id'] == 'backlight:panel' and d['value'] == 60 for d in s['displays']))
                changed('brightness', lambda s: s.update(pauseRead=False))
                gate.unlink()
                # The external value confirms the held response was applied.
                wait_for(lambda s: not s['busy'] and any(d['id'] == 'ddc:1' and d['value'] == external_value for d in s['displays']))
                assert next(d['value'] for d in snapshot()['displays'] if d['id'] == 'backlight:panel') == 60
                assert ipc('adjust', 5, 'eDP-1') == 'true'
                wait_for(lambda s: not s['busy'] and any(d['id'] == 'backlight:panel' and d['value'] == 65 for d in s['displays']))
                assert load('brightness')['displays'][1]['value'] == 65
            ipc('clear')
            changed('brightness', lambda s: s.update(pauseRead=True))
            ipc('discover')
            wait_for(lambda s: (base / 'brightness-read-paused').exists())
            changed('brightness', lambda s: s['displays'].pop(1))
            wait_for(lambda s: len(s['displays']) == 1)
            changed('brightness', lambda s: s.update(pauseRead=False))
            (base / 'brightness-read-paused').unlink()
            wait_for(lambda s: not s['busy'])
            assert len(snapshot()['displays']) == 1, 'stale discovery must not restore a removed backlight'
            assert snapshot()['events'] == [], 'device removal must be silent'
            print('PASS: backlight watcher, no idle DDC polling, local suppression, freshness and removal')

            ipc('present', 'volume', 125, 'false')
            wait_for(lambda s: s['active'] and s['value'] == 125)
            time.sleep(1)
            ipc('present', 'brightness', 60, 'false')
            time.sleep(.7)
            assert snapshot()['sliderValue'] == 60, snapshot()
            assert snapshot()['active'] and snapshot()['kind'] == 'brightness'
            wait_for(lambda s: not s['active'])
            for kit in ('default', 'rounded', 'minimal', 'windowsxp', 'windows7'):
                ipc('kit', kit)
                wait_for(lambda s: s['kit'] == kit)
                assert 0 < snapshot()['cardHeight'] < 200
                assert snapshot()['sliderPosition'] == .6, snapshot()
            for edge in ('top', 'left', 'right', 'bottom', ''):
                placement = json.loads(ipc('placement', 1920, 1080, edge))
                assert placement['width'] == 300
                assert placement['bottom'] == (102 if edge == 'bottom' else 32)
                assert placement['left'] >= (86 if edge == 'left' else 16)
            small = json.loads(ipc('placement', 240, 160, 'right'))
            assert small['width'] + small['left'] <= 240 - 86
            print('PASS: replacement, timeout restart, all kits and bar-aware constrained placement')
        finally:
            process.terminate()
            process.wait(timeout=5)
    output = (base / 'run.log').read_text()
    for error in ('ReferenceError', 'TypeError', 'Binding loop', 'Unable to assign', 'is not a type'):
        assert error not in output, output
