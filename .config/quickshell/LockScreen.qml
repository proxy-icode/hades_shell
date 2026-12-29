import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtMultimedia

Scope {
    id: root

    // --- Lockscreen Appearance Config ---
    // Point this to any .jpg/.png/.webp OR .mp4/.mov/.webm Aerial video
    readonly property string wallpaperPath: "/home/hades_proxy/Pictures/Images/Transparent_Conversation.webp"
    readonly property bool blurBackground: false
    readonly property real blurStrength: 0.35 // 0.0 to 1.0 (only used when blurBackground is true)

    readonly property bool isVideo: /\.(mp4|mov|webm|mkv)$/i.test(wallpaperPath)

    property bool locked: false
    property bool powerMenuOpen: false
    property string errorText: ""
    property bool authenticating: false
    property string currentTime: Qt.formatTime(new Date(), "HH:mm")
    property string currentDate: Qt.formatDate(new Date(), "ddd dd MMM")

    readonly property string username: Quickshell.env("USER") || "user"
    readonly property string avatarPath: Quickshell.env("HOME") + "/.face"

    // Trigger via `qs ipc call lock lock`
    IpcHandler {
        target: "lock"
        function lock(): void { root.lockNow(); }
    }

    function lockNow() {
        if (root.locked) return;
        root.errorText = "";
        root.powerMenuOpen = false;
        root.locked = true;
    }

    Timer {
        interval: 1000
        running: root.locked
        repeat: true
        onTriggered: {
            const now = new Date();
            root.currentTime = Qt.formatTime(now, "HH:mm");
            root.currentDate = Qt.formatDate(now, "ddd dd MMM");
        }
    }

    PamContext {
        id: pam
        config: "login"

        onPamMessage: {
            if (this.responseRequired) {
                this.respond(root._pendingPassword);
                root._pendingPassword = "";
            }
        }

        onCompleted: result => {
            root.authenticating = false;
            if (result === PamResult.Success) {
                root.locked = false;
                root.errorText = "";
                root.powerMenuOpen = false;
            } else {
                root.errorText = "Wrong password";
            }
        }
    }

    property string _pendingPassword: ""

    function submitPassword(pw) {
        if (!pw || root.authenticating) return;
        root.authenticating = true;
        root.errorText = "";
        root._pendingPassword = pw;
        pam.start();
    }

    WlSessionLock {
        id: sessionLock
        locked: root.locked

        WlSessionLockSurface {
            id: surface

            // --- Backdrop (Static Image or Looping Aerial Video) ---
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

                    // Static image mode + Animated .webp / .gif
                    AnimatedImage {
                        anchors.fill: parent
                        visible: !root.isVideo
                        source: !root.isVideo ? ("file://" + root.wallpaperPath) : ""
                        fillMode: Image.PreserveAspectCrop
                        playing: root.locked && !root.isVideo
                        cache: false
                    }

                    // Aerial / video mode (only decodes while locked)
                    VideoOutput {
                        id: videoOut
                        anchors.fill: parent
                        visible: root.isVideo
                        fillMode: VideoOutput.PreserveAspectCrop
                    }

                    MediaPlayer {
                        id: bgVideo
                        source: root.isVideo ? ("file://" + root.wallpaperPath) : ""
                        loops: MediaPlayer.Infinite
                        videoOutput: videoOut
                        audioOutput: AudioOutput { muted: true }

                        Component.onCompleted: if (root.isVideo) play()
                        Component.onDestruction: stop()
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
                        root.powerMenuOpen = false;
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
                    text: root.currentTime
                    font.family: Theme.fontFamily
                    font.pixelSize: 56
                    font.bold: true
                    color: Theme.text
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.currentDate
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
                        source: "file://" + root.avatarPath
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
                        enabled: !root.authenticating
                        focus: true

                        Component.onCompleted: forceActiveFocus()

                        Text {
                            anchors.centerIn: parent
                            text: root.authenticating ? "Unlocking…" : "Password"
                            font: pwInput.font
                            color: Theme.muted
                            visible: !pwInput.text && !root.authenticating
                        }

                        Keys.onReturnPressed: {
                            const val = pwInput.text;
                            pwInput.text = "";
                            root.submitPassword(val);
                        }
                        Keys.onEnterPressed: {
                            const val = pwInput.text;
                            pwInput.text = "";
                            root.submitPassword(val);
                        }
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

            // --- Bottom Right: Power Menu Popup + Trigger Button ---
            RowLayout {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.rightMargin: 28
                anchors.bottomMargin: 28
                spacing: 10

                Rectangle {
                    id: powerPopup
                    property real animHeight: root.powerMenuOpen ? (menuCol.implicitHeight + 12) : 0
                    Behavior on animHeight { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                    Layout.alignment: Qt.AlignBottom
                    Layout.preferredWidth: 120
                    Layout.preferredHeight: animHeight
                    opacity: root.powerMenuOpen ? 1 : 0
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
                                { label: "Shutdown", cmd: ["systemctl", "poweroff"] },
                                { label: "Reboot",   cmd: ["systemctl", "reboot"] },
                                { label: "Sleep",    cmd: ["systemctl", "suspend"] }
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
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 1
                                    color: Theme.text
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.powerMenuOpen = false;
                                        Quickshell.execDetached(modelData.cmd);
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
                    color: root.powerMenuOpen ? Theme.accent : Theme.bg
                    border.color: Theme.surface
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "󰒓"
                        font.family: Theme.fontFamily
                        font.pixelSize: 20
                        color: root.powerMenuOpen ? Theme.bg : Theme.text
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.powerMenuOpen = !root.powerMenuOpen
                    }
                }
            }
        }
    }
}
