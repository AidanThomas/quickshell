import QtQuick
import QtQuick.Effects
import Quickshell

Item {
    id: root

    required property ShellScreen output
    property string wallpaperPath: ""
    property bool synchronousWallpaper: false
    property bool showLogo: true
    property real contentScale: 1
    readonly property bool wallpaperSettled: wallpaperPath.length === 0
        || wallpaper.status === Image.Ready || wallpaper.status === Image.Error

    Rectangle {
        anchors.fill: parent
        color: "#080C15"
    }

    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.output && root.wallpaperPath.length > 0 ? Qt.resolvedUrl(root.wallpaperPath) : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.max(1, (root.output?.width ?? width) / 2),
            Math.max(1, (root.output?.height ?? height) / 2))
        asynchronous: !root.synchronousWallpaper
        visible: false
        clip: true
        layer.enabled: true
    }

    // Only the effected image is ever displayed, including its first frame.
    MultiEffect {
        anchors.fill: parent
        source: wallpaper
        visible: wallpaper.status === Image.Ready
        blurEnabled: true
        blur: 1
        blurMax: 64
        blurMultiplier: 1
        autoPaddingEnabled: false
    }

    NixLogo {
        anchors.centerIn: parent
        iconSize: Math.min(850 * root.contentScale, parent.width * 0.78, parent.height * 0.9)
        width: iconSize
        height: iconSize
        monochrome: false
        opacity: 0.16
        visible: root.showLogo
    }
}
