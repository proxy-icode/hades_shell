import Quickshell.Services.Mpris
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root
    Layout.fillWidth: true
    implicitHeight: 58

    readonly property var player: {
        const players = Mpris.players.values;
        for (let i = 0; i < players.length; i++) {
            if (players[i].isPlaying) return players[i];
        }
        return players.length > 0 ? players[0] : null;
    }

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
        running: root.visible && root.player !== null && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    RowLayout {
        anchors.fill: parent
        spacing: 12

        // Bigger Album Artwork (56x56)
        ClippingRectangle {
            Layout.preferredWidth: 56
            Layout.preferredHeight: 56
            radius: 10
            color: Qt.rgba(1, 1, 1, 0.08)

            Image {
                id: artImage
                anchors.fill: parent
                source: root.player?.trackArtUrl ?? ""
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                visible: status === Image.Ready
            }

            Text {
                anchors.centerIn: parent
                visible: artImage.status !== Image.Ready
                text: "󰎈"
                font.family: Theme.fontFamily
                font.pixelSize: 22
                color: Theme.muted
            }
        }

        // Title + Artist + Seek Bar with Timers
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                Layout.fillWidth: true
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
                    height: 3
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

                Text {
                    text: root.formatTime(root.player?.length)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize - 3
                    color: Theme.muted
                }
            }
        }

        // Prev / Play-Pause / Next
        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 6

            Text {
                text: "󰒮"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                color: root.player?.canGoPrevious ? Theme.text : Theme.muted
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player?.previous()
                }
            }

            Rectangle {
                implicitWidth: 28
                implicitHeight: 28
                radius: 14
                color: Theme.accent

                Text {
                    anchors.centerIn: parent
                    text: root.player?.isPlaying ? "󰏤" : "󰐊"
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                    color: Theme.bg
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player?.togglePlaying()
                }
            }

            Text {
                text: "󰒭"
                font.family: Theme.fontFamily
                font.pixelSize: 15
                color: root.player?.canGoNext ? Theme.text : Theme.muted
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.player?.next()
                }
            }
        }
    }
}
