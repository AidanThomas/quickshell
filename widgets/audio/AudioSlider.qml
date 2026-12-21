import qs.config

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Slider {
    id: root

    Layout.fillWidth: true

    from: 0
    to: 1
    focusPolicy: Qt.StrongFocus

    background: Rectangle {
        x: root.leftPadding + (root.horizontal ? 0 : (root.availableWidth - width) / 2)
        y: root.topPadding + (root.horizontal ? (root.availableHeight - height) / 2 : 0)
        width: root.horizontal ? root.availableWidth : 4
        height: root.horizontal ? 4 : root.availableHeight
        radius: 2
        color: Theme.borderSubtle

        Rectangle {
            y: root.horizontal ? 0 : root.visualPosition * parent.height
            width: root.horizontal ? root.visualPosition * parent.width : parent.width
            height: root.horizontal ? parent.height : root.position * parent.height
            radius: 2
            color: root.enabled ? Theme.accentCyan : Theme.textMuted
        }
    }

    handle: Rectangle {
        x: root.leftPadding + (root.horizontal ? root.visualPosition * (root.availableWidth - width) : (root.availableWidth - width) / 2)
        y: root.topPadding + (root.horizontal ? (root.availableHeight - height) / 2 : root.visualPosition * (root.availableHeight - height))
        implicitWidth: root.horizontal ? 12 : 20
        implicitHeight: 12
        radius: root.horizontal ? 6 : 3
        color: !root.enabled ? Theme.textMuted
            : root.pressed || root.hovered || root.visualFocus ? Theme.textPrimary : Theme.accentCyan
        border.width: root.visualFocus ? 1 : 0
        border.color: Theme.accentCyan

        Behavior on color {
            ColorAnimation {
                duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
                easing.type: Theme.motionFeedbackEasing
            }
        }
    }
}
