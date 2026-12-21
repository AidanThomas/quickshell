import qs.components
import qs.config
import qs.widgets.power

import QtQuick
import Quickshell
import Quickshell.Wayland

ShellRoot {
    id: root

    Variants {
        model: Quickshell.screens
        PowerMenu {
            required property ShellScreen modelData
            output: modelData
            primary: LayoutPolicy.primaryScreens(Quickshell.screens)[0] === modelData
        }
    }

    Variants {
        model: LayoutPolicy.primaryScreens(Quickshell.screens)

        Frame {
            required property ShellScreen modelData

            output: modelData
            topBarHeight: Theme.topBarHeight
        }
    }

    Variants {
        model: LayoutPolicy.primaryScreens(Quickshell.screens)

        PanelWindow {
            required property ShellScreen modelData

            screen: modelData

            anchors {
                top: true
                left: true
                right: true
            }

            // Reserve room through the widget bottoms without making the
            // monitor-sized frame exclusive.
            implicitHeight: 1
            exclusiveZone: Theme.barReservedHeight
            color: "transparent"

            mask: Region {
                width: 0
                height: 0
            }

            WlrLayershell.namespace: "quickshell:frame-reservation"
        }
    }

    Variants {
        model: LayoutPolicy.secondaryScreens(Quickshell.screens)

        SecondaryBar {
            required property ShellScreen modelData
            output: modelData
        }
    }
}
