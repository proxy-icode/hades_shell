import QtQuick
import QtQuick.Layouts
import ".."

Rectangle {
    id: root
    property bool active: false

    radius: 16
    color: Theme.bg
    border.color: Theme.surface
    border.width: 1
    clip: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Header: Title + Clear + DND toggle
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Notifications"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                font.bold: true
                color: Theme.text
                Layout.fillWidth: true
            }

            Text {
                visible: NotifService.unreadCount > 0
                text: "Clear"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 1
                color: clearArea.containsMouse ? Theme.text : Theme.muted

                MouseArea {
                    id: clearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotifService.clearAll()
                }
            }

            // Single DND switch
            Rectangle {
                width: 34
                height: 18
                radius: 9
                color: NotifService.dnd ? Theme.accent : Theme.surface
                Behavior on color { ColorAnimation { duration: 140 } }

                Rectangle {
                    width: 14
                    height: 14
                    radius: 7
                    y: 2
                    x: NotifService.dnd ? 18 : 2
                    color: NotifService.dnd ? Theme.bg : Theme.text
                    Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotifService.dnd = !NotifService.dnd
                }
            }

            Text {
                text: NotifService.dnd ? "󰂛" : "󰂚"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                color: NotifService.dnd ? Theme.accent : Theme.muted
            }
        }

        // Scrollable body
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: contentCol.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: contentCol
                width: parent.width
                spacing: 6

                // Empty state
                Item {
                    visible: NotifService.unreadCount === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 160

                    Text {
                        anchors.centerIn: parent
                        text: NotifService.dnd ? "Do Not Disturb is on" : "All caught up"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        color: Theme.muted
                    }
                }

                // System notifications section (collapses automatically if empty)
                Text {
                    visible: NotifService.systemNotifications.length > 0
                    text: "System"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    font.bold: true
                    color: Theme.muted
                }

                Repeater {
                    model: NotifService.systemNotifications
                    delegate: NotifRow {}
                }

                // Divider only when both sections have items
                Rectangle {
                    visible: NotifService.systemNotifications.length > 0 && NotifService.appNotifications.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    Layout.topMargin: 2
                    Layout.bottomMargin: 2
                    color: Theme.surface
                }

                // App notifications section
                Text {
                    visible: NotifService.appNotifications.length > 0
                    text: "App notifications"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    font.bold: true
                    color: Theme.muted
                }

                Repeater {
                    model: NotifService.appNotifications
                    delegate: NotifRow {}
                }
            }
        }
    }

    component NotifRow: Rectangle {
        id: card
        required property var modelData
        readonly property var notif: modelData

        Layout.fillWidth: true
        implicitHeight: rowCol.implicitHeight + 12
        radius: 10
        color: rowHover.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(1, 1, 1, 0.04)
        border.color: Theme.surface
        border.width: 1

        MouseArea {
            id: rowHover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            anchors.topMargin: 6
            anchors.bottomMargin: 6
            spacing: 8

            ColumnLayout {
                id: rowCol
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: (card.notif.appName ? card.notif.appName + " · " : "") + (card.notif.summary || "Notification")
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    visible: (card.notif.body || "").length > 0
                    Layout.fillWidth: true
                    text: card.notif.body || ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                    color: Theme.muted
                }
            }

            // Trailing 'x' dismiss button
            Text {
                text: "×"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 3
                color: dismissArea.containsMouse ? Theme.text : Theme.muted
                Layout.alignment: Qt.AlignVCenter

                MouseArea {
                    id: dismissArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: NotifService.dismiss(card.notif)
                }
            }
        }
    }
}
