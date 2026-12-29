pragma Singleton
import Quickshell
import QtQuick

Singleton {
    // Smoked Glass
    readonly property color bg: Qt.rgba(0.08, 0.09, 0.11, 0.78)
    readonly property color surface: Qt.rgba(1.0, 1.0, 1.0, 0.14)
    readonly property color accent:  "#e8ecf4"   // crisp ice-white (wallpaper-proof)
    readonly property color text:    "#f4f6fa"
    readonly property color muted:   Qt.rgba(0.92, 0.94, 0.98, 0.60)

    readonly property string fontFamily: "JetBrainsMono Nerd Font"
    readonly property int fontSize: 13
    readonly property int barHeight: 32
    readonly property int radius: 6
}
