# Hades Shell

A Quickshell desktop for Hyprland with a compact media island, an app and file launcher, a wallpaper picker, and a PAM-backed lock screen. The island also holds system stats, a calendar, tasks, alarms, a timer and a stopwatch.

## Quick start

This tree follows the Lua configuration used by Hyprland 0.57.2. The reference setup runs CachyOS with Quickshell 0.3.2 and Qt 6.12.1. Run `qs --version -v` and compare the runtime and build versions of Qt after upgrades.

1. Install Quickshell with Wayland, Hyprland, PAM and PipeWire support. Use a session with systemd-logind, a working `login` PAM service and a polkit agent. The supplied Hyprland config starts `hyprpolkitagent`.
2. Install the components below for the features you use. The default apps are Ghostty and Dolphin. Set your own in [hyprland.lua](hyprland.lua).
3. Preview the shell from this checkout in a separate Hyprland session with `qs -p "$PWD/quickshell/shell.qml"`. Avoid running two notification servers or two copies of the shell in one session.
4. Back up existing configs. Copy `quickshell/` to `~/.config/quickshell/`. Review and merge `hyprland.lua` and `hypridle.conf` into `~/.config/hypr/`. Keep only one Quickshell startup command. The legacy Thunar settings are optional.
5. Put images or videos in `~/Pictures/Wallpapers/`. Sign out and back in to run the startup commands. Verify locking and unlocking in a test session before relying on suspend.

## Desktop components

| Feature | Programs and services |
| --- | --- |
| Audio and media | PipeWire, WirePlumber, MPRIS players, Qt Multimedia, FFmpeg |
| Network and Bluetooth | NetworkManager, BlueZ and their CLI tools. Settings use nm-connection-editor and Blueman when available, with Ghostty fallbacks for nmtui and bluetoothctl. |
| Search and clipboard | Python 3, fd, wl-clipboard, cliphist and coreutils |
| Screenshots and brightness | grim, slurp, brightnessctl or logind via busctl |
| Power and idle | UPower, power-profiles-daemon, Hypridle and systemd-inhibit |
| Desktop integration | Hyprland and GTK desktop portals, rtkit, libnotify, xdg-utils, qt6ct, btop and the freedesktop sound theme |
| Appearance | JetBrainsMono Nerd Font and a color emoji font. Edit [Theme.qml](quickshell/Theme.qml) to change colors and typography. |

**Clipboard privacy.** The supplied config stores text and images in cliphist. The launcher previews the most recent 40 entries. This limit does not expire older history. Set `clipboardHistory = false` in the Lua config before login to disable the watchers and previews. Existing history is retained.

**Locking.** Super + L requests a session lock. The shell's suspend action waits for compositor confirmation. Hypridle requests a lock before sleep and reports inactivity after five minutes. No timed auto-lock is configured. The optional battery charge limit helper requires separate review and installation as described in [ROADMAP.md](ROADMAP.md).

## Shortcuts

| Keys | Action |
| --- | --- |
| Super + Space | Toggle launcher. Prefix searches with `f `, `e ` or `v ` for files, emoji or clipboard. |
| Super + W | Select wallpaper |
| Super + . | Emoji picker |
| Super + Shift + V | Clipboard history |
| Super + Q / Super + E | Terminal / file manager |
| Super + Shift + S | Copy a selected region |
| Super + Shift + P | Save a selected region in ~/Pictures/Screenshots |
| Print | Copy the entire screen |
| Super + L | Lock session |

## Checks

Run these from the repository root with Qt 6 tools installed.

```sh
python3 -B -m unittest discover -s tests
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests
hyprland --verify-config -c "$PWD/hyprland.lua"
```

The unit tests use fake devices, clipboard tools and authentication backends. Live suspend, authentication and monitor changes require session testing. See the [roadmap](ROADMAP.md) for the development history.

The bundled emoji catalogue uses Unicode data under the [Unicode License v3](quickshell/data/LICENSE.unicode).
