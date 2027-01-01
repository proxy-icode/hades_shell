import Quickshell
import Quickshell.Wayland
import QtQuick
import "widgets"

PanelWindow {
    required property var modelData
    screen: modelData
    WlrLayershell.namespace: "quickshell-workspaces"

    anchors {
        top: true
        left: true
    }
    margins {
        top: 6
        left: 12
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: pill.implicitWidth
    implicitHeight: Theme.barHeight

    Rectangle {
        id: pill
        anchors.fill: parent
        implicitWidth: ws.implicitWidth + 20
        height: Theme.barHeight
        radius: height / 2
        color: Theme.bg
        border.color: Theme.surface
        border.width: 1

        Workspaces {
            id: ws
            anchors.centerIn: parent
        }
    }
}
