pragma Singleton

import Quickshell
import Quickshell.Services.Notifications
import QtQuick

Singleton {
    id: root

    property bool dnd: false
    onDndChanged: if (dnd) dismissToast()
    property bool suppressPreviews: false
    onSuppressPreviewsChanged: if (suppressPreviews) dismissToast()
    property var latestToast: null

    // Emitted when clicking a toast in the Island so SystemPill opens page 4
    signal openPanelRequested(var output)

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            if (!root.suppressPreviews && !root.dnd && !n.lastGeneration) {
                root.latestToast = n;
                toastTimer.restart();
            }
        }
    }

    Timer {
        id: toastTimer
        interval: 3500
        repeat: false
        onTriggered: root.latestToast = null
    }

    function isSystemNotif(n) {
        if (!n) return false;
        if (n.urgency === NotificationUrgency.Critical) return true;
        const app = (n.appName || "").toLowerCase();
        const sysKeywords = [
            "system", "network", "nm-applet", "bluetooth", "blueman",
            "battery", "power", "upower", "volume", "audio",
            "brightness", "screenshot", "grim", "hyprland", "systemd",
            "udiskie"
        ];
        return sysKeywords.some(k => app.includes(k));
    }

    readonly property var allNotifications: {
        const list = [];
        const vals = server.trackedNotifications.values;
        for (let i = vals.length - 1; i >= 0; i--) {
            if (vals[i]) list.push(vals[i]);
        }
        return list;
    }

    readonly property var systemNotifications: allNotifications.filter(n => isSystemNotif(n))
    readonly property var appNotifications: allNotifications.filter(n => !isSystemNotif(n))
    readonly property int unreadCount: allNotifications.length

    function dismiss(n) {
        if (!n) return;
        if (latestToast === n) latestToast = null;
        n.dismiss();
    }

    function clearAll() {
        latestToast = null;
        const copy = allNotifications.slice();
        for (const n of copy) {
            if (n) n.dismiss();
        }
    }

    function dismissToast() {
        toastTimer.stop();
        latestToast = null;
    }
}
