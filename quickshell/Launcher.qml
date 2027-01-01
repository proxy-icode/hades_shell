import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import "LauncherSearch.js" as Search

PanelWindow {
    id: root
    required property var modelData
    required property LauncherController controller
    required property WallpaperService wallpaperService
    readonly property LockScreen lockScreen: controller.lockScreen
    screen: modelData

    Connections {
        target: root.controller
        function onOpenRequested(output, tab) {
            if (output === root.modelData) root.openLauncher(tab);
        }
        function onApplicationsChanged() {
            if (root.opened) root.rebuildResults();
        }
        function onAppHistoryChanged() {
            if (root.opened && !root.rawQuery) root.rebuildResults();
        }
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: !lockScreen.privateMode && (opened || drawerWrapper.height > 0)
    WlrLayershell.namespace: "quickshell-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    PowerConfirmation {
        id: power
        onConfirmed: action => {
            if (!root.opened || root.lockScreen.privateMode) return;
            Quickshell.execDetached(["systemctl", action]);
            root.closeLauncher();
        }
    }
    onSelectedIndexChanged: power.cancel()
    onActiveTabChanged: power.cancel()

    property bool opened: false
    property string activeTab: "all"
    property int selectedIndex: 0
    property var fileResults: []
    property var clipItems: []
    property var results: []
    property string launchError: ""

    readonly property int drawerWidth: 460
    readonly property int drawerHeight: 400
    readonly property var query: Search.parse(activeTab, searchInput.text)
    onQueryChanged: refreshQuery()
    readonly property string rawQuery: query.term
    readonly property string visibleTab: query.mode === "files" ? "all" : query.mode
    property var worker: null
    property bool clipboardLoaded: false
    Timer { id: confirmClear; interval: 5000 }

    function changeHistory(id) {
        if (!opened || worker || query.mode !== "clip" || lockScreen.privateMode) return;
        if (!id && !confirmClear.running) {
            confirmClear.restart();
            return;
        }
        confirmClear.stop();
        launchError = "";
        startProvider(true, ["python3", clipboardHelper, id ? "delete" : "wipe", id || "confirmed"]);
    }
    readonly property string clipboardHelper: Quickshell.shellPath("helpers/clipboard.py")

    // Hidden from the empty "Recent / Apps" home list, still searchable by name
    readonly property var defaultHiddenPatterns: [
        /bulk rename/i,
        /^cmake$/i,
        /^avahi/i,
        /^qt\s?(assistant|designer|linguist|qdbusviewer)/i,
        /^lstopo/i,
        /^uxterm$/i,
        /^xterm$/i,
        /^electron\d*$/i,
        /^b(vnc|ssh)$/i,
        /^hardware locality/i
    ]

    // Release pointer input immediately, including during the exit animation.
    mask: Region {
        width: root.opened ? root.width : 0
        height: root.opened ? root.height : 0
    }

    function openLauncher(initialTab) {
        if (root.lockScreen.privateMode) return;
        controller.closeCurrent();
        controller.current = root;
        confirmClear.stop();
        power.cancel();
        root.launchError = "";
        root.activeTab = initialTab || "all";
        root.opened = true;
        root.selectedIndex = 0;
        searchInput.text = "";
        root.refreshQuery();
        focusTimer.restart();
    }

    function closeLauncher() {
        confirmClear.stop();
        power.cancel();
        root.opened = false;
        if (controller.current === root) controller.current = null;
        searchInput.focus = false;
        searchInput.text = "";
        focusTimer.stop();
        cancelProvider();
        root.clipboardLoaded = false;
        root.clipItems = [];
        root.fileResults = [];
        root.results = [];
    }

    function isHiddenByDefault(appName) {
        if (!appName) return false;
        for (const rx of root.defaultHiddenPatterns) {
            if (rx.test(appName)) return true;
        }
        return false;
    }

    function frecencyScore(appId) {
        const rec = controller.appHistory[appId];
        if (!rec) return 0;
        const ageHours = Math.max(0, (Date.now() - (rec.lastUsed || 0)) / 3600000);
        const recencyWeight = ageHours < 4 ? 120 : (ageHours < 24 ? 80 : (ageHours < 168 ? 45 : 20));
        return recencyWeight + Math.min(180, (rec.count || 1) * 18);
    }

    // --- Inline System Actions ---
    function brightnessCommand(percent) {
        return ["python3", "-I", Quickshell.shellPath("helpers/brightness.py"), String(percent)];
    }

    readonly property var staticActions: [
        { title: "Mute / Unmute Audio", subtitle: "Toggle default sink mute", icon: "󰖁", keywords: "mute audio volume sound silence", cmd: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"] },
        { title: "Volume Up (+10%)", subtitle: "PipeWire audio", icon: "󰕾", keywords: "volume up louder audio", cmd: ["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", "10%+"] },
        { title: "Volume Down (-10%)", subtitle: "PipeWire audio", icon: "󰖀", keywords: "volume down quieter audio", cmd: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "10%-"] },
        { title: "System Dark Mode", subtitle: "Switch portal / GTK / browser color-scheme", icon: "󰖔", keywords: "dark mode theme appearance night", cmd: ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark"] },
        { title: "System Light Mode", subtitle: "Switch portal / GTK / browser color-scheme", icon: "󰖨", keywords: "light mode theme appearance day", cmd: ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-light"] },
        { title: "Brightness 100%", subtitle: "Max display backlight", icon: "󰃠", keywords: "brightness max full screen", cmd: brightnessCommand(100) },
        { title: "Brightness 50%", subtitle: "Half display backlight", icon: "󰃟", keywords: "brightness half dim screen", cmd: brightnessCommand(50) },
        { title: "System Monitor (btop)", subtitle: "Open floating btop", icon: "󰍛", keywords: "btop htop monitor cpu ram stats", cmd: ["ghostty", "--class=floating.btop", "-e", "btop"] },
        { title: "Lock Screen", subtitle: "Lock Screen", icon: "󰌾", keywords: "lock screen", sessionAction: "lock" },
        { title: "Suspend", subtitle: "Sleep laptop", icon: "󰤄", keywords: "suspend sleep power", sessionAction: "suspend" },
        { title: "Reboot", subtitle: "Restart system", icon: "󰜉", keywords: "reboot restart power", sessionAction: "reboot" },
        { title: "Shutdown", subtitle: "Power off system", icon: "󰐥", keywords: "shutdown poweroff off", sessionAction: "poweroff" }
    ]

    // --- Fuzzy Scoring (higher = better) ---
    function scoreText(query, target) {
        if (!target) return -1;
        const q = query.toLowerCase();
        const t = target.toLowerCase();
        if (t === q) return 1200;
        if (t.startsWith(q)) return 1000 - Math.min(200, t.length - q.length);

        const words = t.split(/[\s\-_./]+/);
        for (let i = 0; i < words.length; i++) {
            if (words[i].startsWith(q)) return 800 - i * 15;
        }

        const idx = t.indexOf(q);
        if (idx !== -1) return 600 - Math.min(150, idx * 4);

        let qi = 0, score = 0, streak = 0;
        for (let ti = 0; ti < t.length && qi < q.length; ti++) {
            if (t[ti] === q[qi]) {
                streak++;
                const boundary = (ti === 0 || /[\s\-_./]/.test(t[ti - 1]));
                score += 12 + streak * 6 + (boundary ? 18 : 0);
                qi++;
            } else {
                streak = 0;
            }
        }
        return qi === q.length ? (200 + score - Math.min(120, t.length)) : -1;
    }

    // --- Safe Live Calculator ---
    function tryCalc(q) {
        if (!q || !/[0-9]/.test(q) || !/[+\-*/%^()]/.test(q)) return null;
        if (!/^[0-9+\-*/().%\s^]+$/.test(q)) return null;
        try {
            const expr = q
                .replace(/\^/g, "**")
                .replace(/(\d+(?:\.\d+)?)%/g, "($1/100)");
            const val = Function('"use strict"; return (' + expr + ')')();
            if (typeof val === "number" && isFinite(val)) {
                return Number.isInteger(val) ? String(val) : String(parseFloat(val.toFixed(6)));
            }
        } catch (e) {}
        return null;
    }

    // --- Dynamic Inline Commands (`vol 45`, `bright 70`) ---
    function dynamicActions(q) {
        const out = [];
        const volMatch = q.match(/^(?:vol|volume)\s+(\d{1,3})%?$/i);
        if (volMatch) {
            const pct = Math.max(0, Math.min(100, parseInt(volMatch[1], 10)));
            out.push({
                kind: "action", badge: "Action", icon: "󰕾",
                title: "Set Volume to " + pct + "%",
                subtitle: "wpctl set-volume @DEFAULT_AUDIO_SINK@ " + pct + "%",
                score: 1500,
                cmd: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", pct + "%"]
            });
        }
        const brMatch = q.match(/^(?:br|bright|brightness)\s+(\d{1,3})%?$/i);
        if (brMatch) {
            const pct = Math.max(5, Math.min(100, parseInt(brMatch[1], 10)));
            out.push({
                kind: "action", badge: "Action", icon: "󰃠",
                title: "Set Brightness to " + pct + "%",
                subtitle: "Display backlight",
                score: 1500,
                cmd: brightnessCommand(pct)
            });
        }
        return out;
    }

    function publish(items) {
        const selected = Search.key(results[selectedIndex]);
        root.results = items;
        const index = selected ? items.findIndex(item => Search.key(item) === selected) : 0;
        root.selectedIndex = Math.max(0, index);
    }

    function rebuildResults() {
        if (!root.opened) return;
        const mode = query.mode;
        const q = query.term;
        const items = [];

        if (mode === "emoji" || mode === "wallpapers") return;

        if (mode === "clip") {
            for (const c of root.clipItems) {
                const s = q ? scoreText(q, c.preview) : 100;
                if (s >= 0) {
                    items.push({
                        kind: "clip", badge: "Clip", icon: "󰅌",
                        title: c.preview,
                        subtitle: "Enter to copy to clipboard",
                        clipId: c.id,
                        score: s
                    });
                }
            }
            if (q) items.sort((a, b) => b.score - a.score);
            root.publish(items);
            return;
        }

        if (mode === "files") {
            for (const path of root.fileResults) {
                const name = path.split("/").pop() || path;
                const s = q ? Math.max(scoreText(q, name) + 80, scoreText(q, path)) : 100;
                items.push({
                    kind: "file", badge: "File", icon: "󰈙",
                    title: name,
                    subtitle: path.replace(Quickshell.env("HOME"), "~"),
                    filePath: path,
                    score: Math.max(0, s)
                });
            }
            items.sort((a, b) => b.score - a.score);
            root.publish(items.slice(0, 20));
            return;
        }

        // --- "all" mode ---
        const calcRes = tryCalc(q);
        if (calcRes !== null) {
            items.push({
                kind: "calc", badge: "Calc", icon: "󰃬",
                title: "= " + calcRes,
                subtitle: q + "  ·  Enter to copy",
                copyText: calcRes,
                score: 2000
            });
        }

        for (const act of dynamicActions(q)) items.push(act);

        const apps = controller.applications || [];
        if (!q) {
            // Empty state: frecency-ranked apps first, then clean alphabetical fallback
            for (const a of apps) {
                if (root.isHiddenByDefault(a.name)) continue;
                const f = root.frecencyScore(a.id);
                items.push({
                    kind: "app",
                    badge: f > 0 ? "Recent" : "App",
                    icon: "󰀻",
                    iconName: a.icon,
                    title: a.name,
                    subtitle: a.genericName || a.comment || "Application",
                    entry: a,
                    score: f > 0 ? (1000 + f) : 100
                });
            }
            items.sort((a, b) => (b.score - a.score) || a.title.localeCompare(b.title));
            root.publish(items.slice(0, 14));
            return;
        }

        // Query search: all apps (including hidden-by-default ones) + actions + files
        for (const a of apps) {
            const nameScore = scoreText(q, a.name);
            const kwScore = scoreText(q, (a.genericName || "") + " " + (a.keywords || []).join(" "));
            const best = Math.max(nameScore, kwScore > 0 ? kwScore - 150 : -1);
            if (best >= 0) {
                items.push({
                    kind: "app", badge: "App", icon: "󰀻",
                    iconName: a.icon,
                    title: a.name,
                    subtitle: a.genericName || a.comment || "Application",
                    entry: a,
                    score: best + Math.min(140, root.frecencyScore(a.id) * 0.5)
                });
            }
        }

        for (const act of root.staticActions) {
            const best = Math.max(scoreText(q, act.title), scoreText(q, act.keywords) - 80);
            if (best >= 0) {
                items.push({
                    kind: "action", badge: "Action", icon: act.icon,
                    title: act.title,
                    subtitle: act.subtitle,
                    cmd: act.cmd, sessionAction: act.sessionAction,
                    score: best + 40
                });
            }
        }

        for (const path of root.fileResults) {
            const name = path.split("/").pop() || path;
            const s = Math.max(scoreText(q, name), scoreText(q, path) - 100);
            if (s >= 0) {
                items.push({
                    kind: "file", badge: "File", icon: "󰈙",
                    title: name,
                    subtitle: path.replace(Quickshell.env("HOME"), "~"),
                    filePath: path,
                    score: s - 60
                });
            }
        }

        items.sort((a, b) => b.score - a.score);
        root.publish(items.slice(0, 24));
    }

    function activateSelection(event) {
        if (event.isAutoRepeat) return;
        if (picker.item) picker.item.accept();
        else activateItem(results[selectedIndex], !!(event.modifiers & Qt.ControlModifier));
    }

    function activateItem(item, allowConfirm = false) {
        if (!root.opened || !item || !root.results.includes(item) || root.lockScreen.privateMode) return;
        if (item.kind === "app" && item.entry) {
            const entry = item.entry;
            if (entry.runInTerminal) {
                const argv = Array.from(entry.command);
                if (!argv[0] || /%[ick]/.test(entry.execString.replace(/%%/g, ""))) {
                    root.launchError = "Unsupported terminal command";
                    return;
                }
                Quickshell.execDetached({
                    command: ["ghostty", "-e", ...argv],
                    workingDirectory: entry.workingDirectory || Quickshell.env("HOME")
                });
            } else {
                entry.execute();
            }
            controller.recordLaunch(entry.id);
        } else if (item.sessionAction === "lock") {
            root.lockScreen.lockNow();
        } else if (item.sessionAction === "suspend") {
            root.lockScreen.suspendNow();
        } else if (item.sessionAction === "reboot" || item.sessionAction === "poweroff") {
            power.request(item.sessionAction, allowConfirm);
            return;
        } else if (item.kind === "action" && item.cmd) {
            Quickshell.execDetached(item.cmd);
        } else if (item.kind === "calc") {
            Quickshell.execDetached(["wl-copy", item.copyText]);
        } else if (item.kind === "file") {
            Quickshell.execDetached(["xdg-open", item.filePath]);
        } else if (item.kind === "clip") {
            if (worker) return;
            startProvider(true, ["python3", clipboardHelper, "copy", item.clipId]);
            return;
        }
        root.closeLauncher();
    }

    function switchTab(tab) {
        if (root.activeTab === tab && root.query.mode === tab) return;
        root.openLauncher(tab);
        searchInput.forceActiveFocus();
    }

    function cancelProvider() {
        fdDebounce.stop();
        providerTimeout.stop();
        const old = worker;
        worker = null;
        if (old) {
            old.running = false;
            old.destroy();
        }
    }

    function refreshQuery() {
        if (!opened) return;
        confirmClear.stop();
        power.cancel();
        launchError = "";
        results = [];
        selectedIndex = 0;
        fileResults = [];
        if (query.mode !== "clip") {
            cancelProvider();
            clipItems = [];
            clipboardLoaded = false;
            if ((query.mode === "files" || query.mode === "all") && query.term.length >= 2)
                fdDebounce.restart();
        } else if (Quickshell.env("HADES_CLIPBOARD_HISTORY") === "0") {
            cancelProvider();
            launchError = "History disabled";
        } else if (!clipboardLoaded && !worker?.clipboard) {
            cancelProvider();
            startProvider(true, ["python3", clipboardHelper, "list"]);
        }
        rebuildResults();
    }

    function startProvider(clipboard, command) {
        // Each process owns its collector. No callback can publish another query's output.
        worker = provider.createObject(root, { clipboard: clipboard, command: command });
        providerTimeout.restart();
        worker.running = true;
        if (worker && !worker.running) providerFailed();
    }

    function providerFailed(timeout = false) {
        if (!worker) return;
        launchError = worker.clipboard ? Search.clipboardError(timeout ? 15 : -1) : "Search failed";
        cancelProvider();
    }

    Timer {
        id: providerTimeout
        interval: 8000
        onTriggered: root.providerFailed(true)
    }

    Timer {
        id: focusTimer
        interval: 40
        onTriggered: if (root.opened) searchInput.forceActiveFocus()
    }

    Timer {
        id: fdDebounce
        interval: 160
        onTriggered: root.startProvider(false, [
            "fd", "--fixed-strings", "--print0", "--max-results", "12",
            "--exclude", ".git", "--exclude", "node_modules", "--exclude", ".cache",
            "--exclude", "target", "--", root.query.term, Quickshell.env("HOME")
        ])
    }

    Component {
        id: provider
        Process {
            id: job
            required property bool clipboard
            stdout: StdioCollector { id: output }
            // A missing executable may stop without emitting exited.
            onRunningChanged: if (!running) Qt.callLater(checkStopped)
            function checkStopped() {
                if (root.worker === job && !running) root.providerFailed();
            }
            onExited: (code, status) => {
                if (root.worker !== job || !root.opened) return;
                providerTimeout.stop();
                root.worker = null;
                if (code !== 0 || status !== 0) {
                    root.launchError = clipboard ? Search.clipboardError(code) : "Search failed";
                } else if (clipboard && command[2] === "copy") {
                    job.destroy();
                    root.closeLauncher();
                    return;
                } else if (clipboard) {
                    root.clipboardLoaded = true;
                    root.clipItems = Search.parseClipboard(output.text);
                } else {
                    root.fileResults = output.text.split("\0").filter(path => path.length > 0);
                }
                job.destroy();
                root.rebuildResults();
            }
        }
    }

    // Full-screen scrim when opened
    Item {
        enabled: root.opened
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            enabled: root.opened
            onClicked: root.closeLauncher()
        }

        // --- Expanded Flared Drawer ---
        Item {
            id: drawerWrapper
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.drawerWidth + 32
            height: root.opened ? root.drawerHeight : 0
            opacity: root.opened ? 1 : 0
            visible: height > 1
            clip: true

            Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 160 } }

            // Left concave flare
            Shape {
                anchors.right: drawerBox.left
                anchors.bottom: drawerBox.bottom
                width: 16; height: 16
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Theme.bg
                    strokeColor: "transparent"
                    startX: 16; startY: 0
                    PathQuad { x: 0; y: 16; controlX: 16; controlY: 16 }
                    PathLine { x: 16; y: 16 }
                    PathLine { x: 16; y: 0 }
                }
            }

            // Right concave flare
            Shape {
                anchors.left: drawerBox.right
                anchors.bottom: drawerBox.bottom
                width: 16; height: 16
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    fillColor: Theme.bg
                    strokeColor: "transparent"
                    startX: 0; startY: 0
                    PathQuad { x: 16; y: 16; controlX: 0; controlY: 16 }
                    PathLine { x: 0; y: 16 }
                    PathLine { x: 0; y: 0 }
                }
            }

            Rectangle {
                id: drawerBox
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -18
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.drawerWidth
                height: root.drawerHeight + 18
                radius: 20
                color: Theme.bg
                border.color: Theme.surface
                border.width: 1

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    anchors.topMargin: 14
                    anchors.bottomMargin: 28
                    spacing: 10

                    // Search Pill
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 12
                        color: Theme.surface
                        border.color: searchInput.activeFocus ? Theme.accent : "transparent"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 8

                            Text {
                                text: ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                color: Theme.muted
                            }

                            TextInput {
                                id: searchInput
                                Layout.fillWidth: true
                                color: Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                selectionColor: Theme.accent
                                selectedTextColor: Theme.bg
                                clip: true

                                Text {
                                    anchors.fill: parent
                                    text: root.activeTab === "wallpapers" ? "Search wallpapers…"
                                          : root.activeTab === "emoji"
                                          ? "Search emojis (skull, fire, aura)…"
                                          : (root.activeTab === "clip"
                                             ? "Filter clipboard history…"
                                             : "Search apps, files, calc, actions…")
                                    font: searchInput.font
                                    color: Theme.muted
                                    visible: !searchInput.text
                                    verticalAlignment: Text.AlignVCenter
                                }


                                Keys.onEscapePressed: root.closeLauncher()
                                Keys.onLeftPressed: event => {
                                    event.accepted = !!picker.item && event.modifiers === Qt.NoModifier;
                                    if (event.accepted) picker.item.move(-1);
                                }
                                Keys.onRightPressed: event => {
                                    event.accepted = !!picker.item && event.modifiers === Qt.NoModifier;
                                    if (event.accepted) picker.item.move(1);
                                }
                                Keys.onPressed: event => {
                                    if (!picker.item) return;
                                    if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) {
                                        picker.item.nextCategory(event.key === Qt.Key_PageDown ? 1 : -1);
                                        event.accepted = true;
                                    }
                                }
                                Keys.onDownPressed: {
                                    if (picker.item) { picker.item.move(picker.item.columns); return; }
                                    if (root.results.length > 0) {
                                        root.selectedIndex = (root.selectedIndex + 1) % root.results.length;
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onUpPressed: {
                                    if (picker.item) { picker.item.move(-picker.item.columns); return; }
                                    if (root.results.length > 0) {
                                        root.selectedIndex = (root.selectedIndex - 1 + root.results.length) % root.results.length;
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onReturnPressed: event => root.activateSelection(event)
                                Keys.onEnterPressed: event => root.activateSelection(event)
                                Keys.onTabPressed: event => {
                                    const order = ["all", "clip", "emoji", "wallpapers"];
                                    const next = order[(order.indexOf(root.visibleTab) + 1) % order.length];
                                    root.switchTab(next);
                                    event.accepted = true;
                                }
                            }
                        }
                    }

                    // Filter Pills + Section Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { id: "all", label: "Search" },
                                { id: "clip", label: "Clipboard" },
                                { id: "emoji", label: "Emoji" },
                                { id: "wallpapers", label: "Wallpapers" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.visibleTab === modelData.id
                                height: 22
                                implicitWidth: pillTxt.implicitWidth + 16
                                radius: 11
                                color: active ? Theme.accent : Theme.surface

                                Text {
                                    id: pillTxt
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize - 2
                                    font.bold: active
                                    color: active ? Theme.bg : Theme.text
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.switchTab(modelData.id)
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            visible: root.query.mode !== "clip" || !!root.launchError
                            Layout.maximumWidth: 116
                            elide: Text.ElideRight
                            text: picker.item ? picker.item.count + (root.visibleTab === "emoji" ? " emojis" : " found") : (root.results.length && root.launchError) || (root.rawQuery ? root.results.length + " results" : (root.activeTab === "all" ? "Frequent" : "Tab to switch"))
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 2
                            color: Theme.muted
                        }
                        Rectangle {
                            visible: root.query.mode === "clip" && root.clipItems.length > 0 && !root.launchError
                            implicitWidth: clearLabel.implicitWidth + 16
                            implicitHeight: 22
                            radius: 11
                            color: confirmClear.running ? Theme.accent : Theme.surface
                            Text {
                                id: clearLabel
                                anchors.centerIn: parent
                                text: confirmClear.running ? "Confirm clear all?" : "Clear all"
                                color: confirmClear.running ? Theme.bg : Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize - 2
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.worker
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.changeHistory("")
                            }
                        }
                    }

                    Loader {
                        id: picker
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        active: root.opened && (root.visibleTab === "emoji" || root.visibleTab === "wallpapers")
                        visible: active
                        sourceComponent: root.visibleTab === "wallpapers" ? wallpaperPicker : emojiPicker
                    }

                    Component {
                        id: wallpaperPicker
                        WallpaperGrid {
                            term: root.rawQuery
                            service: root.wallpaperService
                            onApplied: root.closeLauncher()
                        }
                    }

                    Component {
                        id: emojiPicker
                        EmojiGrid {
                            term: root.rawQuery
                            onChosen: glyph => {
                                if (!root.opened || root.lockScreen.privateMode) return;
                                Quickshell.execDetached(["wl-copy", glyph]);
                                EmojiService.record(glyph);
                                root.closeLauncher();
                            }
                        }
                    }

                    // Unified Results List + Empty State
                    Item {
                        visible: !picker.active
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        ListView {
                            id: resultList
                            anchors.fill: parent
                            clip: true
                            spacing: 4
                            model: root.results

                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                readonly property bool selected: index === root.selectedIndex

                                width: resultList.width
                                height: 44
                                radius: 10
                                color: selected ? Theme.surface : (rowHover.hovered ? Qt.rgba(1, 1, 1, 0.06) : "transparent")
                                border.color: selected ? Qt.rgba(0.91, 0.93, 0.96, 0.35) : "transparent"
                                border.width: 1

                                HoverHandler { id: rowHover }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.activateItem(modelData, true)
                                    onEntered: root.selectedIndex = index
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Item {
                                        implicitWidth: 26
                                        implicitHeight: 26

                                        Image {
                                            id: appIcon
                                            anchors.fill: parent
                                            source: modelData.iconName ? Quickshell.iconPath(modelData.iconName, true) : ""
                                            visible: source !== "" && status === Image.Ready
                                            sourceSize: Qt.size(26, 26)
                                        }

                                        Text {
                                            anchors.centerIn: parent
                                            visible: !appIcon.visible
                                            text: modelData.icon || "󰀻"
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize + 3
                                            color: Theme.accent
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.title || ""
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize
                                            font.bold: selected
                                            color: Theme.text
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: power.pending && power.pending === modelData.sessionAction
                                                ? "Click again or Ctrl+Enter to confirm"
                                                : (modelData.subtitle || "")
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize - 2
                                            color: Theme.muted
                                        }
                                    }

                                    Rectangle {
                                        height: 18
                                        width: badgeTxt.implicitWidth + 10
                                        radius: 6
                                        color: modelData.kind === "calc" ? Theme.accent : Theme.surface

                                        Text {
                                            id: badgeTxt
                                            anchors.centerIn: parent
                                            text: modelData.kind === "clip" ? "Delete" : modelData.badge || ""
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize - 3
                                            color: modelData.kind === "calc" ? Theme.bg : Theme.muted
                                        }
                                        MouseArea {
                                            anchors.fill: parent
                                            anchors.margins: -4
                                            enabled: modelData.kind === "clip"
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.changeHistory(modelData.clipId)
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.results.length === 0
                            text: root.launchError || (root.query.mode === "files" && root.rawQuery.length < 2
                                  ? "Type at least 2 characters to search files"
                                  : (root.query.mode === "clip"
                                     ? (root.worker ? "Loading history…" : "Clipboard history is empty")
                                     : "No matches"))
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 1
                            color: Theme.muted
                        }
                    }
                }
            }
        }
    }
}
