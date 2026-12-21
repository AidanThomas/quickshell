pragma ComponentBehavior: Bound

import qs.config
import qs.components

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as Controls
import Quickshell.Services.Pipewire

DisclosurePopup {
    id: popup

    required property var sink
    required property var source

    property bool mixerSelected: false
    property real mixerProgress: 0

    implicitWidth: 320 + 120 * mixerProgress
    implicitHeight: content.implicitHeight + 24
    initialFocusTarget: tabButtons.itemAt(mixerSelected ? 1 : 0) ?? content
    originEdge: DisclosureGeometry.Bottom
    surfaceGap: (Theme.topBarHeight - Theme.islandHeight) / 2
        + Theme.screenEdgeGap
        + Theme.canopyBackingMargin

    function updatePageProgress(): void {
        pageTransition.stop();
        const target = mixerSelected ? 1 : 0;
        if (!effectiveOpen || reducedMotion) {
            mixerProgress = target;
            return;
        }

        pageTransition.to = target;
        pageTransition.start();
    }

    onMixerSelectedChanged: updatePageProgress()
    onReducedMotionChanged: {
        if (reducedMotion)
            updatePageProgress();
    }

    Component.onCompleted: mixerProgress = mixerSelected ? 1 : 0

    NumberAnimation {
        id: pageTransition

        target: popup
        property: "mixerProgress"
        duration: MotionPreferences.duration(Theme.motionStateDuration)
        easing.type: Theme.motionSpatialEasing
    }

    PwObjectTracker {
        objects: [popup.sink, popup.source]
    }

    DisclosureSurface {
        id: surface

        anchors.fill: parent
        geometry: popup.geometry
        revealProgress: popup.revealProgress
        originEdge: popup.originEdge
        connected: !popup.canopyPresentationActive
        materialVisible: !popup.canopyPresentationActive
        padding: 12

        TechnicalSurface {
            anchors.fill: parent
            anchors.margins: -surface.padding
            visible: popup.canopyPresentationActive
            fillColor: Theme.islandSurface
            outlineWidth: Theme.islandBorderWidth
            outlineColor: Theme.borderDefault
            radius: Math.max(0, Theme.popupRadius - Theme.canopyBackingMargin)
        }

        ColumnLayout {
            id: content

            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }

            spacing: 10

            Item {
                id: tabRow

                Layout.fillWidth: true
                Layout.preferredHeight: 38

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: Theme.borderSubtle
                }

                Row {
                    id: tabs

                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: parent.height
                    spacing: 3

                    Repeater {
                        id: tabButtons

                        model: ["Audio", "Mixer"]

                        Controls.AbstractButton {
                            id: tab

                            required property string modelData
                            required property int index
                            readonly property bool selected: popup.mixerSelected === (index === 1)

                            width: tabLabel.implicitWidth + 26
                            height: tabs.height
                            hoverEnabled: true
                            focusPolicy: Qt.StrongFocus
                            Accessible.name: modelData
                            Accessible.role: Accessible.PageTab
                            Accessible.selected: selected

                            function selectTab(index: int): void {
                                popup.mixerSelected = index === 1;
                                tabButtons.itemAt(index)?.forceActiveFocus(Qt.TabFocusReason);
                            }

                            onClicked: popup.mixerSelected = index === 1
                            Keys.onReturnPressed: clicked()
                            Keys.onEnterPressed: clicked()
                            Keys.onLeftPressed: selectTab(0)
                            Keys.onRightPressed: selectTab(1)

                            HoverHandler {
                                cursorShape: Qt.PointingHandCursor
                            }

                            background: Rectangle {
                                radius: 7
                                color: tab.selected
                                    ? Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.08)
                                    : (tab.hovered ? Theme.islandSurfaceHover : "transparent")
                                border.width: tab.visualFocus ? 1 : 0
                                border.color: Theme.textPrimary

                                Behavior on color {
                                    ColorAnimation {
                                        duration: MotionPreferences.duration(Theme.motionFeedbackDuration)
                                        easing.type: Easing.OutCubic
                                    }
                                }
                            }

                            contentItem: Text {
                                id: tabLabel

                                text: tab.modelData
                                color: tab.selected ? Theme.textPrimary : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Rectangle {
                    readonly property Item activeTab: tabButtons.itemAt(popup.mixerSelected ? 1 : 0)

                    x: activeTab?.x ?? 0
                    anchors.bottom: parent.bottom
                    width: activeTab?.width ?? 0
                    height: 2
                    radius: 1
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.accentBlue }
                        GradientStop { position: 1; color: Theme.accentCyan }
                    }

                    Behavior on x {
                        NumberAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Easing.OutCubic
                        }
                    }

                    Behavior on width {
                        NumberAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: popup.mixerSelected
                    text: channelInspector.channels.length + (channelInspector.channels.length === 1 ? " stream" : " streams")
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.letterSpacing: 0.45
                }
            }

            Item {
                // Keep each page at its natural height and reveal it inside
                // the animated surface instead of compressing its controls.
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                implicitHeight: audioPage.implicitHeight
                    + (channelInspector.implicitHeight - audioPage.implicitHeight) * popup.mixerProgress
                clip: true

                ColumnLayout {
                    id: audioPage

                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: implicitHeight
                    opacity: Math.max(0, 1 - 2 * popup.mixerProgress)
                    visible: opacity > 0
                    enabled: !popup.mixerSelected
                    spacing: 10


                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Output header
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                font.family: Theme.fontFamily
                                text: "OUTPUT"
                                color: Theme.accentCyan

                                font {
                                    pixelSize: 11
                                    bold: true
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Text {
                                font.family: Theme.fontFamily
                                text: popup.sink?.audio ? Math.round(popup.sink.audio.volume * 100) + "%" : "--%"
                                color: popup.sink?.audio?.muted ? Theme.accentAmber : Theme.textMuted
                                font.pixelSize: 11
                            }
                        }

                        // Output controls
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            AudioMuteButton {
                                muted: popup.sink?.audio?.muted ?? true
                                unavailable: !popup.sink?.audio
                                Accessible.name: muted ? "Unmute output" : "Mute output"
                                onMuteRequested: {
                                    if (popup.sink?.audio)
                                        popup.sink.audio.muted = !popup.sink.audio.muted;
                                }
                            }

                            AudioSlider {
                                enabled: !!popup.sink?.audio
                                Accessible.name: "Output volume"
                                value: popup.sink?.audio?.volume ?? 0
                                onMoved: {
                                    if (popup.sink?.audio)
                                        popup.sink.audio.volume = value;
                                }
                            }
                        }

                        // Output devices
                        AudioDeviceSelect {
                            id: outputDeviceSelect

                            selectedNode: popup.sink
                            deviceModel: Pipewire.nodes.values.filter(node => !!node?.audio && node.isSink && !node.isStream).map(node => ({
                                        text: node.description.length > 0 ? node.description : node.name,
                                        value: node
                                    }))

                            onDeviceSelected: node => {
                                Pipewire.preferredDefaultAudioSink = node;
                            }

                            Connections {
                                target: Pipewire

                                function onReadyChanged() {
                                    outputDeviceSelect.syncCurrentDevice();
                                }

                                function onDefaultAudioSinkChanged() {
                                    outputDeviceSelect.syncCurrentDevice();
                                }
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: Theme.borderSubtle
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Input header
                        RowLayout {
                            Layout.fillWidth: true

                            Text {
                                font.family: Theme.fontFamily
                                text: "INPUT"
                                color: Theme.accentBlue

                                font {
                                    pixelSize: 11
                                    bold: true
                                }
                            }

                            Item {
                                Layout.fillWidth: true
                            }

                            Text {
                                font.family: Theme.fontFamily
                                text: popup.source?.audio ? Math.round(popup.source.audio.volume * 100) + "%" : "--%"
                                color: popup.source?.audio?.muted ? Theme.accentAmber : Theme.textMuted
                                font.pixelSize: 11
                            }
                        }

                        // Input controls
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            AudioMuteButton {
                                muted: popup.source?.audio?.muted ?? true
                                unavailable: !popup.source?.audio
                                Accessible.name: muted ? "Unmute microphone" : "Mute microphone"
                                activeIconName: "audio.microphone"
                                mutedIconName: "audio.microphoneMuted"
                                onMuteRequested: {
                                    if (popup.source?.audio)
                                        popup.source.audio.muted = !popup.source.audio.muted;
                                }
                            }

                            AudioSlider {
                                enabled: !!popup.source?.audio
                                Accessible.name: "Input volume"
                                value: popup.source?.audio?.volume ?? 0
                                onMoved: {
                                    if (popup.source?.audio)
                                        popup.source.audio.volume = value;
                                }
                            }
                        }

                        // Input devices
                        AudioDeviceSelect {
                            id: inputDeviceSelect

                            selectedNode: popup.source
                            deviceModel: Pipewire.nodes.values.filter(node => !!node?.audio && !node.isSink && !node.isStream).map(node => ({
                                        text: node.description.length > 0 ? node.description : node.name,
                                        value: node
                                    }))

                            onDeviceSelected: node => {
                                Pipewire.preferredDefaultAudioSource = node;
                            }

                            Connections {
                                target: Pipewire

                                function onReadyChanged() {
                                    inputDeviceSelect.syncCurrentDevice();
                                }

                                function onDefaultAudioSourceChanged() {
                                    inputDeviceSelect.syncCurrentDevice();
                                }
                            }
                        }
                    }
                }

                AudioChannelInspector {
                    id: channelInspector

                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: implicitHeight
                    opacity: Math.max(0, 2 * popup.mixerProgress - 1)
                    visible: opacity > 0
                    enabled: popup.mixerSelected
                    active: popup.effectiveOpen && (popup.mixerSelected || visible)
                    sink: popup.sink

                }
            }
        }
    }
}
