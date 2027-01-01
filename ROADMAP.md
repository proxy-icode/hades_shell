# Hades Shell roadmap

Audit of `006cda5` on 2026-12-31. The numbered findings and line references below describe that baseline. Track implementation and validation separately here.

## Current checkout

The [README](README.md) describes the current layout. The launcher now limits clipboard previews to 40 entries. Calendar and clock use separate pages. The wallpaper picker, task list, media keys and brightness controls share the live desktop configuration. The notes below record earlier checkpoints and may describe superseded behavior.

## Implementation checkpoint 4 — project only

- Timer and Watch use 12 px vertical spacing, 6 px button gaps, 26 px controls and a 23 px clock. The calendar page grows by 22 px. The three minute presets remain.
- Keep aggregate charge and read health and cycles for the physical battery. Quickshell 0.3.2 already reports health in percent. The Yoga reported 95.34% and 49 cycles with AC connected at 0 W. Use kernel measurements when the active rate is unavailable. The read-only probe changed, while the privileged write operation remains unchanged.
- Clipboard mode searches every stored cliphist preview, subject to cliphist's own preview width and history limit. Delete removes a single entry. Clear all applies even to filtered-out entries and requires another click within five seconds. Changing the query or closing cancels confirmation. No automatic expiry added. Clearing history leaves the current Wayland clipboard alone.
- Verified the layout and deletion flow in an isolated two-output session with 65 synthetic entries. Charging under load was simulated. Live charging settings and clipboard history were untouched.

## Implementation checkpoint 3 — project only

### Power

BatteryService now shares UPower readings, PowerProfiles and caffeine across outputs. The 42 px selector uses 23 px icons and hides Performance when unavailable. Choose `auto`, `lenovo`, `threshold` or `disabled` using the mode setting in BatteryService.qml. Auto detects the Lenovo switch first, then a single standard battery end threshold. Multiple threshold batteries are left untouched. Threshold mode requests 80% by default, configurable from 50 to 99, and requests 100% to disable. Firmware may reject unsupported values. Lenovo chooses its own limit.

The Yoga exposes a root-owned Lenovo control. After reviewing the helper, an administrator can install it once from the repository root using the following command. Repeat after changes to the helper. No passwordless rule is needed.

```sh
sudo install -D -o root -g root -m 0755 quickshell/helpers/charge.py /usr/local/libexec/hades-charge
```

The UI invokes that fixed executable through pkexec. It requires a desktop authentication agent, validates the backend and prior state, writes one value and verifies readback. The shell itself never runs elevated. Check the toggle and restore the initial state only with permission on the target laptop. No administrator install or real charging change was performed during implementation.

### Island clock

On the third Island page, select Timer, Watch or Alarm. Watch has lap recording and a full-width lap list. In Alarms, click a time to edit it. An empty weekday selection means once at the next occurrence. Enabled schedules and labels persist in Quickshell state in alarms.json. Timer, stopwatch, laps and five-minute snoozes are session-only. All outputs share one clock and one player. Alarms are based on local wall time. The shell does not wake a suspended laptop. An occurrence detected a minute or more late produces a generic missed notification. Short delays ring normally. The lock screen hides labels and offers snooze and dismissal.

### Verification

Five Python tests include temporary Lenovo and threshold nodes, stale state, invalid values and ambiguous hardware. Thirty QtTest checks include midnight, repeating weekdays and duration formatting. Isolated two-output Quickshell tests checked shared countdowns, alarm reload, one-time disablement, snooze, missed events, laps and a single simulated audio player. Real Polkit prompts, hardware writes, suspend/resume, sound and fractional scaling still need target verification.

## Implementation checkpoint 2

### Launcher

- **Search** combines apps, actions, calculations and files. Files start after two characters and a 160 ms debounce. Use `f ` for files alone. Tab cycles Search, Clipboard and Emoji. Search never fetches clipboard entries unless you explicitly use `v `.
- **Clipboard** opens with Super+Shift+V or `qs ipc call launcher clipboard`. For a deployed Arch session, the required packages are `python`, `wl-clipboard` and `cliphist`. Both wl-paste watchers must run in that session to capture new text and image entries. Installing cliphist alone does not launch them. Missing tools, disabled collection, empty history, read failures and timeouts are distinct. The helper decodes into anonymous memory before invoking wl-copy so a failed decode leaves the current clipboard intact.
- **Emoji** opens with Super+period or `e `. Search English names, aliases and keywords. Use arrows to move, Page Up/Down for categories, Enter to copy and Escape to dismiss. Recent and Frequent are session-only. Noto Color Emoji provides glyphs, with actual coverage depending on the installed font. The grid loads on demand.
- **Data** ships offline with 3,963 fully qualified sequences from [Unicode Emoji 18.0](https://www.unicode.org/Public/emoji/latest/emoji-test.txt), [English CLDR annotations](https://github.com/unicode-org/cldr-json/tree/main/cldr-json/cldr-annotations-full/annotations/en) and the previous Hades aliases. The source hashes are embedded in the JSON. The Unicode license is alongside it. Rebuild with `python tools/build_emoji.py emoji-test.txt annotations.json` after downloading both data files. Check the group order and update the coverage test on upgrades.

### Desktop wallpaper

One shared selection drives a background surface per output. The project removes mpvpaper autostart. The lock screen still uses its own appearance settings. Qt Multimedia and a working video backend (tested with qt6-multimedia-ffmpeg) are required. Only local absolute paths are accepted. The first launch uses a dark solid colour unless HADES_WALLPAPER supplies a path. Set an image first to choose a fallback, then a video. Example commands for a session running this build follow.

```sh
qs ipc call wallpaper set "$HOME/Pictures/cover.png"
qs ipc call wallpaper set "$HOME/Videos/wallpaper.mp4"
qs ipc call wallpaper status
qs ipc call wallpaper pause
qs ipc call wallpaper resume
```

`set` starts loading. Check `status` for the selected path, manual pause flag, pending load and error. Successful selections persist in Quickshell's per-shell state directory. Manual pause lasts for the session. Playback also pauses under the lock and on the output with a fullscreen workspace. GIF and WebP desktop backgrounds display a still frame. Videos loop without audio. Closing an output destroys its player. A failed load returns to the saved still or solid background.

### Validation

Run the Qt and Lua checks below plus `python -B -m unittest discover -s tests`. For an isolated stress test, `bash tests/wallpaper-soak.sh 60 100` requires Sway, FFmpeg, Quickshell and dbus-run-session. It creates its own headless outputs, D-Bus session and temporary state, then reports the path to the TSV samples. Use a Qt Quick graphics backend supporting video output. The Qt Quick software scene graph can decode video without rendering changing frames.

The installed binaries here are Quickshell 0.3.2 and Hyprland 0.57.2. The Quickshell package still warns about Qt 6.12.0 versus runtime 6.12.1. All interactive validation used a separate headless Sway compositor. Image checks verified OpenGL playback and pause, hotplug, persisted paths containing spaces and #, and missing-video fallback. Synthetic keyboard and clipboard checks covered category changes, emoji copy and recent use, text restore, Tab, Escape, prefixes and absent or disabled cliphist. Native Hyprland fullscreen behaviour and hardware video decoding need target-machine verification.

**Clipboard follow-up, 2027-01-01.** Installed the checksum-verified Arch cliphist 0.7.0 binary in the user's local bin directory. This copy is outside pacman management. Both existing live watchers and Quickshell already included that directory on PATH. An empty history was initialised and the live list operation succeeded with its output discarded. Text and PNG capture and decode passed on an isolated display, using a separate database.

**Memory check.** Two headless outputs completed 100 switches with both the software and OpenGL scene graphs. The software test sampled the whole shell at 392 MiB after five minutes and 392 MiB after 45 minutes, with 37 open descriptors at both readings. This is encouraging for the test MP4 and does not establish the memory behaviour of animated GIFs, hardware video decoding or other resolutions.

## Implementation checkpoint 1

- **P0.1 implemented for shell-initiated actions** — One LockScreen owns all surfaces, IPC and PAM. Super+L requests a lock. Suspend waits for compositor confirmation, with a five-second acquisition timeout. Locking closes overlays and suppresses notification previews. PAM failures, retries and additional prompts are handled. Reboot and shutdown require a second click or launcher Ctrl+Enter within five seconds.
- **P0.2 implemented for launch and secret handling** — Terminal launches use parsed arguments and the desktop working directory. Entries requiring unsupported %i, %c or %k substitution report an error. Protected Wi-Fi uses [Quickshell Networking](https://quickshell.org/docs/v0.3.2/types/Quickshell.Networking/WifiNetwork/) for unambiguous personal networks, falling back to Ghostty with nmtui for manual selection. Passwords no longer enter nmcli arguments. External device and media labels use plain text.
- **Clipboard privacy** — Text and image history remain enabled by default. Set `clipboardHistory = false` in the repository Lua configuration before deployment to disable capture and launcher previews on next login. Existing cliphist data persists independently. To intentionally erase it, use `cliphist wipe` after reviewing what will be lost. Closing or locking clears the drawer's temporary previews only.
- **P1.3–4 partial** — Single launcher IPC and history owner, per-output drawers, native atomic cache writes, application discovery updates, literal NUL-separated file searches, provider cancellation and selection preservation. Workspace routing, notification ownership per output, calculator replacement and clipboard decode failure handling remain open.

### Validation and remaining gates

Run from the repository root, without starting a shell session.

```sh
luac -p hyprland.lua
for file in quickshell/*.qml quickshell/widgets/*.qml tests/*.qml; do
    /usr/lib/qt6/bin/qmlformat "$file" >/dev/null || exit 1
done
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software /usr/lib/qt6/bin/qmltestrunner -input tests
```

QtTest uses fake PAM and compositor objects and captures power signals. No real passwords or power commands are needed. The first run passed all 16 QtTest checks including suite setup and teardown.

A separate headless Sway session ran temporary, checksum-verified Arch Quickshell 0.3.2 with isolated XDG directories, private D-Bus and stubbed power commands. The original duplicate IPC warnings were reproduced, then eliminated. A third output added while locked received a surface. Instrumented checks covered lock confirmation, one simulated suspend, power confirmation, launcher routing fallback, argument boundaries, cache persistence, literal filenames including newlines, clipboard cancellation, missing cliphist and Wi-Fi input clearing.

**Before daily use** verify the actual target build. The test package warned that it was built against Qt 6.12.0 while the host has 6.12.1. Standalone qmllint also reported import and singleton resolution warnings. Live Hyprland focus routing, physical hotplug, actual PAM, NetworkManager, media playback and suspend/resume have not been verified. External sleep, lid-close and idle locking still need dedicated integration. Do not rely on the launcher guard for these paths. Keep the recovery console available for lock tests.

## Baseline and first checkpoint

- **Repository** — Reviewed all 23 QML files, Hyprland Lua, both Thunar files and .gitignore. Git reports 26 tracked paths under `.config/` deleted and their counterparts at the repository root untracked. All 26 pairs matched HEAD byte for byte. Paths below use the working tree, with QML paths relative to `quickshell/`. Before implementation, agree on the canonical tree and record any relocation separately. Stage explicit files only. Avoid committing deletions or maintaining two copies.
- **Installed here** — CachyOS (Arch family). `Hyprland --version` reported **0.57.2**, commit `11cbc6c`. Local pacman metadata confirms **0.57.2-6.1**. Pacman also warned about unknown signature trust for the openai-chatgpt repository. No trust settings changed. This checks the installed binary, not a running compositor.
- **Quickshell unresolved** — Neither `qs` nor `quickshell` resolved on PATH. No matching local pacman package or installation found under /usr, /opt or the user bin directory checked. Qt 6.12.1 qmllint could not import Quickshell. Also missing from PATH here are cliphist and mpvpaper. No package installation attempted. On the target host record the executable path, its `--version`, owning package via `pacman -Qo`, Qt version and available modules. Verify startup and IPC use the same build and configuration (`hyprland.lua:21,33–39,265–266`). The linked v0.2.1 docs are reference points, not an inferred installation.
- **Passed locally** — `luac -p hyprland.lua`, XML parsing of `Thunar/uca.xml` and read-only `qmlformat` parsing of all 23 files. These do not validate Lua dispatchers, QML types, PAM, devices or rendering. No live session tests performed.

Start with a disposable user session or VM, a separate D-Bus session and a recovery console. Use a temporary configuration root, dummy secrets, synthetic notifications and stub power commands. Record baseline screenshots and idle measurements before changing code. Never point test IPC at the daily shell. Keep each numbered item independently reviewable, repeat its checks after each change and revert the failing increment in the test copy before proceeding.

## P0 — Protect the session and credentials

### 1. Give one controller ownership of locking

`shell.qml:24–27` creates a LockScreen per output. Each owns the same lock IPC target, a PAM context and a session lock. [WlSessionLock](https://quickshell.org/docs/v0.2.1/types/Quickshell.Wayland/WlSessionLock/) already supplies a surface per output. Multiple owners risk registration conflicts and losing the owner on unplug. The local locked flag records intent. The launcher directly requests suspend (`Launcher.qml:124`) without checking compositor confirmation.

1. Instantiate LockScreen once under ShellRoot. Retain one lock handler, one PAM conversation and the existing per-output surface design. Separate requested, secure and authenticating states. Make repeat requests idempotent. Close open overlays and suppress private previews on request.
2. Route lock IPC, a dedicated Hyprland shortcut and launcher actions through that controller. Queue at most one requested suspend until the compositor reports secure. Refuse it on failure or timeout, report failure visibly and allow retry. Cover external sleep and idle separately with a tested session manager or logind delay inhibitor. Verify its timeout behaviour. A launcher guard alone cannot cover lid close.
3. In `LockScreen.qml:55–86`, check [PamContext.start()](https://quickshell.org/docs/v0.2.1/types/Quickshell.Services.Pam/PamContext/), distinguish backend errors from denial and handle additional prompts explicitly. Currently the first response consumes the pending password and subsequent prompts get an empty string. Clear pending data and all surface inputs on submission, cancellation, failure and teardown. Only a current successful attempt can release the lock. Review the login PAM stack on the target without editing it.
4. Require explicit confirmation for reboot and shutdown, including the unauthenticated power menu. Review which locked media and microphone bindings in `hyprland.lua:300–311` should remain available.

**Pass when** one and two outputs each show full coverage with one owner. Test repeated IPC, hotplug during authentication, simultaneous submissions, incorrect password, unavailable PAM, a second prompt, lock rejection and suspend/resume. No failed path requests sleep or unlocks. Test shell loss only in the recovery-ready VM. Document recovery before enabling autolock since losing a secure lock client can leave a solid locked screen.

### 2. Remove avoidable secret exposure and shell interpretation

- `widgets/WifiMenu.qml:82–95,603–650` puts the passphrase in nmcli argv and retains the command on a Process. Delegate secret collection to a NetworkManager secret agent or a compatible connection editor. Remove the password-bearing command and clear any temporary input on submit, close, failure and lock. Avoid logging command payloads.
- `Launcher.qml:417–433` passes terminal desktop-entry execString to Ghostty through sh -c. This adds shell interpretation and mishandles desktop field codes. Keep native execution for supported entries. Verify [DesktopEntry](https://quickshell.org/docs/v0.2.1/types/Quickshell/DesktopEntry/) semantics first. For terminal apps pass parsed command arguments directly after Ghostty's -e and honour the working directory, or delegate to a desktop-aware launcher where field expansion is needed. Report unsupported cases.
- `hyprland.lua:37–38` stores both image and text clipboard history. Document retention, provide opt-out and clear controls, and purge in-memory launcher previews on close and lock. Avoid deleting persisted user history implicitly. Set external SSIDs, Bluetooth names and media labels to Text.PlainText as the notification cards already do.

**Pass when** a dummy Wi-Fi secret is absent from process arguments and logs, and test desktop entries preserve spaces, literal punctuation, working directory and field-code semantics. Verify lock and reopen with clipboard history disabled.

## P1 — Make behaviour predictable across outputs

### 3. Route views to the correct screen

- Preserve the explicit screen bindings in WorkspacePill, Island and SystemPill. `shell.qml:19–22` repeats Launcher while `Launcher.qml:8–61` lacks a modelData screen binding and registers the same IPC target per instance. Move IPC, history and active-output selection into one LauncherController. Bind each drawer and chin to its output. Clicks target their own screen, shortcuts target the focused monitor, with a deterministic fallback. Only one view may request exclusive keyboard focus. Close and release focus on removal.
- Pass WorkspacePill.screen to `widgets/Workspaces.qml:17–38,86–120`. Resolve the corresponding Hyprland monitor and its active workspace instead of global focusedWorkspace. Define occupancy for numeric workspaces and handle special workspaces separately. Route wheel and click to the originating monitor. Verify Lua dispatch syntax against the installed compositor. Render five slots plus animation overscan using windowStart, avoiding a delegate for every ID through maxWs.
- `Island.qml:24,46–63,130–135` mirrors a global toast and emits a destination-free signal. Every `SystemPill.qml:40–46` listens. Select one output when a toast arrives and pass its identity through openPanelRequested. Reassign or dismiss safely on unplug.

**Pass when** two different active workspaces remain highlighted independently. Test ID 1000, rotated displays, mixed scale, focus changes, both chins, Super+Space, Super+period and unplug while open. One shortcut opens one drawer, one click opens one panel and Escape restores application focus. Repeat with one output.

### 4. Stabilise launcher queries, selection and persistence

1. Parse the effective mode once before trimming the search term. Currently trimming loses a bare prefix plus space. `Launcher.qml:248–267,471–526,688–693` can run file searches for clipboard or emoji prefixes. Start only relevant providers. Clear stale rows immediately. Invalidate timers and requests on tab change, close and lock.
2. Associate each invocation with an immutable generation, mode and query. Serialise cancellation and restart, dropping late results. Every rebuild currently resets selectedIndex, so a late completion can change what Enter runs. Preserve a stable item key and reject stale activation. Require confirmation for destructive actions even after keyboard selection.
3. **Reproduced** with fd 10.5.2 against the repository. Query `a[` returned exit 1 with the current regex arguments and exit 0 with `--fixed-strings`. Stderr is discarded. Use direct argv, literal matching, the existing exclusions and result cap, and NUL-delimited paths where supported. Distinguish missing provider, failure and no matches. Check cliphist decode and copy separately so a failed decode cannot overwrite the clipboard.
4. Replace detached truncating writes (`Launcher.qml:96–111,447–462`) with one serialised, atomic writer under XDG cache. Validate history records, merge launches during initial load and recover from malformed JSON. Refresh clipboard data on entry. Cache normalised DesktopEntries fields and invalidate on application changes. Bound calculator input and replace dynamic Function evaluation with a tested arithmetic parser preserving percent and exponent behaviour.

**Pass when** delayed results cannot override a newer query, close or keyboard selection. Exercise rapid typing, empty prefixes, spaces, missing tools, corrupted history, concurrent launches, desktop entry changes and calculator errors. Reopening shows the latest valid history.

### 5. Separate notification lifetime, visibility and read state

`NotifService.qml:16–38,53–84` tracks every notification. Its 3.5-second timer only clears latestToast. The bell counts every tracked item as unread. System and app lists are rebuilt separately and two Repeaters in `widgets/NotificationMenu.qml:122–161` instantiate cards per output.

1. Keep the existing singleton and keepOnReload. Track live IDs and replacements, clear stale references on client close and implement [Notification expiry](https://quickshell.org/docs/v0.2.1/types/Quickshell.Services.Notifications/Notification/) using the installed API's units and default/never-expire values. Distinguish expiry from user dismissal. Keep any optional history bounded and separate from live objects. Never silently evict ongoing notifications to meet a history cap.
2. Mark visible entries read on viewing. Preserve the bell dot for unseen items. Turning on DND should stop the current marquee and suppress new toasts while retaining panel entries. Avoid replay after reload or unlock. Treat app-name keyword classification as presentation only.
3. Match advertised actions, images and persistence to actual behaviour. Disable unsupported capabilities until implemented. For supported actions invoke only current live actions. Replace eager cards with a sectioned ListView preserving System and App headings and plain text. Batch large clears and update grouping once per change.

**Pass when** replacement updates one card and its toast, client close removes it, timed and persistent items differ correctly, DND toggles immediately, read counts survive panel changes and reload produces no duplicate toasts. Test 500 synthetic arrivals, Clear and another notification daemon owning the bus.

## P2 — Reduce duplicated work and isolate platform dependencies

### 6. Move state out of per-screen widgets, one service per change

Follow Theme and NotifService's singleton pattern. Keep hover, menu page, swipe state and geometry local. Publish typed state, availability, busy and error properties with explicit operations. Give each backend one owner, reject overlapping writes, check exit status and reconcile with observed state. Keep fixed-command fallbacks behind the same interface only where the installed build lacks support.

| Order | Source and finding | Implementation and check |
| --- | --- | --- |
| 1. Power | Battery starts at 100% and samples the first BAT every 5 s. BatteryMenu separately reads sysfs every 2 s while active and owns the sleep inhibitor. | Use Quickshell.Services.UPower for aggregate charge and status. Expose unavailable on desktops. Share one caffeine inhibitor across screens. Isolate profiles and IdeaPad conservation mode, read back after changes and respect existing permissions. Test two batteries, no battery, denied write and unplug with caffeine enabled. |
| 2. Network | Network polls nmcli every 3 s plus a Wi-Fi query off Ethernet. WifiMenu duplicates parsing, matches profile names to SSIDs and disconnects the first Wi-Fi device. | Prefer a verified native NetworkManager binding or event-driven D-Bus adapter. Otherwise centralise nmcli with stable locale and escaping. Track device, access point and profile UUID separately. Use the actual interface for disconnect and UUID for forget. Test duplicate SSIDs, renamed profiles, escaped names, two adapters and daemon loss. |
| 3. Bluetooth | Bluetooth polls every 3 s. BluetoothMenu polls every 2.5 s while open and runs per-device commands. Pair also grants trust automatically. | Check installed Quickshell Bluetooth support, otherwise wrap BlueZ events. Share one timed discovery session, stop after the last viewer closes and separate trust from pairing. Test rejected pairing, adapter removal and names containing delimiters. |
| 4. Timer and clock | CalendarTimer counts callbacks per Island and owns alarm playback. Closing an output can destroy its timer. Calendar date refresh depends on manual reset. | Move the deadline, pause state and alarm into TimerService. Recompute on resume, emit one completion and use Clock's minute-precision SystemClock for dates, including lock time. Keep month browsing local. Test midnight, suspend and output removal. |
| 5. Audio and media | Audio already uses PipeWire and Media uses MPRIS. Each view chooses its own player and visible views trigger position updates. | Share sink tracking and player selection, route launcher volume through the same service and refresh progress once while visible and playing. Preserve hardware keys. Test default sink loss, two players and no players. |

### 7. Measure before tuning

- The three collapsed status widgets schedule roughly **52 top-level poll cycles per minute per output** (12 battery + 20 Bluetooth + 20 network), before Wi-Fi fallback and child commands. This is a timer estimate, not measured CPU usage. Aim for zero periodic external status commands with native backends and a constant fallback rate as displays are added.
- Preserve SystemStats' active-page guard. Share sampling between visible views, refresh CPU deltas after reopening, read /proc directly where supported and sample disk and expensive GPU probes less often. Label frequency ratios separately from utilisation. Stop sampling with no viewers. Lazy-load heavy menu content only after persistent state moves out.
- `hyprland.lua:36` launches mpvpaper for all outputs. Wallpaper.qml is not instantiated. Avoid enabling a second renderer. Make the hard-coded lock and optional wallpaper paths configurable, retain a solid fallback and profile video decoding per output. Stop hidden marquee and background animation work. Keep the existing blur rule.
- Compare three 60-second runs each for one and two outputs, idle and with menus open, under identical wallpaper conditions. Record median CPU, RSS, child starts, frame times and p95 key-to-results latency with a fixed app/file fixture. Include a hotplug loop and notification burst. Require no extra idle backend polling on output two, no accumulating workers and no latency regression. Investigate memory growth after repeated open/close cycles.

## P3 — Maintainability and release checks

- Split Launcher into controller, providers, scoring functions and the existing drawer. Split Wi-Fi and Bluetooth delegates after service extraction. Test pure parsing and scoring functions with fixtures. Keep one place for configurable programs, cache paths, wallpaper and feature availability. Document required and optional packages, IPC names, PAM assumptions and recovery in README. Keep Thunar accelerators and the exo-open custom action independent, and verify the action in a directory containing spaces.
- Add CI for Lua syntax, XML, read-only QML parsing and qmllint with the pinned Quickshell imports. Treat unresolved imports as an incomplete check. Add isolated smoke tests for one IPC registration per target, simulated provider failures and notification lifecycle. Keep compositor, lock, suspend and hardware checks in a separate disposable-session checklist.
- **Visual acceptance for every step** — Preserve Theme.qml smoked glass, ice-white accents, JetBrainsMono Nerd Font, 32 px bar, five workspace slots, pill positions, drawer chin, motion and lock composition. Compare before/after captures at 100%, 125% and 150% scaling for collapsed, expanded, toast, drawer and lock states. Check narrow outputs for clipping and transparent areas for click-through. Use synthetic data only.
- Promote changes only after the relevant checks pass. Keep a known-good test configuration for rollback. Deployment, live configuration changes, compositor restarts and remote pushes are outside this audit.
