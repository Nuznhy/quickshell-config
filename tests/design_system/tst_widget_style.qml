import QtQuick
import QtTest
import qs.modules.appearance
import qs.components.shared
import qs.components.ui as UI
import qs.config
import qs.config as ConfigScripts

Rectangle {
    id: root
    width: 680
    height: 900
    color: "#191724"
    UI.ScrollView {
        id: settingsScroll
        x: 20
        y: 100
        width: 620
        height: 780
        clip: true
        contentWidth: availableWidth
        WidgetStyleSettings {
            id: settings
            width: settingsScroll.availableWidth
        }
    }
    BarHoverIndicator {
        id: first
        x: 20
        y: 20
        width: 100
        height: 42
        hovered: false
    }
    BarHoverIndicator {
        id: second
        x: 160
        y: 20
        width: 100
        height: 42
        hovered: first.hovered
    }
    TestCase {
        name: "WidgetStyling"
        when: windowShown
        function init() {
            Theme.reducedMotion = false;
            first.hovered = false;
            first.active = false;
            first.focused = false;
            Theme.verticalBar = false;
            Theme.resetWidgetStyle();
            settings.previewState = "interactive";
            settings.editorTab = 0;
            settingsScroll.width = 620;
            settingsScroll.contentItem.contentY = 0;
            wait(350);
        }
        function cleanup() {
            Theme.reducedMotion = false;
        }
        function test_reduced_motion_settles_hover_and_overrides_all_kits() {
            first.hovered = true;
            tryVerify(() => first.lineOpacity > 0 && first.lineOpacity < 1);
            Theme.reducedMotion = true;
            compare(first.lineOpacity, 1);
            first.hovered = false;
            compare(first.lineOpacity, 0);
            const previous = Theme.uiKit;
            for (const kit of ["default", "rounded", "minimal", "windows7", "windowsxp"]) {
                Theme.uiKit = kit;
                compare(Design.durationFast, 0);
                compare(Design.durationNormal, 0);
                compare(Design.durationSlow, 0);
                compare(Design.motionDuration(300), 0);
            }
            Theme.reducedMotion = false;
            Theme.uiKit = previous;
            verify(Design.durationNormal > 0);
            compare(Design.motionDuration(300), 300);
        }
        function test_defaults_validation() {
            compare(ConfigScripts.WidgetStyle.normalize(undefined), ConfigScripts.WidgetStyle.defaults());
            compare(ConfigScripts.WidgetStyle.normalize({
                lines: "invalid",
                background: "instant",
                duration: -1,
                strength: "12"
            }), Object.assign(ConfigScripts.WidgetStyle.defaults(), {
                background: "instant"
            }));
            compare(ConfigScripts.WidgetStyle.normalize({
                duration: 410,
                strength: 12.4
            }).duration, 420);
            compare(ConfigScripts.WidgetStyle.normalize({
                duration: Infinity,
                strength: 90
            }), ConfigScripts.WidgetStyle.defaults());
            const legacy = ConfigScripts.WidgetStyle.normalize({
                duration: 420,
                strength: 23
            });
            compare(legacy.duration, 420);
            compare(legacy.exitDuration, 420);
            compare(legacy.lineAnimation, "fade");
            compare(ConfigScripts.WidgetStyle.normalize({
                hoverColor: "#Ab12EF"
            }).hoverColor, "#ab12ef");
            compare(ConfigScripts.WidgetStyle.normalize({
                hoverColor: "red",
                lineThickness: 100
            }).hoverColor, "accent");
            compare(ConfigScripts.WidgetStyle.normalize({
                hoverColor: "red",
                lineThickness: 100
            }).lineThickness, 2);
        }
        function test_modes_and_interruption() {
            first.hovered = true;
            tryVerify(() => first.lineOpacity > 0 && first.lineOpacity < 1);
            Theme.setWidgetStyle("lines", "off");
            compare(first.lineOpacity, 0);
            first.active = true;
            compare(first.lineOpacity, 0);
            Theme.setWidgetStyle("lines", "instant");
            compare(first.lineOpacity, 1);
            first.hovered = false;
            first.active = false;
            compare(first.lineOpacity, 0);
            Theme.setWidgetStyle("background", "animated");
            first.hovered = true;
            tryVerify(() => first.backgroundOpacity > 0 && first.backgroundOpacity < 0.12);
            Theme.setWidgetStyle("background", "off");
            compare(first.backgroundOpacity, 0);
        }
        function test_shared_background_focus_and_geometry() {
            Theme.setWidgetStyle("lines", "off");
            Theme.setWidgetStyle("background", "instant");
            Theme.setWidgetStyle("strength", 24);
            first.hovered = true;
            compare(first.backgroundOpacity, 0.24);
            compare(second.backgroundOpacity, first.backgroundOpacity);
            compare(first.width, 100);
            compare(first.height, 42);
            first.hovered = false;
            first.active = true;
            compare(first.backgroundOpacity, 0);
            first.focused = true;
            verify(findChild(first, "widget-focus-outline").visible);
            compare(first.lineOpacity, 0);
            Theme.setWidgetStyle("lines", "instant");
            Theme.verticalBar = true;
            compare(findChild(first, "widget-leading-line").width, 2);
            compare(findChild(first, "widget-trailing-line").height, first.height);
        }
        function test_controls_preview_and_reset() {
            const duration = findChild(settings, "widget-style-duration");
            const strength = findChild(settings, "widget-style-strength");
            verify(duration.enabled);
            verify(!strength.enabled);
            findChild(settings, "widget-style-lines").selected(0);
            findChild(settings, "widget-style-background").selected(1);
            verify(!duration.enabled);
            verify(strength.enabled);
            Theme.setWidgetStyle("strength", 23);
            const preview = findChild(settings, "widget-style-preview");
            mouseMove(preview, 20, 20);
            mouseClick(preview, 20, 20);
            verify(preview.selected);
            compare(Theme.widgetStyle.strength, 23);
            wait(200);
            grabImage(root).save('/tmp/qs-widget-styling-horizontal.png');
            Theme.verticalBar = true;
            mouseMove(preview, 20, 20);
            wait(200);
            grabImage(root).save('/tmp/qs-widget-styling-vertical.png');
            const reset = findChild(settings, "widget-style-reset");
            settingsScroll.contentItem.contentY = reset.mapToItem(settings, 0, 0).y - 400;
            wait(50);
            mouseClick(reset);
            compare(Theme.widgetStyle, ConfigScripts.WidgetStyle.defaults());
            compare(Theme.verticalBar, true);
        }
        function test_presets_custom_edits_and_preview_states() {
            const picker = findChild(settings, "widget-style-preset");
            picker.activated(2);
            compare(Theme.widgetStyle.lineAnimation, "grow");
            compare(Theme.widgetStyle.linePlacement, "inner");
            compare(picker.currentIndex, 2);
            settings.previewState = "hover";
            wait(300);
            grabImage(root).save('/tmp/qs-widget-styling-lines.png');
            findChild(settings, "widget-style-lineThickness").valueEdited(5);
            compare(Theme.widgetStyle.lineThickness, 5);
            compare(picker.currentIndex, -1);
            compare(picker.displayText, "Custom");
            const indicator = findChild(settings, "widget-style-preview-indicator");
            findChild(settings, "widget-style-preview-state").selected(2);
            verify(indicator.active && !indicator.hovered);
            findChild(settings, "widget-style-preview-state").selected(3);
            verify(indicator.focused && !indicator.hovered);
            settings.editorTab = 2;
            findChild(settings, "widget-style-hoverColor").activated(5);
            const hex = findChild(settings, "widget-style-hoverColor-hex");
            verify(hex.visible);
            hex.text = "#123abc";
            hex.editingFinished();
            compare(Theme.widgetStyle.hoverColor, "#123abc");
            hex.text = "#oops";
            hex.editingFinished();
            compare(hex.text, "#123abc");
            Theme.setWidgetStyle("hoverColor", "#fedcba");
            compare(hex.text, "#fedcba");
            wait(100);
            grabImage(root).save('/tmp/qs-widget-styling-colors.png');
        }
        function test_geometry_colors_and_active_effects_across_kits() {
            const previous = Theme.uiKit;
            for (const kit of ["default", "minimal", "rounded", "windows7", "windowsxp"]) {
                Theme.uiKit = kit;
                Theme.setWidgetStyle("lines", "instant");
                Theme.setWidgetStyle("background", "instant");
                Theme.setWidgetStyle("activeStyle", "both");
                Theme.setWidgetStyle("activeStrength", 28);
                Theme.setWidgetStyle("activeColor", "#123abc");
                Theme.setWidgetStyle("lineThickness", 4);
                Theme.setWidgetStyle("lineLength", 60);
                Theme.setWidgetStyle("lineInset", 3);
                Theme.setWidgetStyle("roundedLines", true);
                Theme.setWidgetStyle("linePlacement", "inner");
                Theme.setWidgetStyle("backgroundShape", "pill");
                first.active = true;
                compare(first.backgroundOpacity, 0.28);
                compare(first.backgroundColor, Qt.color("#123abc"));
                for (const position of ["top", "bottom", "left", "right"]) {
                    first.barPosition = position;
                    first.vertical = position === "left" || position === "right";
                    const leading = findChild(first, "widget-leading-line");
                    const trailing = findChild(first, "widget-trailing-line");
                    verify(leading && trailing);
                    compare(leading.visible, position === "bottom" || position === "right");
                    compare(trailing.visible, !leading.visible);
                    compare(first.vertical ? leading.width : leading.height, 4);
                    compare(first.vertical ? leading.height : leading.width, (first.vertical ? first.height : first.width) * 0.6);
                    compare(leading.radius, 2);
                    compare(leading.color, Qt.color("#123abc"));
                }
                Theme.setWidgetStyle("activeStyle", "off");
                compare(first.lineOpacity, 0);
                compare(first.backgroundOpacity, 0);
                first.focused = true;
                verify(findChild(first, "widget-focus-outline").visible);
                first.focused = false;
            }
            first.vertical = Qt.binding(() => Theme.verticalBar);
            first.barPosition = Qt.binding(() => Theme.barPosition || (first.vertical ? "left" : "top"));
            Theme.uiKit = previous;
        }
        function test_editor_layout_wide_and_narrow() {
            Theme.setWidgetStyle("background", "animated");
            const fields = [["lineAnimation", "linePlacement"], ["strength", "backgroundShape"], ["activeStyle", "activeStrength"], ["duration", "exitDuration"]];
            for (const width of [620, 340]) {
                settingsScroll.width = width;
                for (let tab = 0; tab < fields.length; tab++) {
                    settings.editorTab = tab;
                    wait(50);
                    const left = findChild(settings, "widget-style-" + fields[tab][0]);
                    const right = findChild(settings, "widget-style-" + fields[tab][1]);
                    verify(left.width > 250 && right.width > 250, "Fields need usable width on tab " + tab);
                    const leftPosition = left.mapToItem(settings, 0, 0);
                    const rightPosition = right.mapToItem(settings, 0, 0);
                    if (width > 480) {
                        verify(leftPosition.x + left.width < rightPosition.x, "Columns must not overlap");
                    } else {
                        compare(leftPosition.x, rightPosition.x);
                        verify(rightPosition.y > leftPosition.y + left.height, "Narrow editors must stack fields");
                    }
                    if (width === 340 && tab === 0)
                        grabImage(root).save('/tmp/qs-widget-styling-narrow.png');
                }
            }
        }
        function test_animated_geometry_and_separate_leave_timing() {
            Theme.setWidgetStyle("lineAnimation", "grow");
            Theme.setWidgetStyle("duration", 1000);
            Theme.setWidgetStyle("exitDuration", 60);
            first.hovered = true;
            const line = findChild(first, "widget-leading-line");
            tryVerify(() => line.width > 0 && line.width < first.width);
            first.hovered = false;
            tryCompare(first, "lineOpacity", 0, 300);
            Theme.setWidgetStyle("lineAnimation", "slide");
            Theme.setWidgetStyle("lineLength", 40);
            first.hovered = true;
            tryVerify(() => line.x < 0 && first.lineOpacity > 0);
            Theme.reducedMotion = true;
            compare(first.lineOpacity, 1);
            compare(line.x, first.width * 0.3);
            compare(line.width, first.width * 0.4);
        }
    }
}
