pragma Singleton

import QtQuick
import Quickshell.Io

QtObject {
    id: root

    property var pathsByOutput: ({})
    property bool ready: false

    function refresh(): void {
        if (probe.running)
            return;
        ready = false;
        probe.running = true;
    }

    function updateWallpapers(text: string): void {
        const wallpapers = {};
        try {
            const outputsByNamespace = JSON.parse(text);
            for (const outputs of Object.values(outputsByNamespace)) {
                for (const output of outputs) {
                    if (output.name && typeof output.displaying?.image === "string")
                        wallpapers[output.name] = output.displaying.image;
                }
            }
        } catch (error) {
            // An unavailable daemon leaves the opaque backdrop visible.
        }
        root.pathsByOutput = wallpapers;
        root.ready = true;
    }

    property Process probe: Process {
        command: ["timeout", "1s", "awww", "query", "--json"]
        stdout: StdioCollector { id: wallpaperOutput }
        onExited: code => root.updateWallpapers(code === 0 ? wallpaperOutput.text : "{}")
    }
}
