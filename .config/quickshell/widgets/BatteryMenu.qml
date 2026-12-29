import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: root
    property bool active: false

    width: 290
    height: statusMsg.length > 0 ? 232 : 212
    radius: 18
    color: Theme.bg
    border.color: Theme.surface
    border.width: 1
    clip: true

    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    property string batStatus: "Unknown"
    property int capacity: 0
    property int healthPct: -1
    property int cycleCount: -1
    property real watts: 0
    property string timeLabel: ""
    property bool caffeineEnabled: false
    property bool conservationSupported: false
    property bool conservationWritable: false
    property bool conservationEnabled: false
    property string currentProfile: ""
    property string statusMsg: ""

    readonly property int profileIndex: {
        if (currentProfile === "power-saver") return 0;
        if (currentProfile === "balanced") return 1;
        if (currentProfile === "performance") return 2;
        return -1;
    }

    readonly property string wattText: {
        if (batStatus === "Charging") return "+" + watts.toFixed(1) + "W";
        if (batStatus === "Discharging") return "-" + watts.toFixed(1) + "W";
        return watts > 0.1 ? watts.toFixed(1) + "W" : "0.0W";
    }

    onActiveChanged: {
        if (active) {
            statusMsg = "";
            refresh();
        }
    }

    function formatDuration(hours) {
        if (!isFinite(hours) || hours <= 0 || hours > 99) return "";
        const totalMins = Math.round(hours * 60);
        const h = Math.floor(totalMins / 60);
        const m = totalMins % 60;
        if (h === 0) return m + "m";
        return h + "h " + m + "m";
    }

    function refresh() {
        if (!infoProc.running) infoProc.running = true;
    }

    function toggleConservation() {
        if (!conservationSupported) return;
        if (!conservationWritable) {
            statusMsg = "Needs udev/chmod permission on conservation_mode";
            return;
        }
        const next = !conservationEnabled;
        conservationEnabled = next;
        statusMsg = "";
        consProc.command = [
            "sh", "-c",
            "f=$(ls /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode 2>/dev/null | head -n1); [ -n \"$f\" ] && echo \"$1\" > \"$f\"",
            "_", next ? "1" : "0"
        ];
        consProc.running = true;
    }

    function setProfile(prof) {
        if (currentProfile === prof) return;
        currentProfile = prof;
        statusMsg = "";
        profileProc.command = ["powerprofilesctl", "set", prof];
        profileProc.running = true;
    }

    // Background idle/sleep inhibitor while Caffeine Mode is ON (persists when popup closes)
    Process {
        id: caffeineProc
        running: root.caffeineEnabled
        command: ["systemd-inhibit", "--what=idle:sleep", "--who=Quickshell", "--why=Caffeine Mode", "sleep", "infinity"]
    }

    // Conservation mode writer
    Process {
        id: consProc
        stderr: StdioCollector { id: consErr }
        onRunningChanged: {
            if (!running) {
                const err = consErr.text.trim();
                if (err.length > 0) root.statusMsg = err.split("\n")[0];
                root.refresh();
            }
        }
    }

    // Power profile writer
    Process {
        id: profileProc
        stderr: StdioCollector { id: profErr }
        onRunningChanged: {
            if (!running) {
                const err = profErr.text.trim();
                if (err.length > 0) root.statusMsg = err.split("\n")[0];
                root.refresh();
            }
        }
    }

    // Poll battery stats, wattage, health, cycles, conservation mode, and active profile
    Process {
        id: infoProc
        command: [
            "sh", "-c",
            "b=$(ls -d /sys/class/power_supply/BAT* 2>/dev/null | head -n1); [ -z \"$b\" ] && echo NONE && exit 0; st=$(cat \"$b/status\" 2>/dev/null); cap=$(cat \"$b/capacity\" 2>/dev/null); cyc=$(cat \"$b/cycle_count\" 2>/dev/null); if [ -f \"$b/energy_now\" ]; then now=$(cat \"$b/energy_now\"); full=$(cat \"$b/energy_full\"); des=$(cat \"$b/energy_full_design\"); if [ -f \"$b/power_now\" ]; then rate=$(cat \"$b/power_now\"); else c=$(cat \"$b/current_now\" 2>/dev/null); v=$(cat \"$b/voltage_now\" 2>/dev/null); rate=$(( (${c:-0} * ${v:-0}) / 1000000 )); fi; uw=$rate; else now=$(cat \"$b/charge_now\" 2>/dev/null); full=$(cat \"$b/charge_full\" 2>/dev/null); des=$(cat \"$b/charge_full_design\" 2>/dev/null); rate=$(cat \"$b/current_now\" 2>/dev/null); v=$(cat \"$b/voltage_now\" 2>/dev/null); uw=$(( (${rate:-0} * ${v:-0}) / 1000000 )); fi; cmf=$(ls /sys/bus/platform/drivers/ideapad_acpi/*/conservation_mode 2>/dev/null | head -n1); if [ -n \"$cmf\" ]; then cm=$(cat \"$cmf\" 2>/dev/null); [ -w \"$cmf\" ] && cmw=1 || cmw=0; else cm=NA; cmw=0; fi; prof=$(powerprofilesctl get 2>/dev/null); echo \"$st|$cap|$cyc|$now|$full|$des|$rate|$uw|$cm|$cmw|$prof\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim();
                if (!raw || raw === "NONE") return;
                const p = raw.split("|");
                if (p.length < 11) return;

                const st = p[0];
                const cap = parseInt(p[1]) || 0;
                const cyc = (p[2] !== "" && !isNaN(parseInt(p[2]))) ? parseInt(p[2]) : -1;
                const now = parseFloat(p[3]) || 0;
                const full = parseFloat(p[4]) || 0;
                const des = parseFloat(p[5]) || 0;
                const rate = Math.abs(parseFloat(p[6]) || 0);
                const uw = Math.abs(parseFloat(p[7]) || 0);
                const cm = p[8];
                const cmw = p[9] === "1";
                const prof = p[10].trim();

                root.batStatus = st;
                root.capacity = cap;
                root.cycleCount = cyc;
                root.healthPct = (full > 0 && des > 0) ? Math.min(100, Math.round((full / des) * 100)) : -1;
                root.watts = uw / 1000000.0;
                root.conservationSupported = cm !== "NA";
                root.conservationWritable = cmw;
                root.conservationEnabled = cm === "1";
                root.currentProfile = prof;

                if (st === "Charging") {
                    const dur = rate > 0 ? root.formatDuration((full - now) / rate) : "";
                    root.timeLabel = dur ? ("(" + dur + " to full)") : "(Charging)";
                } else if (st === "Discharging") {
                    const dur = rate > 0 ? root.formatDuration(now / rate) : "";
                    root.timeLabel = dur ? ("(" + dur + " left)") : "(Discharging)";
                } else if (st === "Full") {
                    root.timeLabel = "(Full)";
                } else if (st === "Not charging") {
                    root.timeLabel = root.conservationEnabled ? "(Capped)" : "(Plugged in)";
                } else {
                    root.timeLabel = "";
                }
            }
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.active
        onTriggered: root.refresh()
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 9

        // --- 1. HEADER: Battery (Time Est.) | Live Wattage ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Battery"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                font.bold: true
                color: Theme.text
            }

            Text {
                visible: root.timeLabel.length > 0
                text: root.timeLabel
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                color: Theme.muted
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Item {
                visible: root.timeLabel.length === 0
                Layout.fillWidth: true
            }

            Text {
                text: root.wattText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                font.bold: true
                color: root.batStatus === "Charging"
                    ? Theme.accent
                    : (root.batStatus === "Discharging" ? Theme.text : Theme.muted)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.surface
        }

        // --- 2. BATTERY HEALTH + CYCLE COUNT ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: "Battery Health"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.text
            }

            Item { Layout.fillWidth: true }

            Text {
                text: (root.healthPct >= 0 ? (root.healthPct + "%") : "--")
                    + (root.cycleCount >= 0 ? (" · " + root.cycleCount + " cycles") : "")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                color: Theme.muted
            }
        }

        // --- 3. CAFFEINE MODE ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "󰅶"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                color: root.caffeineEnabled ? Theme.accent : Theme.muted
            }

            Text {
                text: "Caffeine Mode"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.text
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: 34
                implicitHeight: 18
                radius: 9
                color: root.caffeineEnabled ? Theme.accent : Theme.surface
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.caffeineEnabled ? (parent.width - width - 2) : 2
                    color: root.caffeineEnabled ? Theme.bg : Theme.muted
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.caffeineEnabled = !root.caffeineEnabled
                }
            }
        }

        // --- 4. CONSERVATION MODE ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            opacity: root.conservationSupported ? 1.0 : 0.45

            Text {
                text: "󰂄"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                color: root.conservationEnabled ? Theme.accent : Theme.muted
            }

            Text {
                text: "Conservation Mode"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.text
            }

            Item { Layout.fillWidth: true }

            Rectangle {
                implicitWidth: 34
                implicitHeight: 18
                radius: 9
                color: root.conservationEnabled ? Theme.accent : Theme.surface
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: root.conservationEnabled ? (parent.width - width - 2) : 2
                    color: root.conservationEnabled ? Theme.bg : Theme.muted
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: root.conservationSupported ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: root.toggleConservation()
                }
            }
        }

        // Optional inline feedback message
        Text {
            visible: root.statusMsg.length > 0
            Layout.fillWidth: true
            text: root.statusMsg
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
            color: Theme.accent
            elide: Text.ElideRight
        }

        Item { Layout.fillHeight: true }

        // --- 5. POWER PROFILE SEGMENTED BAR (Power Saver | Balanced | Performance) ---
        Rectangle {
            id: profileBar
            Layout.fillWidth: true
            implicitHeight: 34
            radius: 12
            color: Theme.surface
            opacity: root.profileIndex >= 0 ? 1.0 : 0.45

            // Sliding active pill
            Rectangle {
                visible: root.profileIndex >= 0
                width: (parent.width - 6) / 3
                height: parent.height - 6
                y: 3
                x: 3 + root.profileIndex * ((parent.width - 6) / 3)
                radius: 9
                color: Theme.accent
                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 0

                Repeater {
                    model: [
                        { id: "power-saver", icon: "󰌪" },
                        { id: "balanced",    icon: "󰗑" },
                        { id: "performance", icon: "󰓅" }
                    ]
                    delegate: Item {
                        required property var modelData
                        readonly property bool isActive: root.currentProfile === modelData.id
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize + 4
                            color: isActive ? Theme.bg : (segHover.containsMouse ? Theme.text : Theme.muted)
                        }

                        MouseArea {
                            id: segHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setProfile(modelData.id)
                        }
                    }
                }
            }
        }
    }
}
