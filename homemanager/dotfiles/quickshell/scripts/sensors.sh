#!/usr/bin/env bash
# Temperatures are millidegrees. Prefer the GPU edge sensor over the hotspot.
shopt -s nullglob
while true; do
    cpu='' gpu=''
    for sensor in /sys/class/hwmon/hwmon*; do
        case $(<"$sensor/name") in
            k10temp|coretemp|zenpower)
                [[ -r $sensor/temp1_input ]] && cpu=$(<"$sensor/temp1_input") ;;
            amdgpu|nouveau|i915|xe|nvidia|radeon)
                [[ -r $sensor/temp1_input ]] && gpu=$(<"$sensor/temp1_input") ;;
            applesmc)
                for label in "$sensor"/temp*_label; do
                    case $(<"$label") in
                        TCGC|TG0D) [[ -r ${label%label}input ]] && gpu=$(<"${label%label}input") ;;
                    esac
                done ;;
        esac
    done
    if [[ -z $gpu ]] && command -v nvidia-smi >/dev/null; then
        temp=$(timeout 2 nvidia-smi --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null | head -1)
        [[ $temp =~ ^[0-9]+$ ]] && gpu=$((temp*1000))
    fi
    printf '%s\t%s\n' "${cpu:--1}" "${gpu:--1}"
    sleep 3
done
