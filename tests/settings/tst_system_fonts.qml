import QtQuick
import QtTest
import qs.modules.appearance
import qs.config

Rectangle {
    width: 650
    height: 900
    SystemFontSettings {
        id: settings
        width: 600
        x: 20
        y: 20
    }
    TestCase {
        name: "SystemFonts"
        when: windowShown
        function init() {
            Theme.setSystemFont("system", "", 11);
            Theme.setSystemFont("monospace", "", 11);
            Theme.uiKit = "default";
            wait(20);
        }
        function cleanup() {
            Theme.setSystemFont("system", "", 11);
            Theme.setSystemFont("monospace", "", 11);
            Theme.uiKit = "default";
        }
        function test_desktop_and_monospace_are_independent_of_bar() {
            const bar = Theme.barFontFamily;
            const icon = Design.iconFontFamily;
            Theme.setSystemFont("system", "DejaVu Sans", 15);
            Theme.setSystemFont("monospace", "DejaVu Sans Mono", 12);
            compare(Design.fontFamily, "DejaVu Sans");
            compare(Design.bodySize, Math.round(UiKit.tokens.bodySize * 15 / 11));
            compare(Theme.barFontFamily, bar);
            compare(Design.iconFontFamily, icon);
            waitForPolish(settings);
            mouseClick(findChild(settings, "system-font-reset"));
            compare(Theme.systemFontFamily, "");
            compare(Theme.monospaceFontFamily, "DejaVu Sans Mono");
            compare(Design.bodySize, UiKit.tokens.bodySize);
            waitForPolish(settings);
            mouseClick(findChild(settings, "monospace-font-reset"));
            compare(Theme.monospaceFontFamily, "");
        }
        function test_size_disabled_until_font_selected() {
            compare(findChild(settings, "system-font-size").enabled, false);
            Theme.setSystemFont("system", "Noto Sans", 12);
            compare(findChild(settings, "system-font-size").enabled, true);
            compare(findChild(settings, "monospace-font-size").enabled, false);
        }
        function test_desktop_font_overrides_kit_until_reset() {
            Theme.uiKit = "windows7";
            compare(Design.fontFamily, UiKit.active.fontFamily);
            Theme.setSystemFont("system", "Noto Sans", 12);
            compare(Design.fontFamily, "Noto Sans");
            Theme.uiKit = "windowsxp";
            compare(Design.fontFamily, "Noto Sans");
            Theme.setSystemFont("system", "", 11);
            compare(Design.fontFamily, UiKit.active.fontFamily);
        }
        function test_choose_system_font_with_keyboard() {
            const trigger = findChild(settings, "system-font-picker");
            const search = findChild(trigger.parent, "system-font-search");
            verify(search !== null);
            mouseClick(trigger);
            tryCompare(search, "activeFocus", true);
            const family = trigger.parent.families[0];
            search.text = family;
            const choices = findChild(trigger.parent, "system-font-choices");
            tryVerify(() => choices.count > 0);
            tryCompare(choices, "currentIndex", 0);
            keyClick(Qt.Key_Return);
            compare(Theme.systemFontFamily, family);
            compare(Theme.monospaceFontFamily, "");
        }
        function test_invalid_values_and_bounds() {
            Theme.setSystemFont("system", "Noto Sans", 99);
            compare(Theme.systemFontSize, 24);
            Theme.setSystemFont("system", "Bad,Font", 11);
            compare(Theme.systemFontFamily, "Noto Sans");
            Theme.setSystemFont("monospace", "DejaVu Sans Mono", 1);
            compare(Theme.monospaceFontSize, 8);
            Theme.setSystemFont("system", null, 11);
            Theme.setSystemFont("system", "Bad", NaN);
            compare(Theme.systemFontFamily, "Noto Sans");
        }
    }
}
