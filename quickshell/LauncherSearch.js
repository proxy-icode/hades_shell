function parse(tab, text) {
    const prefix = tab === "all" && /^\s*([fve])\s+/i.exec(text);
    if (!prefix) return { mode: tab, term: text.trim() };
    const modes = { f: "files", v: "clip", e: "emoji" };
    return { mode: modes[prefix[1].toLowerCase()], term: text.slice(prefix[0].length).trim() };
}

function key(item) {
    if (!item) return "";
    return item.kind + ":" + (item.entry?.id ?? item.filePath ?? item.clipId ?? item.copyText ?? item.title);
}

function parseClipboard(text) {
    const items = [];
    for (const line of text.split("\n")) {
        if (items.length === 40) break;
        const tab = line.indexOf("\t");
        if (tab <= 0) continue;
        const id = line.slice(0, tab);
        if (/^\d+$/.test(id)) items.push({ id, preview: line.slice(tab + 1).trim() });
    }
    return items;
}

function clipboardError(code) {
    switch (code) {
    case 10: return "History disabled";
    case 11: return "Install cliphist";
    case 12: return "Cannot read clipboard history";
    case 13: return "Clipboard item no longer available";
    case 14: return "Cannot copy with wl-copy";
    case 16: return "Clipboard update failed";
    case 15: return "Clipboard search timed out";
    default: return "Clipboard unavailable";
    }
}
