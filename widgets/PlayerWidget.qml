import qs.config
import qs.components
import qs.widgets.player
import QtQuick
import Quickshell.Services.Mpris

Item {
    id: root

    required property Item popupOrigin
    property bool showVisualizer: true

    implicitWidth: {
        if (root.spotifyAvailable)
            return root.showVisualizer ? 360 : 280;
        return root.showVisualizer ? visualizer.implicitWidth : 0;
    }
    implicitHeight: Theme.islandHeight - Theme.islandPaddingVertical * 2

    property string fallbackPlayerAddress: ""

    readonly property var player: Mpris.players.values.find(candidate => {
        const identity = String(candidate?.identity ?? "").toLocaleLowerCase();
        const desktopEntry = String(candidate?.desktopEntry ?? "").toLocaleLowerCase();
        return identity === "spotify" || desktopEntry.includes("spotify");
    })
    readonly property var fallbackPlayer: {
        const candidates = Mpris.players.values.filter(candidate =>
            candidate !== root.player && (candidate?.canTogglePlaying ?? false));
        return candidates.find(candidate => candidate.isPlaying)
            ?? candidates.find(candidate => root.playerAddress(candidate) === root.fallbackPlayerAddress);
    }
    readonly property var controlPlayer: root.player ?? root.fallbackPlayer
    readonly property bool spotifyAvailable: root.player !== undefined
    readonly property bool hasPlayer: root.spotifyAvailable
    readonly property alias disclosure: popupWindow.lifecycle
    readonly property bool popupOpen: popupWindow.effectiveOpen
    readonly property bool canTogglePlaying: root.controlPlayer?.canTogglePlaying ?? false
    readonly property string accessibleName: root.spotifyAvailable ? "Spotify" : "Audio activity"
    readonly property string trackDescription: root.spotifyAvailable
        ? `${root.player?.trackTitle || "Untitled"} by ${root.player?.trackArtist || "Unknown artist"}`
        : (root.fallbackPlayer
            ? `Audio activity; ${root.fallbackPlayer.isPlaying ? "playing" : "paused"}`
            : "Audio activity")
    readonly property string tooltipText: root.spotifyAvailable
        ? (root.canTogglePlaying ? "Spotify — secondary click to play or pause" : "Spotify")
        : (root.canTogglePlaying ? "Audio activity — click to play or pause" : "Audio activity")

    function activate(inputSource = DisclosureLifecycle.ProgrammaticInput) {
        if (root.spotifyAvailable)
            popupWindow.toggle(inputSource);
        else
            root.togglePlaying();
    }

    function closePopup(reason = DisclosureLifecycle.Programmatic, inputSource = DisclosureLifecycle.ProgrammaticInput, restoreFocus = false) {
        popupWindow.requestClose(reason, inputSource, restoreFocus);
    }

    function togglePlaying() {
        if (root.canTogglePlaying) {
            if (!root.spotifyAvailable)
                root.fallbackPlayerAddress = root.playerAddress(root.controlPlayer);
            root.controlPlayer.togglePlaying();
        }
    }

    function playerAddress(player) {
        return player?.dbusName ?? "";
    }

    Repeater {
        model: Mpris.players

        Item {
            id: activityObserver
            required property var modelData
            visible: false

            Connections {
                target: activityObserver.modelData

                function onIsPlayingChanged() {
                    if (activityObserver.modelData !== root.player
                            && activityObserver.modelData?.isPlaying
                            && (activityObserver.modelData?.canTogglePlaying ?? false))
                        root.fallbackPlayerAddress = root.playerAddress(activityObserver.modelData);
                }
            }
        }
    }

    Item {
        id: content
        visible: root.spotifyAvailable
        anchors.fill: parent
        implicitHeight: 28
        z: 1

        Rectangle {
            id: visualizerDivider
            visible: root.showVisualizer
            anchors {
                left: parent.left
                leftMargin: visualizer.x + visualizer.width + 12
                verticalCenter: parent.verticalCenter
            }
            width: 1
            height: 20
            color: Qt.rgba(Theme.textPrimary.r, Theme.textPrimary.g, Theme.textPrimary.b, 0.1)
        }

        Column {
            id: compactMetadata

            anchors {
                left: parent.left
                leftMargin: root.showVisualizer
                    ? visualizerDivider.x + visualizerDivider.width + 13
                    : 0
                right: parent.right
                rightMargin: root.showVisualizer ? 42 : 0
                verticalCenter: parent.verticalCenter
            }
            spacing: 0
            opacity: root.player?.isPlaying ? 1 : 0.68

            Behavior on opacity {
                NumberAnimation {
                    duration: MotionPreferences.duration(Theme.motionStateDuration)
                    easing.type: Theme.motionStateEasing
                }
            }

            Row {
                width: parent.width

                Text {
                    width: parent.width
                    text: root.hasPlayer ? (root.player?.trackTitle || "Untitled") : "No media source"
                    color: root.player?.isPlaying ? Theme.textPrimary : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1

                    Behavior on color {
                        ColorAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Theme.motionStateEasing
                        }
                    }
                }
            }

            Text {
                width: parent.width
                text: root.hasPlayer
                    ? `${root.player?.trackArtist || "Unknown artist"}${root.player?.trackAlbum ? " · " + root.player.trackAlbum : ""}`.toUpperCase()
                    : "PLAYER UNAVAILABLE"
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 8
                font.weight: Font.Medium
                font.letterSpacing: 0.35
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        Image {
            visible: root.showVisualizer
            anchors {
                right: parent.right
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            width: 28
            height: 28
            source: root.player?.isPlaying
                ? Qt.resolvedUrl("../assets/icons/spotify-playing.svg")
                : Qt.resolvedUrl("../assets/icons/spotify-paused.svg")
            sourceSize: Qt.size(width, height)
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

    }

    AudioVisualizerWidget {
        id: visualizer
        visible: root.showVisualizer
        opacity: 1
        z: 0
        anchors {
            left: parent.left
            leftMargin: root.spotifyAvailable ? 12 : 0
            verticalCenter: parent.verticalCenter
        }
    }

    PlayerPopup {
        id: popupWindow
        origin: root.popupOrigin
        player: root.player
        implicitWidth: 560
        implicitHeight: 238
        artworkSize: 238
    }
}
