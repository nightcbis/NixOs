#!/usr/bin/env bash
set -euo pipefail
state=${XDG_STATE_HOME:-$HOME/.local/state}/quickshell
config=$state/wallpaper.conf
folder=$HOME/Pictures/Wallpaper

case ${1:-} in
    start)
        # Keep the Home Manager default if the selected image was removed.
        if [[ -r $config ]]; then
            saved=$(sed -n 's/^    path = //p' "$config")
            if [[ -f $saved && -r $saved ]]; then exec hyprpaper -c "$config"; fi
        fi
        exec hyprpaper
        ;;
    current)
        hyprctl hyprpaper listactive | head -n 1 | cut -d' ' -f2-
        ;;
    apply)
        path=$2
        [[ -f $path && -r $path && ${path%/*} == "$folder" ]] || exit 2
        # These characters delimit Hyprpaper config lines and IPC arguments.
        [[ $path != *","* && $path != *"#"* && $path != *$'\n'* && $path != *$'\r'* ]] || exit 3
        mkdir -p "$state"
        temp=$(mktemp "$state/wallpaper.conf.XXXXXX")
        trap 'rm -f -- "$temp"' EXIT
        printf 'splash = false\nwallpaper {\n    monitor =\n    path = %s\n    fit_mode = cover\n}\n' "$path" > "$temp"
        monitors=$(hyprctl monitors | awk '$1=="Monitor" {print $2}')
        [[ -n $monitors ]] || exit 4
        while IFS= read -r monitor; do
            reply=$(hyprctl hyprpaper wallpaper "$monitor,$path,cover")
            [[ -z $reply || $reply == ok ]] || exit 4
        done <<< "$monitors"
        active=$(hyprctl hyprpaper listactive)
        while IFS= read -r monitor; do
            grep -Fxq -- "$monitor: $path" <<< "$active" || exit 4
        done <<< "$monitors"
        mv "$temp" "$config"
        ;;
    *) exit 2 ;;
esac
