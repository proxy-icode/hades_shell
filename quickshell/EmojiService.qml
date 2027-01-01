pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "EmojiSearch.js" as Search

Singleton {
    id: root
    property var groups: []
    property var entries: []
    property string error: ""
    // Session-only usage. No emoji or clipboard history is written by this service.
    property var usage: Object.create(null)
    property int order: 0

    function record(glyph) {
        const previous = usage[glyph];
        usage[glyph] = { count: (previous?.count ?? 0) + 1, order: ++order };
    }

    FileView {
        path: Quickshell.shellPath("data/emoji.json")
        preload: true
        onLoaded: {
            try {
                const data = JSON.parse(text());
                root.groups = data.groups;
                root.entries = data.items.map(Search.prepare);
            } catch (e) { root.error = "Invalid emoji catalogue"; }
        }
        onLoadFailed: root.error = "Emoji catalogue unavailable"
    }
}
