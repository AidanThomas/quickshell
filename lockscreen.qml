pragma ComponentBehavior: Bound

import qs.components
import qs.config
import qs.widgets.lockscreen

import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    id: root

    settings.watchFiles: false
    property bool unlockRequested: false
    readonly property string lockRequest: Quickshell.env("QUICKSHELL_LOCK_REQUEST") ?? ""

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    LockAuthentication {
        id: authController
        available: sessionLock.secure

        onAuthenticated: {
            if (!sessionLock.secure)
                return;
            root.unlockRequested = true;
            console.info("Session authentication succeeded");
            sessionLock.locked = false;
            quitTimer.start();
        }
    }

    WlSessionLock {
        id: sessionLock

        // The lock target is realized when Quickshell initializes the Wayland
        // manager, so the locked property is initially false.
        locked: true

        onSecureStateChanged: {
            if (secure) {
                console.info("Session lock secured");
                if (root.lockRequest.length > 0) {
                    Quickshell.execDetached(["quickshell", "--path", Quickshell.shellPath("shell.qml"),
                        "ipc", "call", "powerMenu", "lockReady", root.lockRequest]);
                }
            }
        }

        WlSessionLockSurface {
            id: surface
            color: "#080C15"

            LockScreenView {
                anchors.fill: parent
                output: surface.screen
                primary: LayoutPolicy.primaryScreens(Quickshell.screens)[0] === surface.screen
                authentication: authController
                date: clock.date
            }
        }
    }

    // The lock starts immediately at login, including before awww has started.
    // Re-query until each output has a wallpaper, while maintaining an opaque lock.
    Timer {
        interval: 2000
        repeat: true
        running: sessionLock.locked && Quickshell.screens.some(screen =>
            !WallpaperSource.pathsByOutput[screen.name])
        onTriggered: WallpaperSource.refresh()
    }

    Timer {
        id: quitTimer
        interval: 100
        onTriggered: {
            if (!sessionLock.locked && !sessionLock.secure)
                Qt.quit();
            else
                restart();
        }
    }

    Timer {
        interval: 3000
        running: !root.unlockRequested && !sessionLock.locked && !sessionLock.secure
        onTriggered: {
            // A rejected or unsupported lock leaves no lock object to release.
            if (!sessionLock.locked && !sessionLock.secure)
                Qt.exit(1);
        }
    }

    Component.onCompleted: {
        try {
            const wallpapers = JSON.parse(Quickshell.env("QUICKSHELL_LOCK_WALLPAPERS") ?? "{}");
            if (wallpapers && typeof wallpapers === "object")
                WallpaperSource.pathsByOutput = wallpapers;
        } catch (error) {
            // Direct launches use the wallpaper daemon and the local fallback.
        }
        if (Quickshell.screens.some(screen => !WallpaperSource.pathsByOutput[screen.name]))
            WallpaperSource.refresh();
    }
}
