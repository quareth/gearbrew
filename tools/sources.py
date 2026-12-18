"""The reviewed Forever target and active source pins, shared by the offline tools."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCK = ROOT / "tools/forever.json"
TARGET = json.loads(LOCK.read_text())
BUILD = TARGET["build"]
DATE = TARGET["date"]
MAX_INPUT = 12 * 1024 * 1024


def revision(name):
    source = TARGET["sources"][name]
    return source["repo"] + "/" + source["commit"]


def single_file(name):
    (path, info), = TARGET["sources"][name]["files"].items()
    return revision(name) + "/" + path, info["sha256"]
