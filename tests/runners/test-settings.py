#!/usr/bin/env python3
"""Test the layout model, drag/drop UI, and section geometry in isolation."""
from pathlib import Path
from design_test_support import (prepare_script_dirs, qml_import_path, prepare_component_dirs, install_design,
                                 component_path, prepare_service_dirs, service_path, write_service_registry)
import os
import shutil
import subprocess
import tempfile
import json
import time
from diagnostics_test_support import install_diagnostic_mocks

root = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='qs-settings-test-') as directory:
    target = Path(directory)
    prepare_script_dirs(target)
    prepare_component_dirs(target)
    for subdir in ['config', 'components', 'modules/settings', 'modules/bar/widgets', 'runtime']:
        (target / subdir).mkdir(parents=True, exist_ok=True, mode=0o700)
    for name in ['ControlSwitch.qml', 'NotificationButton.qml', 'WallpaperSelector.qml',
                 'WallpaperPage.qml', 'WallpaperPreview.qml', 'WallhavenBrowser.qml', 'SettingsIcon.qml', 'SettingsIconEditor.qml', 'BarFontPicker.qml', 'FontPicker.qml', 'SystemFontSettings.qml', 'AppearanceSlider.qml', 'WorkspaceSettingsPanel.qml']:
        shutil.copyfile(component_path(root, name), component_path(target, name))
    # Offline Wallhaven service: records requests; tests emit downloads directly.
    prepare_service_dirs(target)
    font_service_mock = '''pragma Singleton
import QtQuick
QtObject {
    property bool busy: false
    property bool pending: false
    property string errorMessage: ""
    function schedule() {}
}
'''
    service_path(target, 'SystemFonts.qml').write_text(font_service_mock)
    write_service_registry(target, 'singleton SystemFonts 1.0 SystemFonts.qml')
    service_path(target, 'Liquidctl.qml').write_text('pragma Singleton\nimport QtQuick\nQtObject { property bool installed: false; function probe() {} }\n')
    write_service_registry(target, 'singleton Liquidctl 1.0 Liquidctl.qml')
    service_path(target, 'Wallhaven.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    id: root
    property bool ready: true
    readonly property var sortings: ["toplist", "date_added", "relevance", "random", "views", "favorites"]
    readonly property var topRanges: ["1d", "3d", "1w", "1M", "3M", "6M", "1y"]
    property string apiKey: ""
    property string username: ""
    property string query: ""
    property string categories: "111"
    property string purity: "100"
    property string sorting: "toplist"
    property string topRange: "1M"
    property bool matchResolution: false
    property int collection: 0
    readonly property bool hasKey: apiKey.length > 0
    property var items: []
    property int page: 1
    property int lastPage: 1
    property int total: 0
    property bool searched: false
    property string errorMessage: ""
    property var collections: []
    property string collectionsError: ""
    property string downloadingId: ""
    property string downloadError: ""
    property bool loading: false
    property bool downloading: false
    property var searches: []
    property var lastDownload: null
    signal downloaded(string id, string fileUrl, var context)
    function setOption(name, value) { root[name] = value; return true; }
    function setAccount(key, name) { apiKey = key; username = name; }
    function search(pageNumber, atleast) { searches = searches.concat([{page: pageNumber, atleast: atleast}]); searched = true; }
    function download(item, context) { lastDownload = {item: item, context: context}; }
}
''')
    write_service_registry(target, 'singleton Wallhaven 1.0 Wallhaven.qml')
    for path in ['config/BarLayoutData.js', 'modules/settings/BarLayoutEditor.qml', 'modules/bar/BarSection.qml']:
        shutil.copyfile(root / path, target / path)
    (target / 'config/qmldir').write_text('singleton Theme 1.0 Theme.qml\nsingleton BarLayout 1.0 BarLayout.qml\nsingleton Settings 1.0 Settings.qml\n')
    with (target / 'config/qmldir').open('a') as stream:
        stream.write('singleton WorkspaceAppearance 1.0 WorkspaceAppearance.qml\n')
    shutil.copyfile(root / 'config/WorkspaceAppearanceData.js', target / 'config/WorkspaceAppearanceData.js')
    appearance = (root / 'config/WorkspaceAppearance.qml').read_text().split('    Timer {')[0]
    appearance = appearance.replace('import Quickshell\n', '').replace('import Quickshell.Io\n', '').replace('Singleton {', 'QtObject {').replace('property bool ready: false', 'property bool ready: true').replace('saveTimer.restart();', '')
    (target / 'config/WorkspaceAppearance.qml').write_text(appearance + '}\n')
    theme_source = (root / 'config/Theme.qml').read_text()
    wallpaper_functions = theme_source[theme_source.index('    function wallpaperMode('):theme_source.index('    function setWallpaperFolder(')]
    (target / 'config/Theme.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    id: root
    property bool ready: true
    property string wallpaperFolder: ""
    function setWallpaperFolder(value) { wallpaperFolder = value; }
    readonly property string defaultSettingsIcon: "󰒓"
    property string settingsIcon: defaultSettingsIcon
    property string settingsIconSource: ""
    property string systemFontFamily: ""
    property int systemFontSize: 11
    property string monospaceFontFamily: ""
    property int monospaceFontSize: 11
    SYSTEM_FONT_FUNCTION
    function save() {}
    property int fontSize: 20
    readonly property string defaultBarFontFamily: "JetBrainsMono Nerd Font"
    property string barFontFamily: defaultBarFontFamily
    function setBarFontFamily(value) { barFontFamily = value; }
    function setSettingsIcon(glyph, source) {
        settingsIcon = glyph.trim() || defaultSettingsIcon;
        settingsIconSource = source;
    }
    property var connectedScreens: [{name: "DP-1"}, {name: "HDMI-A-1"}]
    property var wallpapers: ({})
    property string mode: "dark"
    property bool separateWallpapers: false
    property var lightWallpapers: ({})
    property var darkWallpapers: ({})
    property Timer saveTimer: Timer { id: appearanceSaveTimer; interval: 250 }
    WALLPAPER_FUNCTIONS
    property bool verticalBar: false
    readonly property color bg: "#191724"
    readonly property color surface: "#1f1d2e"
    readonly property color overlay: "#26233a"
    readonly property color highlightMed: "#403d52"
    readonly property color highlightHigh: "#524f67"
    readonly property color iris: "#c4a7e7"
    readonly property color text: "#e0def4"
    readonly property color subtle: "#908caa"
    readonly property color love: "#eb6f92"
    readonly property string fontFamily: "sans-serif"
}
'''.replace('    WALLPAPER_FUNCTIONS', wallpaper_functions).replace('    SYSTEM_FONT_FUNCTION', theme_source[theme_source.index('    function setSystemFont('):theme_source.index('    function setBarPosition(')]))
    (target / 'config/Settings.qml').write_text('''pragma Singleton
import QtQuick
QtObject { readonly property int barHeight: 42; readonly property int widgetSpacing: 12 }
''')
    (target / 'config/BarLayout.qml').write_text('''pragma Singleton
import QtQuick
import qs.config as ConfigScripts
QtObject {
    property var state: ConfigScripts.BarLayoutData.defaults()
    property bool ready: true
    property var undoStack: []
    readonly property bool canUndo: undoStack.length > 0
    function commit(next) { undoStack = undoStack.concat([state]); state = next; }
    function undo() { if (!canUndo) return; state = undoStack[undoStack.length - 1]; undoStack = undoStack.slice(0, -1); }
    property bool showMedia: true
    property bool showWorkspaces: true
    function ids(section) { return state.sections[section]; }
    function entry(id) { return ConfigScripts.BarLayoutData.widget(id); }
    function isEnabled(id) { return !state.disabled.includes(id); }
    function reset() { commit(ConfigScripts.BarLayoutData.defaults()); }
    function setEnabled(id, enabled) { commit(ConfigScripts.BarLayoutData.setEnabled(state, id, enabled)); }
    function move(id, section, index) { commit(ConfigScripts.BarLayoutData.move(state, id, section, index)); }
}
''')
    # DropdownWidget's popup contract without its native window.
    popup = ('; property var bar: null; property bool dropdownOpen: false; '
             'function togglePopup() { const open = !dropdownOpen; bar.closeAllPopups(); dropdownOpen = open; } '
             'Connections { target: root.bar; function onCloseAllPopups() { root.dropdownOpen = false; } }')
    for name, conditional in [('WorkspaceBar', 'implicitWidth: BarLayout.showWorkspaces ? 30 : 0'),
                              ('Tray', 'implicitWidth: 30; objectName: "tray"' + popup),
                              ('MediaWidget', 'implicitWidth: 30; visible: BarLayout.showMedia; objectName: "media"' + popup)]:
        (target / f'modules/bar/widgets/{name}.qml').write_text('import QtQuick\nimport qs.config\nItem { id: root; implicitHeight: 42; ' + conditional + ' }\n')
    for path in (root / 'tests/settings').glob('tst_*.qml'):
        shutil.copyfile(path, target / path.name)
    (target / 'test wallpaper.svg').write_text('''<svg xmlns="http://www.w3.org/2000/svg" width="800" height="450">
<defs><linearGradient id="sky" x2="0" y2="1"><stop stop-color="#403d70"/><stop offset="1" stop-color="#ebbcba"/></linearGradient></defs>
<path fill="url(#sky)" d="M0 0h800v450H0z"/><circle cx="590" cy="125" r="50" fill="#f6c177"/>
<path fill="#31748f" d="M0 380L240 140 430 365 580 235 800 400V450H0z"/>
<path fill="#1f1d2e" d="M0 450L180 300 330 420 510 305 800 450z"/></svg>''')
    (target / 'not an image.jpg').write_text('This is not an image.')
    (target / 'gallery/subfolder').mkdir(parents=True)
    (target / 'empty-gallery').mkdir()
    for name in ['first image.svg', 'SECOND.SVG', 'subfolder/nested.svg']:
        shutil.copyfile(target / 'test wallpaper.svg', target / 'gallery' / name)
    (target / 'gallery/readme.txt').write_text('Not a wallpaper')
    install_design(target)
    env = dict(os.environ, QT_QPA_PLATFORM='offscreen', XDG_RUNTIME_DIR=str(target / 'runtime'))
    subprocess.run([os.environ.get('QMLTESTRUNNER', '/usr/lib/qt6/bin/qmltestrunner'), '-import', str(qml_import_path(target)), '-input', str(target)], env=env, check=True)

    # Exercise the real FileView singleton across process restarts, never the
    # desktop shell's state. A failed write is produced with a directory at the
    # intended file path, which is reliable even when tests run as root.
    shutil.copyfile(root / 'config/BarLayout.qml', target / 'config/BarLayout.qml')
    (target / 'shell.qml').write_text('''import QtQuick
import Quickshell
import qs.config
ShellRoot {
    property int elapsed: 0
    property bool started: false
    function fail(message) { console.error("SETTINGS_TEST_FAILED: " + message); Qt.quit(); }
    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            elapsed += 50;
            if (elapsed > 5000) { fail("timeout"); return; }
            if (!BarLayout.ready) return;
            const phase = Quickshell.env("QS_TEST_PHASE");
            if (!started) {
                started = true;
                if (phase === "write") {
                    BarLayout.move("clock", "start", 1);
                    BarLayout.setEnabled("settings", false);
                } else if (phase === "read") {
                    if (BarLayout.ids("start")[1] !== "clock" || BarLayout.isEnabled("settings")) {
                        fail("saved state was not restored"); return;
                    }
                } else if (phase === "corrupt") {
                    if (!BarLayout.errorMessage || BarLayout.ids("center")[0] !== "clock") {
                        fail("corrupt state did not fall back"); return;
                    }
                    BarLayout.reset();
                } else if (phase === "failure") {
                    BarLayout.setEnabled("tray", false);
                }
            }
            if (elapsed < 900) return;
            if (phase === "failure") {
                if (BarLayout.isEnabled("tray") || !BarLayout.errorMessage.includes("could not save")) {
                    fail("write failure was not surfaced"); return;
                }
            } else if (BarLayout.errorMessage) { fail(BarLayout.errorMessage); return; }
            console.log("SETTINGS_TEST_OK: " + phase);
            Qt.quit();
        }
    }
}
''')
    env.update(XDG_STATE_HOME=str(target / 'state'), XDG_CACHE_HOME=str(target / 'cache'),
               QT_QUICK_BACKEND='software')

    def run_phase(phase):
        result = subprocess.run(['quickshell', '--path', str(target)],
                                env=dict(env, QS_TEST_PHASE=phase),
                                text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                timeout=15, check=True)
        if f'SETTINGS_TEST_OK: {phase}' not in result.stdout or 'SETTINGS_TEST_FAILED' in result.stdout:
            raise AssertionError(result.stdout)
        print(f'PASS: real layout persistence / {phase}', flush=True)

    run_phase('write')
    run_phase('read')
    state_file, = (target / 'state').rglob('bar-layout.json')
    state_file.write_text('{invalid json')
    run_phase('corrupt')
    state_file.unlink()
    state_file.mkdir()
    run_phase('failure')

    # Real settings-window lifecycle and recovery IPC with every widget hidden.
    state_file.rmdir()
    for subdir in ['components', 'config', 'services', 'modules', 'scripts', 'kits']:
        shutil.copytree(root / subdir, target / subdir, dirs_exist_ok=True)
    # Persistence/UI tests must not apply fonts to the host desktop. The real
    # worker is exercised separately with isolated HOME and GSettings storage.
    service_path(target, 'SystemFonts.qml').write_text(font_service_mock)
    install_diagnostic_mocks(target, preserve=('Diagnostics', 'SystemFonts', 'SystemStats', 'AppTheming', 'CalendarFeed', 'WallpaperTheme'))
    (target / 'shell.qml').write_text('''import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import qs.config
import qs.services.bar
import qs.services.monitoring
import qs.services.settings
import qs.modules.settings
ShellRoot {
    SettingsWindow { id: window }
    function findControl(item, name) {
        if (item.objectName === name) return item;
        for (const child of item.children || []) {
            const found = findControl(child, name);
            if (found) return found;
        }
        return null;
    }
    IpcHandler {
        target: "test"
        function searchSettings(query: string): string {
            findControl(window.contentItem, "settings-search").text = query;
            return JSON.stringify(window.searchResults);
        }
        function openSearch(): string {
            window.openResult(0);
            return JSON.stringify({page: window.selectedPage, section: window.highlightKey, widget: window.widgetSettings});
        }
        function showPage(page: int, compact: bool): void {
            window.selectedPage = page;
            window.widgetSettings = "";
            window.barTab = 0;
            window.contentItem.Window.window.width = compact ? 640 : 1040;
            window.contentItem.Window.window.height = compact ? 600 : 800;
        }
        function stylePage(): void { window.barTab = 1; }
        function capture(name: string): void {
            findControl(window.contentItem, "settings-content").grabToImage(result => result.saveToFile(Quickshell.env("QS_SETTINGS_PREVIEW_DIR") + "/" + name + ".png"));
        }
        function resave(): void { Theme.save(); BarLayout.save(); }
        function changeSize(): void { Theme.setFontSize(Theme.fontSize === 20 ? 21 : 20); }
        function checkUndo(): bool {
            const before = JSON.stringify(BarLayout.state);
            BarLayout.move("clock", "start", 0);
            BarLayout.undo();
            let valid = JSON.stringify(BarLayout.state) === before;
            const font = Theme.barFontFamily;
            Theme.resetSection("typography");
            valid = valid && Theme.barFontFamily === Theme.defaultBarFontFamily;
            Theme.undoReset();
            return valid && Theme.barFontFamily === font;
        }
        function hideAll(): void {
            for (const entry of BarLayout.registry) BarLayout.setEnabled(entry.id, false);
        }
        function status(): string {
            return JSON.stringify({visible: window.visible, opened: ShellSettings.opened, compact: window.compact,
                ready: Theme.ready && BarLayout.ready && WorkspaceAppearance.ready, workspace: WorkspaceAppearance.state, disabled: BarLayout.state.disabled.length,
                systemFont: [Theme.systemFontFamily, Theme.systemFontSize], monospaceFont: [Theme.monospaceFontFamily, Theme.monospaceFontSize],
                font: Theme.barFontFamily, folder: Theme.wallpaperFolder, icon: Theme.settingsIcon, iconSource: Theme.settingsIconSource,
                separateWallpapers: Theme.separateWallpapers, wallpapers: Theme.wallpapers,
                lightWallpapers: Theme.lightWallpapers, darkWallpapers: Theme.darkWallpapers,
                reducedMotion: Theme.reducedMotion, lockScreen: Theme.lockScreen, widgetStyle: Theme.widgetStyle,
                saving: Theme.saving || BarLayout.saving, saved: Theme.saved || BarLayout.saved,
                error: Theme.errorMessage});
        }
        function resetWidgetStyle(): void { Theme.resetWidgetStyle(); }
        function calendarSettings(): bool {
            window.widgetSettings = "clock";
            return BarLayout.entry("clock").settings && window.widgetSettings === "clock";
        }
        function workspaceSettings(): bool {
            window.widgetSettings = "workspaces";
            return window.widgetSettings === "workspaces";
        }
        function preferences(): void {
            WorkspaceAppearance.setOption("showIcons", false);
            WorkspaceAppearance.setOption("iconStyle", "nerd");
            WorkspaceAppearance.setOption("separator", "::");
            WorkspaceAppearance.setOption("capsule", true);
            Theme.setWidgetStyle("lines", "off");
            Theme.setWidgetStyle("background", "instant");
            Theme.setReducedMotion(true);
            Theme.setReducedMotion("invalid");
            Theme.setWidgetStyle("duration", 420);
            Theme.setWidgetStyle("strength", 23);
            Theme.setWidgetStyle("exitDuration", 160);
            Theme.setWidgetStyle("lineAnimation", "grow");
            Theme.setWidgetStyle("linePlacement", "inner");
            Theme.setWidgetStyle("lineThickness", 3);
            Theme.setWidgetStyle("hoverColor", "#123abc");
            Theme.setWidgetStyle("activeStyle", "both");
            Theme.setSystemFont("system", "Noto Sans", 13);
            Theme.setSystemFont("monospace", "DejaVu Sans Mono", 14);
            Theme.setSystemFont("system", "invalid,font", 11);
            Theme.setBarFontFamily("DejaVu Sans");
            Theme.setBarFontFamily("");
            Theme.setBarFontFamily(null);
            Theme.setWallpaperFolder(Qt.resolvedUrl("gallery").toString());
            Theme.setSettingsIcon("★", Qt.resolvedUrl("test wallpaper.svg").toString());
            Theme.setWallpaper("TEST-1", Qt.resolvedUrl("test wallpaper.svg").toString(), "shared");
            Theme.setWallpaper("TEST-1", Qt.resolvedUrl("gallery/first image.svg").toString(), "light");
            Theme.setWallpaper("TEST-1", "", "dark");
            Theme.setSeparateWallpapers(true);
            Theme.setLockBackground("image", Qt.resolvedUrl("test wallpaper.svg").toString());
            Theme.setLockBackground("color", "#123abc");
            Theme.setLockBackground("mode", "color");
            Theme.setLockBackground("color", "not a color");
            Theme.save();
        }
        function checkWallpaperModes(): bool {
            const previousStyle = Theme.wallpaperTransitionStyle;
            Theme.selectMode("light");
            let valid = Theme.wallpaperFor("TEST-1") === Theme.lightWallpapers["TEST-1"];
            valid = valid && Theme.wallpaperTransitionStyle !== previousStyle
                && Theme.wallpaperTransitionStyle >= 0 && Theme.wallpaperTransitionStyle < 6;
            Theme.selectMode("dark");
            valid = valid && Theme.wallpaperFor("TEST-1") === "";
            Theme.setSeparateWallpapers(false);
            valid = valid && Theme.wallpaperFor("TEST-1") === Theme.wallpapers["TEST-1"];
            Theme.selectMode("light");
            valid = valid && Theme.wallpaperFor("TEST-1") === Theme.wallpapers["TEST-1"];
            Theme.setSeparateWallpapers(true);
            valid = valid && Theme.wallpaperFor("TEST-1") === Theme.lightWallpapers["TEST-1"];
            Theme.selectMode("dark");
            Theme.save();
            return valid;
        }
        function monitoring(): bool {
            window.widgetSettings = "monitoring";
            return window.widgetSettings === "monitoring";
        }
        function monitoringPanels(): int { return SystemStats.panels; }
        function barRouting(): string {
            const calls = [];
            const bar = (name, ids) => ({screen: {name: name}, togglePopup: id => { calls.push(name + ":" + id); return ids.includes(id); }});
            BarPopups.bars = [bar("A", ["clipboard"]), bar("B", ["clipboard", "power"])];
            const results = [BarPopups.toggle("clipboard", "B"), BarPopups.toggle("power", "A"), BarPopups.toggle("missing", "A")];
            return JSON.stringify({results: results, calls: calls});
        }
    }
}
''')
    with (target / 'window.log').open('w+') as log:
        process = subprocess.Popen(['quickshell', '--path', str(target)], env=env,
                                   stdout=log, stderr=subprocess.STDOUT)
        try:
            def ipc(target_name, action, *args):
                result = subprocess.run(['quickshell', 'ipc', '--path', str(target), 'call', target_name, action, *map(str, args)],
                                        env=env, capture_output=True, text=True, timeout=5)
                if result.returncode:
                    raise RuntimeError(result.stdout + result.stderr)
                return result.stdout.strip()

            deadline = time.monotonic() + 8
            while True:
                try:
                    status = json.loads(ipc('test', 'status'))
                    if status['ready']:
                        break
                except (RuntimeError, json.JSONDecodeError):
                    pass
                if time.monotonic() >= deadline:
                    log.seek(0)
                    raise AssertionError(log.read())
                time.sleep(0.05)
            default_widget_style = dict(status['widgetStyle'])
            assert not status['visible']
            assert status['font'] == 'JetBrainsMono Nerd Font'
            assert status['folder'] == '' and status['iconSource'] == '' and status['icon'] == '󰒓'
            assert not status['separateWallpapers']
            assert not status['reducedMotion']
            assert status['lockScreen'] == {'background': 'theme', 'color': '#191724', 'image': '',
                                            'asciiEnabled': False, 'asciiText': ''}
            routing = json.loads(ipc('test', 'barRouting'))
            assert routing == dict(results=[True, True, False],
                                   calls=['B:clipboard', 'A:power', 'B:power', 'A:missing', 'B:missing']), routing
            assert ipc('bar', 'toggle', 'clipboard') == 'true' and ipc('bar', 'toggle', 'missing') == 'false'
            print('PASS: bar popup IPC asks the focused monitor first, then the other bars', flush=True)
            ipc('settings', 'open')
            assert json.loads(ipc('test', 'status'))['visible']
            ipc('settings', 'open')  # Reuses the same window.
            assert ipc('test', 'calendarSettings') == 'true'
            assert ipc('test', 'workspaceSettings') == 'true'
            assert ipc('test', 'monitoringPanels') == '0'
            assert ipc('test', 'monitoring') == 'true'
            assert ipc('test', 'monitoringPanels') == '1'
            assert json.loads(ipc('test', 'searchSettings', 'opacity'))[0]['section'] == 'geometry'
            assert json.loads(ipc('test', 'openSearch')) == dict(page=1, section='geometry', widget='')
            assert json.loads(ipc('test', 'searchSettings', 'font'))[0]['section'] == 'typography'
            assert json.loads(ipc('test', 'openSearch')) == dict(page=0, section='typography', widget='')
            assert json.loads(ipc('test', 'searchSettings', 'reduce motion'))[0]['section'] == 'motion'
            assert json.loads(ipc('test', 'searchSettings', 'diagnostics'))[0]['page'] == 5
            assert json.loads(ipc('test', 'searchSettings', 'quiet hours'))[0]['page'] == 6
            assert json.loads(ipc('test', 'searchSettings', 'no-such-setting')) == []
            ipc('test', 'searchSettings', '')
            for page in range(7):
                ipc('test', 'showPage', page, 'false')
                time.sleep(.15)
                if os.environ.get('QS_SETTINGS_PREVIEW_DIR'):
                    ipc('test', 'capture', f'page-{page}')
                    time.sleep(.15)
            ipc('test', 'showPage', 1, 'true')
            time.sleep(.15)
            assert json.loads(ipc('test', 'status'))['compact']
            if os.environ.get('QS_SETTINGS_PREVIEW_DIR'):
                ipc('test', 'capture', 'compact-layout')
                time.sleep(.15)
            ipc('test', 'stylePage')
            time.sleep(.15)
            if os.environ.get('QS_SETTINGS_PREVIEW_DIR'):
                ipc('test', 'capture', 'compact-style')
                time.sleep(.15)
            print('PASS: settings search destinations and responsive pages', flush=True)
            ipc('test', 'hideAll')
            assert json.loads(ipc('test', 'status'))['disabled'] == 22
            ipc('settings', 'close')
            assert not json.loads(ipc('test', 'status'))['visible']
            assert ipc('test', 'monitoringPanels') == '0'
            ipc('settings', 'open')
            assert json.loads(ipc('test', 'status'))['visible']
            ipc('settings', 'toggle')
            assert not json.loads(ipc('test', 'status'))['opened']
            ipc('test', 'preferences')
            time.sleep(.4)
            preferences = json.loads(ipc('test', 'status'))
            assert not preferences['error'] and not preferences['saving'] and preferences['saved'], preferences
            assert ipc('test', 'checkUndo') == 'true'
            time.sleep(.4)
            ipc('test', 'resave')
            time.sleep(.4)
            assert not json.loads(ipc('test', 'status'))['saving']
            theme_file, = (target / 'state').rglob('theme.json')
            theme_file.unlink()
            theme_file.mkdir()
            ipc('test', 'changeSize')
            time.sleep(.4)
            failed = json.loads(ipc('test', 'status'))
            assert 'could not save' in failed['error'] and not failed['saving'], failed
            theme_file.rmdir()
            ipc('test', 'resave')
            time.sleep(.4)
            recovered = json.loads(ipc('test', 'status'))
            assert not recovered['error'] and not recovered['saving'], recovered
            assert theme_file.is_file()
            print('PASS: repeated saves and retry after a write failure', flush=True)
            assert preferences['workspace'] == dict(version=1, showIcons=False, iconStyle='nerd', separator='::', capsule=True)
            assert preferences['widgetStyle'] == dict(default_widget_style, lines='off', background='instant', duration=420, strength=23, exitDuration=160, lineAnimation='grow', linePlacement='inner', lineThickness=3, hoverColor='#123abc', activeStyle='both')
            assert preferences['font'] == 'DejaVu Sans'
            assert preferences['reducedMotion']
            assert preferences['systemFont'] == ['Noto Sans', 13]
            assert preferences['monospaceFont'] == ['DejaVu Sans Mono', 14]
            assert preferences['lockScreen']['background'] == 'color'
            assert preferences['lockScreen']['color'] == '#123abc'
            process.terminate()
            process.wait(timeout=5)
            process = subprocess.Popen(['quickshell', '--path', str(target)], env=env,
                                       stdout=log, stderr=subprocess.STDOUT)
            deadline = time.monotonic() + 8
            while True:
                try:
                    restored = json.loads(ipc('test', 'status'))
                    if restored['ready']:
                        break
                except (RuntimeError, json.JSONDecodeError):
                    pass
                if time.monotonic() >= deadline: raise AssertionError('Settings restart timed out')
                time.sleep(.05)
            assert not restored['error'], restored
            for key in ['reducedMotion', 'systemFont', 'monospaceFont', 'widgetStyle', 'workspace', 'font', 'folder', 'icon', 'iconSource', 'separateWallpapers', 'wallpapers', 'lightWallpapers', 'darkWallpapers', 'lockScreen']:
                assert restored[key] == preferences[key], (key, restored, preferences)
            ipc('test', 'resetWidgetStyle')
            time.sleep(.4)
            reset = json.loads(ipc('test', 'status'))
            assert reset['widgetStyle'] == default_widget_style
            assert reset['font'] == restored['font']
            print('PASS: widget styling persists and resets independently', flush=True)
            assert ipc('test', 'checkWallpaperModes') == 'true'
            print('PASS: shared/light/dark wallpapers persist, clear independently, and follow theme changes', flush=True)
            print('PASS: wallpaper folder and custom settings icon survive restart', flush=True)
            log.flush()
            log.seek(0)
            output = log.read()
            for error in ['ReferenceError', 'TypeError', 'Binding loop', 'Failed to load configuration']:
                assert error not in output, output
            print('PASS: settings window reuse, close, toggle, and recovery with all widgets hidden', flush=True)
        finally:
            process.terminate()
            process.wait(timeout=5)
