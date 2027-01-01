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
            root.stateMode = "idle";
            root.toastLabel = "";
        }
    }
    required property var modelData
    screen: modelData
    WlrLayershell.namespace: "quickshell-island"

    anchors.top: true
    margins.top: 6

    color: "transparent"
    implicitWidth: 400
    implicitHeight: 250
    exclusiveZone: Theme.barHeight

    property string stateMode: "idle"
    enum Page { Media, Stats, Calendar, Clock }
    readonly property var pages: ["Media", "System", "Calendar", "Clock"]
    property int activePage: Island.Media
    readonly property bool tall: activePage === Island.Calendar || activePage === Island.Clock
    readonly property bool editing: isExpanded && !lockScreen.privateMode &&
        ((activePage === Island.Calendar && calendar.editing) || (activePage === Island.Clock && clockPage.editing))
    property real swipeAccum: 0
    readonly property bool isExpanded: stateMode === "expanded"
    readonly property bool showingToast: !lockScreen.privateMode && !ClockService.ringing
        && !isExpanded && NotifService.latestToast !== null
    readonly property bool hasLiveTimer: ClockService.remaining > 0 || !!ClockService.started || ClockService.elapsed > 0
    // Keep the expanded header above the 300px system pill on narrow displays.
    WlrLayershell.layer: root.isExpanded && (root.screen?.width ?? 0) < root.implicitWidth + 2 * 310 ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: editing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Text {
        anchors.top: pill.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.lockScreen.errorText
        visible: text !== "" && !root.lockScreen.secure
        color: Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        style: Text.Outline
        styleColor: Theme.bg
    }

    // Cached so text doesn't flash empty during the fade-out animation
    property string toastLabel: ""
    property bool toastIsSystem: false

    // Follow the animated bounds in surface-local logical pixels from the first layout.
    mask: Region {
        x: Math.floor(pill.x)
        y: Math.floor(pill.y)
        width: Math.ceil(pill.x + pill.width) - x
        height: Math.ceil(pill.y + pill.height) - y
    }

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

    onShowingToastChanged: {
        marqueeStartDelay.stop();
        marqueeAnim.stop();
        toastText.x = 0;
        if (showingToast) marqueeStartDelay.restart();
    }

    // Grace period after cursor leaves the expanded Island
    Timer {
        id: closeTimer
        interval: 1000
        repeat: false
        running: root.isExpanded && !root.editing && !pillHover.hovered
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
        height: root.isExpanded ? (root.tall ? 238 : 156) : Theme.barHeight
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
                if (root.lockScreen.privateMode) return;
                if (root.showingToast) {
                    NotifService.dismissToast();
                    if (mouse.button === Qt.LeftButton) {
                        NotifService.openPanelRequested(root.screen);
                    }
                } else if (mouse.button === Qt.LeftButton) {
                    if (!root.isExpanded && root.hasLiveTimer) {
                        root.activePage = Island.Clock;
                        clockPage.showActivity();
                    }
                    root.stateMode = root.isExpanded ? "idle" : "expanded";
                }
            }
        }

        // --- Collapsed view (Clock | Live Activity Slot: Timer > Volume) ---
        RowLayout {
            id: collapsedRow
            enabled: !root.isExpanded && !root.showingToast && !root.lockScreen.privateMode
            anchors.centerIn: parent
            spacing: 10
            opacity: (!root.isExpanded && !root.showingToast) ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 120 } }

            AlarmActions { privateMode: root.lockScreen.privateMode }
            Clock { visible: !ClockService.ringing }
            Rectangle { visible: !ClockService.ringing; width: 1; height: 14; color: Theme.surface }

            // Live Timer readout (takes priority over volume when active)
            RowLayout {
                visible: !ClockService.ringing && root.hasLiveTimer
                spacing: 5

                Text {
                    text: !ClockService.remaining ? (ClockService.started ? "◷" : "󰏤") : ClockService.deadline ? "󰔛" : "󰏤"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    color: ClockService.deadline
                        ? (ClockService.remaining <= 15 ? Theme.accent : Theme.text)
                        : Theme.muted
                }

                Text {
                    text: root.formatCompactTimer(ClockService.remaining || ClockService.seconds)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: !!ClockService.deadline && ClockService.remaining <= 15
                    color: ClockService.deadline
                        ? (ClockService.remaining <= 15 ? Theme.accent : Theme.text)
                        : Theme.muted
                }
            }

            // Default idle fallback: Volume %
            Audio {
                visible: !ClockService.ringing && !root.hasLiveTimer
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

        // Expanded view
        ColumnLayout {
            id: expandedCol
            enabled: root.isExpanded && !root.lockScreen.privateMode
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

                AlarmActions { privateMode: root.lockScreen.privateMode }
                Clock { visible: !ClockService.ringing }
                Rectangle { visible: !ClockService.ringing; width: 1; height: 14; color: Theme.surface }
                Audio {
                    visible: !ClockService.ringing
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
                    enabled: root.isExpanded && root.activePage === Island.Media
                    opacity: root.activePage === Island.Media ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                SystemStats {
                    anchors.fill: parent
                    active: root.isExpanded && root.activePage === Island.Stats
                    enabled: active
                    opacity: root.activePage === Island.Stats ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                CalendarPage {
                    id: calendar
                    anchors.fill: parent
                    enabled: root.activePage === Island.Calendar
                    opacity: root.activePage === Island.Calendar ? 1 : 0
                    visible: opacity > 0 && !root.lockScreen.privateMode
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                ClockPage {
                    id: clockPage
                    anchors.fill: parent
                    enabled: root.activePage === Island.Clock
                    opacity: root.activePage === Island.Clock ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }
            }

            // Fixed hit targets keep the pointer over the same dot during animation.
            Item {
                id: footer
                Layout.fillWidth: true
                implicitHeight: 18
                property string hint: ""
                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: footer.hint
                    color: Theme.muted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 2
                }
                Row {
                    anchors.centerIn: parent
                    Repeater {
                        model: root.pages
                        delegate: MouseArea {
                            required property int index
                            required property string modelData
                            width: 24
                            height: 18
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: footer.hint = modelData
                            onExited: if (footer.hint === modelData) footer.hint = ""
                            onClicked: root.activePage = index
                            Rectangle {
                                anchors.centerIn: parent
                                width: root.activePage === index ? 14 : 6
                                height: 6
                                radius: 3
                                color: root.activePage === index ? Theme.accent : parent.containsMouse ? Theme.muted : Theme.surface
                                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 160 } }
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.activePage === Island.Stats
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

                    if (root.swipeAccum <= -60 && root.activePage < root.pages.length - 1) {
                        root.activePage += 1;
                        root.swipeAccum = 0;
                        swipeCooldown.restart();
                    } else if (root.swipeAccum >= 60 && root.activePage > Island.Media) {
                        root.activePage -= 1;
                        root.swipeAccum = 0;
                        swipeCooldown.restart();
                    }
                }
            }
        }
    }
}
