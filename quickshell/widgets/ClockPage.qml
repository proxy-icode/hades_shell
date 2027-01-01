import Quickshell
import "../Schedule.js" as Schedule
import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
    id: root
    spacing: 8

    property int mode: 0
    function showActivity() {
        mode = ClockService.remaining ? 0 : 1;
    }

    readonly property bool editing: mode === 2 && alarms.editing !== -2
    onEnabledChanged: if (!enabled)
        alarms.editing = -2

    AlarmPanel {
        id: alarms
        visible: root.mode === 2
        Layout.fillWidth: true
        Layout.fillHeight: true
        onBack: root.mode = 0
    }
    ColumnLayout {
        visible: root.mode === 3
        Layout.fillWidth: true
        Layout.fillHeight: true
        ClockButton {
            caption: "‹ Stopwatch"
            onClicked: root.mode = 1
        }
        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: ClockService.laps
            delegate: Text {
                required property int index
                required property real modelData
                color: Theme.text
                font.family: Theme.fontFamily
                text: "Lap " + (ClockService.laps.length - index) + "   " + Schedule.duration(Math.floor(modelData / 1000)) + "." + String(modelData % 1000).padStart(3, "0")
            }
        }
    }

    ColumnLayout {
        visible: root.mode < 2
        Layout.fillWidth: false
        Layout.alignment: Qt.AlignCenter
        spacing: 8
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            Repeater {
                model: ["Timer", "Stopwatch", "Alarms"]
                ClockButton {
                    implicitHeight: 26
                    required property int index
                    required property string modelData
                    caption: modelData
                    selected: root.mode === index
                    onClicked: root.mode = index
                }
            }
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: Schedule.duration(root.mode === 0 ? ClockService.remaining : ClockService.seconds)
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: 32
        }
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            visible: root.mode === 0
            Repeater {
                model: [1, 5, 15]
                ClockButton {
                    implicitHeight: 26
                    required property int modelData
                    caption: "+" + modelData + "m"
                    onClicked: ClockService.add(modelData * 60)
                }
            }
        }
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            visible: root.mode === 1
            ClockButton {
                implicitHeight: 26
                enabled: !!ClockService.started
                caption: "Lap"
                onClicked: ClockService.lap()
            }
            ClockButton {
                implicitHeight: 26
                enabled: ClockService.laps.length > 0
                caption: "Laps " + ClockService.laps.length
                onClicked: root.mode = 3
            }
        }
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            ClockButton {
                implicitHeight: 26
                enabled: root.mode === 1 || ClockService.remaining > 0
                caption: (root.mode === 0 ? ClockService.deadline : ClockService.started) ? "Pause" : "Start"
                selected: true
                onClicked: root.mode === 0 ? ClockService.toggleTimer() : ClockService.toggleWatch()
            }
            ClockButton {
                implicitHeight: 26
                enabled: root.mode === 0 ? ClockService.remaining > 0 : !!(ClockService.started || ClockService.elapsed)
                caption: "Reset"
                onClicked: {
                    if (root.mode === 0) {
                        ClockService.deadline = 0;
                        ClockService.paused = 0;
                    } else
                        ClockService.resetWatch();
                }
            }
        }
    }
}
