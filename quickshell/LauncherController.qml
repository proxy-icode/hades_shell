import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Scope {
    id: root
    required property LockScreen lockScreen
    property var current: null
    readonly property var applications: DesktopEntries.applications.values
    signal openRequested(var output, string tab)

    function openFocused(tab) {
        if (lockScreen.privateMode) return;
        const screens = Quickshell.screens;
        const name = Hyprland.focusedMonitor?.name;
        const output = screens.find(s => s.name === name) ?? screens[0];
        if (output) openRequested(output, tab);
    }

    function closeCurrent() {
        if (current) current.closeLauncher();
    }

    Connections {
        target: root.lockScreen
        function onPrivateModeChanged() {
            if (root.lockScreen.privateMode) root.closeCurrent();
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.current ? root.closeCurrent() : root.openFocused("all"); }
        function open(): void { root.openFocused("all"); }
        function emoji(): void {
            if (root.current?.query.mode === "emoji") root.closeCurrent();
            else root.openFocused("emoji");
        }
        function wallpapers(): void {
            if (root.current?.query.mode === "wallpapers") root.closeCurrent();
            else root.openFocused("wallpapers");
        }
        function clipboard(): void {
            if (root.current?.query.mode === "clip") root.closeCurrent();
            else root.openFocused("clip");
        }
        function close(): void { root.closeCurrent(); }
    }

    // One writer for every output. Merge launches that race the initial read.
    readonly property string cacheDirectory: (Quickshell.env("XDG_CACHE_HOME")
        || Quickshell.env("HOME") + "/.cache") + "/quickshell"
    property var appHistory: Object.create(null)
    property bool loaded: false
    property bool saving: false
    property bool dirty: false

    function recordLaunch(id) {
        if (!id) return;
        const next = Object.assign(Object.create(null), appHistory);
        next[id] = { count: (next[id]?.count ?? 0) + 1, lastUsed: Date.now() };
        appHistory = next;
        dirty = true;
        save();
    }

    function save() {
        if (!loaded || !dirty || saving) return;
        dirty = false;
        saving = true;
        history.setText(JSON.stringify(appHistory));
    }

    function loadHistory(text) {
        if (loaded) return;
        const next = Object.assign(Object.create(null), appHistory);
        try {
            const data = JSON.parse(text);
            for (const id of Object.keys(data)) {
                const row = data[id];
                if (!Number.isSafeInteger(row?.count) || row.count < 0
                        || !Number.isFinite(row.lastUsed)) continue;
                next[id] = { count: row.count + (next[id]?.count ?? 0),
                             lastUsed: next[id]?.lastUsed ?? row.lastUsed };
            }
        } catch (e) {
            console.warn("Ignoring invalid launcher history");
        }
        appHistory = next;
        loaded = true;
        save();
    }

    FileView {
        id: history
        path: root.cacheDirectory + "/launcher_history.json"
        preload: true
        atomicWrites: true
        printErrors: false
        onLoaded: root.loadHistory(text())
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) createCache.running = true;
            else console.warn("Launcher history unavailable");
        }
        onSaved: {
            root.saving = false;
            root.save();
        }
        onSaveFailed: {
            root.saving = false;
            root.dirty = true;
            console.warn("Cannot save launcher history");
        }
    }

    Process {
        id: createCache
        command: ["mkdir", "-p", "--", root.cacheDirectory]
        onExited: code => {
            if (code === 0) root.loadHistory("{}");
            else console.warn("Cannot create launcher cache");
        }
    }
}
