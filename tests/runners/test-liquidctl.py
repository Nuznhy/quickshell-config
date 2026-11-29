#!/usr/bin/env python3
"""Mocked cooler backend/UI and native shared-service checks; never writes hardware."""
from pathlib import Path
import json
import os
import shutil
import subprocess
import tempfile
from design_test_support import component_path, install_design, qml_import_path

ROOT = Path(__file__).resolve().parents[2]
subprocess.run(['python3', '-m', 'unittest', 'discover', '-s', str(ROOT / 'tests/liquidctl'), '-v'], check=True)
with tempfile.TemporaryDirectory(prefix='qs-liquidctl-') as directory:
    base = Path(directory)
    for folder in ['config', 'services/liquidctl', 'scripts/liquidctl', 'runtime']:
        (base / folder).mkdir(parents=True, mode=0o700)
    for name in ['LiquidctlCenter.qml', 'AppearanceSlider.qml', 'MonitoringGraph.qml', 'MonitoringBarCell.qml']:
        shutil.copyfile(component_path(ROOT, name), component_path(base, name))
    widget = component_path(ROOT, 'LiquidctlWidget.qml').read_text()
    component_path(base, 'LiquidctlWidget.qml').write_text(widget.replace('import Quickshell\n', '').replace('barWindow: root.QsWindow.window', 'barWindow: null'))
    component_path(base, 'DropdownWidget.qml').write_text('''import QtQuick
Item {
 property var barWindow
 property int popupWidth: 400
 property bool sizeToContent: true
 property bool showStem: false
 property bool dropdownOpen: false
 property Component popupContent
}
''')
    (base / 'config/qmldir').write_text('')
    (base / 'config/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool ready: true
 property string barPosition: "top"
 property bool verticalBar: barPosition === "left" || barPosition === "right"
 property int sideBarWidth: 64
 property int fontSize: 16
 property string fontFamily: "sans-serif"
 property string barFontFamily: fontFamily
}
''')
    (base / 'config/Settings.qml').write_text('''pragma Singleton
import QtQuick
QtObject { property int barHeight: 42; property int popupPadding: 12 }
''')
    (base / 'config/BarLayout.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool ready: true
 property bool coolerEnabled: false
 function isEnabled(id) { return id === "liquidctl" && coolerEnabled; }
}
''')
    production = (ROOT / 'services/liquidctl/Liquidctl.qml').read_text()
    presentation = production[production.index('    function reading('):production.index('    function start(')]
    (base / 'services/liquidctl/Liquidctl.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
 property bool installed: true
 property bool busy: false
 property bool changing: false
 property bool refreshing: false
 property string errorMessage: ""
 property string actionError: ""
 property string message: ""
 property string selectedId: "kraken"
 property var readings: []
 readonly property string sensorKeys: JSON.stringify(readings.map(entry => entry.key))
 property var temperatureHistory: []
 property var calls: []
 property int refreshes: 0
 property var devices: [{id:"kraken", name:"Kraken", channels:[{id:"pump",label:"Pump",minimum:20,maximum:100},{id:"fan",label:"Fan",minimum:0,maximum:100}]}, {id:"other", name:"Other device", channels:[]}]
 readonly property var channels: (devices.find(d => d.id === selectedId) || {}).channels || []
 readonly property bool canControl: installed && !changing && !errorMessage && readings.length > 0
 signal applied(string deviceId, string channel, int duty)
 function refresh() { refreshes++; }
 function selectDevice(id) { selectedId = id; }
 function setSpeed(id, channel, duty) { calls = calls.concat([{id:id, channel:channel, duty:duty}]); }
''' + presentation + '}\n')
    shutil.copyfile(ROOT / 'tests/liquidctl/tst_controls.qml', base / 'tst_controls.qml')
    install_design(base)
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', QT_QUICK_BACKEND='software',
               XDG_RUNTIME_DIR=str(base / 'runtime'), XDG_STATE_HOME=str(base / 'state'),
               XDG_CACHE_HOME=str(base / 'cache'))
    subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'),
                    '-import', str(qml_import_path(base)), '-input', str(base)], env=env, check=True)

    # Actual singleton, helper protocol and native popup, backed by a fake helper.
    (base / 'services/liquidctl/Liquidctl.qml').write_text(production)
    for name in ['DropdownWidget.qml', 'PopupReveal.qml', 'PopupPlacement.js', 'BarHoverIndicator.qml']:
        shutil.copyfile(component_path(ROOT, name), component_path(base, name))
    component_path(base, 'LiquidctlWidget.qml').write_text(widget)
    (base / 'scripts/liquidctl/cooler.py').write_text('''import json,sys,time
from pathlib import Path
base = Path(__file__).parent
args = sys.argv[1:]
with (base / 'commands.jsonl').open('a') as stream:
 stream.write(json.dumps(args) + '\\n')
time.sleep(.05)
r = dict(installed=True,error='')
if args[0] in ('snapshot', 'status'):
 id = args[1] or 'kraken'
 r.update(devices=[dict(id='kraken',name='Kraken',channels=[dict(id='pump',label='Pump',minimum=20,maximum=100)])],selectedId=id,readings=[dict(key='Liquid temperature',value=36.5,unit='°C'),dict(key='Pump duty',value=73,unit='%')])
 if id == 'missing':
  r.update(error='Device disconnected',readings=[])
elif args[0] == 'set':
 r['success'] = args[-1] != '66'
 if not r['success']: r['error'] = 'Mock write failed'
print(json.dumps(r))
''')
    qml_import_path(base)
    (base / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.config
import qs.services.liquidctl
import qs.modules.bar.widgets
ShellRoot {
 id: fixture
 property int step: 0
 property int ticks: 0
 property int successes: 0
 property int samples: 0
 property int stoppedAt: 0
 property int deviceChanges: 0
 Connections {
  target: Liquidctl
  function onDevicesChanged() { fixture.deviceChanges++; }
  function onReadingsChanged() {
   if (Liquidctl.selectedId === "missing" && Liquidctl.readings.length) fixture.fail("old device response was accepted");
   if (Liquidctl.readings.length) fixture.samples++;
  }
  function onBusyChanged() {
   if (fixture.step === 7 && Liquidctl.busy) fixture.fail("polling while disabled");
  }
  function onApplied(deviceId, channel, duty) {
   if (deviceId !== "kraken" || channel !== "pump" || duty !== 65) fixture.fail("action signal");
   fixture.successes++;
  }
 }
 function fail(reason) { console.error("LIQUIDCTL_FAILED: " + reason); Qt.quit(); }
 FloatingWindow {
  id: window
  signal closeAllPopups
  visible: true
  implicitWidth: 700; implicitHeight: 160
  LiquidctlWidget { id: first; x:20; y:20; focusGrabEnabled:false }
  LiquidctlWidget { id: second; x:300; y:20; focusGrabEnabled:false }
 }
 Timer {
  interval: 100; running: true; repeat: true
  onTriggered: {
   fixture.ticks++;
   if (fixture.ticks > 150) { fixture.fail("timeout step " + fixture.step + " " + Liquidctl.errorMessage); return; }
   if (!Liquidctl.ready || Liquidctl.busy) return;
   if (fixture.step === 0) {
    if (!Liquidctl.installed || Liquidctl.readings.length) { fixture.fail("probe reads hardware"); return; }
    BarLayout.coolerEnabled = true;
    fixture.step++;
   } else if (fixture.step === 1 && fixture.samples >= 2) {
    if (Liquidctl.setSpeed("wrong-device", "pump", 65) || Liquidctl.setSpeed("kraken", "pump", 0)) { fixture.fail("invalid write accepted"); return; }
    if (fixture.deviceChanges !== 1 || Liquidctl.temperatureHistory.length < 2) { fixture.fail("device model churn or missing history"); return; }
    first.dropdownOpen = true;
    second.dropdownOpen = true;
    fixture.step++;
   } else if (fixture.step === 2) {
    if (!first.dropdownOpen || first.width < 50 || second.width !== first.width) { fixture.fail("shared widgets"); return; }
    Theme.barPosition = "left";
    Liquidctl.poll();
    if (!Liquidctl.busy || Liquidctl.refreshing || !Liquidctl.canControl) { fixture.fail("background read disrupts controls"); return; }
    if (!Liquidctl.setSpeed("kraken", "pump", 65)) { fixture.fail("valid write rejected"); return; }
    if (Liquidctl.setSpeed("kraken", "pump", 70)) { fixture.fail("overlapping write"); return; }
    fixture.step++;
   } else if (fixture.step === 3 && fixture.successes === 1) {
    if (first.width > 64 || first.height < 30 || Liquidctl.actionError) { fixture.fail("vertical or action error"); return; }
    Liquidctl.setSpeed("kraken", "pump", 66);
    fixture.step++;
   } else if (fixture.step === 4 && Liquidctl.actionError) {
    if (fixture.successes !== 1) { fixture.fail("failed write reported success"); return; }
    Liquidctl.poll();
    Liquidctl.selectDevice("missing");
    fixture.step++;
   } else if (fixture.step === 5 && Liquidctl.errorMessage) {
    if (Liquidctl.readings.length || Liquidctl.canControl || Liquidctl.selectedId !== "missing") { fixture.fail("stale disconnect data"); return; }
    Liquidctl.selectDevice("kraken");
    Theme.barPosition = "bottom";
    fixture.step++;
   } else if (fixture.step === 6 && Liquidctl.readings.length) {
    if (Liquidctl.errorMessage || first.width < 50) { fixture.fail("recovery"); return; }
    const now = Date.now();
    for (let i = 0; i < 400; i++) Liquidctl.recordTemperature(now - 800000 + i * 2000);
    if (Liquidctl.temperatureHistory.length > 301 || Liquidctl.temperatureHistory[0].time < now - 602000) { fixture.fail("unbounded history"); return; }
    Liquidctl.invalidate("Test gap");
    if (Liquidctl.temperatureHistory[Liquidctl.temperatureHistory.length - 1].value !== null) { fixture.fail("missing history gap"); return; }
    first.dropdownOpen = false; second.dropdownOpen = false;
    BarLayout.coolerEnabled = false;
    fixture.stoppedAt = fixture.ticks;
    fixture.step++;
   } else if (fixture.step === 7 && fixture.ticks - fixture.stoppedAt >= 55) {
    console.log("LIQUIDCTL_OK"); Qt.quit();
   }
  }
 }
}
''')
    result = subprocess.run(['quickshell', '--path', str(base)], env=env, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, timeout=20)
    assert 'LIQUIDCTL_OK' in result.stdout and 'LIQUIDCTL_FAILED' not in result.stdout, result.stdout
    for error in ['ReferenceError', 'TypeError', 'Binding loop', 'Failed to load configuration', 'Unable to assign', 'Cannot assign']:
        assert error not in result.stdout, result.stdout
    commands = [json.loads(line) for line in (base / 'scripts/liquidctl/commands.jsonl').read_text().splitlines()]
    assert any(command[0] == 'status' for command in commands), commands
    assert [command for command in commands if command[0] == 'set'] == [['set', 'kraken', 'pump', '65'], ['set', 'kraken', 'pump', '66']], commands
    print('PASS: liquidctl native shared service, serialization, failures, recovery and popup orientations')
