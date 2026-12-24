#!/usr/bin/env bash
# Read-only capability and telemetry probes. No privileged operations.
export LC_ALL=C

if [[ $1 == capabilities ]]; then
    if command -v quickshell >/dev/null && [[ -r "${2:-}" ]]; then
        printf 'lock=yes\n'
    fi
    if command -v hyprctl >/dev/null && hyprctl monitors >/dev/null 2>&1; then
        printf 'logout=yes\n'
    fi
    for entry in Suspend Reboot PowerOff; do
        result=$(busctl --system --timeout=2s call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager "Can$entry" 2>/dev/null)
        case "$result" in
            's "yes"') printf '%s=yes\n' "$entry" ;;
            's "challenge"') printf '%s=challenge\n' "$entry" ;;
            's "no"') printf '%s=denied\n' "$entry" ;;
            *) printf '%s=unavailable\n' "$entry" ;;
        esac
    done
    exit 0
fi

if [[ $1 == provenance ]]; then
    # PRETTY_NAME follows the currently activated OS release, including its
    # codename. Read the assignment as text instead of executing the file.
    awk '/^PRETTY_NAME=/ {
        sub(/^PRETTY_NAME=/, "")
        sub(/^"/, "")
        sub(/"$/, "")
        if (sub(/ \(/, " · ")) sub(/\)$/, "")
        print "os=" $0
        exit
    }' /etc/os-release 2>/dev/null

    # The selected system profile can point at a future boot generation.
    # Prefer it only when it matches the activated system. Otherwise identify
    # the active generation from a matching link, when the match is unique.
    active_system=$(readlink -f /run/current-system 2>/dev/null)
    profile=/nix/var/nix/profiles/system
    profile_link=$(readlink "$profile" 2>/dev/null)
    if [[ -n "$active_system" ]]; then
        if [[ "$(readlink -f "$profile" 2>/dev/null)" == "$active_system" && ${profile_link##*/} =~ ^system-([0-9]+)-link$ ]]; then
            printf 'generation=%s\n' "${BASH_REMATCH[1]}"
        else
            matching_generation=
            for candidate in /nix/var/nix/profiles/system-*-link; do
                [[ -L "$candidate" && "${candidate##*/}" =~ ^system-([0-9]+)-link$ ]] || continue
                generation="${BASH_REMATCH[1]}"
                [[ "$(readlink -f "$candidate" 2>/dev/null)" == "$active_system" ]] || continue
                if [[ -n "$matching_generation" ]]; then
                    matching_generation=
                    break
                fi
                matching_generation="$generation"
            done
            [[ -n "$matching_generation" ]] && printf 'generation=%s\n' "$matching_generation"
        fi
    fi

    if kernel=$(uname -r 2>/dev/null); then
        printf 'kernel=%s\n' "$kernel"
    fi
    exit 0
fi

awk '/^MemTotal:/ {total=$2} /^MemAvailable:/ {available=$2} /^Cached:/ {cache=$2} /^SReclaimable:/ {cache+=$2} END {if(total>0 && available>0) print "memory=" total " " available " " cache}' /proc/meminfo
awk '{print "uptime=" int($1)}' /proc/uptime
df -Pk / 2>/dev/null | awk 'NR==2 {print "storage=" $2 " " $3 " " $4}'
# Prefer CPU package sensors, never substitute disk or Wi-Fi temperatures.
for sensor in /sys/class/hwmon/hwmon*; do
    [[ -r "$sensor/name" ]] || continue
    read -r name < "$sensor/name"
    case "$name" in
        coretemp|k10temp|zenpower|cpu_thermal)
            for label in "$sensor"/temp*_label; do
                [[ -r "$label" ]] || continue
                read -r name < "$label"
                case "$name" in
                    'Package id 0'|Tdie|Tctl)
                        read -r temperature < "${label%_label}_input"
                        printf 'temperature=%s\n' "$temperature"
                        exit_temperature=1
                        break
                        ;;
                esac
            done
            if [[ ${exit_temperature:-0} == 0 && -r "$sensor/temp1_input" ]]; then
                read -r temperature < "$sensor/temp1_input"
                printf 'temperature=%s\n' "$temperature"
            fi
            break
            ;;
    esac
done
if sessions=$(timeout 2s loginctl list-sessions --no-legend --no-pager 2>/dev/null); then
    printf 'sessions=%s\n' "$(awk 'NF {n++} END {print n+0}' <<< "$sessions")"
fi
if [[ -e /run/booted-system/kernel && -e /run/current-system/kernel ]]; then
    if [[ "$(readlink -f /run/booted-system/kernel)" != "$(readlink -f /run/current-system/kernel)" ]]; then
        printf 'restart=yes\n'
    else
        printf 'restart=no\n'
    fi
elif [[ -e /run/reboot-required ]]; then
    printf 'restart=yes\n'
fi
