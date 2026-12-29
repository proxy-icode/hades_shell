import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes

PanelWindow {
    id: root

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: root.opened ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: root.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    property bool opened: false
    property string activeTab: "all" // "all" | "files" | "clip" | "emoji"
    property int selectedIndex: 0
    property var appHistory: ({}) // { [appId]: { count: number, lastUsed: number } }
    property var fileResults: []
    property var clipItems: []
    property var results: []

    readonly property int drawerWidth: 460
    readonly property int drawerHeight: 400
    readonly property string rawQuery: searchInput.text.trim()
    readonly property string historyPath: Quickshell.env("HOME") + "/.cache/quickshell/launcher_history.json"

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

    mask: Region { item: root.opened ? fullScrim : chinHitbox }

    Component.onCompleted: historyLoadProc.running = true

    // Toggle from Hyprland or Niri: `qs ipc call launcher toggle` / `qs ipc call launcher emoji`
    IpcHandler {
        target: "launcher"
        function toggle(): void { root.opened ? root.closeLauncher() : root.openLauncher("all"); }
        function open(): void { root.openLauncher("all"); }
        function emoji(): void { root.opened && root.activeTab === "emoji" ? root.closeLauncher() : root.openLauncher("emoji"); }
        function close(): void { root.closeLauncher(); }
    }

    function openLauncher(initialTab) {
        root.opened = true;
        root.activeTab = initialTab || "all";
        root.selectedIndex = 0;
        searchInput.text = "";
        root.fileResults = [];
        if (root.activeTab === "clip" && !clipProc.running) clipProc.running = true;
        root.rebuildResults();
        focusTimer.restart();
    }

    function closeLauncher() {
        root.opened = false;
        searchInput.focus = false;
        fdDebounce.stop();
    }

    function isHiddenByDefault(appName) {
        if (!appName) return false;
        for (const rx of root.defaultHiddenPatterns) {
            if (rx.test(appName)) return true;
        }
        return false;
    }

    function frecencyScore(appId) {
        const rec = root.appHistory[appId];
        if (!rec) return 0;
        const ageHours = Math.max(0, (Date.now() - (rec.lastUsed || 0)) / 3600000);
        const recencyWeight = ageHours < 4 ? 120 : (ageHours < 24 ? 80 : (ageHours < 168 ? 45 : 20));
        return recencyWeight + Math.min(180, (rec.count || 1) * 18);
    }

    function recordLaunch(appId) {
        if (!appId) return;
        const next = Object.assign({}, root.appHistory);
        const prev = next[appId] || { count: 0, lastUsed: 0 };
        next[appId] = {
            count: (prev.count || 0) + 1,
            lastUsed: Date.now()
        };
        root.appHistory = next;
        const payload = JSON.stringify(next);
        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"',
            "_", root.historyPath, payload
        ]);
    }

    // --- Inline System Actions ---
    readonly property var staticActions: [
        { title: "Mute / Unmute Audio", subtitle: "Toggle default sink mute", icon: "󰖁", keywords: "mute audio volume sound silence", cmd: ["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"] },
        { title: "Volume Up (+10%)", subtitle: "PipeWire audio", icon: "󰕾", keywords: "volume up louder audio", cmd: ["wpctl", "set-volume", "-l", "1", "@DEFAULT_AUDIO_SINK@", "10%+"] },
        { title: "Volume Down (-10%)", subtitle: "PipeWire audio", icon: "󰖀", keywords: "volume down quieter audio", cmd: ["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", "10%-"] },
        { title: "System Dark Mode", subtitle: "Switch portal / GTK / browser color-scheme", icon: "󰖔", keywords: "dark mode theme appearance night", cmd: ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-dark"] },
        { title: "System Light Mode", subtitle: "Switch portal / GTK / browser color-scheme", icon: "󰖨", keywords: "light mode theme appearance day", cmd: ["gsettings", "set", "org.gnome.desktop.interface", "color-scheme", "prefer-light"] },
        { title: "Brightness 100%", subtitle: "Max display backlight", icon: "󰃠", keywords: "brightness max full screen", cmd: ["brightnessctl", "set", "100%"] },
        { title: "Brightness 50%", subtitle: "Half display backlight", icon: "󰃟", keywords: "brightness half dim screen", cmd: ["brightnessctl", "set", "50%"] },
        { title: "System Monitor (btop)", subtitle: "Open floating btop", icon: "󰍛", keywords: "btop htop monitor cpu ram stats", cmd: ["ghostty", "--class=floating.btop", "-e", "btop"] },
        { title: "Lock Screen", subtitle: "Lock Screen", icon: "󰌾", keywords: "lock screen", cmd: ["qs", "ipc", "call", "lock", "lock"] },
        { title: "Suspend", subtitle: "Sleep laptop", icon: "󰤄", keywords: "suspend sleep power", cmd: ["systemctl", "suspend"] },
        { title: "Reboot", subtitle: "Restart system", icon: "󰜉", keywords: "reboot restart power", cmd: ["systemctl", "reboot"] },
        { title: "Shutdown", subtitle: "Power off system", icon: "󰐥", keywords: "shutdown poweroff off", cmd: ["systemctl", "poweroff"] }
    ]

    readonly property var emojiList: [
        { e: "💀", k: "skull dead dying bruh" },
        { e: "😭", k: "sob cry crying laughing" },
        { e: "😂", k: "joy laugh lol tears" },
        { e: "🤣", k: "rofl laugh lmao" },
        { e: "🔥", k: "fire lit hot flame" },
        { e: "🗿", k: "moai moyai stone bruh" },
        { e: "👀", k: "eyes look sus" },
        { e: "✨", k: "sparkles magic aura shiny" },
        { e: "🙏", k: "pray please thanks" },
        { e: "👍", k: "thumbs up ok yes good" },
        { e: "👎", k: "thumbs down no bad" },
        { e: "❤️", k: "heart love red" },
        { e: "💔", k: "broken heart sad" },
        { e: "🥺", k: "pleading puppy eyes pls" },
        { e: "😤", k: "triumph hmph mad steam" },
        { e: "😡", k: "angry mad rage" },
        { e: "🤔", k: "thinking hmm wonder" },
        { e: "🤨", k: "raised eyebrow sus rock" },
        { e: "🫡", k: "salute respect o7" },
        { e: "🫠", k: "melting awkward fine" },
        { e: "🤡", k: "clown fool" },
        { e: "🤓", k: "nerd glasses um actually" },
        { e: "😎", k: "cool sunglasses" },
        { e: "😴", k: "sleep tired zzz" },
        { e: "🤯", k: "mind blown exploding head" },
        { e: "😱", k: "scream shocked omg" },
        { e: "😬", k: "grimace awkward yikes" },
        { e: "🙄", k: "eye roll whatever" },
        { e: "😏", k: "smirk smug" },
        { e: "😈", k: "devil evil smile" },
        { e: "🤝", k: "handshake deal agree" },
        { e: "👏", k: "clap applause" },
        { e: "🙌", k: "raised hands hooray" },
        { e: "🫶", k: "heart hands love" },
        { e: "✌️", k: "peace victory" },
        { e: "🤞", k: "crossed fingers luck" },
        { e: "💯", k: "100 hundred facts" },
        { e: "✅", k: "check done yes green" },
        { e: "❌", k: "cross x no wrong" },
        { e: "⚠️", k: "warning alert caution" },
        { e: "🚀", k: "rocket launch fast ship" },
        { e: "⚡", k: "lightning zap fast power" },
        { e: "🎉", k: "party tada celebrate" },
        { e: "☕", k: "coffee cafe caffeine" },
        { e: "💻", k: "laptop code computer" },
        { e: "🐛", k: "bug debug error" },
        { e: "🔧", k: "wrench fix tool config" },
        { e: "🐧", k: "penguin linux arch" }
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
                subtitle: "brightnessctl set " + pct + "%",
                score: 1500,
                cmd: ["brightnessctl", "set", pct + "%"]
            });
        }
        return out;
    }

    function rebuildResults() {
        const qFull = root.rawQuery;
        let mode = root.activeTab;
        let q = qFull;

        // Prefix shortcuts: "f " -> files, "v " -> clipboard, "e " -> emoji
        if (mode === "all" && qFull.toLowerCase().startsWith("f ")) {
            mode = "files";
            q = qFull.slice(2).trim();
        } else if (mode === "all" && qFull.toLowerCase().startsWith("v ")) {
            mode = "clip";
            q = qFull.slice(2).trim();
            if (root.clipItems.length === 0 && !clipProc.running) clipProc.running = true;
        } else if (mode === "all" && qFull.toLowerCase().startsWith("e ")) {
            mode = "emoji";
            q = qFull.slice(2).trim();
        }

        const items = [];

        if (mode === "emoji") {
            for (const em of root.emojiList) {
                const s = q ? scoreText(q, em.k) : 100;
                if (s >= 0) {
                    items.push({
                        kind: "emoji", badge: "Emoji", icon: em.e,
                        title: em.k.split(" ")[0],
                        subtitle: em.k,
                        copyText: em.e,
                        score: s
                    });
                }
            }
            if (q) items.sort((a, b) => b.score - a.score);
            root.results = items.slice(0, 40);
            root.selectedIndex = 0;
            return;
        }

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
            root.results = items.slice(0, 30);
            root.selectedIndex = 0;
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
            root.results = items.slice(0, 20);
            root.selectedIndex = 0;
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

        const apps = DesktopEntries.applications.values || [];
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
            root.results = items.slice(0, 14);
            root.selectedIndex = 0;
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
                    cmd: act.cmd,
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
        root.results = items.slice(0, 24);
        root.selectedIndex = 0;
    }

    function activateItem(item) {
        if (!item) return;
        if (item.kind === "app" && item.entry) {
            root.recordLaunch(item.entry.id);
            if (item.entry.runInTerminal && item.entry.execString) {
                Quickshell.execDetached(["ghostty", "-e", "sh", "-c", item.entry.execString]);
            } else {
                item.entry.execute();
            }
        } else if (item.kind === "action" && item.cmd) {
            Quickshell.execDetached(item.cmd);
        } else if (item.kind === "calc" || item.kind === "emoji") {
            Quickshell.execDetached(["wl-copy", item.copyText]);
        } else if (item.kind === "file") {
            Quickshell.execDetached(["xdg-open", item.filePath]);
        } else if (item.kind === "clip") {
            Quickshell.execDetached(["sh", "-c", 'cliphist decode "$1" | wl-copy', "_", item.clipId]);
        }
        root.closeLauncher();
    }

    function switchTab(tab) {
        root.activeTab = tab;
        if (tab === "clip") {
            if (!clipProc.running) clipProc.running = true;
        } else if (tab === "files") {
            fdDebounce.restart();
        }
        root.rebuildResults();
        searchInput.forceActiveFocus();
    }

    Process {
        id: historyLoadProc
        command: ["sh", "-c", 'cat "$1" 2>/dev/null || echo "{}"', "_", root.historyPath]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse((this.text || "{}").trim());
                    if (parsed && typeof parsed === "object") {
                        root.appHistory = parsed;
                        if (root.opened) root.rebuildResults();
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 40
        repeat: false
        onTriggered: searchInput.forceActiveFocus()
    }

    Timer {
        id: fdDebounce
        interval: 160
        repeat: false
        onTriggered: {
            let q = root.rawQuery;
            if (q.toLowerCase().startsWith("f ")) q = q.slice(2).trim();
            if (q.length < 2) {
                root.fileResults = [];
                root.rebuildResults();
                return;
            }
            fdProc.running = false;
            fdProc.queryText = q;
            fdProc.running = true;
        }
    }

    Process {
        id: fdProc
        property string queryText: ""
        command: [
            "sh", "-c",
            'fd --max-results 12 --exclude .git --exclude node_modules --exclude .cache --exclude target -- "$1" "$HOME" 2>/dev/null',
            "_", fdProc.queryText
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = (this.text || "").trim();
                root.fileResults = raw ? raw.split("\n") : [];
                root.rebuildResults();
            }
        }
    }

    Process {
        id: clipProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = (this.text || "").trim().split("\n");
                const parsed = [];
                for (const line of lines) {
                    const tab = line.indexOf("\t");
                    if (tab !== -1) {
                        parsed.push({
                            id: line.slice(0, tab),
                            preview: line.slice(tab + 1).trim()
                        });
                    }
                    if (parsed.length >= 40) break;
                }
                root.clipItems = parsed;
                root.rebuildResults();
            }
        }
    }

    // Full-screen scrim when opened
    Item {
        id: fullScrim
        anchors.fill: parent

        MouseArea {
            anchors.fill: parent
            enabled: root.opened
            onClicked: root.closeLauncher()
        }

        // --- Idle Bottom "Chin" ---
        Item {
            id: chinHitbox
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            width: 140
            height: 16
            visible: !root.opened

            Rectangle {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 3
                anchors.horizontalCenter: parent.horizontalCenter
                width: chinHover.hovered ? 124 : 104
                height: chinHover.hovered ? 6 : 4
                radius: height / 2
                color: chinHover.hovered ? Theme.accent : Theme.muted
                opacity: chinHover.hovered ? 0.9 : 0.45

                Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }

            HoverHandler { id: chinHover }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.openLauncher("all")
            }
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
                                    text: root.activeTab === "emoji"
                                          ? "Search emojis (skull, fire, aura)…"
                                          : (root.activeTab === "files"
                                             ? "Type 2+ chars to search files…"
                                             : (root.activeTab === "clip"
                                                ? "Filter clipboard history…"
                                                : "Search apps, files, calc, actions…"))
                                    font: searchInput.font
                                    color: Theme.muted
                                    visible: !searchInput.text
                                    verticalAlignment: Text.AlignVCenter
                                }

                                onTextChanged: {
                                    root.rebuildResults();
                                    if (root.activeTab === "all" || root.activeTab === "files") {
                                        fdDebounce.restart();
                                    }
                                }

                                Keys.onEscapePressed: root.closeLauncher()
                                Keys.onDownPressed: {
                                    if (root.results.length > 0) {
                                        root.selectedIndex = (root.selectedIndex + 1) % root.results.length;
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onUpPressed: {
                                    if (root.results.length > 0) {
                                        root.selectedIndex = (root.selectedIndex - 1 + root.results.length) % root.results.length;
                                        resultList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
                                    }
                                }
                                Keys.onReturnPressed: root.activateItem(root.results[root.selectedIndex])
                                Keys.onEnterPressed: root.activateItem(root.results[root.selectedIndex])
                                Keys.onTabPressed: event => {
                                    const order = ["all", "files", "clip", "emoji"];
                                    const next = order[(order.indexOf(root.activeTab) + 1) % order.length];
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
                                { id: "all", label: "All" },
                                { id: "files", label: "Files" },
                                { id: "clip", label: "Clipboard" },
                                { id: "emoji", label: "Emoji" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool active: root.activeTab === modelData.id
                                height: 22
                                width: pillTxt.implicitWidth + 16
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
                            text: root.rawQuery ? (root.results.length + " results") : (root.activeTab === "all" ? "Frequent" : "Tab to switch")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize - 2
                            color: Theme.muted
                        }
                    }

                    // Unified Results List + Empty State
                    Item {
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
                                    onClicked: root.activateItem(modelData)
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
                                            font.family: modelData.kind === "emoji" ? "Noto Color Emoji" : Theme.fontFamily
                                            font.pixelSize: modelData.kind === "emoji" ? (Theme.fontSize + 7) : (Theme.fontSize + 3)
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
                                            text: modelData.subtitle || ""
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
                                            text: modelData.badge || ""
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize - 3
                                            color: modelData.kind === "calc" ? Theme.bg : Theme.muted
                                        }
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.results.length === 0
                            text: root.activeTab === "files" && root.rawQuery.length < 2
                                  ? "Type at least 2 characters to search files"
                                  : (root.activeTab === "clip"
                                     ? "Clipboard history is empty"
                                     : "No matches")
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
