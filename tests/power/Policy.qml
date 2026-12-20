import qs.widgets.power

import QtQuick
import Quickshell

ShellRoot {
    id: test

    function require(condition: bool, message: string): void {
        if (!condition)
            throw new Error(message);
    }

    function checkPolicy(): void {
        PowerSession.open();
        PowerSession.capabilities = ({
            lock: "yes",
            Suspend: "yes",
            logout: "yes",
            Reboot: "challenge",
            PowerOff: "yes"
        });

        require(PowerSession.actions.length === 5, "expected all five session actions");
        require(!PowerSession.actions[0].confirmation && !PowerSession.actions[1].confirmation,
            "lock and suspend should remain immediate actions");
        require(PowerSession.available("Reboot"), "authentication-required actions should remain available");

        // Only select actions that must enter confirmation. Never confirm or
        // invoke an actual session action from this test.
        for (const key of ["logout", "Reboot", "PowerOff"]) {
            PowerSession.select(key);
            require(PowerSession.pendingAction === key, key + " did not require confirmation");
            require(!PowerSession.busy, key + " began execution before confirmation");
            PowerSession.cancel();
            require(PowerSession.opened && !PowerSession.pendingAction && !PowerSession.busy,
                "cancellation did not restore the action menu");
        }

        PowerSession.capabilities = ({ PowerOff: "denied", Reboot: "unavailable" });
        PowerSession.select("PowerOff");
        PowerSession.select("Reboot");
        require(!PowerSession.pendingAction && !PowerSession.busy, "an unavailable action was accepted");

        PowerSession.capabilities = ({ logout: "yes" });
        PowerSession.select("logout");
        PowerSession.close();
        require(!PowerSession.opened && !PowerSession.pendingAction && !PowerSession.busy,
            "closing the overlay left a pending action");
    }

    Timer {
        interval: 50
        running: true

        onTriggered: {
            try {
                test.checkPolicy();
                console.info("POWER_POLICY_PASS");
                Qt.exit(0);
            } catch (error) {
                console.error("POWER_POLICY_FAIL: " + error.message);
                Qt.exit(1);
            }
        }
    }
}
