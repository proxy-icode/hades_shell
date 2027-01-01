import Quickshell.Services.Mpris
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import ".."
import "../MediaPlayer.js" as Playback

Item {
    id: root
    Layout.fillWidth: true
    implicitHeight: 68
    HoverHandler { id: mediaHover }

    readonly property var player: Playback.current(Mpris.players.values)

    readonly property real progress: (player && player.length > 0)
        ? Math.max(0, Math.min(1, player.position / player.length))
        : 0

    function formatTime(secs) {
        if (!secs || secs < 0 || isNaN(secs)) return "0:00";
        const total = Math.floor(secs);
        const mins = Math.floor(total / 60);
        const rem = total % 60;
        return mins + ":" + (rem < 10 ? "0" : "") + rem;
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.enabled && root.visible && !!root.player?.isPlaying && root.player.length > 0
        onTriggered: {
            const current = root.player;
            if (current?.isPlaying && Mpris.players.values.includes(current))
                current.positionChanged();
        }
    }

    RowLayout {
        anchors.fill: parent
        spacing: 10

        // Album artwork
        ClippingRectangle {
            Layout.preferredWidth: 68
            Layout.minimumWidth: 68
            Layout.preferredHeight: 68
            radius: 12
            color: Qt.rgba(1, 1, 1, 0.08)

            Image {
                id: artImage
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(204, 204)
                asynchronous: true
                visible: status === Image.Ready
            }

            Text {
                anchors.centerIn: parent
                visible: artImage.status !== Image.Ready
                text: "󰎈"
                font.family: Theme.fontFamily
                font.pixelSize: 26
                color: Theme.muted
            }
        }

        // Title + Artist + Seek Bar with Timers
        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                Layout.fillWidth: true
                textFormat: Text.PlainText
                text: root.player?.trackTitle || "Nothing Playing"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize
                font.bold: true
                color: Theme.text
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                textFormat: Text.PlainText
                text: root.player?.trackArtist ?? ""
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
                color: Theme.muted
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                visible: root.player !== null && root.player.length > 0

                Text {
                    text: root.formatTime(root.player?.position)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                    color: Theme.muted
                }

                Rectangle {
                    id: progressTrack
                    Layout.fillWidth: true
                    implicitHeight: 3
                    radius: 1.5
                    color: Qt.rgba(1, 1, 1, 0.2)

                    Rectangle {
                        width: parent.width * root.progress
                        height: parent.height
                        radius: parent.radius
                        color: Theme.accent
                        Behavior on width { NumberAnimation { duration: 200 } }
                    }

                    // Scrubber thumb dot
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: Theme.text
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(0, Math.min(parent.width - width, parent.width * root.progress - width / 2))
                        Behavior on x { NumberAnimation { duration: 200 } }
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.topMargin: -6
                        anchors.bottomMargin: -6
                        cursorShape: root.player?.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: mouse => {
                            if (root.player && root.player.canSeek && root.player.length > 0) {
                                root.player.position = (mouse.x / width) * root.player.length;
                                root.player.positionChanged();
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            id: controls
            Layout.alignment: Qt.AlignVCenter
            spacing: 4

            Repeater {
                model: 3
                delegate: Rectangle {
                    id: button
                    required property int index
                    readonly property bool primary: index === 1
                    readonly property bool available: !!root.player && (primary ? root.player.canTogglePlaying
                            : index === 0 ? root.player.canGoPrevious : root.player.canGoNext)
                    implicitWidth: primary ? 36 : 28
                    implicitHeight: primary ? 36 : 32
                    radius: primary ? 18 : 9
                    color: primary ? (hover.hovered ? "#ffffff" : Theme.accent)
                                   : (hover.hovered ? Theme.surface : "transparent")
                    opacity: available ? 1 : 0.45
                    Behavior on color { ColorAnimation { duration: 100 } }
                    HoverHandler { id: hover; enabled: button.available }
                    Text {
                        anchors.centerIn: parent
                        text: button.primary ? (root.player?.isPlaying ? "󰏤" : "󰐊")
                                             : (button.index === 0 ? "󰒮" : "󰒭")
                        font.family: Theme.fontFamily
                        font.pixelSize: button.primary ? 18 : 20
                        color: button.primary ? Theme.bg : Theme.text
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: button.available ? Qt.PointingHandCursor : Qt.ArrowCursor
                        // Consume unavailable controls so clicks don't collapse the Island.
                        onClicked: {
                            if (!button.available) return;
                            if (button.primary) root.player.togglePlaying();
                            else if (button.index === 0) root.player.previous();
                            else root.player.next();
                        }
                    }
                }
            }
        }
    }

    // Outside the layout so the seek target never moves under the pointer.
    Text {
        x: controls.x + (controls.width - width) / 2
        y: controls.y + controls.height + 2
        text: root.formatTime(root.player?.length) + " total"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 3
        color: Theme.muted
        opacity: mediaHover.hovered && root.player && root.player.length > 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 100 } }
    }
}
