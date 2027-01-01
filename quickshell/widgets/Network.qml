import Quickshell.Io
import QtQuick
import ".."

Item {
    id: root
    signal toggled()

    implicitWidth: label.implicitWidth + 8
    implicitHeight: 22

    property bool ethernetConnected: false
    property string ssid: ""
    property int signalStrength: 0
    property bool connected: ethernetConnected || ssid.length > 0

    readonly property string displaySsid: ssid.length > 10
        ? ssid.slice(0, 10) + "..."
        : ssid

    readonly property string netIcon: {
        if (ethernetConnected) return "󰈀";
        if (!connected) return "󰤭";
        if (signalStrength >= 75) return "󰤨";
        if (signalStrength >= 50) return "󰤥";
        if (signalStrength >= 25) return "󰤢";
        return "󰤟";
    }

    readonly property string netLabel: {
        if (ethernetConnected) return "Ethernet";
        if (ssid.length > 0) return displaySsid;
        return "Offline";
    }

    function splitEscaped(line) {
        return line.replace(/\\:/g, "\u0000").split(":").map(s => s.replace(/\u0000/g, ":"));
    }

    // Check Ethernet first
    Process {
        id: ethProc
        command: ["nmcli", "-t", "-f", "TYPE,STATE", "device"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let ethUp = false;
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split(":");
                    if (parts.length >= 2 && parts[0] === "ethernet" && parts[1] === "connected") {
                        ethUp = true;
                        break;
                    }
                }
                root.ethernetConnected = ethUp;
                if (!ethUp && !wifiProc.running) wifiProc.running = true;
            }
        }
    }

    // Fall back to Wi-Fi status
    Process {
        id: wifiProc
        command: ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL", "device", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let foundSsid = "";
                let foundSig = 0;
                for (let i = 0; i < lines.length; i++) {
                    const parts = root.splitEscaped(lines[i]);
                    if (parts.length >= 3 && parts[0] === "yes") {
                        foundSsid = parts[1];
                        foundSig = parseInt(parts[2]) || 0;
                        break;
                    }
                }
                root.ssid = foundSsid;
                root.signalStrength = foundSig;
            }
        }
    }

    Timer {
        interval: 3000
        repeat: true
        running: true
        onTriggered: if (!ethProc.running) ethProc.running = true
    }

    Text {
        id: label
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.netIcon + " " + root.netLabel
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: root.connected ? Theme.text : Theme.muted
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
