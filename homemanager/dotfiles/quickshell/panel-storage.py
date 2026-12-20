"""One read-only sample. UDisks refreshes SMART independently of the panel."""
import json
import subprocess
import time


def read_json(*command):
    return json.loads(subprocess.check_output(command, timeout=5, stderr=subprocess.DEVNULL))


def health(objects, name):
    prefix = "org.freedesktop.UDisks2."
    block = objects.get("/org/freedesktop/UDisks2/block_devices/" + name, {})
    path = block.get(prefix + "Block", {}).get("Drive", {}).get("data")
    drive = objects.get(path, {})
    props = drive.get(prefix + "Drive.Ata") or drive.get(prefix + "NVMe.Controller", {})
    data = {k: v["data"] for k, v in props.items()}
    if not data.get("SmartUpdated") or time.time() - data["SmartUpdated"] > 7200:
        return "Unavailable", None
    temp = data.get("SmartTemperature", 0)
    celsius = round(temp - 273.15) if 200 < temp < 500 else None
    if data.get("SmartFailing") or data.get("SmartCriticalWarning"):
        return "Warning", celsius
    if data.get("SmartFailing") is False or data.get("SmartCriticalWarning") == []:
        return "OK", celsius
    return "Unavailable", celsius


def volumes(device):
    mounts = [m for m in device.get("mountpoints", []) if m and m.startswith("/")]
    if mounts and device.get("fssize"):
        mount = min(mounts, key=len)
        if mount not in ("/boot", "/boot/efi"):
            yield dict(mount=mount, free=round(device["fsavail"] / 2**30, 1),
                       used=int((device["fsuse%"] or "0%").rstrip("%")))
    for child in device.get("children", []):
        yield from volumes(child)


def sample():
    try:
        objects = read_json("busctl", "--system", "--json=short", "call",
                            "org.freedesktop.UDisks2", "/org/freedesktop/UDisks2",
                            "org.freedesktop.DBus.ObjectManager", "GetManagedObjects")["data"][0]
    except (OSError, ValueError, subprocess.SubprocessError, KeyError, IndexError):
        objects = {}
    devices = read_json("lsblk", "-Jb", "-o", "NAME,TYPE,MODEL,MOUNTPOINTS,FSSIZE,FSAVAIL,FSUSE%")
    for disk in devices["blockdevices"]:
        if disk["type"] != "disk" or disk["name"].startswith("zram"):
            continue
        status, temp = health(objects, disk["name"])
        yield dict(name=disk["model"] or disk["name"], status=status, temp=temp,
                   volumes=list(volumes(disk)))


if __name__ == "__main__":
    print(json.dumps(list(sample())))
