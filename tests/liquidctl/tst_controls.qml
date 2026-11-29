import QtQuick
import QtTest
import qs.config
import qs.services.liquidctl
import qs.modules.liquidctl
import qs.modules.bar.widgets

Item {
    width: 800
    height: 800
    LiquidctlCenter {
        id: center
        width: 400
        height: implicitHeight
    }
    LiquidctlWidget {
        id: widget
        x: 500
        y: 20
    }
    TestCase {
        name: "LiquidctlControls"
        when: windowShown
        function init() {
            Liquidctl.installed = true;
            Liquidctl.errorMessage = "";
            Liquidctl.actionError = "";
            Liquidctl.busy = false;
            Liquidctl.changing = false;
            Liquidctl.temperatureHistory = [
                {
                    time: Date.now() - 5000,
                    value: 36
                },
                {
                    time: Date.now(),
                    value: 36.5
                }
            ];
            Liquidctl.selectedId = "kraken";
            Liquidctl.readings = [
                {
                    key: "Liquid temperature",
                    value: 36.5,
                    unit: "°C"
                },
                {
                    key: "Pump duty",
                    value: 73,
                    unit: "%"
                }
            ];
            Liquidctl.calls = [];
            center.drafts = {};
            Theme.verticalBar = false;
            wait(30);
        }
        function control(name) {
            const item = findChild(center, name);
            verify(item !== null, name);
            return item;
        }
        function test_apply_only_and_polling_preserves_edits() {
            grabImage(center).save("/tmp/quickshell-liquidctl-popup.png");
            const slider = control("cooler-speed-pump");
            slider.valueEdited(65);
            compare(center.drafts.pump, 65);
            compare(Liquidctl.calls.length, 0);
            Liquidctl.readings = [
                {
                    key: "Pump duty",
                    value: 80,
                    unit: "%"
                }
            ];
            compare(slider.value, 65);
            mouseClick(control("cooler-apply-pump"));
            compare(Liquidctl.calls, [
                {
                    id: "kraken",
                    channel: "pump",
                    duty: 65
                }
            ]);
            Liquidctl.applied("kraken", "pump", 65);
            compare(center.drafts.pump, undefined);
        }
        function test_background_refresh_preserves_rows_focus_and_geometry() {
            const slider = control("cooler-speed-pump");
            const number = findChild(slider, "appearance-number");
            const row = control("cooler-reading-Liquid temperature");
            const graph = control("cooler-history");
            const width = widget.width;
            const height = center.implicitHeight;
            const refresh = control("cooler-refresh");
            const refreshWidth = refresh.width;
            number.forceActiveFocus();
            number.text = "65";
            Liquidctl.busy = true;
            Liquidctl.readings = [
                {
                    key: "Liquid temperature",
                    value: 9.5,
                    unit: "°C"
                },
                {
                    key: "Pump duty",
                    value: 80,
                    unit: "%"
                }
            ];
            wait(30);
            compare(control("cooler-reading-Liquid temperature"), row);
            compare(control("cooler-history"), graph);
            compare(widget.width, width);
            compare(center.implicitHeight, height);
            compare(refresh.width, refreshWidth);
            compare(refresh.text, "Refresh");
            verify(slider.enabled);
            verify(control("cooler-device").enabled);
            verify(number.activeFocus);
            compare(number.text, "65");
            number.commit();
            compare(center.drafts.pump, 65);
            Liquidctl.busy = false;
            number.focus = false;
        }
        function test_bottom_indicator_and_history() {
            const level = findChild(widget, "monitoring-level");
            verify(level !== null);
            wait(220);
            verify(Math.abs(level.width / level.parent.width - 0.365) < 0.01);
            const graph = control("cooler-history");
            compare(graph.points.length, 2);
            compare(graph.maximum, 100);
            Liquidctl.temperatureHistory = Liquidctl.temperatureHistory.concat([
                {
                    time: Date.now(),
                    value: null
                }
            ]);
            compare(graph.points[2].value, null);
        }
        function test_selection_discards_edits_and_other_device_read_only() {
            center.edit("pump", 70);
            const picker = control("cooler-device");
            picker.activated(1);
            compare(Liquidctl.selectedId, "other");
            compare(center.drafts.pump, undefined);
            wait(30);
            verify(findChild(center, "cooler-apply-pump") === null);
        }
        function test_error_disables_controls() {
            center.edit("pump", 70);
            Liquidctl.errorMessage = "Device disconnected";
            verify(!control("cooler-apply-pump").enabled);
            verify(control("cooler-error").text.includes("disconnected"));
        }
        function test_temperature_and_orientation_and_uninstalled() {
            compare(findChild(widget, "cooler-temperature").text, "36.5 °C");
            verify(widget.visible);
            verify(widget.width > 50);
            Theme.verticalBar = true;
            wait(30);
            verify(widget.width <= 64);
            verify(widget.height > 30);
            Liquidctl.readings = [];
            compare(findChild(widget, "cooler-temperature").text, "—");
            Liquidctl.installed = false;
            verify(!widget.visible);
            Liquidctl.installed = true;
            verify(widget.visible);
        }
        function test_popup_open_does_not_write() {
            center.active = true;
            center.active = false;
            compare(Liquidctl.calls.length, 0);
            verify(Liquidctl.refreshes > 0);
        }
    }
}
