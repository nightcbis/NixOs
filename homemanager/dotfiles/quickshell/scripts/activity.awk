@load "time"
# Sample only while the drawer is visible. Group processes by executable
# name, and report their share of total CPU capacity across all cores.
function sample(    cmd,line,pid,name,key,ticks,fields,i,total) {
    delete usage
    getline line < "/proc/stat"
    close("/proc/stat")
    split(line, fields)
    for (i=2; i<=9; i++) total += fields[i]
    cmd = "cat /proc/[0-9]*/stat 2>/dev/null"
    while ((cmd | getline line) > 0) {
        if (!match(line, /^([0-9]+) \((.*)\) /, fields)) continue
        pid = fields[1]
        name = fields[2]
        split(substr(line, RLENGTH+1), fields)
        key = pid ":" fields[20]
        ticks = fields[12] + fields[13]
        if ((key in previous) && ticks > previous[key]) usage[name] += ticks - previous[key]
        nextTicks[key] = ticks
    }
    close(cmd)
    delete previous
    for (key in nextTicks) previous[key] = nextTicks[key]
    delete nextTicks
    if (last && total > last) {
        n = asorti(usage, names, "@val_num_desc")
        for (i=1; i<=3; i++) {
            name = names[i]
            if (i<=n) printf "%s\t%.1f", name, 100*usage[name]/(total-last)
            printf "%s", i==3 ? "\n" : "\t"
        }
        fflush()
    }
    last = total
}
BEGIN {
    sample()
    while (1) {
        sleep(2)
        sample()
    }
}
