import QtQuick
import QtQuick.Layouts
import "EmojiSearch.js" as Search

ColumnLayout {
    id: root
    required property string term
    signal chosen(string glyph)
    property int category: -1
    readonly property int columns: 10
    readonly property var matches: Search.filter(EmojiService.entries, term, category, EmojiService.usage)
    readonly property int count: matches.length
    readonly property var current: matches[grid.currentIndex]
    readonly property var labels: ["Frequent", "Recent", "All"].concat(EmojiService.groups)
    spacing: 5

    function move(delta) {
        if (!count) return;
        grid.currentIndex = (grid.currentIndex + (delta % count) + count) % count;
        grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
    }

    function nextCategory(delta) {
        category = (category + 3 + delta + labels.length) % labels.length - 3;
    }

    function accept() {
        if (current) chosen(current.glyph);
    }

    onMatchesChanged: {
        grid.currentIndex = count ? 0 : -1;
        grid.positionViewAtBeginning();
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 2
        Repeater {
            model: ["★", "◷", "All", "😀", "👋", "🐧", "🍔", "🚀", "⚽", "💡", "❤️", "🏁"]
            delegate: Rectangle {
                required property string modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 30
                implicitHeight: 26
                radius: 8
                color: root.category === index - 3 ? Theme.surface : "transparent"
                border.color: hover.hovered ? Theme.muted : "transparent"
                HoverHandler { id: hover }
                Text {
                    anchors.centerIn: parent
                    text: modelData
                    font.family: index < 3 ? Theme.fontFamily : "Noto Color Emoji"
                    font.pixelSize: index === 2 ? 12 : 15
                    color: Theme.text
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.category = index - 3
                }
            }
        }
    }

    GridView {
        id: grid
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        cellWidth: Math.floor(width / root.columns)
        cellHeight: Math.max(1, Math.floor(height / 5))
        model: root.count
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            required property int index
            readonly property var entry: root.matches[index]
            width: grid.cellWidth
            height: grid.cellHeight
            radius: 9
            color: GridView.isCurrentItem ? Theme.surface : "transparent"
            Text {
                anchors.centerIn: parent
                text: entry?.glyph ?? ""
                font.family: "Noto Color Emoji"
                font.pixelSize: 23
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onPositionChanged: grid.currentIndex = index
                onClicked: { grid.currentIndex = index; root.accept(); }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: root.count === 0
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            text: EmojiService.error || (!EmojiService.entries.length ? "Loading emojis…"
                : root.category < -1 && !root.term ? "No emojis used yet" : "No matches")
        }
    }

    Text {
        Layout.fillWidth: true
        text: root.labels[root.category + 3] + (root.current ? "  ·  " + root.current.name : "")
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize - 1
    }
}
