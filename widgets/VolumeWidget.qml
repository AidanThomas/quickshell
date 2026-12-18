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
    readonly property bool inputMuted: root.source?.audio.muted ?? false
    readonly property bool outputMuted: root.sink?.audio.muted ?? false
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

            text: root.inputMuted ? "Unmute microphone" : "Mute microphone"
            tooltipText: root.inputAvailable ? text : "Microphone unavailable"
            unavailable: !root.inputAvailable
            iconName: root.inputMuted ? "audio.microphoneMuted" : "audio.microphone"
            iconSize: 18
            iconColor: root.inputMuted ? Theme.accentAmber : Theme.textMuted

            onClicked: root.toggleInputMute()
        }

        IslandAction {
            id: outputAction

            text: root.outputMuted ? "Unmute output" : "Mute output"
            tooltipText: root.outputAvailable ? text : "Audio output unavailable"
            unavailable: !root.outputAvailable
            iconColor: root.outputMuted ? Theme.accentAmber : Theme.accentCyan

            onClicked: root.toggleOutputMute()

            contentItem: Row {
                id: speakerContent
                spacing: 6

                ShellIcon {
                    id: speakerIcon
                    iconSize: 18
                    name: {
                        if (!root.sink)
                            return "audio.volumeHigh";
                        if (root.sink.audio?.muted)
                            return "audio.muted";
                        return "audio.volumeHigh";
                    }
                    color: root.outputMuted ? Theme.accentAmber : Theme.accentCyan

                    Behavior on color {
                        ColorAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Theme.motionStateEasing
                        }
                    }
                }

                Text {
                    font.family: Theme.fontFamily
                    id: speakerVolume
                    visible: !root.compact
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
}
