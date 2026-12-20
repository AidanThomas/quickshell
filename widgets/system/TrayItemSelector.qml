pragma ComponentBehavior: Bound

import qs.components
import qs.config

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Services.SystemTray

Controls.Button {
    id: selector

    required property SystemTrayItem trayItem
    property bool selected: false
    signal inspectRequested(bool focusMenu)

    readonly property string title: trayItem?.title || trayItem?.tooltipTitle || trayItem?.id || "Unknown application"
    readonly property bool attention: trayItem?.status === Status.NeedsAttention

    implicitHeight: 42
    padding: 6
    enabled: !!trayItem
    focusPolicy: Qt.StrongFocus
    hoverEnabled: true

    Accessible.name: title
    Accessible.description: (attention ? "Attention required. " : "")
        + "Select to inspect application actions. Shift+Enter for secondary activation. Up and Down to scroll."
    Accessible.selected: selected

    Controls.ToolTip.visible: hovered
    Controls.ToolTip.text: selector.title + (selector.attention ? " · Attention required" : "")
    Controls.ToolTip.delay: 650

    onClicked: inspectRequested(false)

    Keys.onMenuPressed: event => {
        selector.inspectRequested(true);
        event.accepted = true;
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)) {
            selector.inspectRequested(true);
            event.accepted = true;
        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
            selector.trayItem?.scroll(event.key === Qt.Key_Up ? 120 : -120, false);
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (event.modifiers & Qt.ShiftModifier)
                selector.trayItem?.secondaryActivate();
            else
                selector.inspectRequested(false);
            event.accepted = true;
        }
    }

    background: Rectangle {
        radius: 6
        color: selector.down ? Theme.islandSurfaceActive
            : (selector.selected ? Theme.secondarySurface
                : (selector.hovered ? Theme.islandSurfaceHover : "transparent"))
        border.width: selector.visualFocus ? 2 : (selector.selected ? 1 : 0)
        border.color: selector.visualFocus ? Theme.textPrimary : Theme.accentBlue

        Behavior on color {
            ColorAnimation {
                duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
                easing.type: Theme.motionFeedbackEasing
            }
        }
    }

    contentItem: RowLayout {
        spacing: 7

        Item {
            Layout.preferredWidth: 22
            Layout.preferredHeight: 22

            Image {
                id: appIcon
                anchors.fill: parent
                source: selector.trayItem?.icon ?? ""
                sourceSize: Qt.size(44, 44)
                fillMode: Image.PreserveAspectFit
            }

            ShellIcon {
                anchors.centerIn: parent
                visible: appIcon.status !== Image.Ready
                name: "system.applications"
                iconSize: 18
                color: Theme.textMuted
            }

            WheelHandler {
                target: null
                onWheel: event => {
                    if (event.angleDelta.y && selector.trayItem)
                        selector.trayItem.scroll(event.angleDelta.y, false);
                    event.accepted = event.angleDelta.y !== 0;
                }
            }

            WheelHandler {
                target: null
                orientation: Qt.Horizontal
                onWheel: event => {
                    if (event.angleDelta.x && selector.trayItem)
                        selector.trayItem.scroll(event.angleDelta.x, true);
                    event.accepted = event.angleDelta.x !== 0;
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: selector.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.textPrimary
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }

        Rectangle {
            visible: selector.attention
            Layout.preferredWidth: 6
            Layout.preferredHeight: 6
            radius: 3
            color: Theme.accentAmber
        }
    }

    HoverHandler {
        cursorShape: selector.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }

    TapHandler {
        acceptedButtons: Qt.RightButton | Qt.MiddleButton
        onTapped: (point, button) => {
            if (button === Qt.MiddleButton)
                selector.trayItem?.secondaryActivate();
            else
                selector.inspectRequested(true);
        }
    }
}
