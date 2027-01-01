pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: panel
    spacing: 4
    property bool editing: false
    onEnabledChanged: if (!enabled) editing = false
    onEditingChanged: {
        if (editing) input.forceActiveFocus();
        else {
            input.focus = false;
            input.clear();
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            text: "To-do"
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            font.bold: true
        }
        Item { Layout.fillWidth: true }
        ClockButton {
            enabled: TodoService.ready
            caption: panel.editing ? "×" : "+"
            implicitHeight: 20
            implicitWidth: 24
            onClicked: panel.editing = !panel.editing
        }
    }
    Text {
        visible: !!TodoService.error
        text: TodoService.error
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 2
        color: Theme.text
        MouseArea {
            anchors.fill: parent
            enabled: TodoService.ready
            cursorShape: Qt.PointingHandCursor
            onClicked: TodoService.save(TodoService.tasks)
        }
    }
    Rectangle {
        visible: panel.editing
        Layout.fillWidth: true
        implicitHeight: 25
        radius: 7
        color: Theme.surface
        border.color: Theme.muted
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
            color: Theme.text
            onAccepted: {
                if (!TodoService.add(text)) return;
                panel.editing = false;
                Qt.callLater(list.positionViewAtEnd);
            }
            Keys.onEscapePressed: panel.editing = false
            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !input.text && !input.preeditText
                text: "New task…"
                font: input.font
                color: Theme.muted
            }
        }
    }
    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: TodoService.tasks
        Text {
            anchors.centerIn: parent
            visible: !list.count && TodoService.ready && !panel.editing
            text: "No tasks yet"
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }
        delegate: Item {
            id: row
            required property var modelData
            width: list.width
            height: Math.max(25, title.implicitHeight + 8)
            HoverHandler { id: hover }
            Rectangle {
                y: 6
                width: 13
                height: 13
                radius: 4
                color: row.modelData.done ? Theme.accent : "transparent"
                border.color: hover.hovered ? Theme.accent : Theme.muted
                Text {
                    anchors.centerIn: parent
                    text: "✓"
                    visible: row.modelData.done
                    color: Theme.bg
                    font.pixelSize: 11
                }
            }
            Text {
                id: title
                x: 19
                y: 5
                width: parent.width - 39
                text: row.modelData.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: row.modelData.done ? Theme.muted : Theme.text
                font.strikeout: row.modelData.done
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
            MouseArea {
                anchors.fill: parent
                anchors.rightMargin: 20
                cursorShape: Qt.PointingHandCursor
                onClicked: TodoService.toggle(row.modelData.id)
            }
            Text {
                anchors.right: parent.right
                width: 20
                height: 25
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: "×"
                visible: hover.hovered
                color: removeArea.containsMouse ? Theme.text : Theme.muted
                MouseArea {
                    id: removeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: TodoService.remove(row.modelData.id)
                }
            }
        }
    }
}
