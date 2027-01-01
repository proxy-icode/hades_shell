#!/usr/bin/env bash
# Run under a disposable headless compositor, never the caller's display or bus.
# Usage: bash tests/wallpaper-soak.sh [minutes] [switches]
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
minutes=${1:-60}
switches=${2:-100}
[[ $minutes =~ ^[0-9]+$ && $switches =~ ^[0-9]+$ ]] || exit 2
for tool in qs ffmpeg dbus-run-session sway; do command -v "$tool" >/dev/null; done
work=$(mktemp -d /tmp/hades-soak.XXXXXXXX)
echo "Temporary test data and logs in $work" >&2
cp -r "$repo/quickshell" "$work/shell"
cd "$work"
unset WAYLAND_DISPLAY WAYLAND_SOCKET DISPLAY SWAYSOCK HYPRLAND_INSTANCE_SIGNATURE DBUS_SESSION_BUS_ADDRESS
export HOME=$work/home XDG_RUNTIME_DIR=$work/runtime XDG_CONFIG_HOME=$work/config
export XDG_CACHE_HOME=$work/cache XDG_STATE_HOME=$work/state XDG_DATA_HOME=$work/data
export DBUS_SYSTEM_BUS_ADDRESS=unix:path=$work/no-system-bus
export WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_HEADLESS_OUTPUTS=2 QT_QPA_PLATFORM=wayland
mkdir -m700 home runtime config cache state data stubs
for tool in nmcli systemctl bluetoothctl; do
    printf '#!/bin/sh\nexit 1\n' > "stubs/$tool"
    chmod +x "stubs/$tool"
done
export PATH=$work/stubs:$PATH
printf 'xwayland disable\noutput * mode 640x360\n' > sway.conf
ffmpeg -loglevel error -f lavfi -i testsrc2=size=640x360:rate=24 -t 4 -an -c:v libx264 -pix_fmt yuv420p a.mp4
cp a.mp4 'b #2.mp4'
export work minutes switches
dbus-run-session -- bash -eu <<'SESSION'
sway -c "$work/sway.conf" > sway.log 2>&1 &
s=$!
cleanup() {
    if [[ -n ${q:-} ]]; then kill "$q" 2>/dev/null || true; fi
    kill "$s" 2>/dev/null || true
}
trap cleanup EXIT
for _ in {1..50}; do
    WAYLAND_DISPLAY=$(find "$XDG_RUNTIME_DIR" -type s -name 'wayland-*' -printf '%f' -quit)
    [[ -n $WAYLAND_DISPLAY ]] && break
    sleep .1
done
[[ -S "$XDG_RUNTIME_DIR/$WAYLAND_DISPLAY" ]]
export WAYLAND_DISPLAY
qs -p "$work/shell" --no-color > shell.log 2>&1 &
q=$!
ipc() { qs -p "$work/shell" ipc call wallpaper "$@"; }
for _ in {1..50}; do
    if ipc status >/dev/null 2>&1; then break; fi
    sleep .1
done
sample() {
    local rss
    rss=$(awk '/^VmRSS:/ {print $2}' /proc/$q/status)
    printf '%s\t%s\t%s\t%s\n' "$1" "$(date +%s)" "$rss" "$(ls /proc/$q/fd | wc -l)"
}
{
    printf 'phase\tunix_time\trss_kib\tfile_descriptors\n'
    sample baseline
    for ((i=1; i<=switches; i++)); do
        if ((i%2)); then file="$work/a.mp4"; else file="$work/b #2.mp4"; fi
        ipc set "$file" >/dev/null
        sleep .6
        state=$(ipc status)
        [[ $state == *"$file"* && $state == *'"pending":false,"error":""'* ]] || exit 1
        sample "change$i"
    done
    for ((i=0; i<=minutes*2; i++)); do
        sample "loop$i"
        if ((i<minutes*2)); then sleep 30; fi
    done
} > memory.tsv
tail -3 memory.tsv
SESSION
