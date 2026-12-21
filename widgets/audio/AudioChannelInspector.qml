pragma ComponentBehavior: Bound

import qs.components
import qs.config

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Services.Pipewire

ColumnLayout {
    id: root

    required property var sink
    property bool active: false
    property PwNode selectedNode: null

    readonly property var playbackNodes: Pipewire.nodes.values.filter(node => node?.isStream && node.isSink)
    readonly property var channels: playbackNodes.filter(node => !!node?.audio)
    readonly property var filteredChannels: {
        const query = search.text.trim().toLowerCase();
        return channels.filter(node => (root.channelName(node) + " " + root.channelSubtitle(node)).toLowerCase().includes(query));
    }
    readonly property var selectedAudio: filteredChannels.includes(selectedNode) ? selectedNode?.audio : null

    spacing: 8
    Layout.fillWidth: true

    function channelName(node): string {
        const name = node?.description || node?.name || "Unknown application";
        const mediaName = String(node?.properties?.["media.name"] ?? "").trim();
        // Some applications expose their proper display-name casing only in media.name.
        if (name === name.toLowerCase() && mediaName.toLowerCase() === name)
            return mediaName;
        return name;
    }

    function channelSubtitle(node): string {
        const mediaName = String(node?.properties?.["media.name"] ?? "").trim();
        return mediaName && mediaName.toLowerCase() !== root.channelName(node).toLowerCase() ? mediaName : "";
    }

    function ensureSelection(): void {
        if (!active)
            return;
        if (!filteredChannels.includes(selectedNode))
            selectedNode = filteredChannels[0] ?? null;
        channelList.currentIndex = filteredChannels.indexOf(selectedNode);
        if (channelList.currentIndex >= 0)
            channelList.positionViewAtIndex(channelList.currentIndex, ListView.Contain);
    }

    function selectChannel(index: int): void {
        if (index < 0 || index >= filteredChannels.length)
            return;
        selectedNode = filteredChannels[index];
        channelList.currentIndex = index;
        channelList.positionViewAtIndex(index, ListView.Contain);
    }

    onFilteredChannelsChanged: Qt.callLater(root.ensureSelection)
    onActiveChanged: {
        if (active)
            Qt.callLater(root.ensureSelection);
    }

    // Track playback nodes before testing availability of their audio objects.
    PwObjectTracker {
        objects: root.active ? root.playbackNodes : []
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        ColumnLayout {
            Layout.preferredWidth: 116
            Layout.fillWidth: false
            Layout.maximumWidth: 116
            Layout.minimumWidth: 80
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: "Master"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: Theme.textPrimary
            }

            Text {
                Layout.fillWidth: true
                text: root.sink?.description || root.sink?.name || "No output device"
                font.family: Theme.fontFamily
                font.pixelSize: 10
                color: Theme.textMuted
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }

        AudioMuteButton {
            muted: root.sink?.audio?.muted ?? true
            unavailable: !root.sink?.audio
            Accessible.name: muted ? "Unmute output" : "Mute output"
            onMuteRequested: {
                if (root.sink?.audio)
                    root.sink.audio.muted = !root.sink.audio.muted;
            }
        }

        AudioSlider {
            enabled: !!root.sink?.audio
            Accessible.name: "Master volume"
            value: root.sink?.audio?.volume ?? 0
            onMoved: {
                if (root.sink?.audio)
                    root.sink.audio.volume = value;
            }
        }

        Text {
            text: root.sink?.audio ? Math.round(root.sink.audio.volume * 100) + "%" : "--%"
            color: root.sink?.audio?.muted ? Theme.accentAmber : Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: 11
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Theme.borderSubtle
    }

    Controls.TextField {
        id: search

        Layout.fillWidth: true
        Layout.preferredHeight: 38
        placeholderText: "Find application"
        Accessible.name: placeholderText
        font.family: Theme.fontFamily
        font.pixelSize: 13
        color: Theme.textPrimary
        selectionColor: Theme.accentBlue
        selectedTextColor: Theme.textPrimary
        placeholderTextColor: Theme.textMuted
        selectByMouse: true
        leftPadding: 46
        rightPadding: search.text.length > 0 ? 42 : 10

        background: Rectangle {
            radius: 10
            color: Theme.popupSurfaceRaised
            border.width: Theme.islandBorderWidth
            border.color: search.activeFocus ? Theme.accentBlue : Theme.borderDefault
        }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 36
            radius: 10
            border.width: 1
            border.color: Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.34)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.18)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.08)
                }
            }

            ShellIcon {
                anchors.centerIn: parent
                name: "navigation.search"
                iconSize: 15
                color: Theme.textPrimary
            }
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            visible: search.text.length > 0
            text: root.filteredChannels.length + "/" + root.channels.length
            font.family: Theme.fontFamily
            font.pixelSize: 10
            color: Theme.textMuted
        }

        Keys.onDownPressed: {
            if (root.filteredChannels.length > 0)
                channelList.forceActiveFocus(Qt.TabFocusReason);
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.preferredHeight: 272
        spacing: 10

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 0

            ListView {
                id: channelList

                anchors.fill: parent
                anchors.rightMargin: contentHeight > height ? 6 : 0
                model: root.active ? root.filteredChannels : []
                clip: true
                spacing: 3
                currentIndex: -1
                activeFocusOnTab: count > 0
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                Accessible.name: "Application streams"

                Keys.onUpPressed: root.selectChannel(Math.max(0, currentIndex - 1))
                Keys.onDownPressed: root.selectChannel(Math.min(count - 1, currentIndex + 1))
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Home || event.key === Qt.Key_End) {
                        root.selectChannel(event.key === Qt.Key_Home ? 0 : count - 1);
                        event.accepted = true;
                    }
                }

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    policy: Controls.ScrollBar.AsNeeded
                }

                delegate: Controls.ItemDelegate {
                    id: channel

                    required property PwNode modelData
                    required property int index
                    readonly property bool selected: root.selectedNode === modelData

                    width: ListView.view.width
                    height: 42
                    padding: 6
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    enabled: !!modelData?.audio
                    Accessible.name: root.channelName(modelData)
                    Accessible.description: [root.channelSubtitle(modelData), modelData?.audio?.muted ? "Muted"
                        : Math.round((modelData?.audio?.volume ?? 0) * 100) + " percent"].filter(Boolean).join(", ")
                    Accessible.selected: selected
                    Controls.ToolTip.visible: hovered && (nameLabel.truncated || subtitleLabel.truncated)
                    Controls.ToolTip.text: [root.channelName(modelData), root.channelSubtitle(modelData)].filter(Boolean).join(" · ")
                    Controls.ToolTip.delay: 650

                    onClicked: {
                        root.selectChannel(index);
                        channelList.forceActiveFocus(Qt.MouseFocusReason);
                    }

                    HoverHandler {
                        cursorShape: channel.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }

                    background: Rectangle {
                        radius: 7
                        color: channel.hovered ? Theme.islandSurfaceHover : "transparent"
                        border.width: channel.selected ? 1 : 0
                        border.color: channelList.activeFocus ? Theme.textPrimary
                            : Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.42)

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0
                                color: channel.selected
                                    ? Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.22)
                                    : (channel.hovered ? Theme.islandSurfaceHover : "transparent")
                            }
                            GradientStop {
                                position: 1
                                color: channel.selected
                                    ? Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.09)
                                    : (channel.hovered ? Theme.islandSurfaceHover : "transparent")
                            }
                        }
                    }

                    contentItem: RowLayout {
                        spacing: 7

                        AudioChannelIcon {
                            node: channel.modelData
                            iconSize: 22
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 1

                            Text {
                                id: nameLabel

                                Layout.fillWidth: true
                                text: root.channelName(channel.modelData)
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.textPrimary
                            }

                            Text {
                                id: subtitleLabel

                                Layout.fillWidth: true
                                visible: text.length > 0
                                text: root.channelSubtitle(channel.modelData)
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: Theme.textMuted
                            }
                        }

                        Text {
                            text: channel.modelData?.audio?.muted ? "Muted"
                                : Math.round((channel.modelData?.audio?.volume ?? 0) * 100) + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: 10
                            color: channel.modelData?.audio?.muted ? Theme.accentAmber : Theme.textMuted
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                width: parent.width
                visible: channelList.count === 0
                text: !Pipewire.ready ? "Audio unavailable"
                    : root.channels.length === 0 ? "No active playback streams" : "No matching applications"
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 12
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
            color: Theme.borderSubtle
        }

        ColumnLayout {
            Layout.preferredWidth: 146
            Layout.fillWidth: false
            Layout.maximumWidth: 146
            Layout.fillHeight: true
            Layout.minimumWidth: 120
            spacing: 7

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                spacing: 7

                AudioChannelIcon {
                    node: root.selectedNode
                    iconSize: 30
                    visible: !!root.selectedNode
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: root.selectedNode ? root.channelName(root.selectedNode) : "No channel"
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: Theme.textPrimary
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        Accessible.role: Accessible.Heading
                    }

                    Text {
                        Layout.fillWidth: true
                        text: !root.selectedAudio ? "Unavailable" : root.selectedAudio.muted ? "Muted" : "Playback"
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        color: root.selectedAudio?.muted ? Theme.accentAmber : Theme.textMuted
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Theme.borderSubtle
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 8

                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    AudioSlider {
                        id: channelFader

                        property PwNode gestureNode: null

                        anchors.centerIn: parent
                        width: 58
                        height: Math.min(190, parent.height)
                        padding: 0
                        orientation: Qt.Vertical
                        wheelEnabled: true
                        enabled: !!root.selectedAudio
                        Accessible.name: root.channelName(root.selectedNode) + " volume"
                        value: root.selectedAudio?.volume ?? 0
                        onPressedChanged: gestureNode = pressed ? root.selectedNode : null
                        onMoved: {
                            if (root.selectedAudio && (!pressed || gestureNode === root.selectedNode))
                                root.selectedAudio.volume = value;
                        }

                        background: Rectangle {
                            radius: 12
                            color: Theme.popupSurfaceRaised
                            border.width: 1
                            border.color: channelFader.visualFocus ? Theme.textPrimary
                                : (channelFader.hovered ? Theme.borderHover : Theme.borderDefault)

                            Rectangle {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: 1
                                }
                                height: Math.max(0, (parent.height - 2) * channelFader.position)
                                radius: 11
                                topLeftRadius: channelFader.position >= 0.99 ? radius : 3
                                topRightRadius: topLeftRadius
                                visible: height > 0
                                opacity: !channelFader.enabled || root.selectedAudio?.muted ? 0.35 : 1

                                gradient: Gradient {
                                    GradientStop {
                                        position: 0
                                        color: Qt.rgba(Theme.accentCyan.r, Theme.accentCyan.g, Theme.accentCyan.b, 0.82)
                                    }
                                    GradientStop {
                                        position: 1
                                        color: Qt.rgba(Theme.accentBlue.r, Theme.accentBlue.g, Theme.accentBlue.b, 0.69)
                                    }
                                }

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.top: parent.top
                                    anchors.topMargin: 5
                                    width: 19
                                    height: 3
                                    radius: 1.5
                                    color: Theme.textPrimary
                                    opacity: 0.75
                                    visible: parent.height >= 12
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 6
                                radius: 8
                                color: "transparent"
                                border.color: Theme.borderSubtle
                            }
                        }

                        // The fill itself indicates the slider position; the whole
                        // capsule remains the native slider's pointer and key target.
                        handle: Item {
                            implicitWidth: 0
                            implicitHeight: 0
                        }
                    }
                }

                ColumnLayout {
                    Layout.preferredWidth: 64
                    Layout.fillWidth: false
                    Layout.maximumWidth: 64
                    spacing: 6

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.selectedAudio ? Math.round(root.selectedAudio.volume * 100) + "%" : "--%"
                        font.family: Theme.fontFamily
                        font.pixelSize: 23
                        font.weight: Font.DemiBold
                        color: root.selectedAudio?.muted ? Theme.accentAmber : Theme.textPrimary
                    }

                    AudioMuteButton {
                        iconSize: 24
                        implicitHeight: 36
                        Layout.alignment: Qt.AlignHCenter
                        muted: root.selectedAudio?.muted ?? true
                        unavailable: !root.selectedAudio
                        Accessible.name: (muted ? "Unmute " : "Mute ") + root.channelName(root.selectedNode)
                        onMuteRequested: {
                            if (root.selectedAudio)
                                root.selectedAudio.muted = !root.selectedAudio.muted;
                        }
                    }
                }
            }
        }
    }
}
