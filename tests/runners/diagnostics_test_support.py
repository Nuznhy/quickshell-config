"""Offline service contracts for diagnostics UI and settings navigation tests."""
from design_test_support import service_path
from notification_test_support import install_notification_mock


SERVICE_MOCKS = {
    'DisplayMode': 'property bool available: true; property string reason: ""',
    'DesktopTv': 'property bool available: true; property string reason: ""',
    'Audio': 'property bool available: true',
    'NetworkState': 'property bool available: true; property string statusError: ""',
    'Brightness': 'property var displays: [{supported: true}]; property string statusError: ""',
    'BatteryState': 'property bool present: false; property string statusError: ""',
    'QuickControls': 'property bool available: false; property string settingsError: ""',
    'SystemInfo': 'property var details: ({os: "Test Linux"}); property string updateError: ""',
    'SystemStats': 'property string launchError: ""; function restart() { refresh(); }',
    'Liquidctl': 'property bool installed: false; property bool enabled: false; property string actionError: ""; function probe() { refresh(); }',
    'BluetoothState': 'property bool available: false',
    'Clipboard': 'property bool ready: true; function retry() { refresh(); }',
    'Notifications': 'property bool ready: true',
    'AppTheming': 'property bool ready: true; property var targets: []',
    'SystemFonts': '',
    'CalendarFeed': 'property bool enabled: false; property bool failed: false; property string message: ""; property var activeFeeds: []; property bool showNextMeeting: false; property bool remindersEnabled: false',
    'CalendarAgenda': 'property bool active: false; property bool loading: false; property int openPanels: 0; property var events: []; property var nextMeeting: null; property string nextLabel: ""',
    'PowerActions': '',
    'WallpaperTheme': '',
    'Diagnostics': 'property bool busy: false; property var dependencies: [{name: "pactl", feature: "Audio", kind: "Command", available: true}]',
}


def install_diagnostic_mocks(target, preserve=()):
    for name, body in SERVICE_MOCKS.items():
        if name in preserve:
            continue
        if name == 'Notifications':
            install_notification_mock(target)
            continue
        service_path(target, name + '.qml').write_text('''pragma Singleton
import QtQuick
QtObject {
    property string errorMessage: ""
    property double lastSuccess: 1000
    property int refreshCount: 0
    function refresh(includeUpdates = false) { refreshCount++; lastSuccess++; errorMessage = ""; }
''' + body + '\n}\n')
