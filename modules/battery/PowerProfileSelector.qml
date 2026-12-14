import QtQuick
import qs.components.shared
import qs.config
import qs.services.battery

Flow {
    spacing: Design.space4
    Repeater {
        model: BatteryState.powerProfiles.profiles
        NotificationButton {
            required property var modelData
            objectName: "power-profile-" + modelData.id
            text: modelData.label
            accent: BatteryState.powerProfiles.current === modelData.id
            enabled: BatteryState.powerProfiles.available && !BatteryState.changing
            Accessible.name: modelData.label + " power profile"
            Accessible.checkable: true
            Accessible.checked: accent
            onClicked: BatteryState.setProfile(modelData.id)
        }
    }
}
