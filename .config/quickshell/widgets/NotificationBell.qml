import QtQuick
import ".."

Item {
    id: root
    signal toggled()

    implicitWidth: 20
    implicitHeight: 20

    Text {
        anchors.centerIn: parent
        text: NotifService.dnd ? "󰂛" : "󰂚"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize + 2
        color: NotifService.dnd
            ? Theme.muted
            : (NotifService.unreadCount > 0 ? Theme.accent : Theme.text)
    }

    // Unread indicator dot
    Rectangle {
        visible: NotifService.unreadCount > 0 && !NotifService.dnd
        width: 6
        height: 6
        radius: 3
        color: Theme.accent
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 1
        anchors.rightMargin: 1
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
