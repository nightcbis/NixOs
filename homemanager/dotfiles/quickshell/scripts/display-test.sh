#!/usr/bin/env bash
# The user service owns both the mode change and rollback. Quickshell only
# holds the confirmation pipe. A crash closes it, a hang times out.
set -eu
if [[ $1 != --guard ]]; then
    [[ $# == 2 && ${HYPRLAND_INSTANCE_SIGNATURE:-} =~ ^[a-zA-Z0-9._-]+$ ]] || exit 1
    ctl=$(type -P hyprctl)
    exec systemd-run --user --pipe --wait --quiet --collect --expand-environment=no \
        --unit="quickshell-display-${HYPRLAND_INSTANCE_SIGNATURE}" \
        --setenv=HYPRLAND_INSTANCE_SIGNATURE --setenv=XDG_RUNTIME_DIR --setenv=PATH \
        "$BASH" "$0" --guard "$ctl" "$1" "$2"
fi

ctl=$2
original=$3
candidate=$4
apply_mode() {
    local reply
    reply=$(timeout 3 "$ctl" eval "$1") && [[ $reply == ok ]]
}
restore_mode() {
    if ! apply_mode "$original"; then
        echo "Display rollback failed" >&2
        exit 3
    fi
}
trap restore_mode EXIT
trap 'exit 1' HUP INT TERM
trap '' PIPE
apply_mode "$candidate" || exit 2
if printf 'testing\n' && IFS= read -r -t 15 decision && [[ $decision == keep ]]; then
    trap - EXIT
fi
