import os
import re
import stat
from pathlib import Path

def repair():
    display = os.environ.get("DISPLAY", "")
    if not re.fullmatch(r":[0-9]+", display):
        return
    target = Path("/tmp/.X11-unix") / ("X" + display[1:])
    source = target.with_name(target.name + "_")
    if os.path.lexists(target) or not source.exists():
        return
    info = source.lstat()
    if info.st_uid != os.getuid() or not stat.S_ISSOCK(info.st_mode):
        return

    # Both original listeners must still belong to the same Xwayland.
    listeners = {}
    for line in Path("/proc/net/unix").read_text().splitlines():
        fields = line.split()
        if len(fields) == 8 and fields[3:6] == ["00010000", "0001", "01"]:
            listeners[fields[7]] = "socket:[" + fields[6] + "]"
    if not all(str(p) in listeners for p in (source, target)):
        return
    for proc in Path("/proc").glob("[0-9]*"):
        try:
            if proc.stat().st_uid != os.getuid() or (proc / "comm").read_text().strip() != "Xwayland":
                continue
            args = (proc / "cmdline").read_bytes().split(b"\0")
            if args[1:2] != [display.encode()]:
                continue
            sockets = {os.readlink(proc / "fd" / os.fsdecode(args[i+1]))
                       for i, arg in enumerate(args[:-1]) if arg == b"-listenfd"}
        except OSError:
            continue
        if all(listeners[str(p)] in sockets for p in (source, target)):
            if not os.path.samestat(info, source.lstat()):
                return
            try:
                os.link(source, target, follow_symlinks=False)
            except FileExistsError:
                return
            print(f"Restored missing {target} from {source} for Xwayland PID {proc.name}")
            return

if __name__ == "__main__":
    repair()
