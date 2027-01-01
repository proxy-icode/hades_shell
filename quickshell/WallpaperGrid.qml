pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import "WallpaperPolicy.js" as Policy

ColumnLayout {
    id: root
    required property string term
    required property WallpaperService service
    signal applied()
    readonly property int columns: 3
    readonly property string helper: Quickshell.shellPath("helpers/wallpapers.py")
    property bool video: false
    property var library: []
    property string error: ""
    property string requestedPath: ""
    readonly property var matches: {
        const filter = term.toLowerCase();
        return library.filter(entry => Policy.kind(entry.path) === (video ? "video" : "image")
                              && entry.name.toLowerCase().includes(filter));
    }
    readonly property int count: matches.length
    readonly property var current: matches[grid.currentIndex]
    spacing: 6

    Component.onCompleted: {
        video = service.video;
        scan.running = true;
    }

    function move(delta) {
        if (!count) return;
        grid.currentIndex = (grid.currentIndex + delta % count + count) % count;
        grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
    }

    Shortcut {
        sequence: "Ctrl+Tab"
        onActivated: root.nextCategory(1)
    }

    function nextCategory(delta) { video = !video; }

    function accept() {
        if (!current || service.locked) return;
        if (current.path === service.path) {
            if (!service.pending && !service.problem) applied();
        } else {
            requestedPath = current.path;
            service.select(requestedPath);
        }
    }

    Connections {
        target: root.service
        function onPathChanged() {
            if (root.service.path !== root.requestedPath) root.requestedPath = "";
        }
        function onPendingChanged() {
            if (root.service.pending) return;
            const requested = root.requestedPath;
            root.requestedPath = "";
            if (requested && requested === root.service.path && !root.service.problem) root.applied();
        }
    }

    // GridView resets its index when the model changes. Select after that reset.
    onMatchesChanged: Qt.callLater(selectCurrent)
    function selectCurrent() {
        const active = matches.findIndex(entry => entry.path === service.path);
        grid.currentIndex = matches.length ? Math.max(0, active) : -1;
        if (grid.currentIndex >= 0) grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
        previews.restart();
    }

    Process {
        id: scan
        command: ["python3", root.helper]
        stdout: StdioCollector { id: listing }
        onExited: (code, status) => {
            if (code || status) root.error = "Could not read wallpapers";
            else {
                try { root.library = JSON.parse(listing.text); }
                catch (e) { root.error = "Could not read wallpapers"; }
            }
        }
    }

    // Only decode visible rows, one frame at a time, after scrolling settles.
    Timer {
        id: previews
        interval: 80
        onTriggered: {
            if (decoder.running || !grid.height) return;
            const first = Math.max(0, Math.floor(grid.contentY / grid.cellHeight)) * root.columns;
            const end = Math.ceil((grid.contentY + grid.height) / grid.cellHeight) * root.columns;
            for (let i = first; i < Math.min(root.count, end); ++i) {
                const entry = root.matches[i];
                if (!entry.preview || entry.cached || entry.failed) continue;
                decoder.entry = entry;
                decoder.command = ["python3", root.helper, entry.path, entry.preview];
                decoder.running = true;
                timeout.restart();
                break;
            }
        }
    }
    Timer { id: timeout; interval: 8000; onTriggered: decoder.running = false }
    Process {
        id: decoder
        property var entry
        property string lastPreview: ""
        onExited: (code, status) => {
            timeout.stop();
            entry.cached = !code && !status;
            entry.failed = !entry.cached;
            if (entry.cached) lastPreview = entry.preview;
            previews.restart();
        }
    }
    Component.onDestruction: {
        scan.running = false;
        decoder.running = false;
    }

    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 202
        implicitHeight: 28
        radius: 10
        color: Theme.surface
        Row {
            anchors.centerIn: parent
            Repeater {
                model: ["Static", "Video"]
                delegate: Rectangle {
                    required property string modelData
                    required property int index
                    readonly property bool selected: root.video === (index === 1)
                    width: 99
                    height: 24
                    radius: 8
                    color: selected ? Theme.accent : hover.hovered ? Theme.surface : "transparent"
                    HoverHandler { id: hover }
                    Text {
                        anchors.centerIn: parent
                        text: modelData
                        color: selected ? Theme.bg : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize - 1
                        font.bold: selected
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.video = index === 1
                    }
                }
            }
        }
    }

    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cacheBuffer: 0
        cellWidth: Math.max(1, Math.floor(width / root.columns))
        cellHeight: Math.round((cellWidth - 8) * 9 / 16) + 27
        boundsBehavior: Flickable.StopAtBounds
        model: root.count
        onContentYChanged: previews.restart()
        onHeightChanged: previews.restart()
        delegate: Item {
            id: tile
            required property int index
            readonly property var entry: root.matches[index]
            readonly property bool selected: GridView.isCurrentItem
            width: grid.cellWidth
            height: grid.cellHeight
            HoverHandler { id: hoverTile }
            ClippingRectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 8
                height: parent.height - 27
                radius: 9
                color: Theme.surface
                border.width: 2
                border.color: tile.selected ? Theme.accent : hoverTile.hovered ? Theme.muted : "transparent"
                contentUnderBorder: true
                Image {
                    id: preview
                    anchors.fill: parent
                    asynchronous: true
                    cache: false
                    source: tile.entry?.cached || (decoder.lastPreview && decoder.lastPreview === tile.entry?.preview)
                            ? Policy.fileUrl(tile.entry.preview) : ""
                }
                Text {
                    anchors.centerIn: parent
                    visible: preview.status !== Image.Ready || root.video
                    text: root.video ? "▶" : "◇"
                    color: Theme.text
                    style: Text.Outline
                    styleColor: Theme.bg
                    font.pixelSize: 18
                }
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 6
                    width: 20
                    height: 20
                    radius: 10
                    color: Theme.accent
                    visible: root.service.path === tile.entry?.path
                    Text { anchors.centerIn: parent; text: "✓"; color: Theme.bg; font.bold: true }
                }
            }
            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 7
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width - 10
                text: tile.entry?.name.replace(/\.[^.]+$/, "") ?? ""
                textFormat: Text.PlainText
                elide: Text.ElideRight
                horizontalAlignment: Text.AlignHCenter
                color: tile.selected ? Theme.text : Theme.muted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSize - 2
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { grid.currentIndex = tile.index; root.accept(); }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: !root.count
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            horizontalAlignment: Text.AlignHCenter
            text: root.error || (scan.running ? "Loading wallpapers…" : root.term ? "No matches"
                : "Add " + (root.video ? "videos" : "images") + " to ~/Pictures/Wallpapers")
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: root.service.problem || (root.service.pending ? "Applying…" : root.current?.name ?? "")
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            color: Theme.text
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 1
        }
        Text {
            text: "Ctrl+Tab · Switch category"
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize - 2
        }
    }
}
