import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import ".."

Rectangle {
    id: root
    property bool active: false

    width: 290
    height: 256
    radius: 18
    color: Theme.bg
    border.color: Theme.surface
    border.width: 1
    clip: true

    property bool btEnabled: false
    property bool scanning: false
    property bool pendingScan: false
    property var knownDevices: []
    property var unknownDevices: []
    property string selectedMac: ""
    property string statusMsg: ""

    onActiveChanged: {
        if (active) {
            selectedMac = "";
            statusMsg = "";
            pendingScan = true;
            refresh();
        } else {
            pendingScan = false;
            stopScan();
        }
    }

    function deviceIcon(iconName) {
        if (!iconName) return "󰂯";
        if (iconName.includes("headset") || iconName.includes("headphone") || iconName.includes("audio-card")) return "󰋋";
        if (iconName.includes("speaker")) return "󰓃";
        if (iconName.includes("mouse")) return "󰍽";
        if (iconName.includes("keyboard")) return "󰌌";
        if (iconName.includes("phone")) return "󰏲";
        if (iconName.includes("gaming") || iconName.includes("input-gaming")) return "󰊗";
        if (iconName.includes("computer")) return "󰌢";
        return "󰂯";
    }

    function refresh() {
        if (!listProc.running) listProc.running = true;
    }

    function startTimedScan() {
        if (!btEnabled || scanProc.running) return;
        scanning = true;
        scanProc.running = true;
    }

    function stopScan() {
        scanning = false;
        if (scanProc.running) scanProc.running = false;
    }

    function toggleBluetooth() {
        const nextState = !btEnabled;
        btEnabled = nextState;
        selectedMac = "";
        if (!nextState) {
            pendingScan = false;
            stopScan();
            knownDevices = [];
            unknownDevices = [];
            statusMsg = "";
        } else {
            statusMsg = "Enabling Bluetooth...";
        }
        powerProc.command = ["bluetoothctl", "power", nextState ? "on" : "off"];
        powerProc.running = true;
    }

    function runAction(label, cmd) {
        if (actionProc.running) return;
        statusMsg = label;
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function connectDevice(mac, name) {
        runAction("Connecting to " + name + "...", ["bluetoothctl", "connect", mac]);
    }

    function disconnectDevice(mac, name) {
        runAction("Disconnecting " + name + "...", ["bluetoothctl", "disconnect", mac]);
    }

    function forgetDevice(mac, name) {
        runAction("Forgetting " + name + "...", ["bluetoothctl", "remove", mac]);
    }

    function pairDevice(mac, name) {
        runAction("Pairing " + name + "...", [
            "sh", "-c",
            "bluetoothctl pair \"$1\" && bluetoothctl trust \"$1\" && bluetoothctl connect \"$1\"",
            "_", mac
        ]);
    }

    // Power toggle worker
    Process {
        id: powerProc
        onRunningChanged: {
            if (!running) {
                root.statusMsg = "";
                if (root.btEnabled) {
                    root.pendingScan = true;
                    root.refresh();
                }
            }
        }
    }

    // Timed 15-second discovery scan
    Process {
        id: scanProc
        command: ["bluetoothctl", "--timeout", "15", "scan", "on"]
        onRunningChanged: {
            if (!running) {
                root.scanning = false;
                if (root.active && root.btEnabled) root.refresh();
            }
        }
    }

    // Poll device list while open
    Timer {
        interval: 2500
        repeat: true
        running: root.active && root.btEnabled
        onTriggered: root.refresh()
    }

    // Fast device fetch: only query `bluetoothctl info` for connected/paired devices
    Process {
        id: listProc
        command: [
            "sh", "-c",
            "pwr=$(bluetoothctl show | awk '/Powered:/{print $2}'); echo \"POWER:$pwr\"; [ \"$pwr\" != \"yes\" ] && exit 0; conn_macs=$(bluetoothctl devices Connected | awk '{print $2}'); paired_macs=$(bluetoothctl devices Paired | awk '{print $2}'); bluetoothctl devices | while read -r _ mac name; do [ -z \"$mac\" ] && continue; is_conn=no; echo \"$conn_macs\" | grep -qx \"$mac\" && is_conn=yes; is_paired=no; echo \"$paired_macs\" | grep -qx \"$mac\" && is_paired=yes; icon=\"\"; bat=\"\"; if [ \"$is_conn\" = \"yes\" ] || [ \"$is_paired\" = \"yes\" ]; then info=$(bluetoothctl info \"$mac\"); icon=$(echo \"$info\" | awk '/Icon:/{print $2}'); bat=$(echo \"$info\" | awk -F'[()]' '/Battery Percentage:/{print $2}'); fi; echo \"DEV|$mac|$name|$is_conn|$is_paired|$icon|$bat\"; done"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                const known = [];
                const unknown = [];
                const macPattern = /^([0-9A-Fa-f]{2}[-:]){5}[0-9A-Fa-f]{2}$/;

                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line.startsWith("POWER:")) {
                        root.btEnabled = line.slice(6).trim() === "yes";
                        continue;
                    }
                    if (!line.startsWith("DEV|")) continue;
                    const parts = line.split("|");
                    if (parts.length < 7) continue;

                    const dev = {
                        mac: parts[1],
                        name: parts[2] || parts[1],
                        connected: parts[3] === "yes",
                        paired: parts[4] === "yes",
                        icon: parts[5],
                        battery: parts[6] ? parseInt(parts[6]) : -1
                    };

                    if (dev.connected || dev.paired) {
                        known.push(dev);
                    } else if (!macPattern.test(dev.name)) {
                        unknown.push(dev);
                    }
                }

                known.sort((a, b) => {
                    if (a.connected !== b.connected) return a.connected ? -1 : 1;
                    return a.name.localeCompare(b.name);
                });
                unknown.sort((a, b) => a.name.localeCompare(b.name));

                root.knownDevices = known;
                root.unknownDevices = unknown;

                if (root.pendingScan) {
                    root.pendingScan = false;
                    if (root.active && root.btEnabled) root.startTimedScan();
                }
            }
        }
    }

    // Connect / Disconnect / Pair / Forget worker
    Process {
        id: actionProc
        stderr: StdioCollector { id: actionErr }
        onRunningChanged: {
            if (!running) {
                const err = actionErr.text.trim();
                root.statusMsg = err.length > 0 ? err.split("\n")[0] : "";
                root.selectedMac = "";
                root.refresh();
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // --- TOP HEADER: Bluetooth | Scan | On-Off Slider | Settings ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Bluetooth"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                font.bold: true
                color: Theme.text
            }

            Text {
                visible: root.btEnabled
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: root.scanning ? Theme.accent : (scanHover.containsMouse ? Theme.accent : Theme.muted)

                MouseArea {
                    id: scanHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.startTimedScan()
                }
            }

            Item { Layout.fillWidth: true }

            // On-Off Pill Slider
            Rectangle {
                implicitWidth: 34
                implicitHeight: 18
                radius: 9
                color: root.btEnabled ? Theme.accent : Theme.surface
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.btEnabled ? (parent.width - width - 2) : 2
                    color: root.btEnabled ? Theme.bg : Theme.muted
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleBluetooth()
                }
            }

            Rectangle { width: 1; height: 14; color: Theme.surface }

            // Settings Gear (blueman-manager)
            Text {
                text: "󰒓"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 2
                color: settingsHover.containsMouse ? Theme.accent : Theme.muted

                MouseArea {
                    id: settingsHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["sh", "-c",
                        "if command -v blueman-manager >/dev/null; then exec blueman-manager; else exec ghostty -e bluetoothctl; fi"])
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.surface
        }

        // Optional status line
        Text {
            visible: root.statusMsg.length > 0
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: root.statusMsg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            color: Theme.accent
            elide: Text.ElideRight
        }

        // --- MIDDLE: Scrollable Devices (~4 items visible) ---
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.centerIn: parent
                visible: !root.btEnabled
                text: "Bluetooth is turned off"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.muted
            }

            Text {
                anchors.centerIn: parent
                visible: root.btEnabled && root.knownDevices.length === 0 && root.unknownDevices.length === 0
                text: root.scanning ? "Scanning for devices..." : "No devices found"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.muted
            }

            Flickable {
                id: listFlick
                anchors.fill: parent
                visible: root.btEnabled
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    visible: listFlick.contentHeight > listFlick.height
                    policy: ScrollBar.AlwaysOn
                    width: 6
                    contentItem: Rectangle {
                        implicitWidth: 4
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.35)
                    }
                    background: Rectangle { color: "transparent" }
                }

                ColumnLayout {
                    id: listCol
                    width: listFlick.width - 10
                    spacing: 4

                    // Connected + Saved Devices
                    Repeater {
                        model: root.knownDevices
                        delegate: ColumnLayout {
                            id: knownItem
                            required property var modelData
                            readonly property bool isSelected: root.selectedMac === modelData.mac
                            Layout.fillWidth: true
                            spacing: 4

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 32
                                radius: 9
                                color: knownItem.isSelected
                                    ? Qt.rgba(1, 1, 1, 0.14)
                                    : (knownHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: root.deviceIcon(knownItem.modelData.icon)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize + 1
                                        color: knownItem.modelData.connected ? Theme.accent : Theme.text
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText
                                        text: knownItem.modelData.name
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize
                                        font.bold: knownItem.modelData.connected
                                        color: knownItem.modelData.connected ? Theme.accent : Theme.text
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: knownItem.modelData.connected && knownItem.modelData.battery >= 0
                                        text: "󰁹 " + knownItem.modelData.battery + "%"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 2
                                        color: Theme.accent
                                    }

                                    Text {
                                        visible: knownItem.modelData.connected && knownItem.modelData.battery < 0
                                        text: "Connected"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 2
                                        color: Theme.accent
                                    }
                                }

                                MouseArea {
                                    id: knownHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedMac = knownItem.isSelected ? "" : knownItem.modelData.mac
                                }
                            }

                            RowLayout {
                                visible: knownItem.isSelected
                                Layout.fillWidth: true
                                Layout.leftMargin: 8
                                Layout.rightMargin: 8
                                spacing: 6

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 26
                                    radius: 8
                                    color: Theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: knownItem.modelData.connected ? "Disconnect" : "Connect"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        font.bold: true
                                        color: Theme.bg
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (knownItem.modelData.connected) root.disconnectDevice(knownItem.modelData.mac, knownItem.modelData.name);
                                            else root.connectDevice(knownItem.modelData.mac, knownItem.modelData.name);
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 26
                                    radius: 8
                                    color: Theme.surface

                                    Text {
                                        anchors.centerIn: parent
                                        text: "Forget"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        color: Theme.text
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.forgetDevice(knownItem.modelData.mac, knownItem.modelData.name)
                                    }
                                }
                            }
                        }
                    }

                    // Divider before Unknown Devices
                    Rectangle {
                        visible: root.unknownDevices.length > 0 && root.knownDevices.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.bottomMargin: 2
                        height: 1
                        color: Theme.surface
                    }

                    Text {
                        visible: root.unknownDevices.length > 0
                        text: root.scanning ? "Unknown devices (scanning...)" : "Unknown devices"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                        font.bold: true
                        color: Theme.muted
                        Layout.leftMargin: 4
                    }

                    // Unknown Devices (Just Pair)
                    Repeater {
                        model: root.unknownDevices
                        delegate: ColumnLayout {
                            id: unknownItem
                            required property var modelData
                            readonly property bool isSelected: root.selectedMac === modelData.mac
                            Layout.fillWidth: true
                            spacing: 4

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 32
                                radius: 9
                                color: unknownItem.isSelected
                                    ? Qt.rgba(1, 1, 1, 0.14)
                                    : (unknownHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent")

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: root.deviceIcon(unknownItem.modelData.icon)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize + 1
                                        color: Theme.muted
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText
                                        text: unknownItem.modelData.name
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize
                                        color: Theme.text
                                        elide: Text.ElideRight
                                    }
                                }

                                MouseArea {
                                    id: unknownHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedMac = unknownItem.isSelected ? "" : unknownItem.modelData.mac
                                }
                            }

                            Rectangle {
                                visible: unknownItem.isSelected
                                Layout.fillWidth: true
                                Layout.leftMargin: 8
                                Layout.rightMargin: 8
                                implicitHeight: 26
                                radius: 8
                                color: Theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "Pair"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 1
                                    font.bold: true
                                    color: Theme.bg
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.pairDevice(unknownItem.modelData.mac, unknownItem.modelData.name)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
