import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import ".."

Item {
    id: root
    property bool showSlider: false

    implicitWidth: showSlider ? 100 : (compactLabel.implicitWidth + 8)
    implicitHeight: 22

    readonly property var sink: Pipewire.defaultAudioSink
    PwObjectTracker { objects: [root.sink] }

    readonly property real volNorm: sink?.audio ? Math.max(0, Math.min(1, sink.audio.volume)) : 0
    readonly property int volPct: Math.round(volNorm * 100)
    readonly property bool muted: sink?.audio?.muted ?? false

    readonly property string volIcon: {
        if (muted || volPct === 0) return "󰝟";
        if (volPct < 34) return "󰕿";
        if (volPct < 67) return "󰖀";
        return "󰕾";
    }

    function setVolume(v) {
        if (!root.sink?.audio) return;
        root.sink.audio.volume = Math.max(0, Math.min(1.0, v));
    }

    // --- Collapsed view: Icon + Percentage ---
    Text {
        id: compactLabel
        visible: !root.showSlider
        anchors.centerIn: parent
        text: root.volIcon + " " + root.volPct + "%"
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        color: root.muted ? Theme.muted : Theme.text
    }

    MouseArea {
        visible: !root.showSlider
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
        onWheel: wheel => root.setVolume(root.volNorm + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
    }

    // --- Expanded view: Icon + Live Slider ---
    RowLayout {
        visible: root.showSlider
        anchors.fill: parent
        spacing: 8

        Text {
            text: root.volIcon
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize + 1
            color: root.muted ? Theme.muted : Theme.text

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
            }
        }

        Rectangle {
            id: sliderTrack
            Layout.fillWidth: true
            height: 5
            radius: 2.5
            color: Qt.rgba(1, 1, 1, 0.18)

            Rectangle {
                width: parent.width * (root.muted ? 0 : root.volNorm)
                height: parent.height
                radius: parent.radius
                color: root.muted ? Theme.muted : Theme.accent
                Behavior on width { NumberAnimation { duration: 80 } }
            }

            MouseArea {
                anchors.fill: parent
                anchors.topMargin: -6
                anchors.bottomMargin: -6
                cursorShape: Qt.PointingHandCursor
                onPressed: mouse => root.setVolume(mouse.x / width)
                onPositionChanged: mouse => { if (pressed) root.setVolume(mouse.x / width) }
                onWheel: wheel => root.setVolume(root.volNorm + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
            }
        }
    }
}
