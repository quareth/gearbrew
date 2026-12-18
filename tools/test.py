"""Run each addon test in a fresh Lua 5.1 VM, in manifest order."""
from pathlib import Path
import sys
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
INSTALLED = sys.argv[1:] == ["--installed"]
ADDON = (Path.cwd() if INSTALLED else ROOT) / "Gearbrew"


def run(test):
    lua = LuaRuntime(unpack_returned_tuples=True)
    assert lua.eval("_VERSION") == "Lua 5.1"
    ns = lua.table()
    for name in (ADDON / "Gearbrew.toc").read_text().splitlines():
        if name.endswith(".lua") and name != "Bootstrap.lua":
            path = ADDON / name
            lua.compile(path.read_text(), name="@" + name)("Gearbrew", ns)
    lua.compile(test.read_text(), name="@" + str(test))(ns)
    print("PASS", test.name, flush=True)


if __name__ == "__main__":
    args = [] if INSTALLED else sys.argv[1:]
    files = [Path(arg) for arg in args] or sorted((ROOT / "tests").glob("*.lua"))
    if INSTALLED:
        print("Checking the extracted archive", flush=True)
    if not files:
        sys.exit("Missing Lua tests")
    for path in files:
        run(path)
