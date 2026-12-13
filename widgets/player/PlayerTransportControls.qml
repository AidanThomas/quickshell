import qs.config
import qs.components

import QtQuick

Row {
    id: root

    required property var player

    property real controlSize: 24
    property real playControlSize: root.controlSize
    property real transportIconSize: 16

    spacing: 4

    IslandAction {
        anchors.verticalCenter: parent.verticalCenter
        width: root.controlSize
        height: root.controlSize
        text: "Previous track"
        tooltipText: text
        iconName: "media.previous"
        hoverIconName: "media.previousGradient"
        gradientIconOnHover: true
        iconSize: root.transportIconSize
        unavailable: !(root.player?.canGoPrevious ?? false)
        onClicked: {
            if (root.player?.canGoPrevious)
                root.player.previous();
        }
    }

    IslandAction {
        anchors.verticalCenter: parent.verticalCenter
        width: root.playControlSize
        height: root.playControlSize
        text: root.player?.isPlaying ? "Pause" : "Play"
        tooltipText: text
        iconName: root.player?.isPlaying ? "media.pause" : "media.play"
        hoverIconName: root.player?.isPlaying ? "media.pauseGradient" : "media.playGradient"
        iconSize: root.transportIconSize
        gradientIconOnHover: true
        unavailable: !(root.player?.canTogglePlaying ?? false)
        onClicked: {
            if (root.player?.canTogglePlaying)
                root.player.togglePlaying();
        }
    }

    IslandAction {
        anchors.verticalCenter: parent.verticalCenter
        width: root.controlSize
        height: root.controlSize
        text: "Next track"
        tooltipText: text
        iconName: "media.next"
        hoverIconName: "media.nextGradient"
        gradientIconOnHover: true
        iconSize: root.transportIconSize
        unavailable: !(root.player?.canGoNext ?? false)
        onClicked: {
            if (root.player?.canGoNext)
                root.player.next();
        }
    }
}
