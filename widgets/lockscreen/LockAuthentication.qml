import QtQuick
import Quickshell.Services.Pam

QtObject {
    id: root

    property bool available: false
    property string statusMessage: ""
    property bool failed: false
    readonly property bool acceptingResponse: available && pam.active && pam.responseRequired
    readonly property bool busy: available && pam.active && !pam.responseRequired
    readonly property bool retryAllowed: available && !pam.active && !retryTimer.running
    readonly property string prompt: acceptingResponse && pam.message.length > 0
        ? pam.message.trim().replace(/:\s*$/, "") : "Enter password"
    readonly property bool responseVisible: acceptingResponse && pam.responseVisible

    signal authenticated

    function begin(): void {
        if (!root.available || pam.active)
            return;
        if (!pam.start()) {
            root.failed = true;
            root.statusMessage = "Unable to start authentication. Press Enter to retry.";
        }
    }

    function submit(response: string): void {
        if (!root.acceptingResponse || response.length === 0)
            return;
        root.failed = false;
        root.statusMessage = "";
        pam.respond(response);
    }

    onAvailableChanged: {
        if (available) {
            root.begin();
        } else {
            retryTimer.stop();
            if (pam.active)
                pam.abort();
        }
    }

    property PamContext pam: PamContext {
        config: "hyprlock"

        onPamMessage: {
            if (root.available && messageIsError) {
                root.failed = true;
                root.statusMessage = message;
            }
        }

        onCompleted: result => {
            if (!root.available)
                return;

            if (result === PamResult.Success) {
                root.authenticated();
                return;
            }

            root.failed = true;
            if (result === PamResult.Failed) {
                root.statusMessage = "Incorrect password";
                retryTimer.restart();
            } else if (result === PamResult.MaxTries) {
                root.statusMessage = "Too many attempts. Press Enter to retry.";
            } else {
                root.statusMessage = "Authentication unavailable. Press Enter to retry.";
            }
        }
    }

    property Timer retryTimer: Timer {
        interval: 750
        onTriggered: root.begin()
    }
}
