import QtQuick
import QtTest
import "../quickshell/LauncherSearch.js" as Search

TestCase {
    name: "LauncherSearch"
    function test_prefixes() {
        compare(Search.parse("all", "f "), {mode: "files", term: ""});
        compare(Search.parse("all", " V test "), {mode: "clip", term: "test"});
        compare(Search.parse("all", "e "), {mode: "emoji", term: ""});
        compare(Search.parse("files", "f a["), {mode: "files", term: "f a["});
    }
    function test_clipboard() {
        compare(Search.parseClipboard("1\ta\tb\ninvalid\tbad\n"), [{id: "1", preview: "a\tb"}]);
        compare(Search.parseClipboard("1\ttest\n".repeat(80)).length, 40);
    }
    function test_clipboard_diagnostics() {
        compare(Search.clipboardError(11), "Install cliphist");
        compare(Search.clipboardError(12), "Cannot read clipboard history");
        compare(Search.clipboardError(15), "Clipboard search timed out");
    }
    function test_selection() {
        verify(Search.key({kind:"file", filePath:"/a/b"}) !== Search.key({kind:"file", filePath:"/b/b"}));
        compare(Search.key({kind:"app", entry:{id:"app1"}}), "app:app1");
    }
}
