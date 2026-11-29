import QtQuick
import qs.components.shared
import qs.config

FontPicker {
    label: "Bar font"
    controlName: "bar-font"
    family: Theme.barFontFamily
    resetFamily: Theme.defaultBarFontFamily
    previewSize: Math.min(Theme.fontSize, 20)
    editable: Theme.ready
    onFamilySelected: family => Theme.setBarFontFamily(family)
}
