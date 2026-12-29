import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.UPower
import QtQuick

PanelWindow {
	id: root
	required property var modelData
	screen: modelData

	WlrLayershell.layer: WlrLayer.Background
	exclusionMode: ExclusionMode.Ignore
	color: Theme.bg

	anchors {
		top: true
		bottom: true
		left: true
		right: true
	}

	// Grab monitor matching screen, then check active workspace
	readonly property var hyprMonitor: Hyprland.monitorFor(root.screen)
	readonly property bool hasFullscreen: hyprMonitor?.activeWorkspaces?.hasFullscreen ?? false

	AnimatedImage {
		anchors.fill: parent
		source: "file:///home/hades_proxy/Pictures/GIFs/anemoia.gif"
		fillMode: Image.PreserveAspectCrop
		cache: false
		playing: true
		asynchronous: true
	}
}
