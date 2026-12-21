import qs.components
import qs.widgets
import qs.config
import QtQuick
import Quickshell
import "widgets/notifications/NotificationUtils.js" as NotificationUtils

ShellRoot {
    id: test
    property int stage: 0
    property double capReadyAt: 0
    property real cappedBackingHeight: 0
    property real notificationIconWidth: 0
    function check(condition, message) {
        if (!condition) {
            console.error("INBOX_FAIL " + message);
            Qt.exit(1);
        }
    }

    function checkEdgePlacement() {
        const panel = widget.disclosure.focusTarget.QsWindow.window;
        const surface = panel.inputTarget;
        const sideGap = widget.disclosure.exclusiveInScope ? 0 : Theme.screenEdgeGap;
        check(Math.abs(surface.x + surface.width + sideGap - panel.screen.width) < 1,
            "surface aligned to right edge");
        const verticalGap = widget.disclosure.exclusiveInScope ? Theme.screenEdgeGap * 2 : Theme.screenEdgeGap;
        check(surface.y === Theme.barReservedHeight + verticalGap, "surface below bar");
        if (widget.disclosure.exclusiveInScope) {
            check(Math.abs(surface.y + surface.height + verticalGap - panel.screen.height) < 1,
                "history fills available monitor height");
            const dndToggle = findItem(surface, "notificationDndToggle");
            check(dndToggle !== null, "DND toggle exists in header");
            if (dndToggle) {
                const corner = dndToggle.mapToItem(surface, dndToggle.width, 0);
                check(Math.abs(corner.x - (surface.width - 12)) < 1 && Math.abs(corner.y - 12) < 1,
                    "DND toggle pinned to top right");
            }
        }
    }

    function findItem(item, name) {
        if (item.objectName === name)
            return item;
        for (const child of item.children) {
            const found = findItem(child, name);
            if (found)
                return found;
        }
        return null;
    }

    function checkToastRows() {
        const panel = widget.disclosure.focusTarget.QsWindow.window;
        const rows = findItem(panel.inputTarget, "notificationToastRows");
        const repeater = findItem(panel.inputTarget, "notificationToastRepeater");
        if (!rows || !repeater)
            return;
        // The column positions delegates during polish. Check the geometry that
        // will be rendered, including while the row height is animating.
        rows.forceLayout();
        if (cappedBackingHeight > 0 && widget.pendingToasts.length === widget.maximumToasts)
            check(Math.abs(panel.inputTarget.height - cappedBackingHeight) < 0.5,
                "backing height changes while replacing a capped toast");
        let previous = null;
        for (let index = 0; index < repeater.count; index++) {
            const current = repeater.itemAt(index);
            if (!current || current.height <= 0)
                continue;
            if (previous)
                check(current.y + 0.5 >= previous.y + previous.height,
                    "toast rows overlap at index " + index + ": " + current.y + " < " + (previous.y + previous.height));
            previous = current;
        }
    }

    PanelWindow {
        anchors { top: true; right: true }
        implicitWidth: 160
        implicitHeight: 52
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        Item {
            id: origin
            x: 40
            y: 8
            width: 60
            height: 36
            NotificationWidget {
                id: widget
                anchors.centerIn: parent
                popupOrigin: origin
            }
        }
    }

    Timer {
        interval: 16
        running: !widget.disclosure.exclusiveInScope && widget.disclosure.interactive
        repeat: true
        onTriggered: test.checkToastRows()
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            if (test.stage === 0 && widget.notifications.length >= 2
                    && widget.disclosure.lifecycleState === DisclosureLifecycle.Open) {
                test.check(widget.unreadCount === 2, "arrival unread count");
                const badge = test.findItem(widget, "notificationCountBadge");
                test.check(badge && badge.visible && badge.label === "2", "unread count inside bell badge");
                test.notificationIconWidth = widget.implicitWidth;
                test.check(widget.pendingToasts.length === 2, "two visible toasts");
                test.check(widget.pendingToasts[0].summary === "Second message", "newest toast first");
                const sections = NotificationUtils.historySections(widget.notifications, widget.metadata, false);
                test.check(sections.unread.length === 2 && sections.earlier.length === 0, "unread section");
                test.check(sections.unread[0].summary === "Second message", "newest unread first");
                test.check(NotificationUtils.historyRows(sections, false).length === 3, "heading and unread rows");
                test.check(widget.notifications[0].actions.length === 1, "provided action retained");
                test.check(widget.disclosure.requestedOpen, "toast opened");
                test.check(!widget.disclosure.exclusiveInScope, "toast focus");
                test.checkEdgePlacement();
                test.check(widget.disclosure.focusTarget.QsWindow.window.inputTarget.height > 100,
                    "joined stack expands to fit both toasts");
                test.stage = 7;
                console.log("INBOX_READY_BURST");
            } else if (test.stage === 7 && widget.notifications.length >= 5) {
                test.check(widget.pendingToasts.length === 5, "five toast cap");
                test.capReadyAt = Date.now() + 350;
                test.stage = 11;
            } else if (test.stage === 11 && Date.now() >= test.capReadyAt) {
                test.cappedBackingHeight = widget.disclosure.focusTarget.QsWindow.window.inputTarget.height;
                test.check(test.cappedBackingHeight > 200, "full backing height");
                test.stage = 12;
                console.log("INBOX_READY_CAP");
            } else if (test.stage === 12 && widget.notifications.length >= 7) {
                test.check(widget.pendingToasts.length === 5, "five toast cap");
                test.check(widget.pendingToasts[0].summary === "Group 5", "burst newest first");
                test.check(widget.truncatedToastCount === 2, "overflow count");
                test.stage = 8;
                console.log("INBOX_READY_STAGGER");
            } else if (test.stage === 8 && widget.notifications.length >= 8) {
                test.check(widget.pendingToasts.length === 5, "cap remains five");
                test.check(widget.pendingToasts[0].summary === "Staggered message", "newest toast on top");
                test.check(widget.truncatedToastCount === 3, "overflow count accumulates");
                test.stage = 9;
            } else if (test.stage === 9 && widget.pendingToasts.length < 5) {
                test.cappedBackingHeight = 0;
                test.check(widget.pendingToasts.length > 0, "earlier toasts expire independently");
                test.check(widget.pendingToasts[0].summary === "Staggered message", "newest survives earlier expiry");
                test.stage = 10;
            } else if (test.stage === 10 && !widget.popupOpen) {
                test.check(widget.pendingToasts.length === 0, "toast timed out");
                test.check(widget.truncatedToastCount === 0, "overflow resets when stack expires");
                test.check(widget.unreadCount === 8, "toast timeout preserves unread");
                widget.activate();
                test.check(widget.unreadCount === 8, "opening preserves unread");
                test.stage = 1;
            } else if (test.stage === 1 && widget.disclosure.lifecycleState === DisclosureLifecycle.Open
                    && widget.disclosure.exclusiveInScope) {
                test.checkEdgePlacement();
                const panel = widget.disclosure.focusTarget.QsWindow.window;
                // Desktop clicks outside this private test panel must not
                // interrupt the programmatic history actions being verified.
                panel.clickAwayEnabled = false;
                const markReadButton = test.findItem(panel.inputTarget, "notificationMarkReadButton");
                test.check(markReadButton && markReadButton.visible, "mark-read action visible");
                const card = markReadButton.parent;
                const dismissButton = test.findItem(card, "notificationDismissButton");
                test.check(dismissButton.contentItem.assetName === "trash-fill-mask.svg"
                    && markReadButton.contentItem.assetName === "check-bold-mask.svg", "notification action SVG assets");
                test.check(dismissButton.iconName === "notifications.dismiss"
                    && Math.abs(dismissButton.x + dismissButton.width - (card.width - 10)) < 1
                    && Math.abs(dismissButton.y - 10) < 1, "trash icon at top right");
                test.check(markReadButton.iconName === "notifications.markRead"
                    && Math.abs(markReadButton.x + markReadButton.width - (card.width - 10)) < 1
                    && Math.abs(markReadButton.y + markReadButton.height - (card.height - 10)) < 1,
                    "plain check at bottom right");
                markReadButton.clicked();
                test.check(widget.unreadCount === 7, "mark read");
                test.check(widget.disclosure.requestedOpen, "mark read keeps history open");
                test.check(panel.historySections.earlier.length === 1
                    && panel.historyRows.filter(row => row.kind === "notification").length === 7,
                    "read notification moves into collapsed earlier section");
                widget.markAllRead();
                test.check(widget.unreadCount === 0, "mark all read");
                const badge = test.findItem(widget, "notificationCountBadge");
                test.check(!badge.visible && widget.implicitWidth === test.notificationIconWidth,
                    "bell stays the same width when badge disappears");
                test.check(panel.historyRows.length === 1 && panel.historyRows[0].kind === "earlierHeader",
                    "all read notifications are folded away");
                test.stage = 13;
            } else if (test.stage === 13) {
                const panel = widget.disclosure.focusTarget.QsWindow.window;
                if (!panel)
                    return;
                const earlierToggle = test.findItem(panel.inputTarget, "notificationEarlierToggle");
                if (!earlierToggle)
                    return;
                earlierToggle.clicked();
                test.check(panel.earlierExpanded && panel.historyRows.length === 9,
                    "earlier button expands read notifications");
                earlierToggle.clicked();
                test.check(!panel.earlierExpanded && panel.historyRows.length === 1,
                    "earlier button folds read notifications away");
                const dndToggle = test.findItem(widget.disclosure.focusTarget.QsWindow.window.inputTarget,
                    "notificationDndToggle");
                dndToggle.clicked();
                test.check(widget.doNotDisturb && Qt.colorEqual(dndToggle.iconColor, Theme.accentBlue),
                    "DND icon toggles on");
                dndToggle.clicked();
                test.check(!widget.doNotDisturb && Qt.colorEqual(dndToggle.iconColor, Theme.textMuted),
                    "DND icon toggles off");
                dndToggle.clicked();
                widget.activate();
                test.stage = 2;
                console.log("INBOX_READY_DND");
            } else if (test.stage === 2 && widget.notifications.length >= 9) {
                test.check(widget.pendingToasts.length === 0, "normal arrival suppressed");
                test.stage = 3;
                console.log("INBOX_READY_CRITICAL");
            } else if (test.stage === 3 && widget.notifications.length >= 10 && widget.disclosure.requestedOpen) {
                test.check(widget.hasUrgent, "critical recorded");
                test.check(widget.pendingToasts[0]?.urgency === 2, "critical bypasses DND");
                test.check(widget.disclosure.requestedOpen, "critical toast open");
                widget.activate();
                test.stage = 4;
            } else if (test.stage === 4 && widget.disclosure.lifecycleState === DisclosureLifecycle.Open
                    && widget.disclosure.exclusiveInScope) {
                test.checkEdgePlacement();
                const panel = widget.disclosure.focusTarget.QsWindow.window;
                test.check(panel.historyRows[0].kind === "critical", "critical notification pinned first");
                widget.markRead(panel.historyRows[0].notification);
                test.check(panel.historyRows[0].kind === "critical", "read critical remains pinned");
                panel.unreadOnly = true;
                test.check(panel.historyRows.every(row => row.kind !== "earlierHeader" && row.kind !== "critical"),
                    "unread filter hides earlier and read critical notifications");
                panel.unreadOnly = false;
                widget.clearNotifications();
                test.stage = 6;
            } else if (test.stage === 6 && widget.notifications.length === 0) {
                test.check(widget.unreadCount === 0, "clear resets unread");
                widget.activate();
                test.stage = 5;
            } else if (test.stage === 5 && !widget.popupOpen) {
                console.log("INBOX_PASS");
                Qt.quit();
            }
        }
    }
    Timer {
        interval: 20000
        running: true
        onTriggered: { console.error("INBOX_TIMEOUT " + test.stage); Qt.exit(1); }
    }
}
