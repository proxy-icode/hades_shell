import QtQuick
import ".."

Rectangle {
    id: button
    property string caption
    property bool selected: false
    signal clicked()
    implicitWidth: label.implicitWidth + 12
    implicitHeight: 23
    opacity: enabled ? 1 : 0.45
    radius: 8
    color: selected ? Theme.accent : Theme.surface
    Text {
        id: label
        anchors.centerIn: parent
        text: button.caption
        font.family: Theme.fontFamily
        font.pixelSize: 11
        color: button.selected ? Theme.bg : Theme.text
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: button.clicked()
    }
}
