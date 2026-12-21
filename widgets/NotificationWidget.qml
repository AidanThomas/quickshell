pragma ComponentBehavior: Bound

import qs.config
import qs.components
import qs.widgets.notifications

import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Item {
    id: root

    required property Item popupOrigin

    implicitWidth: content.implicitWidth
    implicitHeight: Math.max(24, content.implicitHeight)

    readonly property var notifications: notificationServer.trackedNotifications.values.filter(n => n !== null)
    property alias metadata: preferences.metadata
    readonly property int maximumToasts: 5
    readonly property int toastDuration: 5000
    property var toastEntries: []
    property int truncatedToastCount: 0
    property double toastPausedAt: 0
    readonly property var pendingToasts: toastEntries.map(entry => notifications.find(n => n?.id === entry.id))
        .filter(n => n !== undefined && n !== null)
    readonly property int unreadCount: notifications.filter(n => isUnread(n)).length
    readonly property bool hasUrgent: notifications.some(n => n?.urgency === 2)
    readonly property bool doNotDisturb: preferences.quietUntil === -1
        || preferences.quietUntil > clock.now
    readonly property alias disclosure: notificationCenter.lifecycle
    readonly property bool popupOpen: notificationCenter.effectiveOpen || notificationCenter.historyOpening
    readonly property string statusDescription: `${unreadCount} unread notification${unreadCount === 1 ? "" : "s"}`
        + (doNotDisturb ? ", do not disturb enabled" : "")

    PersistentProperties {
        id: preferences
        property double quietUntil: 0
        property var metadata: ({})
    }

    QtObject {
        id: clock
        property double now: Date.now()
    }

    Timer {
        interval: 1000
        repeat: true
        running: preferences.quietUntil > 0
        onTriggered: {
            clock.now = Date.now();
            if (preferences.quietUntil <= clock.now)
                preferences.quietUntil = 0;
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: root.toastEntries.length > 0 && root.toastPausedAt === 0
        onTriggered: {
            const now = Date.now();
            const remaining = root.toastEntries.filter(entry => entry.expiresAt > now);
            if (remaining.length !== root.toastEntries.length)
                root.updateToastEntries(remaining);
        }
    }

    function updateToastEntries(entries) {
        if (entries.length !== 0 || toastEntries.length !== 0)
            toastEntries = entries;
        if (entries.length === 0) {
            truncatedToastCount = 0;
            toastPausedAt = 0;
        }
    }

    function enqueueToast(notification) {
        const now = toastPausedAt || Date.now();
        const entries = [{ id: notification.id, expiresAt: now + toastDuration },
            ...toastEntries.filter(entry => entry.id !== notification.id)];
        truncatedToastCount += Math.max(0, entries.length - maximumToasts);
        updateToastEntries(entries.slice(0, maximumToasts));
    }

    function hideToast(id) {
        updateToastEntries(toastEntries.filter(entry => entry.id !== id));
    }

    function clearToasts() {
        updateToastEntries([]);
    }

    function setToastPaused(paused) {
        if (paused) {
            if (toastEntries.length > 0 && toastPausedAt === 0)
                toastPausedAt = Date.now();
        } else if (toastPausedAt !== 0) {
            const elapsed = Date.now() - toastPausedAt;
            toastEntries = toastEntries.map(entry => ({
                id: entry.id,
                expiresAt: entry.expiresAt + elapsed
            }));
            toastPausedAt = 0;
        }
    }

    function isUnread(notification): bool {
        return notification !== null && !(metadata[notification.id]?.read ?? false);
    }

    function receivedAtFor(notification) {
        if (!notification)
            return null;
        const time = metadata[notification.id]?.receivedAt;
        return time ? new Date(time) : null;
    }

    function markRead(notification) {
        if (!notification)
            return;
        const previous = metadata[notification.id] ?? {};
        metadata = Object.assign({}, metadata, {
            [notification.id]: { receivedAt: previous.receivedAt, read: true }
        });
    }

    function markAllRead() {
        const next = Object.assign({}, metadata);
        for (const notification of notifications)
            next[notification.id] = { receivedAt: next[notification.id]?.receivedAt, read: true };
        metadata = next;
    }

    function setQuiet(duration) {
        clock.now = Date.now();
        preferences.quietUntil = duration > 0 ? clock.now + duration : duration;
    }

    onDoNotDisturbChanged: {
        if (doNotDisturb) {
            const criticalIds = pendingToasts.filter(n => n.urgency === 2).map(n => n.id);
            updateToastEntries(toastEntries.filter(entry => criticalIds.includes(entry.id)));
        }
    }

    function toggleDoNotDisturb() {
        setQuiet(doNotDisturb ? 0 : -1);
    }

    function requestPopupOpen(inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        return notificationCenter.openHistory(inputSource);
    }

    function togglePopup(inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        return notificationCenter.toggleHistory(inputSource);
    }

    function activate(inputSource = DisclosureLifecycle.ProgrammaticInput) {
        togglePopup(inputSource);
    }

    function dismissNotification(notification) {
        if (notification)
            notification.dismiss();
    }

    function clearNotifications() {
        for (const notification of Array.from(notifications)) {
            if (notification)
                notification.dismiss();
        }
    }

    function pruneMetadata() {
        const next = {};
        const activeIds = notifications.filter(n => n !== null).map(n => n.id);
        for (const id of activeIds) {
            if (metadata[id])
                next[id] = metadata[id];
        }
        metadata = next;
        updateToastEntries(toastEntries.filter(entry => activeIds.includes(entry.id)));
    }

    onNotificationsChanged: pruneMetadata()

    NotificationServer {
        id: notificationServer
        keepOnReload: true
        actionsSupported: true

        onNotification: notification => {
            notification.tracked = true;
            root.metadata = Object.assign({}, root.metadata, {
                [notification.id]: { receivedAt: Date.now(), read: false }
            });

            if (notificationCenter.historyOpening)
                return;
            if (root.doNotDisturb && notification.urgency !== 2)
                return;

            root.enqueueToast(notification);
            Qt.callLater(() => {
                if (!notificationCenter.historyOpening)
                    notificationCenter.showToast();
            });
        }
    }

    Item {
        id: content
        anchors.centerIn: parent
        implicitWidth: 28
        implicitHeight: 26
        width: implicitWidth
        height: implicitHeight

        ShellIcon {
            name: root.doNotDisturb ? "notifications.muted"
                : (root.unreadCount > 0 ? "notifications.ringing" : "notifications.default")
            iconSize: 20
            width: iconSize
            height: iconSize
            anchors.centerIn: parent
            color: root.hasUrgent ? Theme.accentRed
                : (root.doNotDisturb ? Theme.accentBlue : Theme.textPrimary)

            Behavior on color {
                ColorAnimation {
                    duration: MotionPreferences.duration(Theme.motionStateDuration)
                    easing.type: Theme.motionStateEasing
                }
            }
        }

        Rectangle {
            id: countBadge
            objectName: "notificationCountBadge"
            readonly property string label: root.unreadCount > 9 ? "9+" : String(root.unreadCount)

            anchors.top: parent.top
            anchors.right: parent.right
            width: Math.max(height, badgeText.implicitWidth + 6)
            height: 13
            radius: height / 2
            visible: root.unreadCount > 0 && !root.doNotDisturb
            color: root.hasUrgent ? Theme.accentRed : Theme.accentAmber
            border.width: 1
            border.color: Qt.rgba(Theme.popupSurface.r, Theme.popupSurface.g, Theme.popupSurface.b, 1)

            TextMetrics {
                id: badgeMetrics
                font: badgeText.font
                text: badgeText.text
            }

            Text {
                id: badgeText
                // Centre the visible glyphs instead of the font's line box.
                x: (countBadge.width - badgeMetrics.tightBoundingRect.width) / 2
                    - badgeMetrics.tightBoundingRect.x
                y: countBadge.height / 2 - baselineOffset
                    - badgeMetrics.tightBoundingRect.y - badgeMetrics.tightBoundingRect.height / 2
                text: countBadge.label
                color: countBadge.border.color
                font.family: Theme.fontFamily
                font.pixelSize: 9
                font.weight: Font.Bold
            }
        }
    }

    NotificationCenter {
        id: notificationCenter
        origin: root.popupOrigin
        notifications: root.notifications
        unreadCount: root.unreadCount
        readState: root.metadata
        receivedAtFor: root.receivedAtFor
        dismissNotification: root.dismissNotification
        clearNotifications: root.clearNotifications
        markRead: root.markRead
        markAllRead: root.markAllRead
        doNotDisturb: root.doNotDisturb
        toggleDoNotDisturb: root.toggleDoNotDisturb
        pendingToasts: root.pendingToasts
        truncatedToastCount: root.truncatedToastCount
        maximumToasts: root.maximumToasts
        onToastsConsumed: root.clearToasts()
        onToastHidden: notificationId => root.hideToast(notificationId)
        onToastPauseChanged: paused => root.setToastPaused(paused)
    }
}
