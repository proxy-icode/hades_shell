import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "widgets"

PanelWindow {
    id: root
    required property LockScreen lockScreen
    Connections {
        target: root.lockScreen
        function onPrivateModeChanged() {
            if (!root.lockScreen.privateMode) return;
            root.activeMenu = "";
        }
    }
    required property var modelData
    screen: modelData
    WlrLayershell.namespace: "quickshell-system"

    anchors.top: true
    anchors.right: true
    margins.top: 6
    margins.right: 10

    color: "transparent"
    implicitWidth: 300
    implicitHeight: Theme.barHeight + 280
    exclusionMode: ExclusionMode.Ignore
    focusable: root.activeMenu !== ""

    readonly property var menuOrder: ["wifi", "bluetooth", "battery", "notifications"]
    property string activeMenu: "" // "", "wifi", "bluetooth", "battery", "notifications"
    property real swipeAccum: 0
    readonly property bool pointerInside: pillHover.hovered || popupHover.hovered

    function toggleMenu(name) {
        if (lockScreen.privateMode) return;
        swipeAccum = 0;
        activeMenu = (activeMenu === name) ? "" : name;
    }

    function stepMenu(dir) {
        const idx = menuOrder.indexOf(activeMenu);
        if (idx === -1) return;
        const next = Math.max(0, Math.min(menuOrder.length - 1, idx + dir));
        if (next !== idx) activeMenu = menuOrder[next];
    }

    Connections {
        target: NotifService
        function onOpenPanelRequested(output) {
            if (output !== root.screen || root.lockScreen.privateMode) return;
            root.swipeAccum = 0;
            root.activeMenu = "notifications";
        }
    }

    Timer {
        id: closeTimer
        interval: 800
        repeat: false
        running: root.activeMenu !== "" && !root.pointerInside && !wifiMenu.editingPassword
        onTriggered: root.activeMenu = ""
    }

    Timer {
        id: swipeCooldown
        interval: 350
        repeat: false
    }

    Timer {
        id: swipeReset
        interval: 250
        repeat: false
        onTriggered: root.swipeAccum = 0
    }

    mask: Region {
        item: pill
        Region { item: root.activeMenu !== "" ? popupHost : pill }
    }

    Rectangle {
        id: pill
        anchors.top: parent.top
        anchors.right: parent.right

        width: pillRow.implicitWidth + 24
        height: Theme.barHeight
        radius: height / 2
        color: Theme.bg
        border.color: Theme.surface
        border.width: 1

        HoverHandler { id: pillHover }

        RowLayout {
            id: pillRow
            anchors.centerIn: parent
            spacing: 10

            Network {
                onToggled: root.toggleMenu("wifi")
            }

            Rectangle { width: 1; height: 14; color: Theme.surface }

            Bluetooth {
                onToggled: root.toggleMenu("bluetooth")
            }

            Rectangle { width: 1; height: 14; color: Theme.surface }

            Battery {
                onToggled: root.toggleMenu("battery")
            }

            Rectangle { width: 1; height: 14; color: Theme.surface }

            NotificationBell {
                onToggled: root.toggleMenu("notifications")
            }
        }
    }

    Item {
        id: popupHost
        anchors.top: pill.bottom
        anchors.topMargin: 8
        anchors.right: pill.right
        width: 290
        height: root.activeMenu === "battery" ? batteryMenu.height : 256

        HoverHandler { id: popupHover }

        WifiMenu {
            id: wifiMenu
            anchors.fill: parent
            active: root.activeMenu === "wifi"
            enabled: active
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        BluetoothMenu {
            anchors.fill: parent
            active: root.activeMenu === "bluetooth"
            enabled: active
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        BatteryMenu {
            id: batteryMenu
            anchors.top: parent.top
            anchors.right: parent.right
            active: root.activeMenu === "battery"
            enabled: active
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        NotificationMenu {
            anchors.fill: parent
            active: root.activeMenu === "notifications"
            enabled: active
            opacity: active ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }

        Item {
            anchors.fill: parent
            z: 100
            visible: root.activeMenu !== ""

            WheelHandler {
                orientation: Qt.Horizontal
                acceptedDevices: PointerDevice.AllDevices
                onWheel: event => {
                    if (swipeCooldown.running) return;
                    const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x;
                    if (dx === 0) return;

                    root.swipeAccum += dx;
                    swipeReset.restart();

                    if (root.swipeAccum <= -60) {
                        root.stepMenu(1);
                        root.swipeAccum = 0;
                        swipeCooldown.restart();
                    } else if (root.swipeAccum >= 60) {
                        root.stepMenu(-1);
                        root.swipeAccum = 0;
                        swipeCooldown.restart();
                    }
                }
            }
        }
    }
}
