// Keyboard controls and the island should always address the same player.
function current(players) {
    for (const player of players) {
        if (player.isPlaying) return player;
    }
    return players[0] ?? null;
}
