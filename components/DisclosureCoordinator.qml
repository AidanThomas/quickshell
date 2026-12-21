pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

QtObject {
    id: root

    readonly property string defaultScope: "shell"
    readonly property string leftScope: "bar-left"
    readonly property string centreScope: "bar-centre"
    readonly property string rightScope: "bar-right"

    property var activeByScope: ({})
    property var surfaces: []
    readonly property var interactiveSurfaces: surfaces.filter(surface => surface?.interactionEnabled)
    readonly property var dismissibleSurfaces: interactiveSurfaces.filter(surface => surface.clickAwayEnabled)
    property int screenshotSelectionLayers: 0

    // Slurp (used by Hyprshot) creates a selection layer on each output.
    // Yield the compositor grab while selection is active, leaving the popup
    // surfaces mapped so they remain visible in the screenshot.
    property Socket layerEvents: Socket {
        readonly property string instance: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""
        path: instance.length > 0
            ? `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr/${instance}/.socket2.sock`
            : ""
        connected: path.length > 0
        onConnectionStateChanged: {
            if (!connected)
                root.screenshotSelectionLayers = 0;
        }

        // The Hyprland singleton's rawEvent does not forward these layer events.
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                if (data === "openlayer>>selection") {
                    root.screenshotSelectionLayers++;
                    focusLossTimer.stop();
                } else if (data === "closelayer>>selection") {
                    root.screenshotSelectionLayers = Math.max(0, root.screenshotSelectionLayers - 1);
                }
            }
        }
    }

    // Focus-grab clearing and layer events arrive over separate connections.
    // Allow the screenshot layer event to arrive before treating loss as a click-away.
    property Timer focusLossTimer: Timer {
        interval: 100
        onTriggered: {
            if (root.screenshotSelectionLayers > 0)
                return;
            for (const surface of root.dismissibleSurfaces.slice())
                surface.requestClose(DisclosureLifecycle.FocusLoss, DisclosureLifecycle.Pointer);
        }
    }

    // A single compositor grab includes every open disclosure and its origin
    // window, allowing pointer interaction across the bar without dismissal.
    property HyprlandFocusGrab focusGrab: HyprlandFocusGrab {
        windows: {
            const windows = [];
            for (const surface of root.interactiveSurfaces) {
                const originWindow = surface.origin?.QsWindow.window;
                for (const window of [surface, originWindow]) {
                    if (window && !windows.includes(window))
                        windows.push(window);
                }
            }
            return windows;
        }
        active: root.dismissibleSurfaces.length > 0 && root.screenshotSelectionLayers === 0

        onCleared: {
            if (root.screenshotSelectionLayers === 0 && root.dismissibleSurfaces.length > 0)
                focusLossTimer.restart();
        }
    }

    function registerSurface(surface): void {
        if (!root.surfaces.includes(surface))
            root.surfaces = [...root.surfaces, surface];
    }

    function unregisterSurface(surface): void {
        root.surfaces = root.surfaces.filter(candidate => candidate && candidate !== surface);
    }

    function closeAll(reason = DisclosureLifecycle.Programmatic): void {
        for (const disclosure of Object.values(root.activeByScope))
            disclosure?.requestClose(reason);
    }

    signal activeDisclosureChanged(string scopeId, var disclosure)

    function normalizedScope(scopeId: string): string {
        return scopeId.length > 0 ? scopeId : root.defaultScope;
    }

    function activeDisclosure(scopeId = root.defaultScope): var {
        return root.activeByScope[root.normalizedScope(scopeId)] ?? null;
    }

    function activate(disclosure: var): void {
        if (disclosure === null || disclosure === undefined || !disclosure.exclusiveInScope)
            return;

        focusLossTimer.stop();

        const scopeId = root.normalizedScope(disclosure.scopeId);
        let active = root.activeDisclosure(scopeId);
        if (active === disclosure)
            return;

        // Remove stale registration for this disclosure before assigning its
        // current scope. This also makes changing scope deterministic.
        root.release(disclosure);
        active = root.activeDisclosure(scopeId);

        if (active !== null) {
            active.requestClose(DisclosureLifecycle.Replacement, DisclosureLifecycle.ProgrammaticInput);
        }

        const next = Object.assign({}, root.activeByScope);
        next[scopeId] = disclosure;
        root.activeByScope = next;
        root.activeDisclosureChanged(scopeId, disclosure);
    }

    function release(disclosure: var): void {
        if (disclosure === null || disclosure === undefined)
            return;

        const next = Object.assign({}, root.activeByScope);
        const releasedScopes = [];

        for (const scopeId of Object.keys(next)) {
            if (next[scopeId] !== disclosure)
                continue;

            delete next[scopeId];
            releasedScopes.push(scopeId);
        }

        if (releasedScopes.length === 0)
            return;

        root.activeByScope = next;
        for (const scopeId of releasedScopes)
            root.activeDisclosureChanged(scopeId, null);
    }

    function requestOpen(disclosure: var, inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        if (disclosure === null || disclosure === undefined)
            return false;

        return disclosure.requestOpen(inputSource);
    }

    function requestClose(disclosure: var, reason = DisclosureLifecycle.Programmatic, inputSource = DisclosureLifecycle.ProgrammaticInput, restoreFocus = false): bool {
        if (disclosure === null || disclosure === undefined)
            return false;

        return disclosure.requestClose(reason, inputSource, restoreFocus);
    }

    function toggle(disclosure: var, inputSource = DisclosureLifecycle.ProgrammaticInput): bool {
        if (disclosure === null || disclosure === undefined)
            return false;

        return disclosure.toggle(inputSource);
    }
}
