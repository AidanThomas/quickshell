pragma ComponentBehavior: Bound

import qs.config
import qs.components
import qs.widgets.audio
import QtQuick
import Quickshell.Services.Pipewire

Item {
    id: root

    required property Item popupOrigin
    property bool compact: false

    implicitWidth: content.implicitWidth
    implicitHeight: Math.max(24, content.implicitHeight)

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property alias disclosure: popup.lifecycle
    readonly property bool popupOpen: popup.effectiveOpen
    readonly property bool inputMuted: root.source?.audio?.muted ?? false
    readonly property bool outputMuted: root.sink?.audio?.muted ?? false
    readonly property bool inputAvailable: root.source?.audio !== undefined && root.source?.audio !== null
    readonly property bool outputAvailable: root.sink?.audio !== undefined && root.sink?.audio !== null
    readonly property bool childActionHovered: microphoneAction.hovered || outputAction.hovered
    readonly property string statusDescription: {
        const input = root.inputAvailable ? (root.inputMuted ? "microphone muted" : "microphone available") : "microphone unavailable";
        const output = root.outputAvailable
            ? (root.outputMuted ? "output muted" : `output ${Math.round(root.sink.audio.volume * 100)} percent`)
            : "output unavailable";
        return `${input}, ${output}`;
    }

    function togglePopup(inputSource = DisclosureLifecycle.ProgrammaticInput) {
        popup.toggle(inputSource);
    }

    function openPopup(inputSource: int) {
        popup.requestOpen(inputSource);
    }

    function closePopup(reason = DisclosureLifecycle.Programmatic, inputSource = DisclosureLifecycle.ProgrammaticInput) {
        popup.requestClose(reason, inputSource);
    }

    function toggleInputMute() {
        if (root.inputAvailable)
            root.source.audio.muted = !root.source.audio.muted;
    }

    function toggleOutputMute() {
        if (root.outputAvailable)
            root.sink.audio.muted = !root.sink.audio.muted;
    }

    function adjustOutputVolume(steps) {
        if (!root.outputAvailable || steps === 0)
            return;

        root.sink.audio.volume = Math.max(0, Math.min(1, root.sink.audio.volume + steps * 0.02));
    }

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    AudioPopup {
        id: popup
        origin: root.popupOrigin
        sink: root.sink
        source: root.source
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 10

        IslandAction {
            id: microphoneAction

            anchors.verticalCenter: parent.verticalCenter
            text: "Open audio controls"
            tooltipText: root.inputAvailable
                ? (root.inputMuted ? "Right-click to unmute microphone" : "Right-click to mute microphone")
                : "Microphone unavailable"
            unavailable: !root.inputAvailable
            iconName: root.inputMuted ? "audio.microphoneMuted" : "audio.microphone"
            iconSize: 18
            iconColor: root.inputMuted ? Theme.accentAmber : Theme.textPrimary

            onClicked: root.togglePopup(visualFocus ? DisclosureLifecycle.Keyboard : DisclosureLifecycle.Pointer)

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: root.toggleInputMute()
            }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            IslandAction {
                id: outputAction

                anchors.verticalCenter: parent.verticalCenter
                text: "Open audio controls"
                tooltipText: root.outputAvailable
                    ? (root.outputMuted ? "Right-click to unmute output" : "Right-click to mute output")
                    : "Audio output unavailable"
                unavailable: !root.outputAvailable
                iconName: root.outputMuted ? "audio.muted" : "audio.volumeHigh"
                iconSize: 18
                iconColor: root.outputMuted ? Theme.accentAmber : Theme.textPrimary

                onClicked: root.togglePopup(visualFocus ? DisclosureLifecycle.Keyboard : DisclosureLifecycle.Pointer)

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.RightButton
                    onClicked: root.toggleOutputMute()
                }

                Behavior on iconColor {
                    ColorAnimation {
                        duration: MotionPreferences.duration(Theme.motionStateDuration)
                        easing.type: Theme.motionStateEasing
                    }
                }
            }

            Text {
                id: speakerVolume

                anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.fontFamily
                visible: !root.compact
                opacity: root.outputAvailable ? 1 : Theme.iconUnavailableOpacity
                text: root.sink?.audio ? Math.round(root.sink.audio.volume * 100) + "%" : "--%"
                color: root.outputMuted ? Theme.accentAmber : Theme.textPrimary

                Behavior on color {
                    ColorAnimation {
                        duration: MotionPreferences.duration(Theme.motionStateDuration)
                        easing.type: Theme.motionStateEasing
                    }
                }
            }
        }
    }
}
