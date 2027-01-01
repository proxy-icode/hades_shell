import QtQuick
import QtTest
import "../quickshell/MediaPlayer.js" as Playback

TestCase {
    name: "MediaPlayer"
    function test_selection() {
        const paused = { isPlaying: false };
        const playing = { isPlaying: true };
        compare(Playback.current([]), null);
        verify(Playback.current([paused]) === paused);
        verify(Playback.current([paused, playing]) === playing);
    }
}
