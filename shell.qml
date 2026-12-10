//@ pragma UseQApplication
import Quickshell
import QtQuick
import qs.modules.bar
import qs.modules.osd
import qs.modules.notifications
import qs.modules.wallpaper
import qs.modules.settings
import qs.services.appearance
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
        model: Quickshell.screens

        Bar {
            required property var modelData
            assignedScreen: modelData
        }
    }
}
