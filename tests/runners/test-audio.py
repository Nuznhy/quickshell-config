#!/usr/bin/env python3
"""Exercise audio switching and failed readback without removing confirmed state."""
from pathlib import Path
from design_test_support import prepare_service_dirs, write_service_registry, prepare_script_dirs
import os
import shlex
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='qs-audio-') as directory:
    base = Path(directory)
    prepare_service_dirs(base)
    prepare_script_dirs(base)
    for name in ['services', 'scripts', 'config', 'runtime']:
        (base / name).mkdir(exist_ok=True, mode=0o700)
    shutil.copyfile(ROOT / 'services/audio/Audio.qml', base / 'services/audio/Audio.qml')
    write_service_registry(base, 'singleton Audio 1.0 Audio.qml\n')
    (base / 'config/qmldir').write_text('singleton Settings 1.0 Settings.qml\n')
    (base / 'config/Settings.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property var volumeControlCommand: [] }\n')
    helper = base / 'scripts/mock.py'
    helper.write_text('import sys\nfrom pathlib import Path\n(Path(__file__).parent / sys.argv[1]).write_text(sys.argv[2])\n')
    for name, mode in [('audio-select-output', 'output'), ('audio-select-input', 'input')]:
        (base / 'scripts/audio' / (name + '.sh')).write_text('exec python3 ' + shlex.quote(str(helper)) + ' ' + mode + ' "$@"\n')
    shutil.copyfile(ROOT / 'scripts/audio/audio-status.sh', base / 'scripts/audio/audio-status.sh')
    bindir = base / 'bin'
    bindir.mkdir()
    pactl = bindir / 'pactl'
    pactl.write_text("""#!/usr/bin/env python3
from pathlib import Path
import json, sys, time
base = Path(__file__).resolve().parents[1] / 'scripts'
def read(name, default):
    return (base / name).read_text() if (base / name).exists() else default
def count():
    return int(read('count', '0'))
# Like real pactl, print one JSON document without a trailing newline.
if sys.argv[1:] == ['--format=json', 'info']:
    print(json.dumps({'default_sink_name': read('output', 'speaker1'), 'default_source_name': read('input', 'mic1')}), end='')
    sys.exit(0)
if sys.argv[1:] == ['--format=json', 'list']:
    snapshot = count() + 1
    (base / 'count').write_text(str(snapshot))
    if snapshot == 3:
        print('temporary read failure')
        sys.exit(1)
    level = read('volume', '45%')
    if snapshot == 4:
        time.sleep(.5)
    def device(name): return {'name': name, 'description': name, 'mute': False, 'volume': {'mono': {'value_percent': level}}}
    print(json.dumps({'sinks': [device('speaker1'), device('speaker2')], 'sources': [device('mic1'), device('mic2')], 'sink_inputs': []}), end='')
    sys.exit(0)
assert sys.argv[1:] == ['subscribe']
if not (base / 'disconnected').exists():
    while count() < 3:
        time.sleep(.03)
    time.sleep(.35)
    for _ in range(15):
        print("Event 'change' on sink-input #3", flush=True)
    while count() < 4:
        time.sleep(.02)
    time.sleep(.1)
    (base / 'volume').write_text('55%')
    print("Event 'change' on sink #1", flush=True)
    while count() < 5:
        time.sleep(.02)
    for _ in range(10):
        print("Event 'new' on client #2", flush=True)
        time.sleep(.12)
    (base / 'disconnected').touch()
else:
    (base / 'volume').write_text('65%')
    time.sleep(20)
""")
    pactl.chmod(0o755)
    (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.services.audio
ShellRoot {
    Timer { interval: 12000; running: true; onTriggered: fail("timeout step " + step + " output " + Audio.defaultOutput + " error " + Audio.errorMessage) }
    property int step: 0
    property var outputs: null
    property var microphones: null
    function fail(message) { console.error("AUDIO_FAILED", message); Qt.quit(); }
    Timer {
        interval: 100; running: true; repeat: true
        onTriggered: {
            if (Audio.switching || Audio.switchingMicrophone) return;
            if (step === 0 && Audio.defaultOutput === "speaker1") {
                outputs = Audio.outputs; microphones = Audio.microphones;
                Audio.selectOutput("speaker2"); step++; return;
            }
            if (step === 1 && Audio.defaultOutput === "speaker2") {
                Audio.selectMicrophone("mic2"); step++; return;
            }
            if (step === 2 && Audio.errorMessage) {
                if (Audio.outputs !== outputs || Audio.microphones !== microphones || Audio.volumeLevel !== 45 || Audio.defaultMicrophone !== "mic1") {
                    fail("failed readback cleared confirmed state"); return;
                }
                step++; return;
            }
            if (step === 3 && Audio.defaultMicrophone === "mic2") {
                if (Audio.errorMessage || Audio.outputs !== outputs || Audio.microphones !== microphones) { fail("recovery rebuilt device lists"); return; }
                if (Audio.volumeLevel === 55) step++;
            }
            if (step === 4 && Audio.volumeLevel === 65) {
                console.log("AUDIO_OK"); Qt.quit();
            }
        }
    }
}
''')
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software', XDG_RUNTIME_DIR=str(base / 'runtime'),
               PATH=str(bindir) + os.pathsep + os.environ['PATH'])
    result = subprocess.run(['quickshell', '--path', str(base)], env=env, capture_output=True, text=True, timeout=15)
    output = result.stdout + result.stderr
    assert 'AUDIO_OK' in output and 'AUDIO_FAILED' not in output, output
    assert (base / 'scripts/count').read_text() == '6', 'unexpected idle or duplicate snapshots'
    for error in ['ReferenceError', 'TypeError', 'Binding loop', 'Unable to assign']:
        assert error not in output, output
    print('PASS: audio switching, readback failure, coalesced events, mid-read updates, idle and reconnect')
