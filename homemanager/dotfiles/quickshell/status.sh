export LC_ALL=C
# The CPU drawer requests this stream only while GameMode is active.
if [[ $1 == gaming ]]; then
    shopt -s nullglob
    steam_name() {
        local library manifest
        while IFS= read -r library; do
            manifest=$library/steamapps/appmanifest_$1.acf
            [[ -r $manifest ]] || continue
            awk -F'"' '$2=="name" {print $4; exit}' "$manifest"
            return
        done < <(awk -F'"' '$2=="path" {print $4}' "$HOME/.steam/steam/steamapps/libraryfolders.vdf" 2>/dev/null)
    }
    while true; do
        stats= clients= fps=
        for gpu in /sys/class/drm/card[0-9]*/device; do
            [[ -r $gpu/gpu_busy_percent ]] || continue
            stats="GPU $(<"$gpu/gpu_busy_percent")%"
            if [[ -r $gpu/mem_info_vram_used && -r $gpu/mem_info_vram_total ]]; then
                stats+="  ·  VRAM $(awk -v used="$(<"$gpu/mem_info_vram_used")" -v total="$(<"$gpu/mem_info_vram_total")" 'BEGIN {printf "%.1f / %.1f GiB", used/2^30, total/2^30}')"
            fi
            break
        done
        games=$(busctl --user --auto-start=no call com.feralinteractive.GameMode /com/feralinteractive/GameMode com.feralinteractive.GameMode ListGames 2>/dev/null)
        # Steam registers multiple launcher processes for one game.
        declare -A seen=()
        for word in $games; do
            [[ $word =~ /Games/([0-9]+) ]] || continue
            pid=${BASH_REMATCH[1]}
            IFS= read -r name 2>/dev/null < "/proc/$pid/comm" || continue
            if [[ -r /proc/$pid/cgroup && $(<"/proc/$pid/cgroup") =~ app-steam-app([0-9]+)- ]]; then
                app=${BASH_REMATCH[1]}
                [[ ${seen[$app]} ]] && continue
                seen[$app]=1
                name=$(steam_name "$app")
                name=${name:-Steam app $app}
            fi
            clients+="${clients:+, }$name"
        done
        # MangoHud CSV logging is optional. Never display a stale session.
        newest=
        for log in "${MANGOHUD_OUTPUT_FOLDER:-$HOME/MangoHud}"/*.csv; do
            [[ -f $log && $log -nt $newest ]] && newest=$log
        done
        if [[ -n $newest ]] && (( EPOCHSECONDS - $(stat -c %Y "$newest") <= 4 )) &&
            head -n 5 "$newest" | grep -qi '^fps,'; then
            fps=$(tail -n 1 "$newest" | awk -F, '$1 ~ /^[0-9]+([.][0-9]+)?$/ {printf "%.0f FPS", $1}')
        fi
        printf '%s\t%s\t%s\n' "$stats" "${clients//$'\t'/ }" "$fps"
        sleep 2
    done
fi

# Battery percentage, state, estimated minutes and watts for all monitors.
while true; do
    battery= state= minutes= watts= design= full= cycles= unit= remaining=
    for bat in /sys/class/power_supply/BAT*; do
        [ -r "$bat/capacity" ] || continue
        battery=$(<"$bat/capacity")
        [[ -r $bat/cycle_count ]] && cycles=$(<"$bat/cycle_count")
        kind=charge unit=mAh
        if [[ -r $bat/energy_full ]]; then kind=energy unit=Wh; fi
        [[ -r $bat/$kind"_full_design" ]] && design=$(cat "$bat/$kind"_full_design)
        [[ -r $bat/$kind"_full" ]] && full=$(cat "$bat/$kind"_full)
        [[ -r $bat/$kind"_now" ]] && remaining=$(cat "$bat/$kind"_now)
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
    recording=0
    pgrep -x "wf-recorder|wl-screenrec|gpu-screen-reco" >/dev/null 2>&1 && recording=1
    ollama=0
    if [[ -e "$HOME/.config/systemd/user/luna-ai.service" ]] && systemctl --user is-active --quiet luna-ai.service 2>/dev/null; then
        ollama=1
    fi
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$battery" "$state" "$minutes" "$watts" "$design" "$full" "$cycles" "$unit" "$remaining" "$recording" "$ollama"
    sleep 5
done
