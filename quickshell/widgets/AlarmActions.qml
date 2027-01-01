import QtQuick
import ".."

Row {
    property bool privateMode: false
    spacing: 5
    visible: ClockService.ringing
    Text {
        width: 113
        anchors.verticalCenter: parent.verticalCenter
        text: parent.privateMode ? "Alarm" : ClockService.alerts[0] ?? ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Theme.fontFamily
        font.pixelSize: 12
        color: Theme.text
    }
    ClockButton { caption: "Snooze 5m"; onClicked: ClockService.dismiss(true) }
    ClockButton { caption: "Dismiss"; selected: true; onClicked: ClockService.dismiss(false) }
}
