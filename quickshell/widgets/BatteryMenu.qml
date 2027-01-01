import Quickshell
import QtQuick.Controls
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: root
    property bool active: false

    width: 290
    height: statusMsg.length > 0 ? 242 : 222
    radius: 18
    color: Theme.bg
    border.color: Theme.surface
    border.width: 1
    clip: true

    Behavior on height { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

    readonly property var battery: BatteryService.battery
    readonly property string batStatus: BatteryService.status
    readonly property real watts: BatteryService.watts
    readonly property real healthPct: BatteryService.health
    readonly property int cycleCount: BatteryService.sample?.cycles ?? -1
    readonly property string estimate: formatDuration((BatteryService.charging ? battery?.timeToFull : battery?.timeToEmpty) / 3600)
    readonly property string timeLabel: batStatus + ((BatteryService.charging || BatteryService.discharging) && estimate ? " · " + estimate : "")
    readonly property bool conservationSupported: BatteryService.control.kind !== "none"
    readonly property bool conservationEnabled: BatteryService.enabled
    readonly property string statusMsg: BatteryService.error
    readonly property int profileIndex: BatteryService.profiles.indexOf(BatteryService.profile)
    onActiveChanged: if (active) BatteryService.refresh()
    Timer { running: root.active; interval: 5000; repeat: true; onTriggered: BatteryService.refresh() }

    readonly property string wattText: {
        if (watts < 0) return "— W";
        if (batStatus === "Charging") return "+" + watts.toFixed(1) + "W";
        if (batStatus === "Discharging") return "-" + watts.toFixed(1) + "W";
        return watts > 0.1 ? watts.toFixed(1) + "W" : "0.0W";
    }

    function formatDuration(hours) {
        if (!isFinite(hours) || hours <= 0 || hours > 99) return "";
        const totalMins = Math.round(hours * 60);
        const h = Math.floor(totalMins / 60);
        const m = totalMins % 60;
        if (h === 0) return m + "m";
        return h + "h " + m + "m";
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
                text: BatteryService.packs.length > 1 ? BatteryService.physical.nativePath + " Health" : "Battery Health"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                color: Theme.text
            }

            Item { Layout.fillWidth: true }

            Text {
                text: (root.healthPct >= 0 ? (root.healthPct.toFixed(2) + "%") : "--")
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
                color: BatteryService.caffeine ? Theme.accent : Theme.muted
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
                color: BatteryService.caffeine ? Theme.accent : Theme.surface
                Behavior on color { ColorAnimation { duration: 150 } }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    anchors.verticalCenter: parent.verticalCenter
                    x: BatteryService.caffeine ? (parent.width - width - 2) : 2
                    color: BatteryService.caffeine ? Theme.bg : Theme.muted
                    Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: BatteryService.caffeine = !BatteryService.caffeine
                }
            }
        }

        // --- 4. CONSERVATION MODE ---
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            visible: root.conservationSupported
            opacity: BatteryService.busy ? 0.55 : 1

            Text {
                text: "󰂄"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                color: root.conservationEnabled ? Theme.accent : Theme.muted
            }

            Text {
                text: BatteryService.control.kind === "lenovo" ? "Conservation Mode" : "Charge limit " + (root.conservationEnabled ? BatteryService.control.value : BatteryService.limit) + "%"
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
                    onClicked: BatteryService.toggle()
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
            implicitHeight: 42
            radius: 12
            color: Theme.surface
            opacity: root.profileIndex >= 0 ? 1.0 : 0.45

            // Sliding active pill
            Rectangle {
                visible: root.profileIndex >= 0
                width: (parent.width - 6) / BatteryService.profiles.length
                height: parent.height - 6
                y: 3
                x: 3 + root.profileIndex * ((parent.width - 6) / BatteryService.profiles.length)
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
                    ].slice(0, BatteryService.profiles.length)
                    delegate: Item {
                        required property var modelData
                        required property int index
                        readonly property bool isActive: root.profileIndex === index
                        ToolTip.visible: segHover.containsMouse
                        ToolTip.text: ["Power Saver", "Balanced", "Performance"][index]
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize + 10
                            color: isActive ? Theme.bg : (segHover.containsMouse ? Theme.text : Theme.muted)
                        }

                        MouseArea {
                            id: segHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: BatteryService.setProfile(index)
                        }
                    }
                }
            }
        }
    }
}
