import QtQuick
import QtTest
import "../quickshell/EmojiSearch.js" as Search

TestCase {
    name: "EmojiSearch"
    readonly property var entries: [
        ["🧑🏽‍💻", "technologist: medium skin tone", 1, "computer software"],
        ["🐧", "penguin", 2, "linux arch"],
        ["🇬🇧", "flag: United Kingdom", 8, "uk"]
    ].map(Search.prepare)
    function test_query() {
        compare(Search.filter(entries, "medium computer", -1, {})[0].glyph, "🧑🏽‍💻");
        compare(Search.filter(entries, "arch", -1, {})[0].glyph, "🐧");
        compare(Search.filter(entries, "🇬🇧", -1, {})[0].name, "flag: United Kingdom");
        compare(Search.filter(entries, "linux", 1, {}).length, 0);
    }
    function test_order() {
        const usage = { "🐧": { count: 3, order: 3 }, "🇬🇧": { count: 1, order: 4 } };
        compare(Search.filter(entries, "", -2, usage)[0].glyph, "🇬🇧");
        compare(Search.filter(entries, "", -3, usage)[0].glyph, "🐧");
    }
}
