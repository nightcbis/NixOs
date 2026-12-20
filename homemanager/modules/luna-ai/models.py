"""QuickShell's local Ollama catalog. Only 'pull' starts the server."""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import time
import urllib.request

HOME = Path.home()
CONFIG = HOME / ".config/luna-ai/luna.json"
LIBRARY = HOME / ".ollama/models/manifests/registry.ollama.ai/library"
API = "http://127.0.0.1:11434/api/"


def send(**data):
    print(json.dumps(data), flush=True)


def remote(tag):
    name, version = tag.split(":")
    url = f"https://registry.ollama.ai/v2/library/{name}/manifests/{version}"
    try:
        with urllib.request.urlopen(url, timeout=8) as response:
            data = response.read()
        return dict(digest=hashlib.sha256(data).hexdigest(),
                    size=sum(layer["size"] for layer in json.loads(data)["layers"]))
    except (OSError, ValueError, KeyError):
        return None


def local_digest(path):
    if not path.is_file():
        return ""
    data = path.read_bytes()
    # Recent Ollama releases embed the original registry manifest as a layer.
    for layer in json.loads(data)["layers"]:
        if layer["mediaType"] == "application/vnd.docker.distribution.manifest.v2+json":
            return layer["digest"].removeprefix("sha256:")
    return hashlib.sha256(data).hexdigest()


def catalog(models, check):
    rows = []
    for tag, entry in models.items():
        path = LIBRARY.joinpath(*tag.split(":"))
        digest = local_digest(path)
        rows.append(dict(tag=tag, name=entry["name"], digest=digest))
    if check:
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            send(rows=rows, registry=dict(zip(models, pool.map(remote, models))))
    else:
        send(rows=rows)


def pull(tag):
    subprocess.run(["systemctl", "--user", "start", "luna-ai.service"], check=True)
    for _ in range(40):
        try:
            with urllib.request.urlopen(API + "version", timeout=1):
                break
        except OSError:
            time.sleep(.25)
    else:
        raise RuntimeError("Ollama did not start")
    body = json.dumps({"model": tag, "stream": True}).encode()
    req = urllib.request.Request(API + "pull", body, {"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=180) as stream:
        for line in stream:
            event = json.loads(line)
            if "error" in event:
                raise RuntimeError(event["error"])
            status = event["status"]
            if event.get("total"):
                status = f'{event.get("completed", 0)/1e9:.2f} / {event["total"]/1e9:.2f} GB'
            send(progress=status)
            if status == "success":
                return
    raise RuntimeError("Transfer interrupted")


def main(args):
    models = json.loads(CONFIG.read_text())["provider"]["ollama"]["models"]
    if not all(re.fullmatch(r"[a-z0-9][a-z0-9.-]*:[A-Za-z0-9_][A-Za-z0-9_.-]*", t) for t in models):
        raise ValueError("Invalid local model tag")
    if args in (["list"], ["check"]):
        catalog(models, args == ["check"])
    elif len(args) == 2 and args[0] == "pull" and args[1] in models:
        pull(args[1])
    else:
        raise ValueError("Select a configured model")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except Exception as exc:
        send(error=str(exc))
        sys.exit(1)
