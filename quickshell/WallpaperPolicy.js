function kind(path) {
    if (typeof path !== "string" || !path.startsWith("/") || path.includes("\0")) return "";
    if (/\.(mp4|webm|mkv|mov)$/i.test(path)) return "video";
    if (/\.(png|jpe?g|webp|gif|avif)$/i.test(path)) return "image";
    return "";
}

function fileUrl(path) {
    return path ? "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/") : "";
}

function shouldPlay(paused, locked, fullscreen) {
    return !paused && !locked && !fullscreen;
}
