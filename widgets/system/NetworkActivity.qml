pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Io

Item {
    id: root

    property string interfaceName: ""
    property bool active: true
    readonly property bool monitoring: active && interfaceName.length > 0
    readonly property int sampleCount: 60
    property var samples: emptySamples()
    property var previous: null

    readonly property var latest: samples[samples.length - 1] ?? { upload: 0, download: 0 }

    function emptySamples(): var {
        return Array.from({ length: sampleCount }, () => ({ upload: 0, download: 0 }));
    }

    function reset() {
        previous = null;
        samples = emptySamples();
    }

    function consume(data: string, now: real) {
        for (const line of data.split("\n")) {
            const separator = line.lastIndexOf(":");
            if (separator < 0 || line.slice(0, separator).trim() !== interfaceName)
                continue;

            const fields = line.slice(separator + 1).trim().split(/\s+/);
            const receive = Number(fields[0]);
            const transmit = Number(fields[8]);
            if (fields.length < 16 || !Number.isFinite(receive) || !Number.isFinite(transmit))
                break;

            const last = previous;
            previous = { receive, transmit, time: now };
            if (!last)
                return;

            const seconds = (now - last.time) / 1000;
            if (seconds <= 0 || seconds > 5 || receive < last.receive || transmit < last.transmit) {
                samples = emptySamples();
                return;
            }

            const upload = (transmit - last.transmit) / seconds;
            const download = (receive - last.receive) / seconds;
            samples = [...samples.slice(1), { upload, download }];
            return;
        }

        reset();
    }

    function rateText(rate: real): string {
        if (!previous)
            return "—";
        if (rate >= 1048576)
            return (rate / 1048576).toFixed(1) + " MiB/s";
        return (rate / 1024).toFixed(1) + " KiB/s";
    }

    function level(rate: real): real {
        // Compress the range so small bursts remain visible without allowing
        // a large file transfer to dominate the rest of the bar.
        return Math.min(1, Math.log1p(rate / 1024) / Math.log1p(1024));
    }

    onInterfaceNameChanged: reset()
    onMonitoringChanged: reset()

    FileView {
        id: counters
        path: root.monitoring ? "/proc/net/dev" : ""
        preload: true
        blockLoading: false
        printErrors: false

        onLoaded: {
            if (root.monitoring)
                root.consume(counters.text(), Date.now());
        }

        onLoadFailed: {
            if (root.monitoring)
                root.reset();
        }
    }

    Timer {
        interval: 400
        running: root.monitoring
        repeat: true
        onTriggered: counters.reload()
    }

}
