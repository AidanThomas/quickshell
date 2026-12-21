pragma ComponentBehavior: Bound

import qs.config
import qs.components
import qs.widgets.system

import QtQuick
import QtQuick.Layouts
import Quickshell

import "NotificationUtils.js" as NotificationUtils

Rectangle {
    id: root

    property var notification: null
    property bool showTimestamp: false
    property bool unread: false
    property string timestamp: ""
    property bool joined: false
    property bool joinedTop: false
    property bool joinedBottom: false
    readonly property bool critical: notification?.urgency === 2

    signal clicked
    signal dismissed
    signal readRequested
    signal actionInvoked(var action)

    implicitHeight: Math.max(content.implicitHeight, showTimestamp && unread ? 50 : 24) + 20
    radius: joined ? 0 : Theme.popupRadius
    topLeftRadius: joined && joinedTop ? Theme.popupRadius - 1 : radius
    topRightRadius: topLeftRadius
    bottomLeftRadius: joined && joinedBottom ? Theme.popupRadius - 1 : radius
    bottomRightRadius: bottomLeftRadius
    color: cardMouse.containsMouse ? Theme.popupSurfaceRaised
        : (joined ? (showTimestamp || joinedTop ? Theme.islandSurface : "transparent")
            : (critical && showTimestamp
                ? Qt.tint(Theme.islandSurfaceActive, Qt.rgba(Theme.accentRed.r, Theme.accentRed.g, Theme.accentRed.b, 0.12))
                : Theme.islandSurfaceActive))
    border.width: joined ? 0 : Theme.islandBorderWidth
    border.color: critical ? Theme.accentRed : Theme.borderDefault

    Rectangle {
        width: 3
        height: parent.height - 16
        anchors.left: parent.left
        anchors.leftMargin: 1
        anchors.verticalCenter: parent.verticalCenter
        radius: 1.5
        visible: root.critical || (!root.joined && root.unread)
        color: root.critical ? Theme.accentRed : Theme.accentAmber
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Theme.islandBorderWidth
        color: Theme.borderDefault
        visible: root.joined && !root.joinedBottom
    }

    MouseArea {
        id: cardMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }

    ColumnLayout {
        id: content
        // Leave a dedicated action gutter for the corner-aligned controls.
        anchors {
            left: parent.left
            right: dismissButton.left
            top: parent.top
            margins: 10
            rightMargin: 8
        }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Image {
                Layout.preferredWidth: 28
                Layout.preferredHeight: 28
                Layout.alignment: Qt.AlignTop
                sourceSize.width: 56
                sourceSize.height: 56
                source: {
                    const icon = NotificationUtils.iconFor(root.notification, DesktopEntries.applications.values);
                    return icon !== "" ? Quickshell.iconPath(icon, true) : "";
                }
                fillMode: Image.PreserveAspectFit
                visible: source.toString() !== ""
            }

            NotificationContent {
                Layout.fillWidth: true
                showTimestamp: root.showTimestamp
                notification: root.notification
                timestamp: root.timestamp
                maximumBodyLines: root.joined ? 1 : 4
                unread: root.unread
            }

        }

        Flow {
            Layout.fillWidth: true
            spacing: 4
            visible: actionRepeater.count > 0

            Repeater {
                id: actionRepeater
                model: (root.notification?.actions ?? []).filter(action => action.identifier !== "default" || action.text.length > 0)
                DispatchButton {
                    required property var modelData
                    text: modelData.text || "Open"
                    width: Math.min(implicitWidth, content.width)
                    onClicked: root.actionInvoked(modelData)
                }
            }

        }
    }

    IslandAction {
        id: dismissButton
        objectName: "notificationDismissButton"
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        width: 24
        height: 24
        text: "Dismiss notification"
        tooltipText: text
        iconName: "notifications.dismiss"
        iconSize: 16
        iconColor: hovered ? Theme.accentRed : Theme.textMuted
        onClicked: root.dismissed()
    }

    IslandAction {
        objectName: "notificationMarkReadButton"
        visible: root.showTimestamp && root.unread
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: 10
        width: 24
        height: 24
        text: "Mark read"
        tooltipText: text
        iconName: "notifications.markRead"
        iconSize: 16
        iconColor: hovered ? Theme.accentCyan : Theme.textMuted
        onClicked: root.readRequested()
    }
}
