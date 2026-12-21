"""Merge Luna's managed keys locally, keeping credentials out of the Nix store."""
import fcntl
import json
import os
from pathlib import Path
import sys
import tempfile

from ruamel.yaml import YAML


def merge(current, settings):
    for key, value in settings.items():
        if isinstance(value, dict):
            merge(current.setdefault(key, {}), value)
        else:
            current[key] = value


def configure():
    directory = Path.home() / ".hermes"
    directory.mkdir(mode=0o700, exist_ok=True)
    path = directory / "config.yaml"
    yaml = YAML()
    yaml.preserve_quotes = True
    yaml.width = 4096
    settings = json.loads(Path(sys.argv[1]).read_text())
    with (directory / "config.yaml.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        if path.is_symlink():
            sys.exit("Hermes config is a symlink. Refusing to replace it.")
        original = path.read_bytes() if path.exists() else b""
        config = yaml.load(original) or {}
        # Seed the local route only on a fresh install. Keep later model choices.
        if not config.get("model"):
            config["model"] = settings["initialModel"]
        merge(config, settings["managed"])
        if config == yaml.load(original):
            return
        with tempfile.NamedTemporaryFile(dir=directory, delete=False) as tmp:
            temp = Path(tmp.name)
        try:
            yaml.dump(config, temp)
            if yaml.load(temp) != config:
                sys.exit("Hermes settings failed validation.")
            backup = directory / "config.yaml.before-luna"
            if original and not backup.exists():
                with backup.open("xb") as saved:
                    saved.write(original)
            os.replace(temp, path)
        finally:
            temp.unlink(missing_ok=True)


if __name__ == "__main__":
    os.umask(0o077)
    configure()
