import QtQuick
import QtTest
import qs.components.shared

Item {
    width: 400
    height: 200
    AppearanceSlider {
        id: slider
        width: 360
        label: "Animation duration"
        value: 300
        minimum: 0
        maximum: 600
        stepSize: 20
        suffix: " ms"
        onValueEdited: value => slider.value = value
    }
    TestCase {
        name: "AppearanceNumberInput"
        when: windowShown
        function test_typed_value_snaps_and_invalid_reverts() {
            const field = findChild(slider, "appearance-number");
            field.forceActiveFocus();
            field.text = "413";
            keyClick(Qt.Key_Return);
            compare(slider.value, 420);
            compare(field.text, "420");
            field.text = "9999";
            field.focus = false;
            // Invalid input reverts when leaving the field.
            compare(slider.value, 420);
            compare(field.text, "420");
        }
        function test_external_updates_and_escape() {
            const field = findChild(slider, "appearance-number");
            field.focus = false;
            slider.value = 100;
            compare(field.text, "100");
            field.forceActiveFocus();
            field.text = "200";
            keyClick(Qt.Key_Escape);
            compare(slider.value, 100);
            compare(field.text, "100");
        }
    }
}
