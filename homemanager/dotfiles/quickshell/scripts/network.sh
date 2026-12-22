#!/usr/bin/env bash
# Link metadata is slower-changing than the interface counters.
export LC_ALL=C
dev=$1
base=/sys/class/net/$dev/statistics
i=0
while [[ -r $base/rx_bytes ]]; do
    if (( i++ % 5 == 0 )); then
        ip=$(nmcli -g IP4.ADDRESS device show "$dev" | head -1)
        speed=$(nmcli -g CAPABILITIES.SPEED device show "$dev")
        freq=
        vpn=Unknown
        if types=$(nmcli -g TYPE connection show --active); then
            vpn="No active VPN detected"
            if grep -Eq "^(vpn|wireguard)$" <<< "$types"; then
                vpn="VPN active"
            elif grep -qx tun <<< "$types"; then
                vpn="Tunnel active"
            fi
        fi
        if [[ $2 == wifi ]]; then
            freq=$(nmcli -t -f IN-USE,FREQ device wifi list ifname "$dev" --rescan no | awk -F: '$1=="*" {print $2; exit}')
        fi
    fi
    read -r time rest < /proc/uptime
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$time" "$(<"$base/rx_bytes")" "$(<"$base/tx_bytes")" "${ip%/*}" "$freq" "$speed" "$vpn"
    sleep 1
done
