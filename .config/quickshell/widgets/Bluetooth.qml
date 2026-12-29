import Quickshell.Io
import QtQuick
import ".."

Item {
    id: root
    signal toggled()

    implicitWidth: label.implicitWidth + 8
    implicitHeight: 22

    property bool powered: false
    property bool connected: false

    readonly property string btIcon: {
        if (!powered) return "󰂲";
        if (connected) return "󰂱";
        return "󰂯";
    }

    Process {
        id: statusProc
        command: ["sh", "-c", "pwr=$(bluetoothctl show | awk '/Powered:/{print $2}'); conn=$(bluetoothctl devices Connected | wc -l); echo \"$pwr:$conn\""]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split(":");
                root.powered = parts[0] === "yes";
                root.connected = (parseInt(parts[1]) || 0) > 0;
            }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: true
        onTriggered: if (!statusProc.running) statusProc.running = true
    }

    Text {
        id: label
        anchors.centerIn: parent
        text: root.btIcon
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize + 1
        color: root.connected ? Theme.accent : (root.powered ? Theme.text : Theme.muted)
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
