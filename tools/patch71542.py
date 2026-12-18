"""Reconcile existing Forever items on 71542 while the acquisition feed is still on 71427."""
import argparse
from copy import deepcopy
import json
from pathlib import Path

if __package__:
    from . import import_observed, situations, sources
else:
    import import_observed
    import situations
    import sources

OUTPUT = sources.ROOT / "tools/patch71542.json"
FILES = {
    "simulator-new.json": ("wowsims/forever/50a41dde69561c2b34c49141a60b592b0ccd10bb/assets/database/db.json",
                           "996a4ab1fe03b2569857fa76643cd8bb36b2f4a343bffee3fe479d142b25c716"),
    "zen-new.json": ("KennoBe/Zenial-Gear-Data/537cb80bef54b49131235bad91a63ce5c846a233/data/gear.json",
                     "3293dd43c4ed5831a5f0d10685ed6455856959293a4e9f50153603169f9c8e7f"),
    "zen-old.json": ("KennoBe/Zenial-Gear-Data/516e03ad1c775226994972b71effb7327cefa791/data/gear.json",
                     "53ee3c60e8df1a1c2bc4d86c55f77645e2fba9c35a854ef79f02877ec8c6862f"),
}


def reconcile(base, simulator, current, earlier):
    if base["build"] != earlier["game"] or current["game"] != "1.60.1.71542":
        raise ValueError("Check the two Forever revisions")
    sim = {str(row["id"]): row for row in simulator["items"]}
    changes = {}
    for key, row in sorted(base["items"].items()):
        if row.get("kind") == "enchant":
            continue
        num = str(row["id"])
        check = current["items"][num]
        if check == earlier["items"][num] or row["origin"] != "forever":
            continue
        phase = sim[num]
        props = phase["scalingOptions"]["0"]
        if (phase["name"] != check["n"] or props["ilvl"] != check["il"]
                or check.get("ra") or check.get("e") or phase.get("phase") != 1):
            raise ValueError(f"Check identity or scaling of {key}")
        # Keep acquisition, eligibility and non-numeric effects unchanged.
        # Only a previously indexed stat can be confirmed by this review.
        stats, unknown, _ = import_observed.properties(props.get("stats", {}), check)
        if not (row["stats"].keys() <= stats.keys() <= row["stats"].keys() | row.get("statHints", {}).keys()):
            raise ValueError(f"Review changed stat membership of {key}")
        fields = situations.facts(row["id"], phase, check)
        fields.update(stats=stats, itemLevel=props["ilvl"])
        if row.get("reportedLevel"):
            fields["reportedLevel"] = None
        for field in ("unknown", "statHints"):
            if field in row:
                fields[field] = {k: True for k in row[field] if k not in stats} or None
        if not unknown.keys() <= row.get("unknown", {}).keys():
            raise ValueError(f"New disputed field on {key}")
        changes[key] = {k: v for k, v in fields.items() if v != row.get(k)}
    return {k: v for k, v in changes.items() if v}


def emit(base, lua, indexes, properties):
    """Build changed postings offline. Keep the 71427 catalog intact on older clients."""
    changes = json.loads(OUTPUT.read_bytes())
    items = base["items"].copy()
    lines = ["-- 71542 client corrections. Source pins and checks in tools/patch71542.py.",
             "function GearbrewCatalog:apply71542()", "  local item"]
    for key, fields in sorted(changes.items()):
        row = items[key] = deepcopy(items[key])
        lines.append(f"  item = self.items[{lua(key)}]")
        for name, value in sorted(fields.items()):
            if name not in ("stats", "statHints", "unknown", "itemLevel", "reportedLevel",
                            "interval", "weaponMean", "situations"):
                raise ValueError(f"Unexpected patch field {name}")
            if value is None:
                del row[name]
            else:
                row[name] = value
            literal = "nil" if value is None else lua(value)
            lines.append(f"  item.{name} = {literal}")
        properties(row)
        if not situations.valid(row):
            raise ValueError(f"Invalid target or area change on {key}")
    # Reuse the normal index builder, including its precomputed suggestion runs.
    updated = indexes(items, base["sets"])
    for group, values in updated.items():
        old = base["index"][group]
        if old == values:
            continue
        if group not in ("stat", "slot", "statSimple", "runs") or old.keys() - values.keys():
            raise ValueError(f"Review the {group} index for 71542")
        for field, value in sorted(values.items()):
            if old.get(field) != value:
                lines.append(f"  self.index.{group}[{lua(field)}] = {lua(value)}")
    return lines + ["end"]


if __name__ == "__main__":
    import catalog
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    cache = args.cache.resolve()
    if cache.is_relative_to(sources.ROOT):
        parser.error("Choose a cache outside the repository")
    cache.mkdir(parents=True, exist_ok=True)
    inputs = [json.loads(import_observed.external(cache, name, args.fetch, FILES)) for name in FILES]
    base, _ = catalog.read(sources.ROOT / "data")
    changes = reconcile(base, *inputs)
    content = "{\n" + ",\n".join(f'  "{k}":' + json.dumps(v, sort_keys=True, separators=(",", ":"))
                                   for k, v in sorted(changes.items())) + "\n}\n"
    if args.check:
        if OUTPUT.read_text() != content:
            raise SystemExit("Stale 71542 corrections")
    else:
        OUTPUT.write_text(content)
    print(len(changes), "reviewed 71542 items")
