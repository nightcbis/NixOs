@load "time"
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
        # MemAvailable includes memory the kernel can reclaim without swapping.
        ram = available = -1
        while ((getline < "/proc/meminfo") > 0) {
            if ($1 == "MemTotal:") ram = $2
            if ($1 == "MemAvailable:") { available = $2; break }
        }
        close("/proc/meminfo")
        # Reopen sysfs on every tick. Use the busiest readable GPU on multi-card hosts.
        gpu = -1
        for (i = 1; i < ARGC; i++) {
            path = ARGV[i]
            if ((getline busy < path) > 0 && busy ~ /^[0-9]+$/ && busy + 0 <= 100 && busy + 0 > gpu)
                gpu = busy + 0
            close(path)
        }
        printf "%s %2d%%\t%s\t%s\t%d\n", graph, avg, ram, available, gpu
        fflush()
        sleep(1)
    }
}
