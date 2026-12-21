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

        const applicationIds = [properties["application.id"], properties["application.name"],
            properties["application.process.binary"], node?.name];
        for (const applicationId of applicationIds) {
            if (!applicationId)
                continue;

            // NixOS applications can report wrapper names such as .spotify-wrapped.
            const desktopId = applicationId.replace(/^\./, "").replace(/-wrapped$/, "");
            const entry = DesktopEntries.heuristicLookup(desktopId);
            const entryIcon = entry?.icon ? Quickshell.iconPath(entry.icon, true) : "";
            if (entryIcon)
                return entryIcon;
        }

        if (applicationIds.some(id => String(id ?? "").toLowerCase()
            .replace(/^\./, "").replace(/-wrapped$/, "") === "spotify")) {
            return Quickshell.iconPath("spotify-client", true)
                || Qt.resolvedUrl("../../assets/icons/spotify-playing.svg");
        }
        return "";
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
