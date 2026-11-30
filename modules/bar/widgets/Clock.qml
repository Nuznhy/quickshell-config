pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as Controls
import qs.components.ui as UI
import Quickshell
import qs.config
import qs.services.calendar
import qs.components.popup
import qs.modules.calendar

DropdownWidget {
    id: root
    barWindow: root.QsWindow.window
    implicitWidth: (Theme.verticalBar ? textWidths.vertical : textWidths.time + textWidths.date + (meetingLabel.visible ? meetingLabel.width : 0)) + 24
    implicitHeight: Settings.barHeight
    popupWidth: CalendarFeed.enabled ? Math.min(720, (root.barWindow?.screen?.width || 1920) - 32) : 352
    sizeToContent: true
    showStem: false
    readonly property bool hasMeeting: CalendarFeed.enabled && CalendarFeed.showNextMeeting && !!CalendarAgenda.nextMeeting
    HoverHandler {
        id: clockHover
    }
    Controls.ToolTip.visible: clockHover.hovered && root.hasMeeting
    Controls.ToolTip.text: root.hasMeeting ? CalendarAgenda.nextMeeting.title + "\n" + CalendarAgenda.nextMeeting.calendar + " · " + Qt.formatDateTime(new Date(CalendarAgenda.nextMeeting.start), "ddd, d MMM hh:mm") : ""

    // Size from the font and format, never the current time or date. Measuring
    // every digit also covers fonts without OpenType tabular-number support.
    readonly property var textWidths: {
        metrics.font;
        const widthOf = text => metrics.advanceWidth(text);
        const digitWidth = Math.max(...Array.from({
            length: 10
        }, (_, digit) => widthOf(String(digit))));
        const weekdayWidth = Math.max(...Array.from({
            length: 7
        }, (_, day) => widthOf(Qt.formatDateTime(new Date(2024, 0, day + 1), "dddd"))));
        const monthWidth = Math.max(...Array.from({
            length: 12
        }, (_, month) => widthOf(Qt.formatDateTime(new Date(2024, month, 1), "MMMM"))));
        return {
            vertical: Math.ceil(digitWidth * 2),
            time: Math.ceil(digitWidth * 6 + widthOf("::")),
            date: Math.ceil(digitWidth * 2 + widthOf(" - ") + weekdayWidth + widthOf(", ") + widthOf(" ") + monthWidth)
        };
    }

    FontMetrics {
        id: metrics
        font: timeLabel.font
    }

    UI.Text {
        id: timeLabel
        objectName: "clock-time"
        role: "bar"
        width: Theme.verticalBar ? root.textWidths.vertical : root.textWidths.time
        height: parent.height
        text: Qt.formatDateTime(Time.date, Theme.verticalBar ? "hh\nmm" : "hh:mm:ss")
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: root.dropdownOpen ? Design.barColor("accent") : Design.barColor("text")
        font.pixelSize: Theme.fontSize - 2
        font.family: Theme.barFontFamily
        font.bold: true
        font.features: {
            "tnum": 1
        }
        Rectangle {
            visible: Theme.verticalBar && root.hasMeeting
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: 3
            width: 4
            height: 4
            radius: 2
            color: Design.barColor("accent")
        }
    }

    // The date starts after a fixed time slot. Centering a combined string
    // allows changes in glyph bounds to shift the date within the widget.
    UI.Text {
        objectName: "clock-date"
        role: "bar"
        visible: !Theme.verticalBar
        width: root.textWidths.date
        height: parent.height
        text: " - " + Qt.formatDateTime(Time.date, "dddd, d MMMM")
        horizontalAlignment: Text.AlignLeft
        verticalAlignment: Text.AlignVCenter
        color: timeLabel.color
        font: timeLabel.font
    }

    UI.Text {
        id: meetingLabel
        objectName: "clock-next-meeting"
        role: "bar"
        visible: !Theme.verticalBar && root.hasMeeting
        width: Math.ceil(metrics.advanceWidth(" · Next Wed 23:59"))
        height: parent.height
        text: CalendarAgenda.nextLabel === "Now" ? " · In meeting" : " · Next " + CalendarAgenda.nextLabel
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        font: timeLabel.font
        color: Design.barColor("accent")
    }

    popupContent: CalendarPanel {
        today: Time.date
        active: root.dropdownOpen
        onDismissed: root.dropdownOpen = false
    }
}
