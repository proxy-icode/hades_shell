import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "MediaPlayer.js" as Playback

ShellRoot {
    // One IPC endpoint per session, independent of the number of displays.
    IpcHandler {
        target: "media"
        function control(action: string): void {
            const player = Playback.current(Mpris.players.values);
            if (!player) return;
            if (action === "next" && player.canGoNext) player.next();
            if (action === "previous" && player.canGoPrevious) player.previous();
            if (action === "toggle" && player.canTogglePlaying) player.togglePlaying();
        }
    }

    LockScreen { id: session; wallpaperService: desktopWallpaper }
    LauncherController { id: launcherController; lockScreen: session }
    WallpaperService { id: desktopWallpaper; locked: session.privateMode }

    Variants {
        model: Quickshell.screens
        Wallpaper { service: desktopWallpaper }
    }

    Variants {
        model: Quickshell.screens
        WorkspacePill {}
    }

    Variants {
        model: Quickshell.screens
        Island { lockScreen: session }
    }

    Variants {
        model: Quickshell.screens
        SystemPill { lockScreen: session }
    }

    Variants {
        model: Quickshell.screens
        Scope {
            id: output
            required property var modelData
            Launcher {
                id: launcherDrawer
                modelData: output.modelData
                controller: launcherController
                wallpaperService: desktopWallpaper
            }
            LauncherHandle { drawer: launcherDrawer }
        }
    }
}
