import Quickshell
import QtQuick
import ".."

Text {
    id: root
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    color: Theme.text

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    text: Qt.formatDateTime(clock.date, "ddd d MMM  hh:mm")
}
