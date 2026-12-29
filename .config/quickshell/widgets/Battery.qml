import Quickshell.Io
import QtQuick
import ".."

Item {
    id: root
    signal toggled()

    implicitWidth: label.implicitWidth + 8
    implicitHeight: 22

    property int pct: 100
    property string status: "Unknown"
    readonly property bool charging: status === "Charging"

    readonly property string batIcon: {
        if (charging) return "󰂄";
        if (pct >= 90) return "󰁹";
        if (pct >= 70) return "󰂀";
        if (pct >= 50) return "󰁾";
        if (pct >= 30) return "󰁼";
        if (pct >= 15) return "󰁺";
        return "󰂃";
    }

    Process {
        id: batProc
        command: [
            "sh", "-c",
            "b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); [ -n \"$b\" ] && echo \"$(cat \"$b/capacity\" 2>/dev/null)|$(cat \"$b/status\" 2>/dev/null)\""
        ]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = this.text.trim().split("|");
                if (parts.length >= 2) {
                    root.pct = parseInt(parts[0]) || 0;
                    root.status = parts[1];
                }
            }
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: true
        onTriggered: if (!batProc.running) batProc.running = true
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
