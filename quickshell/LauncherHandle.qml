import Quickshell
import Quickshell.Wayland
import QtQuick

// Only this small bottom strip accepts input while the drawer is closed.
PanelWindow {
    id: handle
    required property Launcher drawer
    screen: drawer.modelData
    visible: !drawer.opened && !drawer.lockScreen.privateMode
    anchors.bottom: true
    implicitWidth: 140
    implicitHeight: 16
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "quickshell-launcher-handle"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 3
        anchors.horizontalCenter: parent.horizontalCenter
        width: chinHover.hovered ? 124 : 104
        height: chinHover.hovered ? 6 : 4
        radius: height / 2
        color: chinHover.hovered ? Theme.accent : Theme.muted
        opacity: chinHover.hovered ? 0.9 : 0.45

        Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }

    HoverHandler { id: chinHover }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: handle.drawer.openLauncher("all")
    }
}
