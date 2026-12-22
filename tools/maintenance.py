"""Weekly Forever check. Only the probe needs GitHub metadata. Never publish or edit the checkout."""
import argparse
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from hashlib import sha1, sha256
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
from urllib.request import Request, urlopen

if __package__:
    from . import catalog, sources
else:
    import catalog
    import sources

ROOT = sources.ROOT
DATA = ("eg-link", "routes", "observed", "forever", "browse", "coverage")
CANDIDATE = ("tools/forever.json", "tools/legacy71427.json", "docs/credits.md", "Gearbrew_Catalog/Data.lua",
             *(f"data/{name}.json" for name in DATA))
SHA = re.compile("[a-f0-9]{40}")
BUILD = re.compile(r"\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,8}")


def fetch(url, *, accept=None, limit=sources.MAX_INPUT):
    headers = {"User-Agent": "Gearbrew-catalog-check"}
    if accept:
        headers["Accept"] = accept
        if os.getenv("GH_TOKEN"):
            headers["Authorization"] = "Bearer " + os.environ["GH_TOKEN"]
    with urlopen(Request(url, headers=headers), timeout=15) as response:
        data = response.read(limit + 1)
    if len(data) > limit:
        raise ValueError(f"Oversize response from {url}")
    return data


def upstream(source):
    api = "https://api.github.com/repos/" + source["repo"]
    head = fetch(api + "/commits/HEAD", accept="application/vnd.github.sha").decode().strip()
    if head.startswith("{"):
        head = json.loads(head)["sha"]
    if not SHA.fullmatch(head):
        raise ValueError("Invalid upstream revision for " + source["repo"])
    if head == source["commit"]:
        return head, None
    tree = json.loads(fetch(f"{api}/git/trees/{head}?recursive=1", accept="application/vnd.github+json"))
    if tree["truncated"]:
        raise ValueError("Incomplete file list for " + source["repo"])
    return head, tree["tree"]


def version(build):
    if not BUILD.fullmatch(build):
        raise ValueError("Invalid Forever version")
    return tuple(map(int, build.split(".")))


def probe(target, lookup=upstream):
    """No source file downloads, installs or Lua tests on the no-change path."""
    changes, holds = {}, []
    build = target["build"]
    with ThreadPoolExecutor(max_workers=3) as pool:
        sources_by_name = target["sources"]
        for name, (head, tree) in zip(sources_by_name, pool.map(lookup, sources_by_name.values())):
            if tree is None:
                continue
            src = sources_by_name[name]
            if name == "eg":
                builds = [entry["path"].split("/")[2] for entry in tree
                          if entry["path"].startswith("data/wowf/") and entry["type"] == "tree"
                          and BUILD.fullmatch(entry["path"].split("/")[2])]
                latest = max(builds, key=version, default=build)
                if version(latest) > version(build):
                    holds.append(f"New Forever build {latest} in EG Link. Review APIs, data and mechanics.")
            blobs = {entry["path"]: entry["sha"] for entry in tree
                     if entry["type"] == "blob" and entry["mode"] in ("100644", "100755")}
            notices = {path: blob for path, blob in blobs.items() if
                       re.fullmatch(r"(LICENSE|NOTICE|COPYING|THIRD_PARTY)[^/]*", path, re.I)}
            if notices != src["notices"]:
                holds.append(f"{name} license or notice changed. Review redistribution terms.")
            changed = {}
            for path, pin in src["files"].items():
                blob = blobs.get(path.format(build=build))
                if not blob or not SHA.fullmatch(blob):
                    holds.append(f"{name} input missing or invalid: {path}")
                elif blob != pin["blob"]:
                    changed[path] = blob
            if changed:
                changes[name] = {"commit": head, "files": changed}
    return dict(build=build, changes=changes, holds=holds)


def fingerprint(plan):
    # Upstream docs-only commits do not invalidate a previously checked snapshot.
    files = {name: update["files"] for name, update in plan["changes"].items()}
    h = sha256(json.dumps(files, sort_keys=True).encode())
    for path in [sources.LOCK, ROOT / "tools/legacy71427.json", ROOT / "requirements-dev.txt", ROOT / "README.md", ROOT / "LICENSE",
                 ROOT / "docs/credits.md",
                 ROOT / "Gearbrew/Gearbrew.toc", *sorted((ROOT / "data").glob("*.json")),
                 *sorted((ROOT / "Gearbrew").glob("*.lua")), *sorted((ROOT / "tools").glob("*.py")),
                 *sorted((ROOT / "tests").glob("*.py")), *sorted((ROOT / "tests").glob("*.lua"))]:
        h.update(path.read_bytes())
    return h.hexdigest()


def summary(plan):
    lines = [f"## Gearbrew · Forever {plan['build']}", ""]
    for name, change in plan["changes"].items():
        lines.append(f"- {name} at `{change['commit']}` — " +
                     ", ".join(path.format(build=plan["build"]) for path in change["files"]))
    if plan["holds"]:
        lines += ["", "**Maintainer review required. The compatible build stays pinned.**",
                  *["- " + why for why in plan["holds"]]]
    elif not plan["changes"]:
        lines.append("No watched files changed. No import, tests or package needed.")
    return "\n".join(lines) + "\n"


def candidate_lock(plan, read=fetch):
    """Only accept paths already listed locally. A new digest is a proposal until reviewed."""
    target = json.loads(sources.LOCK.read_text())
    if plan["holds"] or plan["build"] != target["build"] or not plan["changes"]:
        raise ValueError("No eligible same-build changes")
    target["date"] = datetime.now(timezone.utc).date().isoformat()
    inputs = {}
    for name, change in plan["changes"].items():
        source = target["sources"][name]
        commit = change["commit"]
        if not SHA.fullmatch(commit):
            raise ValueError("Invalid upstream revision")
        source["commit"] = commit
        for path, expected in change["files"].items():
            pin = source["files"][path]
            actual = path.format(build=target["build"])
            uri = f"{source['repo']}/{commit}/{actual}"
            raw = read("https://raw.githubusercontent.com/" + uri)
            blob = sha1(b"blob %d\0" % len(raw) + raw).hexdigest()
            if blob != expected:
                raise ValueError(f"Source changed during review: {uri}")
            pin.update(blob=blob, sha256=sha256(raw).hexdigest())
            inputs[uri] = raw
    return target, inputs


def changed_fields(a, b):
    # One new name can shift thousands of alphabetical index ranks.
    fields = (a.keys() | b.keys()) - {"nameOrder", "origin"}
    return sorted(k for k in fields if a.get(k) != b.get(k))


def unplaced_items(previous, current, catalog):
    """Flag new phase-one equipment that still has no clue after all importers ran."""
    def candidates(db):
        return {row["id"] for row in db["items"] if row.get("type") and row.get("phase") == 1
                and row.get("reqLvl", 0) <= 60}

    placed = {row["id"] for row in catalog["items"].values()
              if row.get("kind") != "enchant" and row.get("sources")}
    placed.update(catalog["sourcesById"])
    return sorted(candidates(current) - candidates(previous) - placed)


def impact(before, after, coverage, presets):
    changes = []
    for group, key, kind in catalog.changes(before, after):
        if group == "items" and kind == "changed":
            a, b = before[group][key], after[group][key]
            if not changed_fields(a, b):
                continue
        changes.append((group, key, kind))
    groups = Counter((group, kind) for group, _, kind in changes)
    lines = ["", "### Proposed changelog", "",
             f"{coverage['equipment']:,} equipment records and {coverage['enchants']} enchant choices.", "",
             "| Records | Added | Changed | Removed |", "| --- | ---: | ---: | ---: |"]
    for group in ("items", "sets", "sourcesById"):
        counts = [str(groups[group, k]) for k in ("added", "changed", "removed")]
        lines.append(f"| {group} | " + " | ".join(counts) + " |")
    touched = {key for group, key, _ in changes if group == "sourcesById"}
    sets = {key for group, key, _ in changes if group == "sets"}
    keys = {key for group, key, _ in changes if group == "items"}
    for snap in (before, after):
        touched.update(item["id"] for key, item in snap["items"].items()
                       if key in keys or item.get("set") in sets)
    affected = [name for name, ids in presets if touched.intersection(ids)]
    lines += ["", f"Presets to review ({len(affected)}): " + (", ".join(affected) or "none"),
              "", "Current coverage gaps — " + ", ".join(f"{key}: {len(coverage[key])}" for key in
                   ("conflicts", "missingRoutes", "unknownFields", "unresolvedInteractions")),
              "", "Item records include enchant choices. Index renumbering and internal origin changes are excluded.",
              "Check the source revisions, licenses and affected presets before merging. Live testing is still required."]
    if "situationalEquipment" in coverage:
        lines += ["", f"{coverage['situationalEquipment']} items with situational bonuses. "
                  f"{len(coverage['situationalUnknowns'])} have disputed amounts. "
                  "Review spell and set changes against docs/situations.md."]
    return changes, "\n".join(lines) + "\n"


def presets():
    from lupa.lua51 import LuaRuntime
    lua = LuaRuntime()
    g = lua.table()
    lua.execute((ROOT / "Gearbrew/Outfits.lua").read_text(), "Gearbrew", g)
    for cls, outfits in sorted(g.outfits.items()):
        for outfit in outfits.values():
            yield f"{cls} {outfit.role} / {outfit.name}", set(outfit["items"].values()) - {0}
    lua.execute((ROOT / "Gearbrew/Situations.lua").read_text(), "Gearbrew", g)
    for preset in g.Situations.presets.values():
        yield preset.name, {item for group in preset.groups.values() for item in group.values()}


def stage(work, target, inputs, cache):
    for directory in ("Gearbrew", "Gearbrew_Catalog", "tools", "tests", "docs", "data", "release"):
        shutil.copytree(ROOT / directory, work / directory, ignore=shutil.ignore_patterns("__pycache__"))
    for name in ("requirements-dev.txt", "Gearbrew-v1.md", "README.md", "LICENSE"):
        shutil.copyfile(ROOT / name, work / name)
    (work / "tools/forever.json").write_text(json.dumps(target, indent=2) + "\n")
    # Keep old observations and the hand-reviewed parts of the catalog pinned.
    # The credits retain their original citations alongside the candidate pins.
    credits = work / "docs/credits.md"
    header = "## Active catalog revisions"
    base = credits.read_text().split("\n" + header)[0].rstrip()
    base = base.replace("This selection was reviewed on", "The original selection was reviewed on")
    base = base.replace("Gearbrew matches ", "The original selection matched ")
    revisions = [header, "", f"Candidate snapshot for {target['build']} generated {target['date']}.",
                 "Earlier revisions above document the original selections and historical comparisons.", ""]
    for src in target["sources"].values():
        repo, commit = src["repo"], src["commit"]
        revisions.append(f"- [{repo} {commit[:10]}](https://github.com/{repo}/tree/{commit})")
    credits.write_text(base + "\n\n" + "\n".join(revisions) + "\n")
    filenames = {"comparison": "zen.json", "recipes": "recipe", "tier": "tier1.lua",
                 "simulator": "phase1.json", "loot": "forever-loot.json"}
    for name, src in target["sources"].items():
        for path in src["files"]:
            uri = f"{src['repo']}/{src['commit']}/" + path.format(build=target["build"])
            if uri in inputs:
                (cache / filenames.get(name, Path(path).name)).write_bytes(inputs[uri])
    for importer in ("eg", "routes", "observed", "forever", "browse"):
        subprocess.run([sys.executable, f"tools/import_{importer}.py", str(cache), "--fetch"],
                       cwd=work, check=True)


def prepare(plan, out, read=fetch, cache=None):
    """Use a disposable source copy. Expose only validated paths on success."""
    out.mkdir(exist_ok=False, parents=True)
    report = out / "report.md"
    report.write_text(summary(plan))
    target, inputs = candidate_lock(plan, read)
    with TemporaryDirectory(prefix="gearbrew-review-") as folder:
        work = Path(folder) / "source"
        temp = Path(folder) / "cache"
        if cache:
            shutil.copytree(cache, temp)
        else:
            temp.mkdir()
        stage(work, target, inputs, temp)
        old, _ = catalog.read(ROOT / "data")
        new, coverage = catalog.read(work / "data")
        comparison = json.loads((temp / "zen.json").read_bytes())["items"]
        disputed = {item["id"] for item in new["items"].values() if "itemLevel" in item
                    and item["itemLevel"] != comparison[str(item["id"])]["il"]}
        if sorted(disputed) != coverage["reportedItemLevels"]:
            raise ValueError("Reported item levels disagree with the independent comparison")
        changes, note = impact(old, new, coverage, presets())
        if "simulator" in plan["changes"]:
            # Only a simulator update needs its previous snapshot. Keep new
            # IDs visible for review even if validation excluded every one.
            uri, expected = sources.single_file("simulator")
            previous = read("https://raw.githubusercontent.com/" + uri)
            if sha256(previous).hexdigest() != expected:
                raise ValueError("Unverified previous simulator snapshot")
            missing = unplaced_items(json.loads(previous), json.loads((temp / "phase1.json").read_bytes()), new)
            if missing:
                note += (f"\nNew equipment candidates without a supported source ({len(missing)})\n\n"
                         + ", ".join(map(str, missing)) + "\n\n"
                         "Review identity, hotfix status and acquisition before adding a source.\n")
        report.write_text(summary(plan) + note)
        if not changes:
            with report.open("a") as stream:
                stream.write("\nNo material catalog change. Tests and packaging skipped.\n")
            return
        with (out / "changes.txt").open("w") as stream:
            for group, key, kind in changes:
                fields = ""
                if group == "items" and kind == "changed":
                    a, b = old[group][key], new[group][key]
                    fields = " " + ", ".join(changed_fields(a, b))
                stream.write(f"{group} {key} {kind}{fields}\n")
        # Recompute the reverse diff from the previous checkout only after
        # material changes. The frozen client must keep its exact contents.
        subprocess.run([sys.executable, "tools/legacy.py", str(ROOT / "data")], cwd=work, check=True)
        subprocess.run([sys.executable, "tools/catalog.py"], cwd=work, check=True)
        subprocess.run([sys.executable, "tools/check.py", "--package"], cwd=work, check=True)
        for name in CANDIDATE:
            dest = out / "review" / name
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(work / name, dest)
        package, = (work / "dist").glob("Gearbrew-*.zip")
        shutil.copyfile(package, out / f"{package.stem}-candidate.zip")
        with report.open("a") as stream:
            stream.write("\nOffline checks passed. The test ZIP retains the current addon version. "
                         "Review the changes and assign a release version separately.\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    watch = commands.add_parser("probe", help="Compare provider revisions and watched file identities")
    watch.add_argument("plan", type=Path)
    refresh = commands.add_parser("prepare", help="Build a same-client candidate in isolation")
    refresh.add_argument("plan", type=Path)
    refresh.add_argument("output", type=Path)
    args = parser.parse_args()
    if args.command == "probe":
        plan = probe(sources.TARGET)
        args.plan.write_text(json.dumps(plan, indent=2) + "\n")
        print(summary(plan))
        if plan["holds"]:
            raise SystemExit("Maintainer review required. No build compatibility was changed.")
        if plan["changes"] and os.getenv("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a") as output:
                output.write("key=" + fingerprint(plan) + "\n")
    else:
        prepare(json.loads(args.plan.read_text()), args.output)


if __name__ == "__main__":
    main()
