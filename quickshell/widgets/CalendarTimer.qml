import Quickshell
import "../Schedule.js" as Schedule
import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
    id: root
    spacing: 12

    // --- Calendar State ---
    property date today: new Date()
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth() // 0-11

    readonly property var monthNames: [
        "Jan", "Feb", "Mar", "Apr", "May", "Jun",
        "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"
    ]

    readonly property var calendarCells: {
        const firstDay = new Date(viewYear, viewMonth, 1);
        const startOffset = (firstDay.getDay() + 6) % 7; // Monday = 0
        const daysInMonth = new Date(viewYear, viewMonth + 1, 0).getDate();
        const daysInPrev = new Date(viewYear, viewMonth, 0).getDate();

        const cells = [];
        for (let i = startOffset - 1; i >= 0; i--) {
            cells.push({ day: daysInPrev - i, current: false, isToday: false });
        }
        const isCurrentMonth = (viewYear === today.getFullYear() && viewMonth === today.getMonth());
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({ day: d, current: true, isToday: isCurrentMonth && d === today.getDate() });
        }
        let nextDay = 1;
        while (cells.length < 42) {
            cells.push({ day: nextDay++, current: false, isToday: false });
        }
        return cells;
    }

    function shiftMonth(delta) {
        let m = viewMonth + delta;
        let y = viewYear;
        if (m < 0) { m = 11; y -= 1; }
        else if (m > 11) { m = 0; y += 1; }
        viewMonth = m;
        viewYear = y;
    }

    property int mode: 0
    function showActivity() { mode = ClockService.remaining ? 0 : 1; }
    SystemClock {
        precision: SystemClock.Minutes
        onDateChanged: {
            if (date.toDateString() === root.today.toDateString()) return;
            const follow = root.viewMonth === root.today.getMonth() && root.viewYear === root.today.getFullYear();
            root.today = date;
            if (follow) {
                root.viewMonth = date.getMonth();
                root.viewYear = date.getFullYear();
            }
        }
    }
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
        ClockButton { caption: "‹ Stopwatch"; onClicked: root.mode = 1 }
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
                text: "Lap " + (ClockService.laps.length-index) + "   " + Schedule.duration(Math.floor(modelData/1000)) + "." + String(modelData%1000).padStart(3,"0")
            }
        }
    }

    // --- Left Column: Month Calendar ---
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: root.mode < 2
        Layout.preferredWidth: 196
        spacing: 4

        // Month Header + Arrows
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
                text: root.monthNames[root.viewMonth] + " " + root.viewYear
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                font.bold: true
                color: Theme.text

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.today = new Date();
                        root.viewYear = root.today.getFullYear();
                        root.viewMonth = root.today.getMonth();
                    }
                }
            }

            Item { Layout.fillWidth: true }

            Repeater {
                model: [
                    { glyph: "‹", delta: -1 },
                    { glyph: "›", delta: 1 }
                ]
                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: 18
                    implicitHeight: 18
                    radius: 9
                    color: navHover.hovered ? Theme.surface : "transparent"
                    HoverHandler { id: navHover }

                    Text {
                        anchors.centerIn: parent
                        text: modelData.glyph
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: Theme.muted
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.shiftMonth(modelData.delta)
                    }
                }
            }
        }

        // Weekday Labels
        Grid {
            Layout.fillWidth: true
            columns: 7
            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]
                delegate: Text {
                    required property string modelData
                    width: parent.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                    font.bold: true
                    color: Theme.muted
                }
            }
        }

        // 7x6 Day Grid
        Grid {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 7

            Repeater {
                model: root.calendarCells
                delegate: Item {
                    required property var modelData
                    width: parent.width / 7
                    height: 17

                    Rectangle {
                        anchors.centerIn: parent
                        width: 17
                        height: 17
                        radius: 8.5
                        color: modelData.isToday ? Theme.accent : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: modelData.day
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 3
                            font.bold: modelData.isToday
                            color: modelData.isToday
                                ? Theme.bg
                                : (modelData.current ? Theme.text : Qt.rgba(1, 1, 1, 0.22))
                        }
                    }
                }
            }
        }
    }

    // Divider
    Rectangle {
        Layout.fillHeight: true
        Layout.topMargin: 4
        Layout.bottomMargin: 4
        implicitWidth: 1
        color: Theme.surface
    }

    ColumnLayout {
        visible: root.mode < 2
        Layout.fillWidth: true
        Layout.preferredWidth: 140
        spacing: 12
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            Repeater {
                model: ["Timer","Watch","Alarm"]
                ClockButton { implicitHeight: 26;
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
            font.pixelSize: 23
        }
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            visible: root.mode === 0
            Repeater {
                model: [1,5,15]
                ClockButton { implicitHeight: 26;
                    required property int modelData
                    caption: "+" + modelData + "m"
                    onClicked: ClockService.add(modelData*60)
                }
            }
        }
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            visible: root.mode === 1
            ClockButton { implicitHeight: 26; caption: "Lap"; onClicked: ClockService.lap() }
            ClockButton { implicitHeight: 26; caption: "Laps " + ClockService.laps.length; onClicked: root.mode = 3 }
        }
        RowLayout {
            spacing: 6
            Layout.alignment: Qt.AlignHCenter
            ClockButton { implicitHeight: 26;
                caption: (root.mode === 0 ? ClockService.deadline : ClockService.started) ? "Pause" : "Start"
                selected: true
                onClicked: root.mode === 0 ? ClockService.toggleTimer() : ClockService.toggleWatch()
            }
            ClockButton { implicitHeight: 26;
                caption: "Reset"
                onClicked: {
                    if (root.mode === 0) { ClockService.deadline = 0; ClockService.paused = 0; }
                    else ClockService.resetWatch();
                }
            }
        }
    }
}
