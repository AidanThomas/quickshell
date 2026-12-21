import qs.config
import qs.widgets
import qs.widgets.power

import QtQuick
import QtQuick.Layouts

Item {
    id: topBar

    required property int barHeight
    required property color glassColor

    readonly property alias leftInputRegion: leftRegion
    readonly property alias centreInputRegion: centreRegion
    readonly property alias rightInputRegion: rightRegion

    signal keyboardNavigationExitRequested

    readonly property int layoutMode: LayoutPolicy.modeForWidth(width)
    readonly property bool notificationsNeedSpace: notificationWidget.unreadCount > 0
        || notificationWidget.hasUrgent || notificationWidget.doNotDisturb
        || notificationWidget.notifications.length > 0 || notificationWidget.popupOpen
    readonly property real rightSpace: centreRegion.occupied
        ? (width - playerIsland.implicitWidth - 16) / 2 - 6
        : width - leftRegion.width - 6
    readonly property real rightBaseWidth: volumeIsland.implicitWidth + clockIsland.implicitWidth + 16 + Theme.islandGap
    readonly property real notificationSpace: notificationIsland.implicitWidth + Theme.islandGap
    readonly property real systemSpace: rightSpace - rightBaseWidth
        - (notificationIsland.visible ? notificationSpace : 0) - Theme.islandGap

    function focusFirstInteractive() {
        workspacesWidget.forceActiveFocus(Qt.TabFocusReason);
    }

    function clearKeyboardFocus() {
        topBar.forceActiveFocus(Qt.OtherFocusReason);
        topBar.focus = false;
    }

    implicitHeight: barHeight

    function canopyRect(): rect {
        const presenter = CanopyDisclosure.presenter;
        if (!presenter || !presenter.canopyPresentationActive)
            return Qt.rect(0, 0, 0, 0);

        const surface = presenter.canopySurfaceRect;
        const topLeft = topBar.mapFromGlobal(Qt.point(surface.x, surface.y));
        const backingMargin = Theme.canopyBackingMargin;
        return Qt.rect(
            topLeft.x - backingMargin,
            topLeft.y - backingMargin,
            surface.width + backingMargin * 2,
            surface.height + backingMargin * 2
        );
    }

    function canopyOriginRect(): rect {
        const presenter = CanopyDisclosure.presenter;
        if (!presenter || !presenter.canopyPresentationActive)
            return Qt.rect(0, 0, 0, 0);

        const origin = presenter.canopyOriginRect;
        const topLeft = topBar.mapFromGlobal(Qt.point(origin.x, origin.y));
        return Qt.rect(topLeft.x, topLeft.y, origin.width, origin.height);
    }

    Item {
        id: leftRegion

        anchors {
            top: parent.top
            bottom: parent.bottom
            left: parent.left
        }
        width: leftContent.implicitWidth + 16

        RowLayout {
            id: leftContent

            anchors {
                verticalCenter: parent.verticalCenter
                left: parent.left
                leftMargin: 8
            }
            spacing: Theme.islandGap

            InteractiveIsland {
                id: sessionIsland

                horizontalPadding: 8
                open: PowerSession.opened
                accessibleName: "NixOS power and session controls"
                tooltipText: "Power and session controls"

                onPrimaryTriggered: inputSource => PowerSession.open(
                    inputSource === DisclosureLifecycle.Keyboard ? sessionIsland : null
                )
                onEscapeRequested: PowerSession.close()

                Item {
                    width: 24
                    height: 24

                    NixLogo {
                        id: nixLogo
                        anchors.fill: parent
                    }

                    ShellIcon {
                        anchors.centerIn: parent
                        visible: nixLogo.status !== Image.Ready
                        name: "session.power"
                        iconSize: 24
                    }
                }
            }

            WidgetIsland {
                id: workspaceIsland

                keyboardFocused: workspacesWidget.activeFocus
                leadingSectionWidth: horizontalPadding + workspacesWidget.attachmentWidth
                leadingSectionColor: Theme.secondarySurface

                WorkspacesWidget { id: workspacesWidget }
            }

            InteractiveIsland {
                id: launcherIsland

                visible: topBar.layoutMode === LayoutPolicy.Full
                horizontalPadding: 9
                disclosure: launcherWidget.disclosure
                accessibleName: "Launcher and search"
                accessibleDescription: "Search applications, open windows, and explicit commands"
                tooltipText: "Search applications and windows"

                onPrimaryTriggered: inputSource => launcherWidget.togglePopup(inputSource)
                onEscapeRequested: launcherWidget.closePopup(
                    DisclosureLifecycle.Escape,
                    DisclosureLifecycle.Keyboard
                )

                LauncherWidget {
                    id: launcherWidget
                    popupOrigin: launcherIsland
                }
            }

            WidgetIsland {
                id: activeContextIsland

                visible: topBar.layoutMode !== LayoutPolicy.Minimum
                hoverEnabled: false
                horizontalPadding: 10

                WindowTitleWidget {
                    id: windowTitleWidget
                    compact: topBar.layoutMode === LayoutPolicy.Compact
                }
            }

        }
    }

    Item {
        id: centreRegion

        readonly property bool occupied: topBar.layoutMode !== LayoutPolicy.Minimum
            && (playerWidget.spotifyAvailable || playerWidget.showVisualizer)
        anchors {
            top: parent.top
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
        }
        width: occupied ? playerIsland.implicitWidth + 16 : 0
        opacity: occupied ? 1 : 0

        Behavior on width {
            enabled: !MotionPreferences.reducedMotion
            NumberAnimation {
                duration: Theme.motionSpatialDuration
                easing.type: Theme.motionSpatialEasing
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: MotionPreferences.duration(Theme.motionStateDuration)
                easing.type: Theme.motionStateEasing
            }
        }

        InteractiveIsland {
            id: playerIsland

            visible: centreRegion.occupied
            anchors.centerIn: parent
            disclosure: playerWidget.disclosure
            secondaryActionEnabled: playerWidget.canTogglePlaying ?? false
            accessibleName: playerWidget.accessibleName
            accessibleDescription: playerWidget.trackDescription ?? ""
            tooltipText: playerWidget.tooltipText

            onPrimaryTriggered: inputSource => playerWidget.activate(inputSource)
            onSecondaryTriggered: playerWidget.togglePlaying()
            onEscapeRequested: playerWidget.closePopup(DisclosureLifecycle.Escape, DisclosureLifecycle.Keyboard)

            PlayerWidget {
                id: playerWidget
                popupOrigin: playerIsland
                showVisualizer: topBar.layoutMode === LayoutPolicy.Full
            }
        }
    }

    Item {
        id: rightRegion

        anchors {
            top: parent.top
            bottom: parent.bottom
            right: parent.right
        }
        width: rightContent.implicitWidth + 16

        RowLayout {
            id: rightContent

            anchors {
                verticalCenter: parent.verticalCenter
                right: parent.right
                rightMargin: 8
            }
            spacing: Theme.islandGap

            InteractiveIsland {
                id: notificationIsland

                visible: topBar.notificationsNeedSpace
                    || (topBar.layoutMode !== LayoutPolicy.Minimum && (!systemWidget.needsSpace
                        || topBar.rightSpace - topBar.rightBaseWidth >= topBar.notificationSpace + systemIsland.minimumSpace + Theme.islandGap))

                disclosure: notificationWidget.disclosure
                attention: notificationWidget.unreadCount > 0
                critical: notificationWidget.hasUrgent
                secondaryActionEnabled: true
                accessibleName: "Notifications"
                accessibleDescription: notificationWidget.statusDescription ?? ""
                tooltipText: "Notifications — secondary click toggles do not disturb"

                onPrimaryTriggered: inputSource => notificationWidget.activate(inputSource)
                onSecondaryTriggered: notificationWidget.toggleDoNotDisturb()
                onEscapeRequested: notificationWidget.disclosure.requestClose(
                    DisclosureLifecycle.Escape,
                    DisclosureLifecycle.Keyboard
                )

                NotificationWidget {
                    id: notificationWidget
                    popupOrigin: notificationIsland
                }
            }

            InteractiveIsland {
                id: volumeIsland

                disclosure: volumeWidget.disclosure
                attention: volumeWidget.inputMuted || volumeWidget.outputMuted
                fullWidthAccent: volumeWidget.popupOpen
                wheelActionEnabled: volumeWidget.outputAvailable ?? false
                accessibleName: "Audio"
                accessibleDescription: volumeWidget.statusDescription ?? ""
                tooltipEnabled: !(volumeWidget.childActionHovered ?? false)
                tooltipText: (volumeWidget.outputAvailable ?? false)
                    ? "Audio — click to open, scroll to adjust output volume"
                    : "Audio unavailable"

                onPrimaryTriggered: inputSource => volumeWidget.togglePopup(inputSource)
                onWheelAdjusted: steps => volumeWidget.adjustOutputVolume(steps)
                onEscapeRequested: volumeWidget.closePopup(
                    DisclosureLifecycle.Escape,
                    DisclosureLifecycle.Keyboard
                )

                VolumeWidget {
                    id: volumeWidget
                    popupOrigin: volumeIsland
                    compact: topBar.layoutMode === LayoutPolicy.Minimum
                }
            }

            InteractiveIsland {
                id: systemIsland

                readonly property real minimumSpace: systemWidget.implicitWidth + 2 * horizontalPadding

                visible: systemWidget.needsSpace || topBar.systemSpace >= minimumSpace
                horizontalPadding: 9
                disclosure: systemWidget.disclosure
                attention: systemWidget.hasAttention
                accessibleName: "System controls"
                accessibleDescription: systemWidget.statusDescription
                tooltipText: systemWidget.tooltipText

                onPrimaryTriggered: inputSource => systemWidget.togglePopup(inputSource)
                onEscapeRequested: systemWidget.disclosure.requestClose(
                    DisclosureLifecycle.Escape,
                    DisclosureLifecycle.Keyboard
                )

                SystemStatusWidget {
                    id: systemWidget
                    popupOrigin: systemIsland
                    onAudioRequested: inputSource => volumeWidget.openPopup(inputSource)
                }
            }

            InteractiveIsland {
                id: clockIsland

                horizontalPadding: 14
                disclosure: clockWidget.disclosure
                accessibleName: "Clock and calendar"
                tooltipText: "Open calendar"

                onPrimaryTriggered: inputSource => clockWidget.toggleCalendar(inputSource)
                onEscapeRequested: clockWidget.closeCalendar(
                    DisclosureLifecycle.Escape,
                    DisclosureLifecycle.Keyboard
                )

                ClockWidget {
                    id: clockWidget
                    popupOrigin: clockIsland
                }
            }
        }
    }

    Keys.onEscapePressed: event => {
        keyboardNavigationExitRequested();
        event.accepted = true;
    }
}
