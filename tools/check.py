"""Validate the exact runtime file set, run all tests, and optionally package it."""
import argparse
from hashlib import sha256
from pathlib import Path
import re
import struct
import subprocess
import sys
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

from lupa.lua51 import LuaRuntime

if __package__:
    from .curseforge import main_version, manifest_patches
    from .sources import TARGET
else:
    from curseforge import main_version, manifest_patches
    from sources import TARGET

ROOT = Path(__file__).resolve().parents[1]
FORBIDDEN = (
    "OnUpdate", "NewTicker", "C_Timer.After", "COMBAT_LOG_EVENT_UNFILTERED",
    "EquipItemByName", "EquipCursorItem", "PickupInventoryItem", "BuyMerchantItem",
    "RollOnLoot", "SendAddonMessage", "SendChatMessage", "loadstring", "CastSpellByName"
)


def require(check, message):
    if not check:
        raise SystemExit(message)


def manifests():
    runtime = LuaRuntime()
    require(runtime.eval("_VERSION") == "Lua 5.1", "Requires Lua 5.1")
    files = []
    version = None
    patches = None
    for folder in ("Gearbrew", "Gearbrew_Catalog"):
        base = ROOT / folder
        toc = base / (folder + ".toc")
        lines = toc.read_text().splitlines()
        meta = dict(line[3:].split(": ", 1) for line in lines if line.startswith("## "))
        supported = manifest_patches(lines, TARGET)
        require(patches is None or patches == supported, f"{folder}: mismatched Forever interfaces")
        patches = supported
        version = version or meta["Version"]
        require(meta["Version"] == version and re.fullmatch(r"\d+\.\d+\.\d+", version), "Version mismatch")
        require(meta.get("Author") and meta.get("Title") and meta.get("Notes"), f"{folder}: missing metadata")
        names = [s for s in lines if s and not s.startswith("#")]
        require(all(re.fullmatch(r"[A-Za-z0-9_]+\.lua", name) for name in names), f"{folder}: unsafe TOC")
        require(sorted(names) == sorted(p.name for p in base.glob("*.lua")), f"{folder}: stale TOC")
        if folder == "Gearbrew":
            require(meta["SavedVariablesPerCharacter"] == "GearbrewDB", "Unexpected storage")
            require(names[0] == "Core.lua" and names[-1] == "Bootstrap.lua", "Invalid load order")
            require(meta.get("IconTexture") == r"Interface\AddOns\Gearbrew\Media\Gearbrew.tga",
                    "Missing Gearbrew icon")
            # Original textures, uncompressed BGRA, bottom-left origin.
            for name, width, height in (("Folio.tga", 512, 256), ("Gearbrew.tga", 128, 128)):
                art = base / "Media" / name
                data = art.read_bytes()
                require(len(data) == 18 + width * height * 4 and data[:3] == bytes((0, 0, 2))
                        and struct.unpack_from("<HHBB", data, 12) == (width, height, 32, 8),
                        f"Invalid {name} format or dimensions")
                files.append(art)
        else:
            require(meta.get("LoadOnDemand") == "1", "Catalog must load on demand")
        files.append(toc)
        for name in names:
            path = base / name
            code = path.read_text()
            runtime.compile(code, name="@" + str(path))
            if folder == "Gearbrew":
                for call in FORBIDDEN:
                    require(not re.search(r'\b' + re.escape(call) + r'\b', code), f"{name}: review {call}")
            files.append(path)
    return version, files


def package_files(paths):
    # Never walk the checkout. Only ship the manifests, their Lua files,
    # approved art, the player guide and the complete attribution notices.
    files = {p.relative_to(ROOT).as_posix(): p for p in paths}
    for name in ("LICENSE", "docs/player.md", "docs/credits.md"):
        files["Gearbrew/" + name] = ROOT / name
    require(len(files) == len({k.casefold() for k in files}), "Case-insensitive path collision")
    for name, path in files.items():
        require(path.resolve() == path and path.is_file(), f"Missing or linked file: {name}")
        require(name == "Gearbrew/LICENSE" or re.fullmatch(
            r"(Gearbrew|Gearbrew_Catalog)/(\w+\.(lua|toc)|Media/\w+\.tga|docs/\w+\.md)", name),
            f"Unexpected package path: {name}")
    return {name: path.read_bytes() for name, path in files.items()}


def write_archive(target, payload):
    with ZipFile(target, "w") as archive:
        for name, data in sorted(payload.items()):
            info = ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            archive.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=9)


def verify_archive(target, payload):
    with ZipFile(target) as archive:
        require(archive.testzip() is None and sorted(archive.namelist()) == sorted(payload),
                "Package manifest mismatch")
        for name, data in payload.items():
            require(archive.read(name) == data, f"Package mismatch: {name}")
        with TemporaryDirectory(prefix="gearbrew-package-") as staging:
            archive.extractall(staging)
            # Resolve addon TOCs and relative loadfile calls from a fresh
            # install. Keep the fixtures outside the shipped package.
            subprocess.run([sys.executable, str(ROOT / "tools/test.py"), "--installed"],
                           cwd=staging, check=True)


def stamp_build(payload, version, number):
    """Stamp the in-memory install files before testing the extracted ZIP."""
    stamped = main_version(version, number)
    for folder in ("Gearbrew", "Gearbrew_Catalog"):
        name = f"{folder}/{folder}.toc"
        original = f"## Version: {version}".encode()
        require(payload[name].splitlines().count(original) == 1, f"Unexpected version in {name}")
        payload[name] = payload[name].replace(original, f"## Version: {stamped}".encode(), 1)
    return stamped


def package(version, paths, main_build=None):
    payload = package_files(paths)
    if main_build is not None:
        version = stamp_build(payload, version, main_build)
    target = ROOT / "dist" / f"Gearbrew-{version}.zip"
    target.parent.mkdir(exist_ok=True)
    # Leave a previously verified archive intact on a failed build.
    with TemporaryDirectory(dir=target.parent) as work:
        candidate = Path(work) / target.name
        write_archive(candidate, payload)
        verify_archive(candidate, payload)
        candidate.replace(target)
    print(f"{target.name}  {sha256(target.read_bytes()).hexdigest()}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--package", action="store_true")
    parser.add_argument("--main-build", metavar="NUMBER", help="Append the main workflow run number to the ZIP and both TOCs")
    args = parser.parse_args()
    if args.main_build is not None and not args.package:
        parser.error("--main-build requires --package")
    version, files = manifests()
    print(f"Lua 5.1 syntax, TOCs and runtime checks passed for {version}", flush=True)
    for command in (["tools/catalog.py", "--check"],
                    ["-m", "unittest", "discover", "-s", "tests", "-v"], ["tools/test.py"]):
        subprocess.run([sys.executable, *command], cwd=ROOT, check=True)
    if args.package:
        package(version, files, args.main_build)
