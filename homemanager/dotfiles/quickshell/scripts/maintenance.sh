#!/usr/bin/env bash
# The Settings drawer reads only the filesystem containing the Nix store.
export LC_ALL=C
read -r used total < <(df -B1 --output=used,size /nix/store | tail -1)
shopt -s nullglob
generations=(/nix/var/nix/profiles/system-[0-9]*-link)
profile_count() {
    local profile="${XDG_STATE_HOME:-$HOME/.local/state}/nix/profiles/$1"
    if [[ ! -L $profile ]]; then
        profile="/nix/var/nix/profiles/per-user/$USER/$1"
    fi
    local links=("$profile"-[0-9]*-link)
    printf '%s' "${#links[@]}"
}
last="No recorded run"
if [[ -r /var/lib/nix-maintenance/last ]]; then
    read -r timestamp _ < /var/lib/nix-maintenance/last
    last=$(date -d "@$timestamp" '+%d %b %Y, %H:%M')
fi
next=$(systemctl show nix-gc.timer -p NextElapseUSecRealtime --value 2>/dev/null)
if [[ -n $next && $next != n/a ]]; then
    next=$(date -d "$next" '+%a %d %b, %H:%M' 2>/dev/null || echo "$next")
else
    next="Timer inactive"
fi
state=$(systemctl show nix-gc.service -p ActiveState --value 2>/dev/null)
printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
    "$used" "$total" "${#generations[@]}" "$last" "$next" "$state" \
    "$(profile_count profile)" "$(profile_count home-manager)"
