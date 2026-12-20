import QtQuick
import Quickshell

Image {
    id: root

    property bool monochrome: true
    property real iconSize: 24
    readonly property string iconName: monochrome ? "nix-snowflake-white" : "nix-snowflake"
    readonly property url scalableSource: "file:///run/current-system/sw/share/icons/hicolor/scalable/apps/" + iconName + ".svg"
    property bool useThemeIcon: false

    // Prefer the SVG so the large watermark is rasterized at its requested size.
    source: useThemeIcon ? Quickshell.iconPath(iconName, true) : scalableSource
    sourceSize: Qt.size(Math.ceil(iconSize * 2), Math.ceil(iconSize * 2))
    fillMode: Image.PreserveAspectFit
    smooth: true

    onIconNameChanged: useThemeIcon = false
    onStatusChanged: {
        if (status === Image.Error && !useThemeIcon)
            useThemeIcon = true;
    }
}
