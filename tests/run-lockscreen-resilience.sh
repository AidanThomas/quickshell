#!/usr/bin/env bash
set -euo pipefail

repository_root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
sway_bin=${SWAY_BIN:-$(command -v sway)}
test_root=$(mktemp -d --tmpdir quickshell-lock-test.XXXXXXXX)
compositor_pid=""
locker_pid=""

stop_case() {
    # Stop the isolated compositor before the locker, even when it is locked.
    if [ -n "$compositor_pid" ]; then
        kill "$compositor_pid" 2>/dev/null || true
        wait "$compositor_pid" 2>/dev/null || true
        compositor_pid=""
    fi
    if [ -n "$locker_pid" ]; then
        kill "$locker_pid" 2>/dev/null || true
        wait "$locker_pid" 2>/dev/null || true
        locker_pid=""
    fi
}

cleanup() {
    stop_case
    rm -r -- "$test_root"
}
trap cleanup EXIT

cat > "$test_root/sway.conf" <<'EOF'
xwayland disable
output * resolution 1280x720
EOF

start_case() {
    local name=$1
    local config=$2
    local runtime="$test_root/$name/runtime"
    local socket=""
    local ipc_socket=""
    mkdir -p -m 700 "$runtime"
    log="$test_root/$name/lock.log"
    compositor_log="$test_root/$name/sway.log"

    # A private runtime directory and forced headless backend keep this test
    # independent of the user's compositor, display, and keyboard.
    env -u WAYLAND_DISPLAY -u DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE -u SWAYSOCK \
        -u DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR="$runtime" XDG_CURRENT_DESKTOP=sway \
        WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_HEADLESS_OUTPUTS=2 \
        WLR_LIBINPUT_NO_DEVICES=1 "$sway_bin" -c "$test_root/sway.conf" \
        --unsupported-gpu > "$compositor_log" 2>&1 &
    compositor_pid=$!

    for _ in {1..50}; do
        socket=$(find "$runtime" -maxdepth 1 -type s -name 'wayland-*' -print -quit)
        ipc_socket=$(find "$runtime" -maxdepth 1 -type s -name 'sway-ipc.*.sock' -print -quit)
        if [ -n "$socket" ] && [ -n "$ipc_socket" ]; then break; fi
        if ! kill -0 "$compositor_pid" 2>/dev/null; then break; fi
        sleep .1
    done
    if [ -z "$socket" ] || [ ! -S "$socket" ] || [ ! -S "$ipc_socket" ]; then
        cat "$compositor_log"
        exit 1
    fi
    "$(dirname "$sway_bin")/swaymsg" -s "$ipc_socket" -t get_outputs -r \
        | jq -e 'length == 2' >/dev/null

    env -u HYPRLAND_INSTANCE_SIGNATURE -u SWAYSOCK -u DISPLAY -u DBUS_SESSION_BUS_ADDRESS \
        XDG_RUNTIME_DIR="$runtime" WAYLAND_DISPLAY="$socket" QT_QPA_PLATFORM=wayland \
        QT_QUICK_BACKEND=software quickshell -p "$config" > "$log" 2>&1 &
    locker_pid=$!
}

wait_for_log() {
    local marker=$1
    for _ in {1..60}; do
        if grep -q "$marker" "$log"; then return; fi
        if ! kill -0 "$locker_pid" 2>/dev/null; then break; fi
        sleep .1
    done
    cat "$log" "$compositor_log"
    exit 1
}

# Use the real production configuration and PAM module without submitting a
# password. The test must remain locked after receiving the password prompt.
start_case prompt "$repository_root/lockscreen.qml"
wait_for_log 'Session lock secured'
wait_for_log 'responseRequired: 1'
kill -0 "$locker_pid"
stop_case

# Only this temporary copy uses test PAM rules. The production lockscreen and
# the system's authentication configuration are never changed.
fixture="$test_root/config"
mkdir -p "$fixture" "$test_root/pam"
for part in components config assets; do
    ln -s "$repository_root/$part" "$fixture/$part"
done
cp -a "$repository_root/widgets" "$fixture/widgets"
cp "$repository_root/lockscreen.qml" "$fixture/lockscreen.qml"

cat > "$fixture/shell.qml" <<'EOF'
import qs.widgets.power
import QtQuick
import Quickshell

ShellRoot {
    property bool requested: false
    Timer {
        interval: 100
        running: true
        onTriggered: {
            PowerSession.open();
            PowerSession.capabilities = ({ lock: "yes" });
            PowerSession.select("lock");
            if (!PowerSession.opened || !PowerSession.busy) {
                Qt.exit(1);
                return;
            }
            requested = true;
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: {
            if (!requested)
                return;
            if (PowerSession.error.length > 0) {
                console.error(PowerSession.error);
                Qt.exit(1);
            } else if (!PowerSession.opened && !PowerSession.busy) {
                console.info("LOCKSCREEN_HANDOFF_PASS");
                Qt.quit();
            }
        }
    }
}
EOF
start_case handoff "$fixture/shell.qml"
wait_for_log 'LOCKSCREEN_HANDOFF_PASS'
stop_case

sed -i "s|config: \"hyprlock\"|config: \"quickshell-lock-test\"\n        configDirectory: \"$test_root/pam\"|" \
    "$fixture/widgets/lockscreen/LockAuthentication.qml"

module_dir=$(awk '$1 == "auth" && $3 ~ /\/pam_unix\.so$/ { sub(/\/pam_unix\.so$/, "", $3); print $3; exit }' /etc/pam.d/hyprlock)
test -f "$module_dir/pam_permit.so"
test -f "$module_dir/pam_deny.so"

printf 'auth required %s/pam_deny.so\n' "$module_dir" > "$test_root/pam/quickshell-lock-test"
start_case deny "$fixture/lockscreen.qml"
wait_for_log 'Session lock secured'
sleep 1
kill -0 "$locker_pid"
if grep -q 'Session authentication succeeded' "$log"; then
    cat "$log"
    exit 1
fi
stop_case

printf 'auth required %s/pam_permit.so\n' "$module_dir" > "$test_root/pam/quickshell-lock-test"
start_case permit "$fixture/lockscreen.qml"
wait_for_log 'Session lock secured'
wait_for_log 'Session authentication succeeded'
for _ in {1..50}; do
    if ! kill -0 "$locker_pid" 2>/dev/null; then break; fi
    sleep .1
done
if kill -0 "$locker_pid" 2>/dev/null; then
    cat "$log"
    exit 1
fi
wait "$locker_pid"
locker_pid=""
stop_case

printf 'LOCKSCREEN_RESILIENCE_PASS\n'
