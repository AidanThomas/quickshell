pragma ComponentBehavior: Bound

import qs.components
import qs.config
import qs.widgets.system
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: root
    required property ShellScreen output
    required property bool primary

    screen: output
    color: "transparent"
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:power-menu"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: primary && PowerSession.opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property string wallpaperPath: PowerSession.wallpapersByOutput[output.name] ?? ""
    property bool wallpaperTimedOut: false
    readonly property bool backgroundReady: wallpaperTimedOut || (PowerSession.wallpaperQueryReady
        && (wallpaperPath.length === 0 || wallpaper.status === Image.Ready || wallpaper.status === Image.Error))

    visible: (PowerSession.opened && backgroundReady) || backdrop.opacity > 0

    Connections {
        target: PowerSession
        function onOpenedChanged() {
            if (PowerSession.opened)
                root.wallpaperTimedOut = false;
        }
    }

    onPrimaryChanged: {
        if (primary && visible && PowerSession.opened)
            Qt.callLater(view.focusEntry);
    }

    Timer {
        interval: 250
        running: PowerSession.opened && !root.backgroundReady
        onTriggered: root.wallpaperTimedOut = true
    }

    onVisibleChanged: {
        if (visible && primary) {
            Qt.callLater(view.focusEntry);
        }
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }

    Item {
        id: backdrop
        anchors.fill: parent
        opacity: PowerSession.opened && root.backgroundReady ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: MotionPreferences.duration(Theme.motionDisclosureDuration)
                easing.type: Theme.motionDisclosureEasing
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#080C15"
        }

        Image {
            id: wallpaper
            anchors.fill: parent
            source: (PowerSession.opened || root.visible) && root.wallpaperPath.length > 0
                ? Qt.resolvedUrl(root.wallpaperPath) : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Math.max(1, root.output.width / 2), Math.max(1, root.output.height / 2))
            asynchronous: true
            visible: status === Image.Ready
            clip: true
            layer.enabled: visible
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1
                blurMax: 64
                blurMultiplier: 1
                autoPaddingEnabled: false
            }
        }

        NixLogo {
            anchors.centerIn: parent
            iconSize: root.primary
                ? Math.min(850 * center.scale, parent.width * 0.78, parent.height * 0.9) : 24
            width: iconSize
            height: iconSize
            monochrome: false
            opacity: 0.16
            visible: root.primary
        }

        // Secondary outputs are covered as well; only the primary owns focus.
        FocusScope {
            id: view
            anchors.fill: parent
            visible: root.primary
            enabled: PowerSession.opened
            focus: true

            Keys.onEscapePressed: PowerSession.cancel()

            Connections {
                target: PowerSession
                function onPendingActionChanged() {
                    if (!root.primary || !PowerSession.opened)
                        return;
                    if (PowerSession.pendingAction)
                        view.lastAction = PowerSession.pendingAction;
                    Qt.callLater(() => {
                        if (PowerSession.pendingAction)
                            cancelButton.forceActiveFocus(Qt.TabFocusReason);
                        else if (view.lastAction)
                            diagnostics.focusAction(view.lastAction);
                    });
                }
            }

            property string lastAction: ""

            function focusEntry(): void {
                if (!root.primary || !root.visible || !PowerSession.opened)
                    return;
                if (PowerSession.pendingAction)
                    cancelButton.forceActiveFocus(Qt.TabFocusReason);
                else
                    menuFocus.forceActiveFocus(Qt.OtherFocusReason);
            }

            Item {
                id: menuFocus
                focus: true
            }
            readonly property real preferredScale: Math.max(1, Math.min(width / 1920, height / 1080))
            readonly property real availableMenuWidth: Math.max(1, width - 48)
            readonly property real availableMenuHeight: Math.max(1, height - 96)

            function fitScale(contentWidth: real, contentHeight: real): real {
                return Math.min(preferredScale, availableMenuWidth / Math.max(1, contentWidth),
                    availableMenuHeight / Math.max(1, contentHeight));
            }

            MouseArea {
                id: backgroundTarget
                anchors.fill: parent

                onClicked: mouse => {
                    const content = PowerSession.pendingAction ? confirmationSurface : center;
                    const point = content.mapFromItem(backgroundTarget, mouse.x, mouse.y);
                    if (!content.contains(point))
                        PowerSession.cancel();
                }
            }

            ColumnLayout {
                id: center
                width: 860
                anchors.centerIn: parent
                scale: view.fitScale(width, implicitHeight)
                spacing: view.height < 650 ? 12 : 28
                visible: !PowerSession.pendingAction

                ClockReadout {
                    Layout.alignment: Qt.AlignHCenter
                    date: clock.date
                    timePixelSize: view.height < 650 ? 52 : 76
                }

                PowerDashboard {
                    id: diagnostics
                    Layout.fillWidth: true
                    compact: view.height < 650 || view.availableMenuWidth < 760
                    pixelScale: center.scale * root.output.devicePixelRatio
                }

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: diagnostics.compact ? 9 : 16

                    NixLogo {
                        iconSize: diagnostics.compact ? 18 : 23
                        Layout.preferredWidth: iconSize
                        Layout.preferredHeight: iconSize
                    }

                    Text {
                        text: PowerSession.osRelease || "OS release unavailable"
                        textFormat: Text.PlainText
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: diagnostics.compact ? 10 : 12
                        font.weight: Font.Medium
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 19
                        color: Theme.borderDefault
                    }

                    RowLayout {
                        spacing: 6

                        Text {
                            text: "Generation"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: diagnostics.compact ? 10 : 11
                        }

                        Text {
                            text: PowerSession.systemGeneration || "—"
                            textFormat: Text.PlainText
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: diagnostics.compact ? 10 : 11
                        }
                    }

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 19
                        color: Theme.borderDefault
                    }

                    RowLayout {
                        spacing: 6

                        Text {
                            text: "Linux"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: diagnostics.compact ? 10 : 11
                        }

                        Text {
                            text: PowerSession.kernelVersion || "—"
                            textFormat: Text.PlainText
                            color: Theme.textPrimary
                            font.family: Theme.fontFamily
                            font.pixelSize: diagnostics.compact ? 10 : 11
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: PowerSession.error.length > 0 || PowerSession.busy
                    text: PowerSession.error || "Waiting for system action…"
                    color: PowerSession.error ? Theme.accentAmber : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            Rectangle {
                id: confirmationSurface
                anchors.centerIn: parent
                width: 480
                implicitHeight: confirmation.implicitHeight + 56
                height: implicitHeight
                scale: view.fitScale(width, height)
                visible: !!PowerSession.pendingAction
                radius: Theme.popupRadius
                color: Theme.popupSurface
                border.color: Theme.borderDefault

                ColumnLayout {
                    id: confirmation
                    anchors.fill: parent
                    anchors.margins: 28
                    spacing: 18

                    RowLayout {
                        ShellIcon {
                            name: PowerSession.pending?.icon ?? "session.power"
                            iconSize: 28
                            color: PowerSession.pendingAction === "PowerOff" ? Theme.accentRed : Theme.accentAmber
                        }
                        Text {
                            text: (PowerSession.pending?.title ?? "") + "?"
                            font.family: Theme.fontFamily
                            font.pixelSize: 24
                            color: Theme.textPrimary
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: PowerSession.pending?.confirmation ?? ""
                        wrapMode: Text.WordWrap
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                        textFormat: Text.PlainText
                    }
                    Text {
                        Layout.fillWidth: true
                        visible: !!PowerSession.pending && PowerSession.availabilityText(PowerSession.pendingAction).length > 0
                        text: PowerSession.availabilityText(PowerSession.pendingAction)
                        color: Theme.accentAmber
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignRight
                        DispatchButton {
                            id: cancelButton
                            text: "Cancel"
                            implicitHeight: 36
                            onClicked: PowerSession.cancel()
                            Keys.onReturnPressed: event => {
                                if (!event.isAutoRepeat)
                                    PowerSession.cancel();
                            }
                            Keys.onEnterPressed: event => {
                                if (!event.isAutoRepeat)
                                    PowerSession.cancel();
                            }
                        }
                        DispatchButton {
                            text: PowerSession.pending?.title ?? ""
                            implicitHeight: 36
                            enabled: PowerSession.available(PowerSession.pendingAction) && !PowerSession.busy
                            iconName: PowerSession.pending?.icon ?? "session.power"
                            background: Rectangle {
                                radius: 7
                                color: parent.down ? Theme.islandSurfaceActive : Theme.islandSurface
                                border.width: parent.visualFocus ? 2 : 1
                                border.color: parent.visualFocus ? Theme.textPrimary
                                    : PowerSession.pendingAction === "PowerOff" ? Theme.accentRed : Theme.accentAmber
                            }
                            onClicked: PowerSession.confirm()
                            Keys.onReturnPressed: event => {
                                if (!event.isAutoRepeat)
                                    PowerSession.confirm();
                            }
                            Keys.onEnterPressed: event => {
                                if (!event.isAutoRepeat)
                                    PowerSession.confirm();
                            }
                        }
                    }
                }
            }

            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 20
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Tab to navigate · Enter to select · Esc to return"
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
