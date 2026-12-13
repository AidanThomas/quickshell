import qs.config
import qs.components

import QtQuick
import QtQuick.Controls

Item {
    id: root

    required property var player
    property real volumeBeforeMute: 1.0

    implicitWidth: 118
    implicitHeight: 38

    TechnicalSurface {
        anchors.fill: parent
        fillColor: Theme.popupSurfaceRaised
        outlineColor: Theme.borderDefault
        outlineWidth: Theme.islandBorderWidth
        highlightVisible: false
        radius: 8
    }

    IslandAction {
        id: volumeIcon

        anchors {
            left: parent.left
            verticalCenter: parent.verticalCenter
        }

        width: 28
        height: 28
        text: (root.player?.volume ?? 0) === 0 ? "Unmute media" : "Mute media"
        tooltipText: text
        iconSize: 16
        iconName: {
            const volume = root.player?.volume ?? 0;
            if (volume === 0)
                return "audio.muted";
            if (volume < 0.5)
                return "audio.volumeLow";
            return "audio.volumeHigh";
        }
        iconColor: (root.player?.volume ?? 0) === 0 ? Theme.accentAmber : Theme.textMuted
        unavailable: !(root.player?.canControl ?? false) || !(root.player?.volumeSupported ?? false)

        onClicked: {
            if (!root.player)
                return;

            if (root.player.volume > 0) {
                root.volumeBeforeMute = root.player.volume;
                root.player.volume = 0;
            } else {
                root.player.volume = root.volumeBeforeMute;
            }
        }
    }

    Slider {
        id: volumeSlider

        anchors {
            left: volumeIcon.right
            leftMargin: 6
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }

        height: 20
        from: 0.0
        to: 1.0
        value: root.player?.volume ?? 1.0
        enabled: (root.player?.canControl ?? false) && (root.player?.volumeSupported ?? false)

        onMoved: {
            root.player.volume = value;
            if (value > 0)
                root.volumeBeforeMute = value;
        }

        background: Rectangle {
            x: volumeSlider.leftPadding
            y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
            width: volumeSlider.availableWidth
            height: 4
            radius: 2
            color: Theme.borderSubtle

            Rectangle {
                width: parent.width * volumeSlider.position
                height: parent.height
                radius: parent.radius

                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.accentBlue }
                    GradientStop { position: 1; color: Theme.accentCyan }
                }
            }
        }

        handle: Rectangle {
            x: volumeSlider.leftPadding + volumeSlider.visualPosition * (volumeSlider.availableWidth - width)
            y: volumeSlider.topPadding + volumeSlider.availableHeight / 2 - height / 2
            width: 10
            height: 10
            radius: width / 2
            color: Theme.accentBlue
            opacity: volumeSlider.hovered || volumeSlider.pressed ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
                    easing.type: Theme.motionFeedbackEasing
                }
            }
        }
    }
}
