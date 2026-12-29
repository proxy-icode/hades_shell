import Quickshell.Hyprland
import QtQuick
import ".."

Item {
    id: root

    readonly property int visibleSlots: 5
    readonly property int slotSize: 22
    readonly property int slotSpacing: 6
    readonly property int step: slotSize + slotSpacing

    implicitWidth: visibleSlots * slotSize + (visibleSlots - 1) * slotSpacing
    implicitHeight: slotSize
    clip: true

    readonly property int activeId: Hyprland.focusedWorkspace?.id ?? 1

    readonly property int maxWs: {
        let m = Math.max(visibleSlots, activeId);
        for (const w of Hyprland.workspaces.values) {
            if (w && w.id > m) m = w.id;
        }
        return m;
    }

    property int windowStart: 1

    function syncWindow() {
        let start = windowStart;
        if (activeId > start + visibleSlots - 1) {
            start = activeId - visibleSlots + 1;
        } else if (activeId < start) {
            start = activeId;
        }
        const maxStart = Math.max(1, maxWs - visibleSlots + 1);
        windowStart = Math.max(1, Math.min(start, maxStart));
    }

    onActiveIdChanged: syncWindow()
    onMaxWsChanged: syncWindow()
    Component.onCompleted: syncWindow()

    Timer {
        id: wheelCooldown
        interval: 150
        repeat: false
    }

    // Vertical scroll, horizontal thumb wheel, and two-finger swipe
    WheelHandler {
        acceptedDevices: PointerDevice.AllDevices
        property real accum: 0

        onWheel: event => {
            if (wheelCooldown.running) return;
            const dx = event.angleDelta.x;
            const dy = event.angleDelta.y;
            const delta = Math.abs(dx) > Math.abs(dy) ? dx : dy;
            if (delta === 0) return;

            if ((accum > 0 && delta < 0) || (accum < 0 && delta > 0)) accum = 0;
            accum += delta;
            if (Math.abs(accum) < 120) return;

            if (accum < 0) {
                Hyprland.dispatch('hl.dsp.focus({ workspace = "r+1" })');
            } else if (root.activeId > 1) {
                Hyprland.dispatch('hl.dsp.focus({ workspace = "r-1" })');
            }
            accum = 0;
            wheelCooldown.restart();
            event.accepted = true;
        }
    }

    Row {
        spacing: root.slotSpacing
        y: 0
        x: -(root.windowStart - 1) * root.step

        Behavior on x {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        Repeater {
            model: root.maxWs

            Rectangle {
                required property int index
                readonly property int wsId: index + 1
                readonly property bool isActive: root.activeId === wsId
                readonly property bool isOccupied: Hyprland.workspaces.values.some(w => w.id === wsId)

                width: root.slotSize
                height: root.slotSize
                radius: width / 2
                color: isActive
                    ? Theme.accent
                    : (isOccupied ? Theme.surface : (wsHover.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"))

                Behavior on color { ColorAnimation { duration: 150 } }

                Text {
                    anchors.centerIn: parent
                    text: wsId
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: isActive
                    color: isActive ? Theme.bg : (isOccupied ? Theme.text : Theme.muted)
                }

                MouseArea {
                    id: wsHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Hyprland.dispatch('hl.dsp.focus({ workspace = ' + wsId + ' })')
                }
            }
        }
    }
}
