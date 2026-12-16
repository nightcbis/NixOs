# One shared sampler for all monitors. Emit tab-separated fields.
export LC_ALL=C
while true; do
    net=$(nmcli -t -f TYPE,STATE,CONNECTION device status | awk -F: '$2=="connected" && ($1=="wifi" || $1=="ethernet") {print $1 " " $3; exit}')
    bt=$(bluetoothctl devices Connected 2>/dev/null | cut -d' ' -f3- | paste -sd, -)
    if [ -z "$bt" ]; then
        if bluetoothctl show 2>/dev/null | grep -q 'Powered: yes'; then bt=On; else bt=Off; fi
    fi
    battery=
    for bat in /sys/class/power_supply/BAT*; do
        [ -r "$bat/capacity" ] || continue
        battery=$(cat "$bat/capacity")
        state=$(cat "$bat/status")
        break
    done
    printf '%s\t%s\t%s\t%s\n' "${net:-Disconnected}" "$bt" "$battery" "$state"
    sleep 5
done
