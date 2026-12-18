pragma ComponentBehavior: Bound

import qs.components
import qs.config
import qs.widgets.system

import QtQuick

Item {
    id: root

    required property Item popupOrigin
    signal audioRequested(int inputSource)

    readonly property alias disclosure: popup.lifecycle
    readonly property bool hasAttention: dispatchStatus.privacyIndicators.length > 0 || dispatchStatus.networkAlert.length > 0
    readonly property string statusDescription: {
        const conditions = dispatchStatus.privacyIndicators.map(indicator => indicator.label);
        if (dispatchStatus.networkAlert)
            conditions.push(dispatchStatus.networkAlert);
        else if (dispatchStatus.connectionType)
            conditions.push(dispatchStatus.connectionType + " connected");
        else
            conditions.push(dispatchStatus.networkTitle);
        return conditions.join(", ");
    }
    readonly property string tooltipText: dispatchStatus.connectedDevice
        ? statusDescription + " · Up: upload · Down: download"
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
            color: dispatchStatus.networkAlert ? Theme.accentAmber
                : (popup.effectiveOpen ? Theme.accentCyan : Theme.textMuted)
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            ShellIcon {
                name: "system.upload"
                iconSize: 12
                color: traffic.latest.upload > 0 ? Theme.accentBlue : Theme.textMuted
                opacity: 0.65 + 0.35 * traffic.level(traffic.latest.upload)
                Behavior on opacity { NumberAnimation { duration: MotionPreferences.duration(Theme.motionStateDuration) } }
            }

            ShellIcon {
                name: "system.download"
                iconSize: 12
                color: traffic.latest.download > 0 ? Theme.accentCyan : Theme.textMuted
                opacity: 0.65 + 0.35 * traffic.level(traffic.latest.download)
                Behavior on opacity { NumberAnimation { duration: MotionPreferences.duration(Theme.motionStateDuration) } }
            }
        }

        Repeater {
            model: dispatchStatus.privacyIndicators

            ShellIcon {
                required property var modelData
                y: (statusContent.height - height) / 2
                name: modelData.icon
                iconSize: 14
                color: Theme.accentPrivacy
            }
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
