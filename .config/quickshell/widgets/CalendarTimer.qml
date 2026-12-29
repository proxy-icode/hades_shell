import Quickshell
import Quickshell.Io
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

    // --- Timer State ---
    property int remainingSeconds: 0
    property bool timerRunning: false
    property bool alarmRinging: false
    property int alarmLoopsLeft: 0

    function formatTimer(totalSec) {
        const h = Math.floor(totalSec / 3600);
        const m = Math.floor((totalSec % 3600) / 60);
        const s = totalSec % 60;
        const pad = n => (n < 10 ? "0" + n : "" + n);
        return pad(h) + ":" + pad(m) + ":" + pad(s);
    }

    Timer {
        interval: 1000
        running: root.timerRunning
        repeat: true
        onTriggered: {
            if (root.remainingSeconds > 1) {
                root.remainingSeconds -= 1;
            } else {
                root.remainingSeconds = 0;
                root.timerRunning = false;
                root.alarmRinging = true;
                root.alarmLoopsLeft = 5;
                alarmProc.running = true;
                Quickshell.execDetached(["notify-send", "-a", "Timer", "Timer Finished", "Your countdown has ended."]);
            }
        }
    }

    Process {
        id: alarmProc
        command: ["pw-play", "/usr/share/sounds/freedesktop/stereo/alarm-clock-elapsed.oga"]
        onExited: {
            if (root.alarmRinging && root.alarmLoopsLeft > 1) {
                root.alarmLoopsLeft -= 1;
                alarmRepeatTimer.restart();
            } else {
                root.alarmRinging = false;
                root.alarmLoopsLeft = 0;
            }
        }
    }

    Timer {
        id: alarmRepeatTimer
        interval: 300
        repeat: false
        onTriggered: {
            if (root.alarmRinging) alarmProc.running = true;
        }
    }

    // --- Left Column: Month Calendar ---
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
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

    // --- Right Column: Timer ---
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.preferredWidth: 140
        spacing: 6

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "Timer"
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            font.bold: true
            color: Theme.muted
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: root.formatTimer(root.remainingSeconds)
            font.family: Theme.fontFamily
            font.pixelSize: 20
            font.bold: true
            color: root.timerRunning ? Theme.accent : Theme.text
        }

        // Quick-add preset pills (+1m, +5m, +15m)
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 4

            Repeater {
                model: [
                    { label: "+1m", sec: 60 },
                    { label: "+5m", sec: 300 },
                    { label: "+15m", sec: 900 }
                ]
                delegate: Rectangle {
                    required property var modelData
                    implicitWidth: presetText.implicitWidth + 10
                    implicitHeight: 18
                    radius: 9
                    color: presetHover.hovered ? Theme.accent : Theme.surface
                    HoverHandler { id: presetHover }

                    Text {
                        id: presetText
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 3
                        color: presetHover.hovered ? Theme.bg : Theme.text
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.remainingSeconds += modelData.sec
                    }
                }
            }
        }

        // Start / Pause | Cancel
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 8

            Text {
                text: root.timerRunning ? "Pause" : "Start"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                font.bold: true
                color: (root.remainingSeconds > 0)
                    ? (startHover.hovered ? Theme.accent : Theme.text)
                    : Theme.muted
                HoverHandler { id: startHover }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (root.remainingSeconds > 0) {
                            root.timerRunning = !root.timerRunning;
                        }
                    }
                }
            }

            Rectangle { width: 1; height: 12; color: Theme.surface }

            Text {
                text: "Cancel"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                color: cancelHover.hovered ? "#f38ba8" : Theme.muted
                HoverHandler { id: cancelHover }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -4
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.timerRunning = false;
                        root.remainingSeconds = 0;
                        root.alarmRinging = false;
                        root.alarmLoopsLeft = 0;
                        alarmRepeatTimer.stop();
                        alarmProc.running = false;
                    }
                }
            }
        }
    }
}
