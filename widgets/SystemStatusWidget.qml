pragma ComponentBehavior: Bound

import qs.components
import qs.config
import qs.widgets.system

import QtQuick
import Quickshell

Item {
    id: root

    required property Item popupOrigin
    signal audioRequested(int inputSource)

    readonly property alias disclosure: popup.lifecycle
    readonly property bool hasAttention: dispatchStatus.privacyIndicators.length > 0 || dispatchStatus.networkAlert.length > 0
    readonly property bool needsSpace: hasAttention || dispatchStatus.trayItems.length > 0
        || dispatchStatus.vpnConnected || !!dispatchStatus.powerDevice
    readonly property string statusDescription: {
        const conditions = dispatchStatus.privacyIndicators.map(indicator => indicator.label);
        if (dispatchStatus.networkAlert)
            conditions.push(dispatchStatus.networkAlert);
        else if (dispatchStatus.connectionType)
            conditions.push(dispatchStatus.connectionType + " connected");
        else
            conditions.push(dispatchStatus.networkTitle);
        if (dispatchStatus.vpnConnected)
            conditions.push(dispatchStatus.vpnName + " connected");
        if (dispatchStatus.powerDevice) {
            conditions.push(dispatchStatus.powerLabel + " " + dispatchStatus.batteryPercent + "% · "
                + dispatchStatus.powerDescription);
            if (dispatchStatus.batteryAlert)
                conditions.push(dispatchStatus.batteryAlert);
        }
        if (dispatchStatus.caffeineActive)
            conditions.push("Caffeine active");
        if (dispatchStatus.trayAlert)
            conditions.push(dispatchStatus.trayAlert);
        return conditions.join(", ");
    }
    readonly property string tooltipText: dispatchStatus.connectedDevice
        ? statusDescription + " · Up: " + traffic.rateText(traffic.latest.upload)
            + " · Down: " + traffic.rateText(traffic.latest.download)
        : statusDescription

    implicitWidth: statusContent.implicitWidth
    implicitHeight: 24

    DispatchStatus {
        id: dispatchStatus
        scanNetworks: popup.interactionEnabled && popup.currentSection === DispatchPopup.Network
    }

    Row {
        id: statusContent

        anchors.centerIn: parent
        spacing: 5

        ShellIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: dispatchStatus.networkIndicatorIcon || "system.network"
            iconSize: 18
            color: dispatchStatus.networkAlert ? Theme.accentAmber : Theme.textPrimary
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            ShellIcon {
                readonly property real activityLevel: traffic.level(traffic.latest.upload)

                name: "system.upload"
                iconSize: 12
                color: traffic.latest.upload > 0
                    ? Qt.tint(Theme.textMuted, Qt.alpha(Theme.accentBlue, 0.55 + 0.45 * activityLevel))
                    : Theme.textMuted
                opacity: 0.65 + 0.35 * activityLevel
                Behavior on opacity { NumberAnimation { duration: MotionPreferences.duration(Theme.motionStateDuration) } }
            }

            ShellIcon {
                readonly property real activityLevel: traffic.level(traffic.latest.download)

                name: "system.download"
                iconSize: 12
                color: traffic.latest.download > 0
                    ? Qt.tint(Theme.textMuted, Qt.alpha(Theme.accentCyan, 0.55 + 0.45 * activityLevel))
                    : Theme.textMuted
                opacity: 0.65 + 0.35 * activityLevel
                Behavior on opacity { NumberAnimation { duration: MotionPreferences.duration(Theme.motionStateDuration) } }
            }
        }

        ShellIcon {
            visible: dispatchStatus.vpnConnected && !dispatchStatus.mozillaVpnConnected
            anchors.verticalCenter: parent.verticalCenter
            name: "system.vpn"
            iconSize: 14
            color: Theme.textPrimary
        }

        Row {
            visible: !!dispatchStatus.powerDevice
            anchors.verticalCenter: parent.verticalCenter
            leftPadding: 3
            spacing: 3

            ShellIcon {
                anchors.verticalCenter: parent.verticalCenter
                name: {
                    if (dispatchStatus.batteryCharging)
                        return "system.batteryCharging";

                    const percent = dispatchStatus.batteryPercent;
                    if (percent <= 5)
                        return "system.batteryEmpty";
                    if (percent <= 25)
                        return "system.batteryLow";
                    if (percent <= 50)
                        return "system.batteryMedium";
                    if (percent < 95)
                        return "system.batteryHigh";
                    return "system.batteryFull";
                }
                iconSize: 16
                color: chargeText.color
            }

            Text {
                id: chargeText

                anchors.verticalCenter: parent.verticalCenter
                text: dispatchStatus.batteryPercent + "%"
                font.family: Theme.fontFamily
                font.pixelSize: 12
                color: dispatchStatus.batteryCritical ? Theme.accentRed
                    : dispatchStatus.batteryAlert ? Theme.accentAmber : Theme.textPrimary
            }
        }

        Rectangle {
            visible: dispatchStatus.privacyIndicators.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: privacyIcons.implicitWidth + 10
            height: 24
            radius: Theme.islandRadius
            color: Qt.rgba(Theme.accentPrivacy.r, Theme.accentPrivacy.g, Theme.accentPrivacy.b, 0.09)
            border.color: Qt.rgba(Theme.accentPrivacy.r, Theme.accentPrivacy.g, Theme.accentPrivacy.b, 0.20)

            Row {
                id: privacyIcons
                anchors.centerIn: parent
                spacing: 5

                Repeater {
                    model: dispatchStatus.privacyIndicators

                    ShellIcon {
                        required property var modelData
                        name: modelData.icon
                        iconSize: 14
                        color: Theme.accentPrivacy
                    }
                }
            }
        }

        Rectangle {
            visible: dispatchStatus.mozillaVpnConnected || dispatchStatus.caffeineActive
                || dispatchStatus.trayAttentionCount > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 18
            color: Theme.borderDefault
        }

        Item {
            visible: dispatchStatus.mozillaVpnConnected
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16

            Image {
                id: vpnAppIcon
                anchors.fill: parent
                // The NixOS system profile exposes Mozilla's original icon even
                // when Qt cannot resolve its name through the active icon theme.
                source: dispatchStatus.mozillaVpnConnected
                    ? (Quickshell.iconPath("org.mozilla.vpn", true)
                        || "file:///run/current-system/sw/share/icons/hicolor/scalable/apps/org.mozilla.vpn.svg")
                    : ""
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
            }

            ShellIcon {
                visible: vpnAppIcon.status !== Image.Ready
                anchors.centerIn: parent
                name: "system.vpn"
                iconSize: 14
                color: Theme.textPrimary
            }
        }

        Item {
            visible: dispatchStatus.caffeineActive
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16

            Image {
                id: caffeineAppIcon
                anchors.fill: parent
                source: dispatchStatus.caffeineActive ? dispatchStatus.caffeineItem?.icon ?? "" : ""
                sourceSize: Qt.size(32, 32)
                fillMode: Image.PreserveAspectFit
            }

            ShellIcon {
                visible: caffeineAppIcon.status !== Image.Ready
                anchors.centerIn: parent
                name: "system.caffeine"
                iconSize: 14
                color: Theme.textPrimary
            }
        }

        Rectangle {
            visible: dispatchStatus.trayAttentionCount > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 6
            height: width
            radius: width / 2
            color: Theme.accentAmber
        }
    }

    NetworkActivity {
        id: traffic
        interfaceName: dispatchStatus.connectedDevice?.name ?? ""
    }

    DispatchPopup {
        id: popup
        origin: root.popupOrigin
        originAvailable: root.popupOrigin.visible
        status: dispatchStatus
        activity: traffic
        onAudioRequested: inputSource => root.audioRequested(inputSource)
    }

    function togglePopup(inputSource: int) {
        popup.toggle(inputSource);
    }
}
