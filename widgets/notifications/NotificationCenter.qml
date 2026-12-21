pragma ComponentBehavior: Bound

import qs.config
import qs.components
import qs.widgets.system

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell

import "NotificationUtils.js" as NotificationUtils

DisclosurePanel {
    id: root
    scopeId: DisclosureCoordinator.rightScope

    required property var notifications
    required property int unreadCount
    required property var readState
    required property var receivedAtFor
    required property var dismissNotification
    required property var clearNotifications
    required property var markRead
    required property var markAllRead
    required property bool doNotDisturb
    required property var toggleDoNotDisturb
    required property var pendingToasts
    required property int truncatedToastCount
    required property int maximumToasts

    signal toastsConsumed
    signal toastHidden(double notificationId)
    signal toastPauseChanged(bool paused)

    property bool historyMode: false
    property int pendingHistoryInput: -1
    readonly property bool historyOpening: pendingHistoryInput !== -1
        || (historyMode && lifecycle.requestedOpen)
    property bool unreadOnly: false
    property bool earlierExpanded: false
    property int displayedOverflowCount: 0
    property var displayedToastIds: []
    property var toastNaturalHeights: ({})
    property real cappedToastHeight: 0
    readonly property bool fullToastStack: displayedToastIds.length >= maximumToasts
    readonly property real inboxWidth: Math.min(380, Math.max(1, (screen?.width ?? 0) - Theme.screenEdgeGap * 2))
    readonly property real verticalGap: historyMode ? Theme.screenEdgeGap * 2 : Theme.screenEdgeGap
    readonly property real panelTop: Theme.barReservedHeight + verticalGap
    readonly property real availableHeight: Math.max(1, (screen?.height ?? 0) - panelTop - verticalGap)
    readonly property real desiredHeight: historyMode
        ? availableHeight
        : Math.min(availableHeight, toastContent.implicitHeight + 2)
    readonly property var historySections: NotificationUtils.historySections(notifications, readState, unreadOnly)
    readonly property var historyRows: NotificationUtils.historyRows(historySections, earlierExpanded)

    screen: origin?.QsWindow.window?.screen ?? null
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    focusOnOpen: historyMode
    clickAwayEnabled: historyMode
    exclusiveInScope: historyMode
    originEdge: DisclosureGeometry.Right
    layerNamespace: "quickshell:notifications"
    inputTarget: inbox
    initialFocusTarget: historyFilter

    function openHistory(inputSource): bool {
        if (historyOpening)
            return false;
        if (!historyMode && effectiveOpen) {
            // Retract the toast before the history panel enters from the edge.
            pendingHistoryInput = inputSource;
            requestClose(DisclosureLifecycle.Programmatic);
            return true;
        }
        historyMode = true;
        toastsConsumed();
        return requestOpen(inputSource);
    }

    function toggleHistory(inputSource): bool {
        if (pendingHistoryInput !== -1) {
            pendingHistoryInput = -1;
            return true;
        }
        if (historyOpening)
            return requestClose(DisclosureLifecycle.OriginToggle, inputSource);
        return openHistory(inputSource);
    }

    function showToast() {
        if (pendingToasts.length === 0 || historyOpening)
            return;
        if (historyMode && effectiveOpen)
            return;
        syncToastRows();
        historyMode = false;
        if (!lifecycle.requestedOpen && !requestOpen(DisclosureLifecycle.ProgrammaticInput)) {
            toastsConsumed();
            return;
        }
        toastPauseChanged(toastHover.hovered);
    }

    function syncToastRows() {
        const ids = pendingToasts.map(notification => notification.id);
        const newestChanged = toastModel.count === 0
            || toastModel.get(0).notificationId !== ids[0];

        // Use the final set of IDs before changing the model. Removing an old
        // row and inserting its replacement must not release the reserved space.
        const heights = {};
        for (const id of ids) {
            if (toastNaturalHeights[id] !== undefined)
                heights[id] = toastNaturalHeights[id];
        }
        displayedToastIds = ids;
        toastNaturalHeights = heights;
        updateCappedToastHeight();

        for (let i = toastModel.count - 1; i >= 0; i--) {
            if (!ids.includes(toastModel.get(i).notificationId)) {
                if (lifecycle.requestedOpen && !MotionPreferences.reducedMotion)
                    toastModel.setProperty(i, "exiting", true);
                else
                    toastModel.remove(i);
            }
        }
        let position = 0;
        for (const id of ids) {
            let existing = -1;
            for (let j = position; j < toastModel.count; j++) {
                if (toastModel.get(j).notificationId === id) {
                    existing = j;
                    break;
                }
            }
            if (existing === -1) {
                toastModel.insert(position, { notificationId: id, exiting: false });
            } else {
                // Let rows that are exiting finish in their original slots.
                while (position < existing && toastModel.get(position).exiting)
                    position++;
                if (existing !== position)
                    toastModel.move(existing, position, 1);
                if (toastModel.get(position).exiting)
                    toastModel.setProperty(position, "exiting", false);
            }
            position++;
        }
        displayedOverflowCount = truncatedToastCount;
        if (newestChanged)
            toastList.contentY = 0;
    }

    function removeExitedToast(notificationId) {
        for (let i = 0; i < toastModel.count; i++) {
            const row = toastModel.get(i);
            if (row.notificationId === notificationId && row.exiting) {
                toastModel.remove(i);
                return;
            }
        }
    }

    function updateCappedToastHeight() {
        if (!fullToastStack) {
            cappedToastHeight = 0;
            return;
        }

        // Keep the full backing reserved until the active stack drops below
        // capacity. A taller incoming toast can expand it when necessary.
        const naturalHeight = displayedToastIds.reduce((total, id) =>
            total + (toastNaturalHeights[id] ?? 0), 0);
        cappedToastHeight = Math.max(cappedToastHeight, naturalHeight);
    }

    function recordToastHeight(notificationId, height) {
        if (!displayedToastIds.includes(notificationId) || toastNaturalHeights[notificationId] === height)
            return;
        toastNaturalHeights = Object.assign({}, toastNaturalHeights, { [notificationId]: height });
        updateCappedToastHeight();
    }

    function closeToast() {
        requestClose(DisclosureLifecycle.Programmatic);
    }

    function refreshToastPresentation() {
        if (historyMode || !lifecycle.requestedOpen)
            return;
        if (pendingToasts.length > 0)
            syncToastRows();
        else
            closeToast();
    }

    onPendingToastsChanged: Qt.callLater(root.refreshToastPresentation)

    onTruncatedToastCountChanged: {
        if (!historyMode && lifecycle.requestedOpen && pendingToasts.length > 0)
            displayedOverflowCount = truncatedToastCount;
    }

    lifecycle.onRequestedOpenChanged: {
        if (!lifecycle.requestedOpen) {
            toastsConsumed();
        }
    }

    lifecycle.onClosed: reason => {
        if (reason !== DisclosureLifecycle.Programmatic)
            pendingHistoryInput = -1;
        if (pendingHistoryInput !== -1) {
            Qt.callLater(() => {
                if (pendingHistoryInput === -1)
                    return;
                const input = pendingHistoryInput;
                pendingHistoryInput = -1;
                openHistory(input);
            });
        } else if (pendingToasts.length > 0) {
            Qt.callLater(() => showToast());
        }
    }

    onEffectiveOpenChanged: {
        if (!effectiveOpen) {
            toastModel.clear();
            displayedOverflowCount = 0;
            displayedToastIds = [];
            toastNaturalHeights = ({});
            cappedToastHeight = 0;
        }
    }

    function openApplication(notification) {
        if (!notification)
            return;
        const defaultAction = notification.actions.find(action => action.identifier === "default");
        if (defaultAction) {
            invokeAction(notification, defaultAction);
            return;
        }

        markRead(notification);
        const entry = NotificationUtils.desktopEntryFor(notification, DesktopEntries.applications.values);
        if (!entry)
            return;

        const expectedIds = [entry.id.toLowerCase(), entry.startupClass.toLowerCase()];
        for (const toplevel of ToplevelManager.toplevels.values) {
            if (expectedIds.includes(toplevel.appId.toLowerCase())) {
                toplevel.activate();
                requestClose(DisclosureLifecycle.Programmatic);
                return;
            }
        }
        entry.execute();
        requestClose(DisclosureLifecycle.Programmatic);
    }

    function invokeAction(notification, action) {
        if (!notification || !action)
            return;
        const notificationId = notification.id;
        markRead(notification);
        action.invoke();
        if (historyMode)
            requestClose(DisclosureLifecycle.Programmatic);
        else
            toastHidden(notificationId);
    }

    ListModel {
        id: toastModel
    }

    Item {
        id: inbox

        width: root.inboxWidth
        height: root.desiredHeight

        x: (root.screen?.width ?? 0)
            - (width + (root.historyMode ? 0 : Theme.screenEdgeGap)) * root.revealProgress
        y: root.panelTop
        clip: true

        DisclosureSurface {
            // Extend the material past the clipped right edge so the history
            // panel has rounded left corners and no visible right-hand border.
            width: parent.width + (root.historyMode ? Theme.popupRadius : 0)
            height: parent.height
            connected: false
            // Both presentations use the shared translucent popup material.
            padding: root.historyMode ? 12 : 1

            Item {
                width: Math.max(1, root.inboxWidth - (root.historyMode ? 24 : 2))
                height: Math.max(0, root.desiredHeight - (root.historyMode ? 24 : 2))
                anchors.left: parent.left

                Column {
                    id: toastContent
                    width: parent.width
                    spacing: 0
                    visible: !root.historyMode

                    Flickable {
                        id: toastList
                        objectName: "notificationToastList"
                        width: parent.width
                        readonly property real backingHeight: root.fullToastStack
                            ? root.cappedToastHeight : contentHeight
                        height: Math.min(Math.max(backingHeight, toastModel.count > 0 ? 1 : 0),
                            Math.max(1, root.availableHeight - 2 - (overflowFooter.visible ? overflowFooter.height : 0)))
                        contentWidth: width
                        contentHeight: toastRows.implicitHeight
                        clip: true
                        interactive: backingHeight > height
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: toastRows
                            objectName: "notificationToastRows"
                            width: toastList.width
                            spacing: 0

                            Repeater {
                                id: toastRepeater
                                objectName: "notificationToastRepeater"
                                model: toastModel

                                delegate: Item {
                                    id: toastSlot
                                    required property int index
                                    required property double notificationId
                                    required property bool exiting
                                    property real expansion: 1
                                    readonly property real naturalHeight: card.implicitHeight

                                    width: toastRows.width
                                    height: card.implicitHeight * expansion
                                    clip: true

                                    function reportNaturalHeight() {
                                        root.recordToastHeight(notificationId, naturalHeight);
                                    }

                                    onNaturalHeightChanged: Qt.callLater(reportNaturalHeight)

                                    Component.onCompleted: {
                                        Qt.callLater(reportNaturalHeight);
                                        if (root.lifecycle.requestedOpen && !MotionPreferences.reducedMotion) {
                                            expansion = 0;
                                            slotMotion.to = 1;
                                            slotMotion.start();
                                        }
                                    }

                                    onExitingChanged: {
                                        slotMotion.stop();
                                        slotMotion.to = exiting ? 0 : 1;
                                        slotMotion.start();
                                    }

                                    // Animate the space reserved by each toast, so other
                                    // rows remain outside it throughout the transition.
                                    NumberAnimation {
                                        id: slotMotion
                                        target: toastSlot
                                        property: "expansion"
                                        duration: MotionPreferences.duration(Theme.motionTransientDuration)
                                        easing.type: Theme.motionTransientEasing
                                        onFinished: {
                                            if (toastSlot.exiting) {
                                                const id = toastSlot.notificationId;
                                                Qt.callLater(() => root.removeExitedToast(id));
                                            }
                                        }
                                    }

                                    NotificationCard {
                                        id: card
                                        x: (1 - toastSlot.expansion) * width
                                        width: toastSlot.width
                                        height: implicitHeight
                                        notification: root.notifications.find(n => n?.id === toastSlot.notificationId) ?? null
                                        joined: true
                                        joinedTop: toastSlot.index === 0
                                        joinedBottom: toastSlot.index === toastModel.count - 1 && !overflowFooter.visible
                                        unread: true
                                        onClicked: root.openHistory(DisclosureLifecycle.Pointer)
                                        onDismissed: root.dismissNotification(notification)
                                        onActionInvoked: action => root.invokeAction(notification, action)
                                    }
                                }
                            }
                        }
                    }

                    Controls.AbstractButton {
                        id: overflowFooter
                        width: parent.width
                        height: 30
                        visible: root.fullToastStack || root.displayedOverflowCount > 0
                        text: root.displayedOverflowCount > 0
                            ? `+${root.displayedOverflowCount} earlier in history` : "View history"
                        hoverEnabled: true
                        onClicked: root.openHistory(DisclosureLifecycle.Pointer)

                        background: Rectangle {
                            bottomLeftRadius: Theme.popupRadius - 1
                            bottomRightRadius: Theme.popupRadius - 1
                            color: overflowFooter.hovered ? Theme.popupSurfaceRaised : Theme.islandSurface
                        }

                        contentItem: Text {
                            text: overflowFooter.text
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                    }

                    HoverHandler {
                        id: toastHover
                        onHoveredChanged: root.toastPauseChanged(hovered)
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8
                    visible: root.historyMode

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(headerText.implicitHeight, dndToggle.implicitHeight)

                        Column {
                            id: headerText
                            anchors.left: parent.left
                            anchors.right: dndToggle.left
                            anchors.rightMargin: 8
                            anchors.top: parent.top
                            spacing: 2
                            Text {
                                text: "NOTIFICATIONS"
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.8
                            }
                            Text {
                                text: `${root.unreadCount} unread · ${root.notifications.length} retained`
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                            }
                        }
                        IslandAction {
                            id: dndToggle
                            objectName: "notificationDndToggle"
                            anchors.right: parent.right
                            anchors.top: parent.top
                            width: implicitWidth
                            height: implicitHeight
                            text: root.doNotDisturb ? "Turn do not disturb off" : "Turn do not disturb on"
                            tooltipText: text
                            iconName: "notifications.dnd"
                            iconColor: root.doNotDisturb ? Theme.accentBlue : Theme.textMuted
                            iconSize: 18
                            onClicked: root.toggleDoNotDisturb()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        DispatchButton {
                            id: historyFilter
                            text: root.unreadOnly ? "Unread" : "All"
                            emphasized: root.unreadOnly
                            onClicked: root.unreadOnly = !root.unreadOnly
                        }
                        DispatchButton {
                            text: "Mark all read"
                            enabled: root.unreadCount > 0
                            onClicked: root.markAllRead()
                        }
                        Item { Layout.fillWidth: true }
                        DispatchButton {
                            text: "Clear all"
                            enabled: root.notifications.length > 0
                            onClicked: root.clearNotifications()
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.historyRows.length === 0
                        Column {
                            anchors.centerIn: parent
                            spacing: 8
                            ShellIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: "action.check"
                                iconSize: 28
                                color: Theme.accentCyan
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "All caught up"
                                color: Theme.textPrimary
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                            }
                            Text {
                                text: root.unreadOnly && root.notifications.length > 0 ? "No unread notifications." : "Nothing waiting for you."
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        visible: root.historyRows.length > 0
                        clip: true
                        spacing: 0
                        model: root.historyRows

                        delegate: Loader {
                            id: row
                            required property var modelData
                            width: ListView.view.width
                            sourceComponent: modelData.kind === "unreadHeader" ? unreadHeader
                                : (modelData.kind === "earlierHeader" ? earlierHeader : notificationRow)

                            Component {
                                id: unreadHeader

                                Item {
                                    implicitHeight: 26

                                    RowLayout {
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        Text {
                                            Layout.fillWidth: true
                                            text: "UNREAD"
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            font.weight: Font.DemiBold
                                            font.letterSpacing: 0.6
                                        }
                                        Text {
                                            text: row.modelData.count ?? 0
                                            color: Theme.accentAmber
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }

                            Component {
                                id: earlierHeader

                                Item {
                                    implicitHeight: earlierToggle.implicitHeight + 16

                                    DispatchButton {
                                        id: earlierToggle
                                        objectName: "notificationEarlierToggle"
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.topMargin: 8
                                        text: `Earlier · ${row.modelData.count ?? 0} read`
                                        labelAlignment: Text.AlignLeft
                                        trailingIconName: root.earlierExpanded ? "device.select" : "navigation.next"
                                        onClicked: root.earlierExpanded = !root.earlierExpanded
                                    }
                                }
                            }

                            Component {
                                id: notificationRow

                                Item {
                                    implicitHeight: historyCard.implicitHeight
                                        + (row.modelData.kind === "critical" ? 8 : 0)

                                    NotificationCard {
                                        id: historyCard
                                        width: parent.width
                                        height: implicitHeight
                                        notification: row.modelData.notification ?? null
                                        unread: notification !== null && !(root.readState[notification.id]?.read ?? false)
                                        joined: row.modelData.kind === "notification"
                                        joinedTop: row.modelData.first ?? false
                                        joinedBottom: row.modelData.last ?? false
                                        showTimestamp: true
                                        timestamp: {
                                            const time = root.receivedAtFor(notification);
                                            return time ? Qt.formatTime(time, "HH:mm") : "";
                                        }
                                        onClicked: root.openApplication(notification)
                                        onDismissed: root.dismissNotification(notification)
                                        onReadRequested: root.markRead(notification)
                                        onActionInvoked: action => root.invokeAction(notification, action)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
