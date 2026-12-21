import qs.config

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: root

    required property var player
    required property int artworkSize
    property real artworkRadius: Theme.popupRadius
    property bool roundRightCorners: true

    readonly property bool artworkAvailable: albumArt.status === Image.Ready

    width: root.artworkSize
    height: root.artworkSize

    Rectangle {
        anchors.fill: parent
        visible: !root.artworkAvailable
        radius: root.artworkRadius
        topRightRadius: root.roundRightCorners ? radius : 0
        bottomRightRadius: topRightRadius
        color: Theme.popupSurfaceRaised
        border.width: 1
        border.color: Theme.borderSubtle

        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.54
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, parent.width * 0.07)
            border.color: Theme.accentBlue

            Rectangle {
                anchors.centerIn: parent
                width: Math.max(3, parent.width * 0.2)
                height: width
                radius: width / 2
                color: Theme.accentCyan
            }
        }
    }

    Image {
        id: albumArt
        anchors.fill: parent
        source: root.player?.trackArtUrl ?? ""
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    Rectangle {
        id: fullAlbumArtMask
        anchors.fill: parent
        radius: root.artworkRadius
        visible: false
        layer.enabled: true
    }

    Shape {
        id: leftAlbumArtMask

        anchors.fill: parent
        visible: false
        layer.enabled: true

        ShapePath {
            fillColor: "white"
            strokeColor: "transparent"
            startX: root.artworkRadius
            startY: 0

            PathLine { x: leftAlbumArtMask.width; y: 0 }
            PathLine { x: leftAlbumArtMask.width; y: leftAlbumArtMask.height }
            PathLine { x: root.artworkRadius; y: leftAlbumArtMask.height }
            PathArc {
                x: 0
                y: leftAlbumArtMask.height - root.artworkRadius
                radiusX: root.artworkRadius
                radiusY: root.artworkRadius
            }
            PathLine { x: 0; y: root.artworkRadius }
            PathArc {
                x: root.artworkRadius
                y: 0
                radiusX: root.artworkRadius
                radiusY: root.artworkRadius
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: albumArt
        visible: root.artworkAvailable
        maskEnabled: true
        maskSource: root.roundRightCorners ? fullAlbumArtMask : leftAlbumArtMask
    }
}
