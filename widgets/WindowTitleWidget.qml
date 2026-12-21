import qs.config
import qs.components

import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Hyprland

Item {
    id: root

    property bool compact: false
    property int maximumWidth: 130

    readonly property var outputMonitor: Hyprland.monitors.values.find(monitor =>
        monitor.name === root.QsWindow.window?.screen?.name) ?? null
    readonly property var focusedWindow: Hyprland.activeToplevel
    property var lastFocusedWindow: null
    readonly property var activeWindow: {
        const monitor = root.outputMonitor;
        if (!monitor || monitor.focused || root.focusedWindow?.monitor === monitor)
            return root.focusedWindow ?? null;

        const workspace = monitor.activeWorkspace;
        const windows = Array.from(workspace?.toplevels.values ?? []);
        if (windows.includes(root.lastFocusedWindow))
            return root.lastFocusedWindow;

        const lastAddress = String(workspace?.lastIpcObject?.lastwindow ?? "").replace(/^0x/, "");
        return windows.find(window => window.address.replace(/^0x/, "") === lastAddress)
            ?? windows[0] ?? null;
    }
    readonly property var windowMetadata: activeWindow?.lastIpcObject ?? ({})
    readonly property string applicationId: String(activeWindow?.wayland?.appId ?? "").trim()
        || String(windowMetadata.class ?? "").trim()
        || String(windowMetadata.initialClass ?? "").trim()
    readonly property var desktopEntry: applicationId.length > 0
        ? DesktopEntries.heuristicLookup(applicationId)
        : null
    readonly property bool showingDesktop: activeWindow === null
    readonly property bool metadataUnavailable: !showingDesktop && applicationId.length === 0
    readonly property bool urgent: activeWindow?.urgent ?? false
    readonly property string applicationName: {
        if (showingDesktop)
            return "Desktop";
        if (desktopEntry?.name)
            return desktopEntry.name;
        if (applicationId.length > 0)
            return root.readableApplicationId(applicationId);
        return "Application";
    }
    readonly property string iconSource: desktopEntry?.icon
        ? Quickshell.iconPath(desktopEntry.icon, true)
        : ""
    readonly property string fullTitle: String(
        activeWindow?.title
        || activeWindow?.wayland?.title
        || ""
    ).trim()
    readonly property string statusDescription: {
        if (showingDesktop)
            return "Desktop focused";
        if (fullTitle.length > 0)
            return `${applicationName}: ${fullTitle}`;
        return `${applicationName} focused`;
    }

    function rememberFocusedWindow(): void {
        if (root.outputMonitor && root.focusedWindow?.monitor === root.outputMonitor)
            root.lastFocusedWindow = root.focusedWindow;
    }

    onFocusedWindowChanged: rememberFocusedWindow()
    onOutputMonitorChanged: rememberFocusedWindow()
    Component.onCompleted: rememberFocusedWindow()

    function readableApplicationId(identifier: string): string {
        const leaf = identifier.split(".").filter(part => part.length > 0).pop() ?? identifier;
        const words = leaf.replace(/[-_]+/g, " ").trim();
        if (words.length === 0)
            return "Application";
        return words.charAt(0).toUpperCase() + words.slice(1);
    }

    implicitWidth: compact ? identityMark.width : Math.min(maximumWidth,
        identityMark.width + titleRow.spacing + Math.ceil(applicationLabel.implicitWidth))
    implicitHeight: 24

    Behavior on implicitWidth {
        NumberAnimation {
            duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
            easing.type: Theme.motionSpatialEasing
        }
    }

    Accessible.role: Accessible.StaticText
    Accessible.name: applicationName
    Accessible.description: statusDescription

    Row {
        id: titleRow

        anchors.fill: parent
        spacing: root.compact ? 0 : 8

        Item {
            id: identityMark

            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20

            Rectangle {
                anchors.fill: parent
                visible: appIcon.status !== Image.Ready
                radius: Theme.islandRadius
                color: root.showingDesktop || root.metadataUnavailable
                    ? Theme.borderSubtle
                    : Theme.secondarySurface
                border.width: Theme.islandBorderWidth
                border.color: root.urgent ? Theme.accentRed : Theme.borderDefault

                ShellIcon {
                    anchors.centerIn: parent
                    name: root.showingDesktop ? "system.desktop" : "system.applications"
                    iconSize: 14
                    color: Theme.textPrimary
                }
            }

            Image {
                id: appIcon

                anchors.fill: parent
                source: root.iconSource
                sourceSize: Qt.size(40, 40)
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            Rectangle {
                visible: root.urgent
                anchors {
                    right: parent.right
                    top: parent.top
                    rightMargin: -2
                    topMargin: -2
                }
                width: 6
                height: 6
                radius: 3
                color: Theme.accentRed
                border.width: 1
                border.color: Theme.islandSurface
            }
        }

        Text {
            id: applicationLabel

            visible: !root.compact
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, parent.width - identityMark.width - parent.spacing)
            text: root.applicationName
            color: root.showingDesktop || root.metadataUnavailable
                ? Theme.textMuted
                : Theme.textPrimary
            elide: Text.ElideRight
            maximumLineCount: 1
            font {
                family: Theme.fontFamily
                pixelSize: 10
                weight: Font.DemiBold
                letterSpacing: 0.2
            }
        }
    }

    HoverHandler {
        id: hoverHandler
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    Controls.ToolTip.visible: hoverHandler.hovered
        && root.fullTitle.length > 0
        && root.fullTitle !== root.applicationName
    Controls.ToolTip.text: root.fullTitle
    Controls.ToolTip.delay: 650
}
