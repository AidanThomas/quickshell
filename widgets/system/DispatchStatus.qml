pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower

Item {
    id: root

    property bool scanNetworks: false
    readonly property var trayItems: SystemTray.items.values
    readonly property var caffeineItem: trayItems.find(item => item?.id === "caffeine") ?? null
    // Caffeine's StatusNotifier status describes tray visibility. Its full cup
    // icon specifically represents active sleep inhibition.
    readonly property bool caffeineActive: {
        const icon = String(caffeineItem?.icon ?? "").split(/[?#]/)[0];
        return /(?:^|\/)caffeine-cup-full(?:\.(?:svg|png))?$/.test(icon);
    }
    readonly property bool vpnConnected: vpnStatus.connected
    readonly property bool mozillaVpnConnected: vpnStatus.mozillaConnected
    readonly property string vpnName: vpnStatus.name
    readonly property int trayAttentionCount: trayItems.filter(item => item?.status === Status.NeedsAttention).length
    readonly property string trayAlert: trayAttentionCount === 1 ? "Application needs attention"
        : trayAttentionCount > 1 ? trayAttentionCount + " applications need attention" : ""
    readonly property var networkDevices: Networking.devices.values
    readonly property var wifiDevices: networkDevices.filter(device => device.type === DeviceType.Wifi)
    readonly property bool canScanWifi: Networking.wifiEnabled && Networking.wifiHardwareEnabled && wifiDevices.length > 0
    readonly property int connectivity: Networking.connectivity
    readonly property bool networkAvailable: Networking.backend !== NetworkBackendType.None
        && (networkDevices.length > 0 || connectivity !== NetworkConnectivity.Unknown)
    readonly property var connectedDevice: networkDevices.find(device => device.connected && device.type === DeviceType.Wired)
        ?? networkDevices.find(device => device.connected && device.type === DeviceType.Wifi)
        ?? networkDevices.find(device => device.connected)
        ?? null
    readonly property var connectedNetwork: connectedDevice?.networks.values.find(network => network.connected) ?? null
    readonly property var connectedInterfaces: {
        const devices = networkDevices.filter(device => device.connected && device !== connectedDevice);
        return connectedDevice ? [connectedDevice, ...devices] : devices;
    }
    readonly property string connectionType: {
        if (connectedDevice?.type === DeviceType.Wired)
            return "Ethernet";
        if (connectedDevice?.type === DeviceType.Wifi)
            return "Wi-Fi";
        return connectedDevice || connectivity === NetworkConnectivity.Full ? "Network" : "";
    }
    readonly property bool networkConnecting: networkDevices.some(device => device.state === ConnectionState.Connecting)
    readonly property bool networkOffline: networkAvailable && !connectedDevice && !networkConnecting
        && connectivity !== NetworkConnectivity.Full && connectivity !== NetworkConnectivity.Portal
        && connectivity !== NetworkConnectivity.Limited
    readonly property string networkAlert: {
        if (!networkAvailable)
            return "";
        if (connectivity === NetworkConnectivity.Portal)
            return "Network sign-in required";
        if (connectivity === NetworkConnectivity.Limited || (connectedDevice && connectivity === NetworkConnectivity.None))
            return "Limited connectivity";
        if (networkOffline)
            return "Network offline";
        return "";
    }
    readonly property string networkIndicatorIcon: {
        if (networkAlert) {
            if (networkOffline) {
                const wired = networkDevices.some(device => device.type === DeviceType.Wired);
                const wifi = wifiDevices.length > 0;
                if (wired !== wifi)
                    return wired ? "system.ethernetOffline" : "system.wifiOffline";
            }
            return "system.networkAlert";
        }
        if (connectedDevice?.type === DeviceType.Wired)
            return "system.ethernet";
        if (connectedDevice?.type === DeviceType.Wifi)
            return "system.wifi";
        return connectionType ? "system.network" : "";
    }
    readonly property string networkTitle: {
        if (!networkAvailable)
            return "Network unavailable";
        if (networkAlert)
            return networkAlert;
        if (!connectedDevice && networkConnecting)
            return "Connecting…";
        return connectedNetwork?.name || (connectionType || "Network") + " connected";
    }
    readonly property string networkDescription: {
        if (!networkAvailable)
            return "NetworkManager is unavailable or has no managed interfaces.";
        if (networkAlert) {
            if (connectivity === NetworkConnectivity.Portal)
                return "Open a browser to sign in to this network.";
            if (networkAlert === "Limited connectivity")
                return "The network is connected, but internet access is limited.";
            return "Choose an available connection or check the network cable.";
        }
        if (!connectedDevice && networkConnecting)
            return "Waiting for NetworkManager.";
        if (connectivity === NetworkConnectivity.Unknown)
            return "Connected · Internet reachability unknown";
        return connectionType && connectionType !== "Network" ? "Connected · " + connectionType : "Connected";
    }
    readonly property var availableConnections: {
        const connections = [];
        for (const device of networkDevices) {
            if (device.type === DeviceType.Wifi && !canScanWifi)
                continue;
            if (device.type === DeviceType.Wired && !device.hasLink)
                continue;

            for (const network of device.networks.values) {
                if (!network.connected && network.name && (network.known || device.type === DeviceType.Wifi))
                    connections.push(network);
            }
        }
        return connections;
    }
    readonly property var savedConnections: availableConnections.filter(network => network.known)
    readonly property var nearbyWifiNetworks: availableConnections.filter(network => !network.known)
    readonly property bool canEnableWifi: networkAvailable && Networking.wifiHardwareEnabled
        && !Networking.wifiEnabled && wifiDevices.length > 0
    readonly property bool canCheckConnectivity: networkAvailable && Networking.canCheckConnectivity
        && Networking.connectivityCheckEnabled && (!!connectedDevice || connectivity === NetworkConnectivity.Full)

    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter
    readonly property var bluetoothDevices: Bluetooth.devices.values.filter(device => device.connected)
    readonly property bool bluetoothAvailable: !!bluetoothAdapter
    readonly property bool bluetoothEnabled: Bluetooth.adapters.values.some(adapter => adapter.enabled)
    readonly property var powerDevice: {
        const display = UPower.displayDevice;
        if (display?.ready && (display.type === UPowerDeviceType.Ups
                || (display.type === UPowerDeviceType.Battery && display.isPresent)))
            return display;
        return UPower.devices.values.find(device => device.ready
            && (device.type === UPowerDeviceType.Ups || (device.isLaptopBattery && device.isPresent))) ?? null;
    }
    readonly property int batteryPercent: Math.round((powerDevice?.percentage ?? 0) * 100)
    readonly property bool batteryCharging: powerDevice?.state === UPowerDeviceState.Charging
    readonly property string powerLabel: powerDevice?.type === UPowerDeviceType.Ups ? "UPS" : "Battery"
    readonly property bool batteryCritical: powerDevice !== null && batteryPercent <= 5
        && powerDevice.state === UPowerDeviceState.Discharging
    readonly property string batteryAlert: {
        if (powerDevice?.state !== UPowerDeviceState.Discharging || batteryPercent > 20)
            return "";
        return (batteryCritical ? "Critical " : "Low ") + (powerLabel === "UPS" ? "UPS charge" : "battery");
    }
    readonly property string powerDescription: {
        switch (powerDevice?.state) {
        case UPowerDeviceState.Charging:
            return "Charging" + timeEstimate(powerDevice.timeToFull, "until full");
        case UPowerDeviceState.Discharging:
            return "Discharging" + timeEstimate(powerDevice.timeToEmpty, "remaining");
        case UPowerDeviceState.FullyCharged:
            return "Fully charged";
        case UPowerDeviceState.Empty:
            return "Empty";
        case UPowerDeviceState.PendingCharge:
            return "Waiting to charge";
        case UPowerDeviceState.PendingDischarge:
            return "Waiting to discharge";
        default:
            return "Charge state unknown";
        }
    }

    readonly property bool captureAvailable: Pipewire.ready
    // A sink feeding a recording stream is playback monitoring. Only audio
    // source-to-recording links and video source links can represent capture.
    readonly property var captureLinks: Pipewire.links.values.filter(link =>
        (link.source?.type === PwNodeType.AudioSource && link.target?.type === PwNodeType.AudioInStream)
        || link.source?.type === PwNodeType.VideoSource
    )
    readonly property var captureSources: {
        const clients = { microphone: new Set(), camera: new Set(), screen: new Set() };
        for (const link of captureLinks) {
            const source = link.source;
            const target = link.target;
            if (link.state !== PwLinkState.Active || !source?.ready)
                continue;

            const properties = target?.ready ? target.properties ?? {} : {};
            const app = properties["application.name"];
            let kind = "";
            if (source.type === PwNodeType.AudioSource) {
                if (!target?.ready)
                    continue;
                // A passive filter-chain stream can exist without anyone using
                // its virtual microphone. Exclude it and playback monitors.
                const passive = properties["node.passive"];
                if (!app && (properties["node.link-group"] || passive === true || passive === "true"))
                    continue;
                if (source.name.endsWith(".monitor"))
                    continue;
                kind = "microphone";
            } else {
                kind = videoCaptureKind(source);
            }

            if (kind)
                clients[kind].add(app || target?.description || target?.name || "Unknown application");
        }
        return {
            microphone: Array.from(clients.microphone).sort(),
            camera: Array.from(clients.camera).sort(),
            screen: Array.from(clients.screen).sort()
        };
    }
    readonly property var captureClients: captureSources.microphone
    readonly property var cameraClients: captureSources.camera
    readonly property var screenClients: captureSources.screen
    readonly property bool microphoneActive: captureAvailable && captureClients.length > 0
    readonly property bool cameraActive: captureAvailable && cameraClients.length > 0
    readonly property bool screenActive: captureAvailable && screenClients.length > 0
    readonly property var privacyIndicators: {
        const indicators = [];
        if (microphoneActive)
            indicators.push({ icon: "audio.microphone", label: "Microphone in use" });
        if (cameraActive)
            indicators.push({ icon: "system.camera", label: "Camera in use" });
        if (screenActive)
            indicators.push({ icon: "system.screenshare", label: "Screen sharing active" });
        return indicators;
    }

    function videoCaptureKind(source): string {
        const properties = source.properties ?? {};
        const role = String(properties["media.role"] ?? "").toLowerCase();
        const api = String(properties["device.api"] ?? "").toLowerCase();
        const name = source.name || properties["node.name"] || "";
        // Hyprland's portal names its screen-capture sources xdph-streaming-*.
        // Other video sources require explicit camera/screen metadata.
        if (role === "screen" || name.startsWith("xdph-streaming-")
                || String(properties["media.name"] ?? "").startsWith("xdph-streaming-"))
            return "screen";
        if (role === "camera" || api === "v4l2" || api === "libcamera"
                || name.startsWith("v4l2_input.") || name.startsWith("libcamera_input."))
            return "camera";
        return "";
    }

    VpnStatus {
        id: vpnStatus
    }

    PwObjectTracker {
        objects: {
            const tracked = new Set();
            for (const link of root.captureLinks) {
                if (link.source && link.target) {
                    tracked.add(link);
                    tracked.add(link.source);
                    tracked.add(link.target);
                }
            }
            return Array.from(tracked);
        }
    }

    Instantiator {
        model: root.wifiDevices

        delegate: Binding {
            required property WifiDevice modelData
            target: modelData
            property: "scannerEnabled"
            value: true
            when: root.scanNetworks && root.canScanWifi
        }
    }

    function timeEstimate(seconds: real, suffix: string): string {
        if (seconds <= 0)
            return "";

        const minutes = Math.max(1, Math.round(seconds / 60));
        const hours = Math.floor(minutes / 60);
        const remainder = minutes % 60;
        const duration = hours > 0
            ? hours + " h" + (remainder > 0 ? " " + remainder + " min" : "")
            : minutes + " min";
        return " · About " + duration + " " + suffix;
    }

    function enableWifi() {
        if (canEnableWifi)
            Networking.wifiEnabled = true;
    }

    function checkConnectivity() {
        if (canCheckConnectivity)
            Networking.checkConnectivity();
    }

    function enableBluetooth() {
        if (bluetoothAdapter && !bluetoothEnabled)
            bluetoothAdapter.enabled = true;
    }
}
