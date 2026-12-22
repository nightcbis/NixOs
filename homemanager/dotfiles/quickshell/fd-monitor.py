"""Observe the installed bar independently. Never launch or signal Quickshell."""
from collections import Counter
from datetime import datetime
import logging
from logging.handlers import RotatingFileHandler
import os
from pathlib import Path
import resource
import select
import subprocess
import sys
import time

home = Path.home()
config = Path(os.getenv("XDG_CONFIG_HOME", home / ".config")) / "quickshell/shell.qml"
instances = Path(os.environ["XDG_RUNTIME_DIR"]) / "quickshell/by-pid"
state = Path(os.getenv("XDG_STATE_HOME", home / ".local/state")) / "quickshell"


def discover():
    # Quickshell leaves stale by-pid links behind and previews have separate configs.
    for link in instances.glob("[0-9]*"):
        try:
            proc = Path("/proc") / link.name
            if "quickshell" not in (proc / "exe").readlink().name:
                continue
            log = link.resolve(strict=True) / "log.log"
            with log.open("rb") as stream:
                if f'Launching config: "{config}"'.encode() in stream.read(65536):
                    return int(link.name), log
        except OSError:
            continue
    return None


def sample(pid):
    proc = Path("/proc") / str(pid)
    limit = resource.prlimit(pid, resource.RLIMIT_NOFILE)[0]
    kinds = Counter()
    for entry in (proc / "fd").iterdir():
        try:
            target = os.readlink(entry)
        except FileNotFoundError:
            continue
        if target.startswith(("pipe:", "socket:")):
            kind = target.split(":")[0]
        elif target.startswith("anon_inode:"):
            kind = target.removeprefix("anon_inode:")
        else:
            kind = "file"
        kinds[kind] += 1
    rss = (proc / "statm").read_text().split()[1]
    started = int((proc / "stat").read_text().rsplit(")", 1)[1].split()[19])
    uptime = time.clock_gettime(time.CLOCK_BOOTTIME) - started / os.sysconf("SC_CLK_TCK")
    count = kinds.total()
    high = limit > 0 and count >= 0.7 * limit
    logging.info("pid=%d fd=%d/%d rss_KiB=%d uptime_s=%d %s%s", pid, count, limit,
                 int(rss) * os.sysconf("SC_PAGE_SIZE") // 1024, uptime,
                 "HIGH " if high else "", dict(kinds))
    return 5 if high else 60


def report_exit(pid, log):
    when = datetime.now().astimezone().isoformat(timespec="seconds")
    try:
        with log.open("rb") as stream:
            stream.seek(max(0, os.fstat(stream.fileno()).st_size - 16384))
            tail = stream.read()
    except OSError:
        tail = b""
    requested = b"Exiting due to IPC request" in tail
    exhausted = b"Too many open files" in tail
    logging.info("exit pid=%d requested=%s fd_exhaustion=%s instance=%s",
                 pid, requested, exhausted, log.parent.name)
    if not requested:
        message = f"Stopped at {when} (PID {pid})."
        if exhausted:
            message += " The log reported too many open files."
        try:
            subprocess.run([sys.argv[1], "-u", "critical", "Quickshell stopped", message],
                           timeout=5, check=True)
        except (OSError, subprocess.SubprocessError):
            logging.warning("Desktop notification failed")


def watch(pid, log):
    # A pidfd signals exit immediately, even between samples or after PID reuse.
    fd = os.pidfd_open(pid)
    try:
        poller = select.poll()
        poller.register(fd, select.POLLIN)
        logging.info("watching pid=%d instance=%s", pid, log.parent.name)
        while not poller.poll(0):
            try:
                delay = sample(pid)
            except OSError as error:
                logging.warning("sample pid=%d failed: %s", pid, error)
                delay = 5
            if poller.poll(delay * 1000):
                break
        report_exit(pid, log)
    finally:
        os.close(fd)


if __name__ == "__main__":
    state.mkdir(parents=True, exist_ok=True)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(message)s",
                        handlers=[RotatingFileHandler(state / "fd-monitor.log",
                                                      maxBytes=2**20, backupCount=4)])
    logging.info("monitor ready, waiting for %s", config)
    while True:
        instance = discover()
        if instance:
            try:
                watch(*instance)
            except OSError as error:
                logging.warning("Cannot watch process: %s", error)
        time.sleep(2)
