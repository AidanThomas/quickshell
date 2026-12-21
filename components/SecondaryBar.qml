import qs.config

import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root

    required property ShellScreen output

    screen: output
    implicitHeight: Theme.topBarHeight
    color: "transparent"
    focusable: false
    exclusiveZone: Theme.barReservedHeight

    anchors {
        top: true
        left: true
        right: true
    }

    WlrLayershell.namespace: "quickshell:secondary-glance"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        Region { item: titleIsland }
        Region { item: clockIsland }
    }

    WindowTitleIsland {
        id: titleIsland

        anchors {
            left: parent.left
            leftMargin: 8
            verticalCenter: parent.verticalCenter
        }
    }

    ClockIsland {
        id: clockIsland

        anchors {
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
    }
}
