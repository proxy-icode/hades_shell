import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import QtQuick
import QtMultimedia
import "WallpaperPolicy.js" as Policy

PanelWindow {
    id: root
    required property var modelData
    required property WallpaperService service
    screen: modelData
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "hades-wallpaper"
    exclusionMode: ExclusionMode.Ignore
    color: "#14171c"
    anchors { top: true; bottom: true; left: true; right: true }

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property bool playing: Policy.shouldPlay(service.paused, service.locked,
        monitor?.activeWorkspace?.hasFullscreen ?? false)

    // Animated images are deliberately rendered as stills.
    Image {
        id: still
        anchors.fill: parent
        source: root.service.video ? root.service.fallbackUrl : root.service.url
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
        onStatusChanged: reportStatus()
        // Switching back to the fallback can leave both source and status unchanged.
        Connections {
            target: root.service
            function onVideoChanged() {
                if (!root.service.video) Qt.callLater(still.reportStatus);
            }
        }
        function reportStatus() {
            if (root.service.video || source.toString() !== root.service.url) return;
            const file = root.service.path;
            if (status === Image.Ready) root.service.ready(file);
            if (status === Image.Error) Qt.callLater(() => root.service.failed(file));
        }
    }

    Loader {
        anchors.fill: parent
        active: root.service.video
        sourceComponent: VideoOutput {
            id: video
            fillMode: VideoOutput.PreserveAspectCrop
            MediaPlayer {
                id: player
                videoOutput: video
                loops: MediaPlayer.Infinite
                // No AudioOutput. Reuse one decoder per output across video changes.
                property string file: ""
                function sync() {
                    const selected = root.service;
                    if (!selected.video) return;
                    if (file !== selected.path) {
                        stop();
                        file = selected.path;
                        source = Policy.fileUrl(file);
                    }
                    if (root.playing) play();
                    else if (playbackState === MediaPlayer.PlayingState) pause();
                }
                onMediaStatusChanged: {
                    if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia)
                        root.service.ready(file);
                }
                onErrorOccurred: {
                    const failedFile = file;
                    Qt.callLater(() => root.service.failed(failedFile));
                }
                Component.onCompleted: sync()
                Component.onDestruction: stop()
            }
            Connections {
                target: root.service
                function onUrlChanged() { Qt.callLater(player.sync); }
            }
            Connections {
                target: root
                function onPlayingChanged() { player.sync(); }
            }
        }
    }
}
