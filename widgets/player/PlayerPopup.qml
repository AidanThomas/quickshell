import qs.config
import qs.components
import qs.widgets

import QtQuick

DisclosurePopup {
    id: root

    required property var player
    required property int artworkSize

    originEdge: DisclosureGeometry.Bottom
    // Align the popup body with the normal tiled-window edge instead of
    // letting the large sleeve surface crowd the centre island.
    surfaceGap: (Theme.topBarHeight - Theme.islandHeight) / 2
        + Theme.screenEdgeGap
        + Theme.canopyBackingMargin

    DisclosureSurface {
        anchors.fill: parent
        geometry: root.geometry
        revealProgress: root.revealProgress
        originEdge: root.originEdge
        connected: !root.canopyPresentationActive
        materialVisible: !root.canopyPresentationActive
        padding: 0

        Row {
            id: popupContent

            anchors.fill: parent
            spacing: 0

            PlayerAlbumArt {
                id: albumArt
                z: 2
                player: root.player
                artworkSize: root.artworkSize
                artworkRadius: Theme.popupRadius
                roundRightCorners: false
            }

            Item {
                id: rackPanel
                width: popupContent.width - albumArt.width
                height: parent.height

                TechnicalSurface {
                    // Extend behind the artwork so only the outer-right
                    // corners are exposed; the centre seam remains square.
                    x: -Theme.popupRadius
                    width: parent.width + Theme.popupRadius
                    height: parent.height
                    fillColor: Theme.popupSurface
                    outlineWidth: 0
                    radius: Theme.popupRadius
                }

                Column {
                    z: 1
                    anchors {
                        fill: parent
                        margins: 19
                    }
                    spacing: 5

                    PlayerMetadata {
                        id: metadata
                        player: root.player
                        width: parent.width
                    }

                    Rectangle {
                        width: parent.width
                        height: 55
                        radius: 8
                        border.width: Theme.islandBorderWidth
                        border.color: Theme.borderSubtle

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0
                                color: Qt.rgba(Theme.accentBlue.r,
                                    Theme.accentBlue.g, Theme.accentBlue.b, 0.11)
                            }
                            GradientStop {
                                position: 1
                                color: Qt.rgba(Theme.accentCyan.r,
                                    Theme.accentCyan.g, Theme.accentCyan.b, 0.035)
                            }
                        }

                        AudioVisualizerWidget {
                            id: popupVisualizer
                            anchors {
                                fill: parent
                                leftMargin: 7
                                rightMargin: 7
                                topMargin: 5
                                bottomMargin: 5
                            }
                            active: root.effectiveOpen
                            fillWidth: true
                            barWidth: 5
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: Theme.borderSubtle
                    }

                    Item {
                        width: parent.width
                        height: 38

                        PlayerInlineVolumeControl {
                            width: transportModule.width
                            player: root.player
                            anchors {
                                left: parent.left
                                verticalCenter: parent.verticalCenter
                            }
                        }

                        Item {
                            id: transportModule
                            width: transportControls.implicitWidth + 12
                            height: 38
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }

                            TechnicalSurface {
                                anchors.fill: parent
                                fillColor: Theme.popupSurfaceRaised
                                outlineColor: Theme.borderDefault
                                outlineWidth: Theme.islandBorderWidth
                                highlightVisible: false
                                radius: 8
                            }

                            PlayerTransportControls {
                                id: transportControls
                                anchors.centerIn: parent
                                player: root.player
                                controlSize: 30
                                playControlSize: 38
                                transportIconSize: 17
                            }
                        }
                    }

                    PlayerProgressControl {
                        id: progressControl
                        player: root.player
                        width: parent.width
                    }
                }
            }
        }

        TechnicalSurface {
            z: 10
            anchors.fill: parent
            fillColor: "transparent"
            outlineWidth: Theme.islandBorderWidth
            outlineColor: Theme.borderHover
            highlightVisible: false
            radius: Theme.popupRadius
        }
    }
}
