import Quickshell
import QtQuick
import QtQuick.Layouts
import ".."

RowLayout {
    id: root
    readonly property bool editing: todos.editing
    spacing: 10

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
    // --- Left Column: Month Calendar ---
    ColumnLayout {
        Layout.preferredWidth: 174
        Layout.maximumWidth: 174
        Layout.minimumWidth: 174
        Layout.fillHeight: true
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

    TodoPanel {
        id: todos
        Layout.preferredWidth: 175
        Layout.fillWidth: true
        Layout.fillHeight: true
    }
}
