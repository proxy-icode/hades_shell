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

    property bool wifiEnabled: true
    property var savedSet: ({})
    property var knownNetworks: []
    property var unknownNetworks: []
    property string selectedSsid: ""
    property TextInput passwordEditor: null
    readonly property bool editingPassword: active && !!passwordEditor?.activeFocus && passwordEditor.visible
    property string statusMsg: ""
    property string upSpeed: "0 B/s"
    property string downSpeed: "0 B/s"
    property real prevRx: -1
    property real prevTx: -1
    property string rescanMode: "auto"

    onActiveChanged: {
        selectedSsid = "";
        if (active) {
            statusMsg = "";
            prevRx = -1;
            prevTx = -1;
            if (!radioProc.running) radioProc.running = true;
            if (!speedProc.running) speedProc.running = true;
        }
    }

    function splitEscaped(line) {
        return line.replace(/\\:/g, "\u0000").split(":").map(s => s.replace(/\u0000/g, ":"));
    }

    function formatSpeed(bytesPerSec) {
        if (bytesPerSec < 1024) return Math.round(bytesPerSec) + " B/s";
        if (bytesPerSec < 1048576) return (bytesPerSec / 1024).toFixed(0) + " KB/s";
        return (bytesPerSec / 1048576).toFixed(1) + " MB/s";
    }

    function signalIcon(sig) {
        if (sig >= 75) return "󰤨";
        if (sig >= 50) return "󰤥";
        if (sig >= 25) return "󰤢";
        return "󰤟";
    }

    function refresh(forceScan) {
        if (!wifiEnabled) return;
        rescanMode = forceScan ? "yes" : "auto";
        if (forceScan) statusMsg = "Scanning...";
        if (!savedProc.running) savedProc.running = true;
    }

    function toggleWifi() {
        const nextState = !wifiEnabled;
        wifiEnabled = nextState;
        selectedSsid = "";
        if (!nextState) {
            knownNetworks = [];
            unknownNetworks = [];
            statusMsg = "";
        } else {
            statusMsg = "Enabling Wi-Fi...";
        }
        radioToggleProc.command = ["nmcli", "radio", "wifi", nextState ? "on" : "off"];
        radioToggleProc.running = true;
    }

    function runAction(label, cmd) {
        if (actionProc.running) return;
        statusMsg = label;
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function connectNetwork(ssid) {
        runAction("Connecting to " + ssid + "...", ["nmcli", "device", "wifi", "connect", ssid]);
    }

    // Keep the rest of the shell usable on builds without Quickshell.Networking.
    Loader {
        id: credentials
        active: root.active
        source: "WifiCredentials.qml"
    }
    Connections {
        target: credentials.item
        function onFinished(success) {
            root.statusMsg = success ? "" : "Connection failed";
            root.selectedSsid = "";
            root.refresh(false);
        }
    }

    function disconnectNetwork(ssid) {
        runAction("Disconnecting...", [
            "sh", "-c",
            "dev=$(nmcli -t -f DEVICE,TYPE device | awk -F: '$2==\"wifi\"{print $1; exit}'); [ -n \"$dev\" ] && nmcli device disconnect \"$dev\""
        ]);
    }

    function forgetNetwork(ssid) {
        runAction("Forgetting " + ssid + "...", ["nmcli", "connection", "delete", "id", ssid]);
    }

    // Check Wi-Fi radio state
    Process {
        id: radioProc
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.wifiEnabled = this.text.trim() === "enabled";
                if (root.wifiEnabled) {
                    root.refresh(false);
                } else {
                    root.knownNetworks = [];
                    root.unknownNetworks = [];
                }
            }
        }
    }

    // Toggle Wi-Fi radio on/off
    Process {
        id: radioToggleProc
        onRunningChanged: {
            if (!running) {
                if (root.wifiEnabled) {
                    rescanDelay.restart();
                } else {
                    root.statusMsg = "";
                }
            }
        }
    }

    Timer {
        id: rescanDelay
        interval: 1200
        repeat: false
        onTriggered: {
            root.statusMsg = "";
            root.refresh(true);
        }
    }

    // Step 1: Fetch saved Wi-Fi profiles
    Process {
        id: savedProc
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const map = Object.create(null);
                const lines = this.text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = root.splitEscaped(lines[i]);
                    if (parts.length >= 2 && parts[1] === "802-11-wireless") {
                        map[parts[0]] = true;
                    }
                }
                root.savedSet = map;
                scanProc.command = ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", root.rescanMode];
                if (!scanProc.running) scanProc.running = true;
            }
        }
    }

    // Step 2: Fetch visible Wi-Fi networks
    Process {
        id: scanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                const bySsid = Object.create(null);
                const lines = this.text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = root.splitEscaped(lines[i]);
                    if (parts.length < 4) continue;
                    const inUse = parts[0] === "*";
                    const ssid = parts[1];
                    const sig = parseInt(parts[2]) || 0;
                    const sec = parts[3];
                    if (!ssid) continue;

                    if (!bySsid[ssid]) {
                        bySsid[ssid] = { ssid: ssid, signal: sig, inUse: inUse, security: sec };
                    } else {
                        if (inUse) bySsid[ssid].inUse = true;
                        if (sig > bySsid[ssid].signal) bySsid[ssid].signal = sig;
                    }
                }

                const known = [];
                const unknown = [];
                const keys = Object.keys(bySsid);
                for (let i = 0; i < keys.length; i++) {
                    const net = bySsid[keys[i]];
                    const isSaved = !!root.savedSet[net.ssid];
                    net.saved = isSaved;
                    if (net.inUse || isSaved) known.push(net);
                    else unknown.push(net);
                }

                known.sort((a, b) => {
                    if (a.inUse !== b.inUse) return a.inUse ? -1 : 1;
                    return b.signal - a.signal;
                });
                unknown.sort((a, b) => b.signal - a.signal);

                root.knownNetworks = known;
                root.unknownNetworks = unknown;
                if (root.statusMsg === "Scanning...") root.statusMsg = "";
            }
        }
    }

    // Connect / Disconnect / Forget worker
    Process {
        id: actionProc
        stdout: StdioCollector { id: actionOut }
        stderr: StdioCollector { id: actionErr }
        onRunningChanged: {
            if (!running) {
                const err = actionErr.text.trim();
                root.statusMsg = err.length > 0 ? err.split("\n")[0] : "";
                root.selectedSsid = "";
                root.refresh(false);
            }
        }
    }

    // Live Upload / Download speed from /proc/net/dev
    Process {
        id: speedProc
        command: ["cat", "/proc/net/dev"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let rx = 0;
                let tx = 0;
                for (let i = 2; i < lines.length; i++) {
                    const line = lines[i].trim();
                    const colonIdx = line.indexOf(":");
                    if (colonIdx === -1) continue;
                    const iface = line.slice(0, colonIdx).trim();
                    if (iface === "lo") continue;
                    const cols = line.slice(colonIdx + 1).trim().split(/\s+/);
                    if (cols.length >= 9) {
                        rx += parseFloat(cols[0]) || 0;
                        tx += parseFloat(cols[8]) || 0;
                    }
                }
                if (root.prevRx >= 0 && root.prevTx >= 0) {
                    root.downSpeed = root.formatSpeed(Math.max(0, rx - root.prevRx));
                    root.upSpeed = root.formatSpeed(Math.max(0, tx - root.prevTx));
                }
                root.prevRx = rx;
                root.prevTx = tx;
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active
        onTriggered: if (!speedProc.running) speedProc.running = true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // --- 1. TOP HEADER: Network | On-Off Slider | Settings ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Network"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                font.bold: true
                color: Theme.text
            }

            Text {
                visible: root.wifiEnabled
                text: "󰑐"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: refreshHover.containsMouse ? Theme.accent : Theme.muted
                MouseArea {
                    id: refreshHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.refresh(true)
                }
            }

            Item { Layout.fillWidth: true }

            // On-Off Pill Slider
            Rectangle {
                id: wifiSwitch
                implicitWidth: 34
                implicitHeight: 18
                radius: 9
                color: root.wifiEnabled ? Theme.accent : Theme.surface
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.wifiEnabled ? (parent.width - width - 2) : 2
                    color: root.wifiEnabled ? Theme.bg : Theme.muted
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.toggleWifi()
                }
            }

            Rectangle { width: 1; height: 14; color: Theme.surface }

            // Settings Gear (nm-connection-editor)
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
                        "if command -v nm-connection-editor >/dev/null; then exec nm-connection-editor; else exec ghostty -e nmtui; fi"])
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.surface
        }

        // Optional status / error line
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

        // --- 2. MIDDLE: Scrollable Networks Only (~4 items visible) ---
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.centerIn: parent
                visible: !root.wifiEnabled
                text: "Wi-Fi is turned off"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.muted
            }

            Flickable {
                id: listFlick
                anchors.fill: parent
                visible: root.wifiEnabled
                contentHeight: listCol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: listFlick.contentHeight > listFlick.height ? ScrollBar.AlwaysOn : ScrollBar.AsNeeded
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

                    // Connected + Saved Networks
                    Repeater {
                        model: root.knownNetworks
                        delegate: ColumnLayout {
                            id: knownItem
                            required property var modelData
                            readonly property bool isSelected: root.selectedSsid === modelData.ssid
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
                                        text: root.signalIcon(knownItem.modelData.signal)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize + 1
                                        color: knownItem.modelData.inUse ? Theme.accent : Theme.text
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText
                                        text: knownItem.modelData.ssid
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize
                                        font.bold: knownItem.modelData.inUse
                                        color: knownItem.modelData.inUse ? Theme.accent : Theme.text
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: knownItem.modelData.inUse ? "Connected" : (knownItem.modelData.signal + "%")
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 2
                                        color: knownItem.modelData.inUse ? Theme.accent : Theme.muted
                                    }
                                }

                                MouseArea {
                                    id: knownHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectedSsid = knownItem.isSelected ? "" : knownItem.modelData.ssid
                                }
                            }

                            // Action Buttons: Connect / Disconnect + Forget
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
                                        text: knownItem.modelData.inUse ? "Disconnect" : "Connect"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        font.bold: true
                                        color: Theme.bg
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (knownItem.modelData.inUse) root.disconnectNetwork(knownItem.modelData.ssid);
                                            else root.connectNetwork(knownItem.modelData.ssid);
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
                                        onClicked: root.forgetNetwork(knownItem.modelData.ssid)
                                    }
                                }
                            }
                        }
                    }

                    // Divider before Unknown Networks
                    Rectangle {
                        visible: root.unknownNetworks.length > 0 && root.knownNetworks.length > 0
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        Layout.bottomMargin: 2
                        height: 1
                        color: Theme.surface
                    }

                    // Unknown Networks
                    Repeater {
                        model: root.unknownNetworks
                        delegate: ColumnLayout {
                            id: unknownItem
                            required property var modelData
                            readonly property bool isSelected: root.selectedSsid === modelData.ssid
                            readonly property var network: isSelected && credentials.item
                                ? credentials.item.findNetwork(modelData.ssid) : null
                            onIsSelectedChanged: if (!isSelected) passInput.clear()
                            onNetworkChanged: if (!network) passInput.clear()

                            function connectSelected() {
                                if (!root.active || !isSelected) return;
                                if (!needsPassword) {
                                    root.connectNetwork(modelData.ssid);
                                } else if (!network) {
                                    Quickshell.execDetached(["ghostty", "-e", "nmtui", "connect"]);
                                } else {
                                    const secret = passInput.text;
                                    passInput.clear();
                                    passInput.focus = false;
                                    root.statusMsg = credentials.item.join(network, secret)
                                        ? "Connecting..." : "Check password or wait for connection";
                                }
                            }

                            readonly property bool needsPassword: modelData.security !== "" && modelData.security !== "--"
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
                                        text: root.signalIcon(unknownItem.modelData.signal)
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize + 1
                                        color: Theme.muted
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        textFormat: Text.PlainText
                                        text: unknownItem.modelData.ssid
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize
                                        color: Theme.text
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: unknownItem.needsPassword
                                        text: "󰌾"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 2
                                        color: Theme.muted
                                    }

                                    Text {
                                        text: unknownItem.modelData.signal + "%"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 2
                                        color: Theme.muted
                                    }
                                }

                                MouseArea {
                                    id: unknownHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.selectedSsid = unknownItem.isSelected ? "" : unknownItem.modelData.ssid;
                                        if (unknownItem.isSelected && unknownItem.network) {
                                            passInput.forceActiveFocus();
                                        }
                                    }
                                }
                            }

                            // Protected networks use the native backend or an external prompt.
                            RowLayout {
                                visible: unknownItem.isSelected
                                Layout.fillWidth: true
                                Layout.leftMargin: 8
                                Layout.rightMargin: 8
                                spacing: 6

                                Rectangle {
                                    visible: unknownItem.needsPassword && !!unknownItem.network
                                    Layout.fillWidth: true
                                    implicitHeight: 26
                                    radius: 8
                                    color: Theme.surface

                                    TextInput {
                                        id: passInput
                                        onActiveFocusChanged: {
                                            if (activeFocus) root.passwordEditor = passInput;
                                            else if (root.passwordEditor === passInput) root.passwordEditor = null;
                                        }
                                        Keys.onEscapePressed: root.selectedSsid = ""
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        verticalAlignment: TextInput.AlignVCenter
                                        echoMode: TextInput.Password
                                        color: Theme.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        clip: true
                                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                        onAccepted: unknownItem.connectSelected()
                                    }

                                    Text {
                                        visible: passInput.text.length === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.leftMargin: 8
                                        text: "Password..."
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        color: Theme.muted
                                    }
                                }

                                Rectangle {
                                    implicitWidth: unknownItem.network ? 68 : 110
                                    Layout.fillWidth: !unknownItem.network
                                    implicitHeight: 26
                                    radius: 8
                                    color: Theme.accent

                                    Text {
                                        anchors.centerIn: parent
                                        text: unknownItem.needsPassword && !unknownItem.network ? "Open nmtui" : "Connect"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSize - 1
                                        font.bold: true
                                        color: Theme.bg
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: unknownItem.connectSelected()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // --- 3. BOTTOM FOOTER: Fixed Upload | Download Speeds ---
        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.surface
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "↑ " + root.upSpeed
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                color: Theme.muted
            }

            Item { Layout.fillWidth: true }

            Rectangle { width: 1; height: 10; color: Theme.surface }

            Item { Layout.fillWidth: true }

            Text {
                text: "↓ " + root.downSpeed
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                color: Theme.muted
            }
        }
    }
}
