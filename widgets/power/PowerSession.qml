pragma Singleton
pragma ComponentBehavior: Bound

import qs.components
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    property bool opened: false
    property Item returnOrigin: null
    property string pendingAction: ""
    property string runningAction: ""
    property string pendingLockRequest: ""
    property string error: ""
    property var capabilities: ({})
    property var history: []
    readonly property int cpuSampleInterval: 500
    readonly property int historyLength: 60000 / cpuSampleInterval
    property real cpu: -1
    property real memoryTotal: -1
    property real memoryAvailable: -1
    property real memoryCache: -1
    property real temperature: -1
    property real storageTotal: -1
    property real storageUsed: -1
    property real storageAvailable: -1
    property real uptime: -1
    property int sessions: -1
    property bool restartRecommended: false
    property string osRelease: ""
    property string systemGeneration: ""
    property string kernelVersion: ""
    property var previousCpu: []
    property double previousCpuTime: 0

    readonly property var actions: [
        { key: "lock", title: "Lock", icon: "session.lock", confirmation: "" },
        { key: "Suspend", title: "Suspend", icon: "session.suspend", confirmation: "" },
        { key: "logout", title: "Log out", icon: "session.logout", confirmation: "Your session will end and open applications will close. Unsaved work may be lost." },
        { key: "Reboot", title: "Restart", icon: "session.restart", confirmation: "The computer will restart. Open applications will close and unsaved work may be lost." },
        { key: "PowerOff", title: "Power off", icon: "session.power", confirmation: "The computer will shut down. Open applications will close and unsaved work may be lost." }
    ]
    readonly property var pending: actions.find(action => action.key === pendingAction) ?? null
    readonly property bool busy: runningAction !== ""
    readonly property string lockscreenPath: Quickshell.shellPath("lockscreen.qml")

    function open(origin = null): void {
        if (opened)
            return;
        returnOrigin = origin;
        DisclosureCoordinator.closeAll(DisclosureLifecycle.Replacement);
        pendingAction = "";
        error = "";
        capabilities = ({});
        WallpaperSource.refresh();
        opened = true;
        refreshCapabilities();
        refreshProvenance();
        sample();
    }

    function close(restoreFocus = true): void {
        pendingAction = "";
        opened = false;
        const origin = returnOrigin;
        returnOrigin = null;
        if (restoreFocus && origin)
            Qt.callLater(() => {
                if (!root.opened && origin?.visible && origin.enabled)
                    origin.forceActiveFocus(Qt.TabFocusReason);
            });
    }

    function cancel(): void {
        if (pendingAction)
            pendingAction = "";
        else
            close();
    }

    function available(key: string): bool {
        return capabilities[key] === "yes" || capabilities[key] === "challenge";
    }

    function availabilityText(key: string): string {
        const state = capabilities[key];
        if (state === "yes")
            return "";
        if (state === "challenge")
            return "Authentication required";
        if (state === "denied")
            return "Permission denied";
        return capabilityProbe.running ? "Checking availability" : "Unavailable";
    }

    function select(key: string): void {
        if (!opened || busy || pendingAction || !available(key))
            return;
        error = "";
        const action = actions.find(candidate => candidate.key === key);
        if (!action)
            return;
        if (action.confirmation)
            pendingAction = key;
        else
            execute(key);
    }

    function confirm(): void {
        if (!pendingAction || busy || !opened || !available(pendingAction))
            return;
        const key = pendingAction;
        pendingAction = "";
        execute(key);
    }

    function execute(key: string): void {
        if (busy || executor.running || !opened || !available(key))
            return;

        // Fixed argument vectors. Login1 enforces policy and inhibitors; no
        // force flags or privilege escalation are used.
        const commands = {
            lock: ["quickshell", "--no-duplicate", "--daemonize", "--path", root.lockscreenPath],
            logout: ["hyprctl", "dispatch", "hl.dsp.exit()"],
            Suspend: ["busctl", "--system", "--allow-interactive-authorization=yes", "--timeout=120s", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "Suspend", "b", "true"],
            Reboot: ["busctl", "--system", "--allow-interactive-authorization=yes", "--timeout=120s", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "Reboot", "b", "true"],
            PowerOff: ["busctl", "--system", "--allow-interactive-authorization=yes", "--timeout=120s", "call", "org.freedesktop.login1", "/org/freedesktop/login1", "org.freedesktop.login1.Manager", "PowerOff", "b", "true"]
        };
        // Execute via bash's exec so a missing executable produces an exit code.
        runningAction = key;
        if (key === "lock") {
            pendingLockRequest = String(Date.now());
            executor.environment = {
                QUICKSHELL_LOCK_REQUEST: pendingLockRequest,
                QUICKSHELL_LOCK_WALLPAPERS: JSON.stringify(WallpaperSource.pathsByOutput)
            };
            lockReadyTimeout.restart();
        } else {
            executor.environment = ({});
        }
        executor.command = ["bash", "-c", 'exec "$@"', "session-action"].concat(commands[key]);
        executor.running = true;
        // Release exclusive input so a Polkit agent can display its prompt.
        if (capabilities[key] === "challenge")
            close(false);
    }

    function lockReady(request: string): void {
        if (runningAction !== "lock" || pendingLockRequest !== request)
            return;
        lockReadyTimeout.stop();
        pendingLockRequest = "";
        runningAction = "";
        close(false);
    }

    function parse(text: string): var {
        const result = {};
        for (const line of text.trim().split("\n")) {
            const separator = line.indexOf("=");
            if (separator > 0)
                result[line.slice(0, separator)] = line.slice(separator + 1);
        }
        return result;
    }

    function values(value: var): var {
        return value ? value.split(" ").map(Number) : [];
    }

    function refreshCapabilities(): void {
        if (!capabilityProbe.running)
            capabilityProbe.running = true;
    }

    function refreshProvenance(): void {
        if (!provenanceProbe.running)
            provenanceProbe.running = true;
    }

    function sample(): void {
        if (!telemetryProbe.running)
            telemetryProbe.running = true;
    }


    function updateCpu(text: string): void {
        const counters = text.split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
        if (counters.length !== 8 || counters.some(value => !Number.isFinite(value))) {
            previousCpu = [];
            history = [];
            cpu = -1;
            return;
        }
        const now = Date.now();
        const current = [counters.reduce((sum, value) => sum + value, 0), counters[3] + counters[4]];
        if (previousCpu.length === 2 && now - previousCpuTime < 3000) {
            const total = current[0] - previousCpu[0];
            const idle = current[1] - previousCpu[1];
            if (total > 0 && idle >= 0) {
                cpu = Math.max(0, Math.min(100, 100 * (total - idle) / total));
                history = history.concat([cpu]).slice(-historyLength);
            }
        } else {
            history = [];
            cpu = -1;
        }
        previousCpu = current;
        previousCpuTime = now;
    }

    function updateTelemetry(text: string): void {
        const data = parse(text);
        const memory = values(data.memory);
        memoryTotal = memory[0] ?? -1;
        memoryAvailable = memory[1] ?? -1;
        memoryCache = memory[2] ?? -1;
        const storage = values(data.storage);
        storageTotal = storage[0] ?? -1;
        storageUsed = storage[1] ?? -1;
        storageAvailable = storage[2] ?? -1;
        temperature = data.temperature !== undefined ? Number(data.temperature) / 1000 : -1;
        uptime = Number(data.uptime ?? -1);
        sessions = Number(data.sessions ?? -1);
        restartRecommended = data.restart === "yes";
    }

    Process {
        id: capabilityProbe
        command: ["bash", Quickshell.shellPath("widgets/power/session-status.sh"), "capabilities", root.lockscreenPath]
        stdout: StdioCollector { id: capabilityOutput }
        onExited: code => root.capabilities = code === 0 ? root.parse(capabilityOutput.text) : ({})
    }


    Process {
        id: telemetryProbe
        command: ["bash", Quickshell.shellPath("widgets/power/session-status.sh"), "telemetry"]
        stdout: StdioCollector { id: telemetryOutput }
        onExited: code => {
            if (root.opened)
                root.updateTelemetry(code === 0 ? telemetryOutput.text : "");
        }
    }

    Process {
        id: provenanceProbe
        command: ["bash", Quickshell.shellPath("widgets/power/session-status.sh"), "provenance"]
        stdout: StdioCollector { id: provenanceOutput }
        onExited: code => {
            const data = code === 0 ? root.parse(provenanceOutput.text) : ({});
            root.osRelease = data.os ?? "";
            root.systemGeneration = data.generation ?? "";
            root.kernelVersion = data.kernel ?? "";
        }
    }

    Process {
        id: executor
        stdout: StdioCollector { id: executionOutput }
        stderr: StdioCollector { id: executionError }
        onExited: code => {
            const action = root.runningAction;
            // The lock launcher exits as soon as it daemonizes. Keep the
            // power backdrop mapped until the lock itself confirms security.
            if (!action || (action === "lock" && code === 0))
                return;
            if (action === "lock") {
                lockReadyTimeout.stop();
                root.pendingLockRequest = "";
            }
            root.runningAction = "";
            const output = executionOutput.text.trim();
            if (code !== 0 || (action === "logout" && output !== "ok")) {
                root.open();
                root.error = (executionError.text.trim() || output || "The action could not be completed.").slice(0, 300);
                root.refreshCapabilities();
            } else {
                root.close(false);
            }
        }
    }

    Timer {
        id: lockReadyTimeout
        interval: 8000
        onTriggered: {
            root.pendingLockRequest = "";
            root.runningAction = "";
            root.open();
            root.error = "Lockscreen did not report that it was ready.";
        }
    }

    FileView {
        id: cpuCounters
        path: "/proc/stat"
        preload: true
        blockLoading: false
        printErrors: false
        onLoaded: root.updateCpu(cpuCounters.text())
        onLoadFailed: root.updateCpu("")
    }

    Timer {
        interval: root.cpuSampleInterval
        running: true
        repeat: true
        onTriggered: cpuCounters.reload()
    }

    Timer {
        interval: 2000
        running: root.opened
        repeat: true
        onTriggered: root.sample()
    }

    Timer {
        interval: 5000
        running: root.opened
        repeat: true
        onTriggered: {
            root.refreshCapabilities();
            root.refreshProvenance();
        }
    }

    IpcHandler {
        target: "powerMenu"
        function toggle(): void {
            if (root.opened)
                root.close();
            else
                root.open();
        }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
        function lockReady(request: string): void { root.lockReady(request); }
    }
}
