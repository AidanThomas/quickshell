import qs.components
import qs.config
import qs.widgets.launcher

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Item {
    id: root

    required property Item popupOrigin

    implicitWidth: 18
    implicitHeight: 18

    readonly property alias disclosure: launcherPopup.lifecycle
    readonly property bool popupOpen: launcherPopup.effectiveOpen

    function togglePopup(inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        return launcherPopup.toggle(inputSource);
    }

    function openPopup(inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        return launcherPopup.requestOpen(inputSource);
    }

    function closePopup(reason = DisclosureLifecycle.Programmatic, inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        return launcherPopup.requestClose(reason, inputSource);
    }

    ShellIcon {
        anchors.centerIn: parent
        name: "navigation.search"
        iconSize: 17
        color: root.popupOpen ? Theme.accentCyan : Theme.textPrimary
    }

    LauncherPopup {
        id: launcherPopup
        origin: root.popupOrigin
    }

    GlobalShortcut {
        name: "launcher"
        description: "Open application and window search"

        onPressed: root.openPopup(DisclosureLifecycle.Shortcut)
    }

    IpcHandler {
        target: "launcher"

        function open(): void {
            root.openPopup(DisclosureLifecycle.Ipc);
        }

        function close(): void {
            root.closePopup(DisclosureLifecycle.Programmatic, DisclosureLifecycle.Ipc);
        }

        function toggle(): void {
            root.togglePopup(DisclosureLifecycle.Ipc);
        }
    }
}
