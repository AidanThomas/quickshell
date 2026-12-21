pragma ComponentBehavior: Bound

import qs.components
import qs.config

import QtQuick
import Quickshell

Item {
    id: root

    required property var node
    property int iconSize: 24

    readonly property string iconSource: {
        const properties = node?.properties ?? {};
        const iconName = properties["application.icon-name"];
        const iconPath = iconName ? Quickshell.iconPath(iconName, true) : "";
        if (iconPath)
            return iconPath;

        const applicationId = properties["application.id"] || properties["application.process.binary"]
            || properties["application.name"] || node?.name;
        const entry = applicationId ? DesktopEntries.heuristicLookup(applicationId) : null;
        return entry?.icon ? Quickshell.iconPath(entry.icon, true) : "";
    }

    implicitWidth: iconSize
    implicitHeight: iconSize

    Image {
        id: applicationIcon

        anchors.fill: parent
        source: root.iconSource
        sourceSize: Qt.size(root.iconSize * 2, root.iconSize * 2)
        fillMode: Image.PreserveAspectFit
        visible: status === Image.Ready
    }

    ShellIcon {
        anchors.centerIn: parent
        visible: applicationIcon.status !== Image.Ready
        name: "system.applications"
        iconSize: root.iconSize - 4
        color: Theme.textMuted
    }
}
