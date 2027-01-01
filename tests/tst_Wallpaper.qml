import QtQuick
import QtTest
import "../quickshell/WallpaperPolicy.js" as Policy

TestCase {
    name: "Wallpaper"
    function test_localMedia() {
        compare(Policy.kind("/Videos/Scene.MP4"), "video");
        compare(Policy.kind("/Images/cover.webp"), "image");
        compare(Policy.kind("https://example.com/a.mp4"), "");
        compare(Policy.kind("../a.mp4"), "");
        compare(Policy.kind("/a.sh"), "");
        compare(Policy.fileUrl("/A #1/50%.mp4"), "file:///A%20%231/50%25.mp4");
    }
    function test_playback() {
        for (let i = 0; i < 8; ++i)
            compare(Policy.shouldPlay(i & 1, i & 2, i & 4), i === 0);
    }
}
