# Battery percentage, state, estimated minutes and watts for all monitors.
export LC_ALL=C
while true; do
    battery= state= minutes= watts=
    for bat in /sys/class/power_supply/BAT*; do
        [ -r "$bat/capacity" ] || continue
        battery=$(<"$bat/capacity")
        state=$(<"$bat/status")
        # Prefer firmware estimates. Otherwise pair microamp-hours with
        # microamps, or microwatt-hours with microwatts.
        read -r minutes watts < <(awk -F= '
            { sub(/^POWER_SUPPLY_/, "", $1); v[$1]=$2 }
            END {
                charging = v["STATUS"] == "Charging"
                current = v["CURRENT_AVG"] ? v["CURRENT_AVG"] : v["CURRENT_NOW"]
                power = v["POWER_AVG"] ? v["POWER_AVG"] : v["POWER_NOW"]
                if (current < 0) current = -current
                if (power < 0) power = -power
                kind = power && ("ENERGY_NOW" in v) ? "ENERGY" : "CHARGE"
                rate = kind == "ENERGY" ? power : current
                if (!power) power = current * v["VOLTAGE_NOW"] / 1000000
                t = charging ? "TIME_TO_FULL" : "TIME_TO_EMPTY"
                seconds = v[t "_AVG"] ? v[t "_AVG"] : v[t "_NOW"]
                now = v[kind "_NOW"]
                full = v[kind "_FULL"]
                if (!seconds && rate && (kind "_NOW" in v)) {
                    amount = charging ? full - now : now
                    # Some firmware reports a different basis for capacity and charge_full.
                    if (charging && full && ("CAPACITY" in v) && (now/full*100 - v["CAPACITY"] > 5 || v["CAPACITY"] - now/full*100 > 5))
                        amount = full * (100 - v["CAPACITY"]) / 100
                    if (amount > 0) seconds = 3600 * amount / rate
                }
                printf "%d %.1f\n", (seconds > 0 && seconds < 604800 ? int(seconds/60 + 0.5) : 0), power/1000000
            }' "$bat/uevent")
        break
    done
    printf '%s\t%s\t%s\t%s\n' "$battery" "$state" "$minutes" "$watts"
    sleep 5
done
