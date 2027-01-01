import QtQuick
import Quickshell
import Quickshell.Io
import "WallpaperPolicy.js" as Policy

Scope {
    id: service
    required property bool locked
    property string path: ""
    property string fallback: ""
    property bool paused: false
    property bool pending: false
    property string problem: ""
    readonly property bool video: Policy.kind(path) === "video"
    readonly property string url: Policy.fileUrl(path)
    readonly property string fallbackUrl: Policy.fileUrl(fallback)

    property string frameUrl: ""
    readonly property string lockUrl: video ? frameUrl : url

    // Serialize requests across outputs. Locking only checks the cache.
    onPathChanged: scheduleFrame()
    onLockedChanged: scheduleFrame()
    function scheduleFrame() {
        frameUrl = "";
        // Let the video binding settle before testing the new selection.
        Qt.callLater(refreshFrame);
    }

    function refreshFrame() {
        if (!video || frame.running) return;
        frame.file = path;
        frame.lookup = locked;
        frame.command = ["python3", Quickshell.shellPath("helpers/wallpapers.py"),
                         locked ? "--cached-frame" : "--prepare-frame", path];
        frame.running = true;
    }

    Process {
        id: frame
        property string file
        property bool lookup
        stdout: StdioCollector { id: result }
        onExited: (code, status) => {
            if (file !== service.path || lookup !== service.locked) {
                Qt.callLater(service.refreshFrame);
                return;
            }
            if (!code && !status) service.frameUrl = Policy.fileUrl(result.text.trim());
        }
    }

    FileView {
        id: preferences
        path: Quickshell.statePath("wallpaper.json")
        printErrors: false
        atomicWrites: true
        blockLoading: true
        onSaveFailed: service.problem = "Could not save wallpaper"
    }

    Component.onCompleted: {
        let saved = {};
        try { saved = JSON.parse(preferences.text() || "{}") || {}; }
        catch (e) { problem = "Invalid wallpaper settings"; }
        if (Policy.kind(saved.fallback) === "image") fallback = saved.fallback;
        const initial = saved.path ?? Quickshell.env("HADES_WALLPAPER");
        if (Policy.kind(initial)) path = initial;
    }

    function select(file) {
        if (!Policy.kind(file)) return "Expected an absolute path to a local video or image";
        if (file === path) return "Already selected";
        problem = "";
        pending = true;
        path = file;
        return "Loading";
    }

    // Only save a new selection after a renderer can open it.
    function ready(file) {
        if (file !== path) return;
        if (!video) fallback = file;
        if (!pending) return;
        pending = false;
        preferences.setText(JSON.stringify({ path: path, fallback: fallback }));
    }

    function failed(file) {
        if (file !== path) return;
        problem = "Wallpaper unavailable";
        pending = false;
        if (fallback === file) fallback = "";
        path = fallback;
    }

    IpcHandler {
        target: "wallpaper"
        function set(path: string): string { return service.select(path); }
        function pause(): void { service.paused = true; }
        function resume(): void { service.paused = false; }
        function status(): string {
            return JSON.stringify({ path: service.path, paused: service.paused,
                pending: service.pending, error: service.problem });
        }
    }
}
