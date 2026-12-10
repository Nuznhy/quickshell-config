pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root
    // The clock reports an invalid date until it completes.
    readonly property date date: isNaN(clock.date) ? new Date() : clock.date

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }
}
