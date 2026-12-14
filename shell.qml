//@ pragma UseQApplication
import Quickshell
import QtQuick
import qs.modules.bar
import qs.modules.osd
import qs.modules.notifications
import qs.modules.wallpaper
import qs.modules.settings
import qs.services.appearance
import qs.services.bar
import qs.services.wallpaper
import qs.services.calendar
import qs.services.settings

ShellRoot {
    Component.onCompleted: {
        AppTheming.refresh();
        SystemFonts.schedule();
        WallpaperTheme.initialize();
        CalendarAgenda.initialize();
    }
    LazyLoader {
        active: ShellSettings.loaded

        SettingsWindow {}
    }
    Wallpapers {}
    NotificationToasts {}
    OsdOverlay {}
    Variants {
        id: bars
        model: Quickshell.screens

        Bar {
            required property var modelData
            assignedScreen: modelData
        }
    }
    Binding {
        target: BarPopups
        property: "bars"
        value: bars.instances
    }
}
