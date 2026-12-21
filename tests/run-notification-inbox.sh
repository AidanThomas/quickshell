#!/usr/bin/env bash
set -euo pipefail

repository_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
runtime_root=$(mktemp -d --tmpdir quickshell-inbox-test.XXXXXXXX)
trap 'rm -r -- "$runtime_root"' EXIT

for part in components config widgets assets; do
    ln -s "$repository_root/$part" "$runtime_root/$part"
done
cp "$repository_root/tests/notifications/Inbox.qml" "$runtime_root/shell.qml"

# Use a private notification service so the test cannot dismiss or generate
# notifications in the user's running shell.
for reduced_motion in 0 1; do
    QUICKSHELL_REDUCED_MOTION="$reduced_motion" dbus-run-session -- bash -euo pipefail -c '
        quickshell -p "$1" > "$1/log" 2>&1 &
        pid=$!
        trap '\''kill "$pid" 2>/dev/null || true'\'' EXIT

        wait_for() {
            for _ in {1..100}; do
                if grep -q "$1" "$2/log"; then return; fi
                if ! kill -0 "$pid" 2>/dev/null; then break; fi
                sleep .1
            done
            cat "$2/log"
            return 1
        }

        wait_for "Configuration Loaded" "$1"
        busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications \
            org.freedesktop.Notifications Notify "susssasa{sv}i" \
            InboxTest 0 "" "First message" "Hello" 2 default Open 0 0
        notify-send -a InboxTest "Second message" "Another message"
        wait_for INBOX_READY_BURST "$1"
        for index in {1..3}; do
            notify-send -a InboxTest "Group $index" "Burst notification"
        done
        wait_for INBOX_READY_CAP "$1"
        for index in {4..5}; do
            notify-send -a InboxTest "Group $index" "Burst notification"
            sleep .4
        done
        wait_for INBOX_READY_STAGGER "$1"
        sleep 1.5
        notify-send -a InboxTest "Staggered message" "This toast expires later"
        wait_for INBOX_READY_DND "$1"
        notify-send -a InboxTest "Muted message" "Quiet time"
        wait_for INBOX_READY_CRITICAL "$1"
        notify-send -a InboxTest -u critical "Critical message" "Critical test"
        wait "$pid" || { cat "$1/log"; exit 1; }
        cat "$1/log"
        grep -q INBOX_PASS "$1/log"
        ! grep -Eq "WARN scene:|INBOX_FAIL|INBOX_TIMEOUT" "$1/log"
    ' bash "$runtime_root"
done
