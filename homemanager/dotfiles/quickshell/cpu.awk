# Calculate usage from deltas, excluding guest time already counted in user time.
BEGIN {
    split("▁ ▂ ▃ ▄ ▅ ▆ ▇ █", bars)
    while (1) {
        graph = ""
        while ((getline < "/proc/stat") > 0 && $1 ~ /^cpu/) {
            total = $2+$3+$4+$5+$6+$7+$8+$9
            idle = $5+$6
            delta = total-last[$1]
            usage = delta ? 100*(1-(idle-rest[$1])/delta) : 0
            last[$1] = total
            rest[$1] = idle
            if ($1 == "cpu") avg = usage
            else if ($1 ~ /^cpu[0-3]$/) graph = graph bars[1+int(usage*0.07)]
        }
        close("/proc/stat")
        printf "%s %2d%%\n", graph, avg
        fflush()
        system("sleep 1")
    }
}
