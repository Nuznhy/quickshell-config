import QtQuick
import qs.services.calendar
import qs.services.calendar as Scripts

QtObject {
    property bool active: false
    property date firstDate
    property date endDate
    property bool loading: false
    property string errorMessage: ""
    function eventsOn(day) {
        return Scripts.CalendarData.eventsOn(CalendarAgenda.events, day);
    }
    function refresh() {
    }
}
