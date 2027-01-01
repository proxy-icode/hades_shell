import QtQuick
import ".."

Item {
    id: root
    signal toggled()

    implicitWidth: label.implicitWidth + 8
    implicitHeight: 22

    readonly property int pct: BatteryService.pct
    readonly property bool charging: BatteryService.charging
    visible: BatteryService.present
    readonly property string batIcon: {
        if (charging) return "󰂄";
        if (pct >= 90) return "󰁹";
        if (pct >= 70) return "󰂀";
        if (pct >= 50) return "󰁾";
        if (pct >= 30) return "󰁼";
        if (pct >= 15) return "󰁺";
        return "󰂃";
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.batIcon + " " + root.pct + "%"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: root.charging ? Theme.accent : (root.pct <= 15 ? "#f38ba8" : Theme.text)
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
