pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
    id: root

    property bool mozillaConnected: false
    property bool networkManagerConnected: false
    readonly property bool connected: mozillaConnected || networkManagerConnected
    readonly property string name: mozillaConnected ? "Mozilla VPN" : "VPN"

    function mozillaStatus(text: string): bool {
        try {
            const reply = JSON.parse(text);
            return JSON.parse(reply.data[0]).connected === true;
        } catch (error) {
            return false;
        }
    }

    function networkManagerStatus(text: string): bool {
        return text.split("\n").some(line => /^(vpn|wireguard):activated$/.test(line.trim()));
    }

    // Quickshell's networking backend models wired and wireless interfaces.
    // Ask the VPN daemon and NetworkManager for their actual connection state.
    Process {
        id: mozillaQuery
        command: [
            "busctl", "--system", "--auto-start=no", "--timeout=2s", "--json=short",
            "call", "org.mozilla.vpn.dbus", "/", "org.mozilla.vpn.dbus", "status"
        ]
        stdout: StdioCollector { id: mozillaOutput }
        stderr: StdioCollector {}
        onExited: exitCode => {
            root.mozillaConnected = exitCode === 0 && root.mozillaStatus(mozillaOutput.text);
        }
    }

    Process {
        id: networkManagerQuery
        command: ["nmcli", "--wait", "2", "-t", "-f", "TYPE,STATE", "connection", "show", "--active"]
        environment: ({ "LC_ALL": "C" })
        stdout: StdioCollector { id: networkManagerOutput }
        stderr: StdioCollector {}
        onExited: exitCode => {
            root.networkManagerConnected = exitCode === 0 && root.networkManagerStatus(networkManagerOutput.text);
        }
    }

    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!mozillaQuery.running)
                mozillaQuery.running = true;
            if (!networkManagerQuery.running)
                networkManagerQuery.running = true;
        }
    }
}
