import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "widgets"

Scope {
    id: root

    // --- Lockscreen Appearance Config ---
    required property WallpaperService wallpaperService
    readonly property bool blurBackground: false
    readonly property real blurStrength: 0.35 // 0.0 to 1.0 (only used when blurBackground is true)

    readonly property bool privateMode: policy.privateMode
    readonly property bool secure: policy.secure
    readonly property string errorText: policy.errorText
    readonly property string username: Quickshell.env("USER") || "user"
    readonly property string avatarPath: Quickshell.env("HOME") + "/.face"

    AssetCheck { id: avatarFile; file: root.avatarPath }
    onPrivateModeChanged: {
        if (privateMode) {
            avatarFile.available = false;
            avatarFile.running = true;
        }
    }

    function lockNow() { policy.requestLock(); }
    function suspendNow() { policy.requestLock(true); }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lockNow(); }
        function status(): string {
            return JSON.stringify({
                locked: sessionLock.locked,
                held: policy.held,
                backendSecure: sessionLock.secure,
                secure: policy.secure,
                acquiring: policy.acquiring,
                privateMode: policy.privateMode,
                authenticating: policy.authenticating,
                sleepPending: policy.sleepPending,
                suspending: policy.suspending
            });
        }
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    LockPolicy {
        id: policy
        backend: sessionLock
        auth: pam
        suspending: suspendProc.running
        onSuspendReady: {
            suspendProc.startedSuccessfully = false;
            suspendProc.running = true;
        }
        onPrivateModeChanged: NotifService.suppressPreviews = privateMode
    }

    Process {
        id: suspendProc
        command: ["systemctl", "suspend"]
        property bool startedSuccessfully: false
        onStarted: startedSuccessfully = true
        onRunningChanged: {
            if (!running && !startedSuccessfully) policy.errorText = "Suspend unavailable";
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) policy.errorText = "Suspend failed";
        }
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: policy.handlePrompt()
        onCompleted: result => policy.finishAuth(result === PamResult.Success, result === PamResult.Error)
    }

    // Replacing WlSessionLock during a file reload can release its lock.
    // Binding restores the previous file-watching setting after unlock.
    Binding {
        target: Quickshell
        property: "watchFiles"
        when: policy.privateMode
        value: false
    }

    WlSessionLock {
        id: sessionLock

        WlSessionLockSurface {
            id: surface
            property bool powerMenuOpen: false
            onPowerMenuOpenChanged: power.cancel()
            PowerConfirmation {
                id: power
                onConfirmed: action => {
                    surface.powerMenuOpen = false;
                    if (policy.secure && !policy.suspending)
                        Quickshell.execDetached(["systemctl", action]);
                }
            }

            Connections {
                target: policy
                function onClearInputs() { pwInput.clear(); }
            }

            // Keep the opaque backdrop visible while loading and on failure.
            Rectangle {
                anchors.fill: parent
                color: "#0b0d12"

                Item {
                    id: mediaContainer
                    anchors.fill: parent
                    layer.enabled: root.blurBackground
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blurMax: 32
                        blur: root.blurStrength
                    }

                    Image {
                        anchors.fill: parent
                        source: root.wallpaperService.lockUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }
                }

                // Light scrim so white clock/text stays readable over bright wallpapers
                Rectangle {
                    anchors.fill: parent
                    color: Qt.rgba(0.04, 0.05, 0.07, 0.25)
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: {
                        surface.powerMenuOpen = false;
                        pwInput.forceActiveFocus();
                    }
                }
            }

            // --- Top Center: Clock & Date ---
            ColumnLayout {
                anchors.top: parent.top
                anchors.topMargin: 56
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatTime(clock.date, "HH:mm")
                    font.family: Theme.fontFamily
                    font.pixelSize: 56
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: Qt.formatDate(clock.date, "ddd dd MMM")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize + 2
                    color: Theme.muted
                }
            }

            // --- Center: Circular PFP, Username, Password Pill ---
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 14

                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 96
                    implicitHeight: 96

                    Rectangle {
                        anchors.fill: parent
                        radius: 48
                        color: Theme.surface
                        visible: avatarImg.status !== Image.Ready

                        Text {
                            anchors.centerIn: parent
                            text: root.username.slice(0, 2).toUpperCase()
                            font.family: Theme.fontFamily
                            font.pixelSize: 28
                            font.bold: true
                            color: Theme.text
                        }
                    }

                    Image {
                        id: avatarImg
                        anchors.fill: parent
                        source: avatarFile.available ? "file://" + root.avatarPath : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                    }

                    Rectangle {
                        id: avatarMask
                        anchors.fill: parent
                        radius: 48
                        visible: false
                        layer.enabled: true
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: avatarImg
                        maskEnabled: true
                        maskSource: avatarMask
                        visible: avatarImg.status === Image.Ready
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 48
                        color: "transparent"
                        border.color: Qt.rgba(1, 1, 1, 0.25)
                        border.width: 1
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.username
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize + 2
                    font.bold: true
                    color: Theme.text
                }

                // Password Pill
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 260
                    implicitHeight: 40
                    radius: 20
                    color: Theme.bg
                    border.color: root.errorText
                        ? "#f38ba8"
                        : (pwInput.activeFocus ? Theme.accent : Theme.surface)
                    border.width: 1

                    TextInput {
                        id: pwInput
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        horizontalAlignment: TextInput.AlignHCenter
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        enabled: policy.secure && !policy.suspending && !policy.sleepPending
                            && (!policy.authenticating || policy.prompt !== "")
                        onEnabledChanged: if (enabled) forceActiveFocus()
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                        clip: true
                        focus: true

                        Component.onCompleted: forceActiveFocus()

                        Text {
                            anchors.centerIn: parent
                            text: policy.prompt || (policy.authenticating ? "Unlocking…" : "Password")
                            textFormat: Text.PlainText
                            font: pwInput.font
                            color: Theme.muted
                            visible: !pwInput.text
                        }

                        onAccepted: policy.submit(text)
                        Keys.onEscapePressed: policy.cancelAuth()
                    }
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.errorText !== ""
                    text: root.errorText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 1
                    color: "#f38ba8"
                }
            }

            AlarmActions {
                privateMode: true
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottomMargin: 38
            }

            // --- Bottom Right: Power Menu Popup + Trigger Button ---
            RowLayout {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 28
                anchors.bottomMargin: 28
                spacing: 10

                Rectangle {
                    id: powerPopup
                    property real animHeight: surface.powerMenuOpen ? (menuCol.implicitHeight + 12) : 0
                    Behavior on animHeight { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Layout.alignment: Qt.AlignBottom
                    Layout.preferredWidth: 120
                    Layout.preferredHeight: animHeight
                    opacity: surface.powerMenuOpen ? 1 : 0
                    visible: animHeight > 1
                    clip: true
                    radius: 14
                    color: Theme.bg
                    border.color: Theme.surface
                    border.width: 1

                    Behavior on opacity { NumberAnimation { duration: 120 } }

                    ColumnLayout {
                        id: menuCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        spacing: 2

                        Repeater {
                            model: [
                                { label: "Shutdown", action: "poweroff" },
                                { label: "Reboot",   action: "reboot" },
                                { label: "Sleep",    action: "suspend" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 32
                                radius: 8
                                color: itemHover.hovered ? Theme.surface : "transparent"

                                HoverHandler { id: itemHover }

                                Text {
                                    anchors.centerIn: parent
                                    text: power.pending === modelData.action ? "Confirm?" : modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 1
                                    color: Theme.text
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.action === "suspend") {
                                            surface.powerMenuOpen = false;
                                            root.suspendNow();
                                        } else {
                                            power.request(modelData.action, true);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.alignment: Qt.AlignBottom
                    implicitWidth: 44
                    implicitHeight: 44
                    radius: 22
                    color: surface.powerMenuOpen ? Theme.accent : Theme.bg
                    border.color: Theme.surface
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        font.family: Theme.fontFamily
                        font.pixelSize: 20
                        color: surface.powerMenuOpen ? Theme.bg : Theme.text
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: surface.powerMenuOpen = !surface.powerMenuOpen
                    }
                }
            }
        }
    }
}
