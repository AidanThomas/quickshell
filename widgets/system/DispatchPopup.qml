pragma ComponentBehavior: Bound

import qs.components
import qs.config
import qs.widgets.system
import qs.widgets.power

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell.Networking

DisclosurePopup {
    id: popup
    scopeId: DisclosureCoordinator.rightScope

    required property DispatchStatus status
    required property NetworkActivity activity
    signal audioRequested(int inputSource)

    enum Section { Network, Privacy, Devices }

    // The instance property is available even when hot reload retains the
    // original registered QML enum.
    readonly property int applicationsSection: 3

    property int selectedSection: -1
    property Network pendingConnection: null
    property bool pendingUsedPassword: false
    property WifiNetwork passwordNetwork: null
    property string connectionMessage: ""

    readonly property int currentSection: selectedSection >= 0 ? selectedSection : preferredSection
    readonly property int preferredSection: {
        if (status.privacyIndicators.length)
            return DispatchPopup.Privacy;
        if (!status.networkAlert && status.batteryAlert)
            return DispatchPopup.Devices;
        if (!status.networkAlert && status.trayAttentionCount > 0)
            return popup.applicationsSection;
        return DispatchPopup.Network;
    }
    readonly property var sections: [
        { label: "Network", icon: "system.network", section: DispatchPopup.Network },
        { label: "Privacy", icon: "system.privacy", section: DispatchPopup.Privacy },
        { label: "Devices", icon: "system.bluetooth", section: DispatchPopup.Devices },
        { label: "Applications", icon: "system.applications", section: popup.applicationsSection }
    ]
    readonly property var secondaryAlerts: {
        const alerts = [];
        if (currentSection !== DispatchPopup.Privacy) {
            for (const indicator of status.privacyIndicators)
                alerts.push({ section: DispatchPopup.Privacy, label: indicator.label, icon: indicator.icon, color: Theme.accentPrivacy });
        }
        if (currentSection !== DispatchPopup.Network && status.networkAlert)
            alerts.push({ section: DispatchPopup.Network, label: status.networkAlert, icon: status.networkIndicatorIcon, color: Theme.accentAmber });
        if (currentSection !== DispatchPopup.Devices && status.batteryAlert)
            alerts.push({ section: DispatchPopup.Devices, label: status.batteryAlert, icon: "session.power",
                color: status.batteryCritical ? Theme.accentRed : Theme.accentAmber });
        if (currentSection !== popup.applicationsSection && status.trayAlert)
            alerts.push({ section: popup.applicationsSection, label: status.trayAlert, icon: "system.attention", color: Theme.accentAmber });
        return alerts;
    }

    implicitWidth: 520
    implicitHeight: 448
    initialFocusTarget: sectionButtons.itemAt(currentSection) ?? dispatchContent
    originEdge: DisclosureGeometry.Bottom
    surfaceGap: Theme.screenEdgeGap

    function tint(color: color, opacity: real): color {
        return Qt.rgba(color.r, color.g, color.b, opacity);
    }

    function linkIcon(device): string {
        if (device?.type === DeviceType.Wired)
            return "system.ethernet";
        if (device?.type === DeviceType.Wifi)
            return "system.wifi";
        return "system.network";
    }

    function linkDetails(device, network): string {
        if (device?.type === DeviceType.Wired)
            return device.linkSpeed > 0 ? "Ethernet · " + device.linkSpeed + " Mb/s" : "Ethernet";
        if (device?.type === DeviceType.Wifi) {
            const signal = network?.signalStrength ?? 0;
            return signal > 0 ? "Wi-Fi · " + Math.round(signal * 100) + "% signal" : "Wi-Fi";
        }
        return device?.name ?? "";
    }

    function selectSection(section: int, keyboard: bool) {
        if (selectedSection !== section) {
            passwordNetwork = null;
            selectedSection = section;
            ledger.contentY = 0;
        }
        if (keyboard)
            sectionButtons.itemAt(section)?.forceActiveFocus(Qt.TabFocusReason);
    }

    function connectNetwork(network: Network, password: string) {
        if (!network || network.connected || network.stateChanging || pendingConnection)
            return;

        passwordNetwork = null;
        connectionMessage = "";
        pendingUsedPassword = password.length > 0;
        pendingConnection = network;
        reconnectTimeout.restart();
        if (password.length)
            network.connectWithPsk(password);
        else
            network.connect();
    }

    function supportsWifiPassword(network: Network): bool {
        const security = network?.security;
        return security === WifiSecurityType.WpaPsk || security === WifiSecurityType.Wpa2Psk
            || security === WifiSecurityType.Sae;
    }

    function submitWifiPassword() {
        if (wifiPassword.text.length)
            connectNetwork(passwordNetwork, wifiPassword.text);
    }

    onPasswordNetworkChanged: wifiPassword.clear()
    onInteractionEnabledChanged: {
        if (!interactionEnabled)
            passwordNetwork = null;
    }

    Connections {
        target: popup.status

        function onCanScanWifiChanged() {
            if (!popup.status.canScanWifi)
                popup.passwordNetwork = null;
        }
    }

    Connections {
        target: popup.lifecycle

        function onRequestedOpenChanged() {
            if (popup.lifecycle.requestedOpen && popup.lifecycle.lifecycleState === DisclosureLifecycle.Closed) {
                popup.selectSection(popup.preferredSection, false);
                ledger.contentY = 0;
                if (!popup.pendingConnection)
                    popup.connectionMessage = "";
            }
        }
    }

    Connections {
        target: popup.pendingConnection

        function onConnectedChanged() {
            if (popup.pendingConnection?.connected) {
                popup.connectionMessage = "Connected.";
                popup.pendingConnection = null;
                reconnectTimeout.stop();
            }
        }

        function onConnectionFailed(reason) {
            const network = popup.pendingConnection;
            popup.pendingConnection = null;
            reconnectTimeout.stop();
            if (reason === ConnectionFailReason.NoSecrets && popup.supportsWifiPassword(network)
                    && popup.interactionEnabled && popup.currentSection === DispatchPopup.Network) {
                popup.connectionMessage = popup.pendingUsedPassword ? "Password rejected. Try again." : "";
                popup.passwordNetwork = network;
                wifiPassword.forceActiveFocus(Qt.OtherFocusReason);
            } else if (reason === ConnectionFailReason.NoSecrets && !popup.supportsWifiPassword(network)) {
                popup.connectionMessage = "This network requires credentials configured in NetworkManager.";
            } else {
                popup.connectionMessage = "Could not connect to the selected network.";
            }
        }
    }

    Timer {
        id: reconnectTimeout
        interval: 30000
        onTriggered: {
            popup.connectionMessage = popup.pendingConnection
                ? "Connection is taking longer than expected." : "The selected network is no longer available.";
            popup.pendingConnection = null;
        }
    }

    Component {
        id: connectionDelegate

        LedgerRow {
            required property Network modelData
            readonly property bool newWifi: modelData ? !modelData.known : false
            iconName: popup.linkIcon(modelData?.device)
            title: modelData?.name ?? ""
            detail: modelData ? popup.linkDetails(modelData.device, modelData)
                + (newWifi ? " · " + WifiSecurityType.toString(modelData.security) : "") : ""
            value: modelData?.stateChanging ? "Connecting…" : ""
            actionText: modelData && !modelData.stateChanging ? (newWifi ? "Join" : "Connect") : ""
            actionEnabled: !popup.pendingConnection && !popup.passwordNetwork
            onActivated: popup.connectNetwork(modelData, "")
        }
    }

    Component {
        id: alertDelegate

        LedgerRow {
            id: attentionRow
            required property var modelData
            iconName: modelData.icon
            title: modelData.label
            tone: modelData.color
            actionText: "View"
            showRule: false
            onActivated: keyboard => popup.selectSection(modelData.section, keyboard)

            Rectangle {
                anchors.fill: parent
                z: -1
                radius: 6
                color: popup.tint(attentionRow.tone, 0.07)
            }
        }
    }

    DisclosureSurface {
        id: surface
        anchors.fill: parent
        geometry: popup.geometry
        revealProgress: popup.revealProgress
        originEdge: popup.originEdge
        connected: false
        materialVisible: false
        padding: 12

        TechnicalSurface {
            anchors.fill: parent
            anchors.margins: -surface.padding
            fillColor: Theme.islandSurface
            outlineWidth: Theme.islandBorderWidth
            outlineColor: Theme.borderDefault
            radius: Theme.popupRadius
        }

        GridLayout {
            id: dispatchContent

            anchors.fill: parent
            columns: 2
            columnSpacing: 12
            rowSpacing: 8

            Item {
                Layout.row: 0
                Layout.column: 0
                Layout.rowSpan: 2
                Layout.preferredWidth: 48 + surface.padding
                Layout.leftMargin: -surface.padding
                Layout.fillHeight: true

                Rectangle {
                    anchors {
                        top: parent.top
                        bottom: parent.bottom
                        right: parent.right
                    }
                    width: 1
                    color: Theme.borderSubtle
                }

                Column {
                    id: railButtons

                    readonly property int buttonSize: 40

                    anchors {
                        top: parent.top
                        horizontalCenter: parent.horizontalCenter
                    }
                    spacing: 5

                    Repeater {
                        id: sectionButtons
                        model: popup.sections

                        DispatchButton {
                            id: sectionButton

                            required property var modelData
                            width: railButtons.buttonSize
                            height: railButtons.buttonSize
                            framed: false
                            emphasized: popup.currentSection === modelData.section
                            accessibleLabel: modelData.label
                            Accessible.role: Accessible.PageTab
                            Accessible.selected: emphasized

                            Controls.ToolTip.visible: hovered
                            Controls.ToolTip.text: modelData.label
                            Controls.ToolTip.delay: 650

                            contentItem: ShellIcon {
                                name: sectionButton.modelData.icon
                                iconSize: 20
                                color: sectionButton.emphasized ? Theme.accentCyan
                                    : (sectionButton.hovered ? Theme.textPrimary : Theme.textMuted)
                            }

                            onClicked: popup.selectSection(modelData.section, visualFocus)
                            Keys.onUpPressed: popup.selectSection(
                                (modelData.section + popup.sections.length - 1) % popup.sections.length, true
                            )
                            Keys.onDownPressed: popup.selectSection(
                                (modelData.section + 1) % popup.sections.length, true
                            )
                            Keys.onReturnPressed: popup.selectSection(modelData.section, true)
                            Keys.onEnterPressed: popup.selectSection(modelData.section, true)
                        }
                    }
                }

                DispatchButton {
                    anchors.bottom: parent.bottom
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: railButtons.buttonSize
                    height: railButtons.buttonSize
                    framed: false
                    accessibleLabel: "Power and session controls"
                    Controls.ToolTip.visible: hovered
                    Controls.ToolTip.text: accessibleLabel
                    Controls.ToolTip.delay: 650
                    contentItem: ShellIcon {
                        name: "session.power"
                        iconSize: 20
                        color: Theme.textMuted
                    }
                    onClicked: PowerSession.open(visualFocus ? popup.origin : null)
                    Keys.onReturnPressed: PowerSession.open(popup.origin)
                    Keys.onEnterPressed: PowerSession.open(popup.origin)
                }

                Rectangle {
                    // The selected index is available before the Repeater creates
                    // its delegates, including on the first popup open.
                    visible: popup.currentSection >= 0 && popup.currentSection < popup.sections.length
                    x: 4
                    y: popup.currentSection * (railButtons.buttonSize + railButtons.spacing) + 6
                    width: 2
                    height: railButtons.buttonSize - 12
                    radius: 1

                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop { position: 0; color: Theme.accentBlue }
                        GradientStop { position: 1; color: Theme.accentCyan }
                    }

                    Behavior on y {
                        enabled: popup.effectiveOpen
                        NumberAnimation {
                            duration: MotionPreferences.duration(Theme.motionStateDuration)
                            easing.type: Theme.motionStateEasing
                        }
                    }
                }
            }

            Item {
                Layout.row: 0
                Layout.column: 1
                Layout.fillWidth: true
                implicitHeight: 40

                RowLayout {
                    anchors.fill: parent
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: popup.sections[popup.currentSection]?.label ?? ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.textPrimary
                        font.family: Theme.fontFamily
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        Accessible.role: Accessible.Heading
                    }

                    DispatchButton {
                        implicitWidth: 36
                        implicitHeight: 26
                        framed: false
                        text: "Esc"
                        accessibleLabel: "Close system controls"
                        onClicked: popup.requestClose(
                            DisclosureLifecycle.Programmatic,
                            visualFocus ? DisclosureLifecycle.Keyboard : DisclosureLifecycle.Pointer,
                            visualFocus
                        )
                    }
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        right: parent.right
                        bottom: parent.bottom
                    }
                    height: 1
                    color: Theme.borderSubtle
                }
            }

            Flickable {
                id: ledger
                visible: popup.currentSection !== popup.applicationsSection
                Layout.row: 1
                Layout.column: 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: ledgerContent.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                clip: true

                Controls.ScrollBar.vertical: Controls.ScrollBar {}

                Connections {
                    target: ledger.Window.window

                    function onActiveFocusItemChanged(): void {
                        const item = ledger.Window.window?.activeFocusItem;
                        let ancestor = item?.parent;
                        while (ancestor && ancestor !== ledger.contentItem)
                            ancestor = ancestor.parent;
                        if (!ancestor)
                            return;

                        const top = item.mapToItem(ledger.contentItem, 0, 0).y;
                        if (top < ledger.contentY)
                            ledger.contentY = Math.max(0, top);
                        else if (top + item.height > ledger.contentY + ledger.height)
                            ledger.contentY = Math.max(0, Math.min(top + item.height - ledger.height, ledger.contentHeight - ledger.height));
                    }
                }

                ColumnLayout {
                    id: ledgerContent
                    width: ledger.width - 8
                    spacing: 14

                    Repeater {
                        model: popup.currentSection === popup.applicationsSection ? [] : popup.secondaryAlerts
                        delegate: alertDelegate
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Network
                        title: "Active interfaces"

                        LedgerRow {
                            visible: !popup.status.connectedInterfaces.length || !!popup.status.networkAlert
                                || popup.status.canCheckConnectivity
                            iconName: popup.status.networkAlert ? popup.status.networkIndicatorIcon : "system.network"
                            title: popup.status.connectedInterfaces.length && !popup.status.networkAlert
                                ? "Internet reachability" : popup.status.networkTitle
                            detail: popup.status.connectedInterfaces.length && !popup.status.networkAlert
                                ? "Check this connection for internet access." : popup.status.networkDescription
                            tone: popup.status.networkAlert ? Theme.accentAmber : Theme.textMuted
                            actionText: popup.status.canCheckConnectivity ? "Check connection" : ""
                            onActivated: popup.status.checkConnectivity()
                        }

                        Repeater {
                            model: popup.currentSection === DispatchPopup.Network ? popup.status.connectedInterfaces : []

                            LedgerRow {
                                required property NetworkDevice modelData
                                readonly property var connection: modelData.networks.values.find(network => network.connected) ?? null
                                iconName: popup.linkIcon(modelData)
                                title: connection?.name || modelData.name
                                detail: popup.linkDetails(modelData, connection)
                                value: modelData === popup.status.connectedDevice ? "Preferred" : "Connected"
                                tone: Theme.accentCyan
                            }
                        }

                        LedgerRow {
                            visible: popup.status.vpnConnected
                            iconName: "system.vpn"
                            title: popup.status.vpnName
                            value: "Connected"
                            tone: Theme.accentCyan
                        }

                        LedgerRow {
                            visible: popup.status.canEnableWifi
                            iconName: "system.wifiOffline"
                            title: "Wi-Fi is off"
                            actionText: "Enable Wi-Fi"
                            onActivated: popup.status.enableWifi()
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: popup.currentSection === DispatchPopup.Network
                            && (!!popup.passwordNetwork || !!popup.pendingConnection || !!popup.connectionMessage)

                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: !!popup.passwordNetwork
                            spacing: 6

                            LedgerRow {
                                iconName: "system.wifi"
                                title: popup.passwordNetwork?.name ?? ""
                                detail: popup.connectionMessage || "Enter the Wi-Fi password."
                                actionText: "Cancel"
                                onActivated: {
                                    popup.passwordNetwork = null;
                                    popup.connectionMessage = "";
                                    sectionButtons.itemAt(DispatchPopup.Network)?.forceActiveFocus(Qt.OtherFocusReason);
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.leftMargin: 8
                                Layout.rightMargin: 8

                                Controls.TextField {
                                    id: wifiPassword

                                    Layout.fillWidth: true
                                    placeholderText: "Wi-Fi password"
                                    Accessible.name: placeholderText
                                    echoMode: TextInput.Password
                                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                    font.family: Theme.fontFamily
                                    color: Theme.textPrimary
                                    placeholderTextColor: Theme.textMuted
                                    background: Rectangle {
                                        radius: 6
                                        color: Theme.popupSurfaceRaised
                                        border.color: wifiPassword.activeFocus ? Theme.accentCyan : Theme.borderDefault
                                    }
                                    onAccepted: popup.submitWifiPassword()
                                }

                                DispatchButton {
                                    text: "Join"
                                    enabled: wifiPassword.text.length > 0 && !popup.pendingConnection
                                    onClicked: popup.submitWifiPassword()
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            visible: !popup.passwordNetwork && text.length > 0
                            text: popup.pendingConnection ? "Connecting to " + popup.pendingConnection.name + "…" : popup.connectionMessage
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Network && popup.status.networkAvailable
                        title: "Other saved connections"

                        LedgerRow {
                            visible: popup.status.savedConnections.length === 0
                            iconName: "system.network"
                            title: "No other saved connections available"
                            detail: "Reachable saved connections appear here."
                        }

                        Repeater {
                            model: popup.currentSection === DispatchPopup.Network ? popup.status.savedConnections : []
                            delegate: connectionDelegate
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Network && popup.status.canScanWifi
                        title: "Nearby Wi-Fi networks"

                        LedgerRow {
                            visible: popup.status.nearbyWifiNetworks.length === 0
                            iconName: "system.wifi"
                            title: "Looking for nearby Wi-Fi networks…"
                        }

                        Repeater {
                            model: popup.currentSection === DispatchPopup.Network ? popup.status.nearbyWifiNetworks : []
                            delegate: connectionDelegate
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Network && popup.activity.monitoring
                        title: "Network activity"

                        NetworkHistory {
                            activity: popup.activity
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Privacy
                        title: "Active capture"

                        LedgerRow {
                            visible: !popup.status.privacyIndicators.length
                            iconName: "system.privacy"
                            title: popup.status.captureAvailable ? "No active capture detected" : "Capture detection unavailable"
                            detail: popup.status.captureAvailable ? "No active PipeWire capture streams observed" : "PipeWire activity unavailable"
                        }

                        LedgerRow {
                            visible: popup.status.microphoneActive
                            iconName: "audio.microphone"
                            title: "Microphone"
                            detail: popup.status.captureClients.join(" · ")
                            value: "Active"
                            tone: Theme.accentPrivacy
                            actionText: "Audio controls"
                            onActivated: keyboard => popup.audioRequested(keyboard ? DisclosureLifecycle.Keyboard : DisclosureLifecycle.Pointer)
                        }

                        LedgerRow {
                            visible: popup.status.cameraActive
                            iconName: "system.camera"
                            title: "Camera"
                            detail: popup.status.cameraClients.join(" · ")
                            value: "Active"
                            tone: Theme.accentPrivacy
                        }

                        LedgerRow {
                            visible: popup.status.screenActive
                            iconName: "system.screenshare"
                            title: "Screen sharing"
                            detail: popup.status.screenClients.join(" · ")
                            value: "Active"
                            tone: Theme.accentPrivacy
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Privacy
                        title: "Detection coverage"

                        LedgerRow {
                            iconName: "audio.microphone"
                            title: "Microphone"
                            detail: !popup.status.captureAvailable ? "PipeWire activity unavailable"
                                : (popup.status.microphoneActive ? "Active PipeWire capture observed" : "No active microphone streams detected")
                            value: !popup.status.captureAvailable ? "Unavailable" : (popup.status.microphoneActive ? "Active" : "Idle")
                            tone: popup.status.microphoneActive ? Theme.accentPrivacy : Theme.textMuted
                            actionText: popup.status.captureAvailable && !popup.status.microphoneActive ? "Audio controls" : ""
                            onActivated: keyboard => popup.audioRequested(keyboard ? DisclosureLifecycle.Keyboard : DisclosureLifecycle.Pointer)
                        }

                        LedgerRow {
                            iconName: "system.camera"
                            title: "Camera"
                            detail: !popup.status.captureAvailable ? "PipeWire activity unavailable"
                                : (popup.status.cameraActive ? "Active PipeWire capture observed" : "No active PipeWire camera capture detected")
                            value: !popup.status.captureAvailable ? "Unavailable" : (popup.status.cameraActive ? "Active" : "Unknown")
                            tone: popup.status.cameraActive ? Theme.accentPrivacy : Theme.textMuted
                        }

                        LedgerRow {
                            iconName: "system.screenshare"
                            title: "Screen sharing"
                            detail: !popup.status.captureAvailable ? "PipeWire activity unavailable"
                                : (popup.status.screenActive ? "Active PipeWire capture observed" : "No active PipeWire screen capture detected")
                            value: !popup.status.captureAvailable ? "Unavailable" : (popup.status.screenActive ? "Active" : "Unknown")
                            tone: popup.status.screenActive ? Theme.accentPrivacy : Theme.textMuted
                        }

                        Text {
                            Layout.fillWidth: true
                            Layout.topMargin: 8
                            text: "Camera and screen activity outside observable PipeWire streams may be missed."
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                            wrapMode: Text.Wrap
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Devices
                        title: "Bluetooth"

                        LedgerRow {
                            visible: !popup.status.bluetoothDevices.length
                            iconName: "system.bluetooth"
                            title: popup.status.bluetoothAvailable
                                ? (popup.status.bluetoothEnabled ? "Bluetooth is on" : "Bluetooth is off") : "Bluetooth unavailable"
                            detail: popup.status.bluetoothEnabled ? "No connected devices"
                                : (popup.status.bluetoothAvailable ? "" : "No Bluetooth adapter available")
                            actionText: popup.status.bluetoothAvailable && !popup.status.bluetoothEnabled ? "Enable Bluetooth" : ""
                            onActivated: popup.status.enableBluetooth()
                        }

                        Repeater {
                            model: popup.currentSection === DispatchPopup.Devices ? popup.status.bluetoothDevices : []

                            LedgerRow {
                                required property var modelData
                                iconName: "system.bluetooth"
                                title: modelData.name || "Bluetooth device"
                                detail: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "% device battery" : ""
                                value: "Connected"
                                tone: Theme.accentCyan
                            }
                        }
                    }

                    LedgerGroup {
                        visible: popup.currentSection === DispatchPopup.Devices && !!popup.status.powerDevice
                        title: "Power"

                        LedgerRow {
                            iconName: "session.power"
                            title: popup.status.powerLabel
                            detail: popup.status.powerDescription
                            value: popup.status.batteryPercent + "%" + (popup.status.batteryAlert ? " · " + popup.status.batteryAlert : "")
                            tone: popup.status.batteryCritical ? Theme.accentRed : (popup.status.batteryAlert ? Theme.accentAmber : Theme.textMuted)
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.row: 1
                Layout.column: 1
                Layout.fillWidth: true
                Layout.fillHeight: true
                visible: popup.currentSection === popup.applicationsSection
                spacing: 8

                Repeater {
                    model: popup.currentSection === popup.applicationsSection ? popup.secondaryAlerts : []
                    delegate: alertDelegate
                }

                TrayInspector {
                    status: popup.status
                    active: popup.effectiveOpen && popup.currentSection === popup.applicationsSection
                }
            }
        }
    }
}
