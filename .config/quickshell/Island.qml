import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import "widgets"

PanelWindow {
    id: root
    required property var modelData
    screen: modelData

    anchors.top: true
    margins.top: 6

    color: "transparent"
    implicitWidth: 400
    implicitHeight: 228
    exclusiveZone: Theme.barHeight

    property string stateMode: "idle"
    property int activePage: 0 // 0 = media, 1 = system stats, 2 = calendar & timer
    property real swipeAccum: 0
    readonly property bool isExpanded: stateMode === "expanded"
    readonly property bool showingToast: !isExpanded && NotifService.latestToast !== null
    readonly property bool hasLiveTimer: calTimer.remainingSeconds > 0

    // Cached so text doesn't flash empty during the fade-out animation
    property string toastLabel: ""
    property bool toastIsSystem: false

    mask: Region { item: pill }

    function launchBtop() {
        root.stateMode = "idle";
        Quickshell.execDetached(["ghostty", "--class=floating.btop", "-e", "btop"]);
    }

    function formatCompactTimer(totalSec) {
        const h = Math.floor(totalSec / 3600);
        const m = Math.floor((totalSec % 3600) / 60);
        const s = totalSec % 60;
        const pad = n => (n < 10 ? "0" + n : "" + n);
        return h > 0 ? (pad(h) + ":" + pad(m) + ":" + pad(s)) : (pad(m) + ":" + pad(s));
    }

    Connections {
        target: NotifService
        function onLatestToastChanged() {
            const n = NotifService.latestToast;
            if (n) {
                const head = [n.appName, n.summary].filter(Boolean).join(" · ");
                root.toastLabel = n.body
                    ? (head ? head + " — " + n.body : n.body)
                    : (head || "Notification");
                root.toastIsSystem = NotifService.isSystemNotif(n);
                marqueeAnim.stop();
                toastText.x = 0;
                if (root.showingToast) marqueeStartDelay.restart();
            } else {
                marqueeStartDelay.stop();
                marqueeAnim.stop();
            }
        }
    }

    // Grace period after cursor leaves the expanded Island
    Timer {
        id: closeTimer
        interval: 1000
        repeat: false
        running: root.isExpanded && !pillHover.hovered
        onTriggered: root.stateMode = "idle"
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

    // Wait for the 240ms pill width morph to settle before measuring overflow
    Timer {
        id: marqueeStartDelay
        interval: 300
        repeat: false
        onTriggered: {
            if (root.showingToast && toastText.implicitWidth > toastViewport.width) {
                marqueeAnim.start();
            }
        }
    }

    Rectangle {
        id: pill
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter

        width: root.isExpanded
            ? 388
            : (root.showingToast
                ? Math.min(388, Math.max(collapsedRow.implicitWidth + 28, toastText.implicitWidth + 54))
                : (collapsedRow.implicitWidth + 28))
        height: root.isExpanded ? (root.activePage === 2 ? 216 : 156) : Theme.barHeight
        radius: root.isExpanded ? 22 : (height / 2)

        color: Theme.bg
        border.color: root.showingToast ? Theme.accent : Theme.surface
        border.width: 1
        clip: true

        Behavior on width { NumberAnimation { duration: 240; easing.type: Easing.OutBack; easing.overshoot: 0.7 } }
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        Behavior on border.color { ColorAnimation { duration: 180 } }

        HoverHandler { id: pillHover }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: (!root.isExpanded) ? Qt.PointingHandCursor : Qt.ArrowCursor

            onClicked: mouse => {
                if (root.showingToast) {
                    NotifService.dismissToast();
                    if (mouse.button === Qt.LeftButton) {
                        NotifService.openPanelRequested();
                    }
                } else if (mouse.button === Qt.LeftButton) {
                    if (!root.isExpanded && root.hasLiveTimer) {
                        root.activePage = 2;
                    }
                    root.stateMode = root.isExpanded ? "idle" : "expanded";
                }
            }
        }

        // --- Collapsed view (Clock | Live Activity Slot: Timer > Volume) ---
        RowLayout {
            id: collapsedRow
            anchors.centerIn: parent
            spacing: 10
            opacity: (!root.isExpanded && !root.showingToast) ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 120 } }

            Clock {}
            Rectangle { width: 1; height: 14; color: Theme.surface }

            // Live Timer readout (takes priority over volume when active)
            RowLayout {
                visible: root.hasLiveTimer
                spacing: 5

                Text {
                    text: calTimer.timerRunning ? "󰔛" : "󰏤"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: calTimer.timerRunning
                        ? (calTimer.remainingSeconds <= 15 ? Theme.accent : Theme.text)
                        : Theme.muted
                }

                Text {
                    text: root.formatCompactTimer(calTimer.remainingSeconds)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: calTimer.timerRunning && calTimer.remainingSeconds <= 15
                    color: calTimer.timerRunning
                        ? (calTimer.remainingSeconds <= 15 ? Theme.accent : Theme.text)
                        : Theme.muted
                }
            }

            // Default idle fallback: Volume %
            Audio {
                visible: !root.hasLiveTimer
            }
        }

        // --- Live Notification Toast Ticker ---
        RowLayout {
            id: toastRow
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 8
            opacity: root.showingToast ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140 } }

            Text {
                text: root.toastIsSystem ? "󰀨" : "󰂚"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize + 1
                color: Theme.accent
                Layout.alignment: Qt.AlignVCenter
            }

            Item {
                id: toastViewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                Text {
                    id: toastText
                    anchors.verticalCenter: parent.verticalCenter
                    x: 0
                    text: root.toastLabel
                    textFormat: Text.PlainText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: Theme.text

                    SequentialAnimation {
                        id: marqueeAnim
                        loops: Animation.Infinite

                        PauseAnimation { duration: 400 }
                        NumberAnimation {
                            target: toastText
                            property: "x"
                            from: 0
                            to: -Math.max(0, toastText.implicitWidth - toastViewport.width)
                            duration: Math.max(1200, Math.max(0, toastText.implicitWidth - toastViewport.width) * 18)
                            easing.type: Easing.Linear
                        }
                        PauseAnimation { duration: 600 }
                        PropertyAction { target: toastText; property: "x"; value: 0 }
                    }
                }
            }
        }

        // --- Expanded view (Pinned Clock | Volume, Swipeable Media <-> Stats <-> Calendar/Timer, Footer) ---
        ColumnLayout {
            id: expandedCol
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            anchors.topMargin: 12
            anchors.bottomMargin: 10
            spacing: 8
            opacity: root.isExpanded ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Clock {}
                Rectangle { width: 1; height: 14; color: Theme.surface }
                Audio {
                    showSlider: true
                    Layout.fillWidth: true
                }
            }

            // Swipeable page container
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Media {
                    anchors.fill: parent
                    opacity: root.activePage === 0 ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                SystemStats {
                    anchors.fill: parent
                    active: root.isExpanded && root.activePage === 1
                    opacity: root.activePage === 1 ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                CalendarTimer {
                    id: calTimer
                    anchors.fill: parent
                    opacity: root.activePage === 2 ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }
            }

            // Footer: centered 3-dot page indicator + right-aligned More... pill on page 1
            Item {
                Layout.fillWidth: true
                implicitHeight: 18

                Row {
                    anchors.centerIn: parent
                    spacing: 6

                    Repeater {
                        model: 3
                        delegate: Rectangle {
                            required property int index
                            width: root.activePage === index ? 14 : 6
                            height: 6
                            radius: 3
                            color: root.activePage === index ? Theme.accent : Theme.surface
                            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 160 } }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -4
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activePage = index
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.activePage === 1
                    height: 18
                    width: moreLabel.implicitWidth + 14
                    radius: 9
                    color: moreArea.containsMouse ? Theme.accent : Theme.surface
                    Behavior on color { ColorAnimation { duration: 140 } }

                    Text {
                        id: moreLabel
                        anchors.centerIn: parent
                        text: "More…"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 2
                        font.bold: true
                        color: moreArea.containsMouse ? Theme.bg : Theme.text
                    }

                    MouseArea {
                        id: moreArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.launchBtop()
                    }
                }
            }
        }

        // Horizontal swipe handler across the expanded Island
        Item {
            anchors.fill: parent
            z: 50
            visible: root.isExpanded

            WheelHandler {
                orientation: Qt.Horizontal
                acceptedDevices: PointerDevice.AllDevices
                onWheel: event => {
                    if (swipeCooldown.running) return;
                    const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x;
                    if (dx === 0) return;

                    root.swipeAccum += dx;
                    swipeReset.restart();

                    if (root.swipeAccum <= -60 && root.activePage < 2) {
                        root.activePage += 1;
                        root.swipeAccum = 0;
                        swipeCooldown.restart();
                    } else if (root.swipeAccum >= 60 && root.activePage > 0) {
                        root.activePage -= 1;
                        root.swipeAccum = 0;
                        swipeCooldown.restart();
                    }
                }
            }
        }
    }
}
