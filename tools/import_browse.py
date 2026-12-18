"""Build the Equipment search keys and item levels from reviewed Forever inputs."""
import argparse
import json
from pathlib import Path
import re

if __package__:
    from . import catalog, import_eg as eg, import_forever as forever, import_observed as observed, situations
else:
    import catalog
    import import_eg as eg
    import import_forever as forever
    import import_observed as observed
    import situations


def generate(items, simulator, checks, scans):
    """Emit normalized English search terms and sort positions, never display labels."""
    records, names = {}, {}
    for item in items:
        if item.get("kind") == "enchant":
            continue
        key = str(item["id"])
        check = checks[key]
        phase = simulator.get(item["id"])
        if phase:
            name = phase["name"]
            level = phase["scalingOptions"]["0"]["ilvl"]
        else:
            scan = next(data[key] for data in scans if key in data)
            name, level = scan["name"], scan["itemLevel"]
        if check.get("n") != name or key in records or not catalog.positive(level):
            raise ValueError(f"Check item identity and level for {key}")
        # Word order and display punctuation are unnecessary for matching.
        normalized = re.sub("[^a-z0-9]+", " ", name.lower().replace("'", "")).strip()
        names[key] = normalized
        entry = {"words": " ".join(sorted(set(normalized.split()))), "itemLevel": level}
        if phase:
            entry.update(situations.facts(item["id"], phase, check))
        if level != check["il"]:
            # The pinned 71427 hotfix adjusted tier item levels after the comparison.
            if not (phase and check["il"] == 65 and level in (68, 70, 72)
                    and any(r["kind"] == "Raid" for r in item["sources"])):
                raise ValueError(f"Unreviewed level conflict for {key}")
            entry["reportedLevel"] = True
        records[key] = entry
    rank = {name: n for n, name in enumerate(sorted(set(names.values())), 1)}
    for key, entry in records.items():
        entry["nameOrder"] = rank[names[key]]
    return records


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    cache = args.cache.resolve()
    if cache.is_relative_to(eg.ROOT):
        parser.error("Choose a cache outside the checkout")
    if args.fetch:
        cache.mkdir(parents=True, exist_ok=True)
    data = eg.ROOT / "data"
    inputs = {p.stem: json.loads(p.read_bytes()) for p in sorted(data.glob("*.json"))
              if p.stem not in ("coverage", "browse")}
    snapshot, _ = catalog.compile_catalog(inputs)
    sim = json.loads(observed.external(cache, "phase1.json", args.fetch, forever.FILES))
    checks = eg.load(cache, "zen", args.fetch)["items"]
    scans = [eg.load(cache, m + "_scan.enUS", args.fetch)["items"] for m in ("stat", "tooltip")]
    records = generate(snapshot["items"].values(), {w["id"]: w for w in sim["items"]}, checks, scans)
    doc = dict(build=eg.BUILD, provenance=dict(
        owner="Gearbrew contributors, the wowsims team and Efficient Games",
        version=f"{forever.SIM}, {eg.EG}/{eg.REVISION}, {eg.CHECK}", date=eg.sources.DATE,
        url="https://github.com/wowsims/forever/tree/" + forever.SIM.split("/")[-1],
        license="WoWSims software MIT, EG Link observations CC BY 4.0. See docs/credits.md.",
        attribution="WoW Forever Simulator (https://wowsims.com/forever). Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).",
        fields="Search terms and order, item level, base weapon interval and mean damage, target and area bonuses.",
        units="Base item level, seconds per swing, extra points or rating. Damage modifiers in percent.",
        transformations="Normalized names, checked levels, isolated passive bonuses from triggered effects, withheld disputed quantities. See docs/situations.md.",
        restrictions="Use client display names and artwork. No tooltip prose or upstream tables."))
    content = json.dumps(doc, ensure_ascii=False, indent=2)[:-2] + ',\n  "browse": {\n'
    content += ",\n".join(f'    "{k}":' + json.dumps(records[k], separators=(",", ":"))
                          for k in sorted(records, key=int)) + "\n  }\n}\n"
    path = data / "browse.json"
    if args.check:
        if path.read_text() != content:
            raise SystemExit("Stale browse data")
    else:
        path.write_text(content)
    print(len(records), "searchable pieces,", sum(bool(r.get("reportedLevel")) for r in records.values()),
          "reported raid levels")


if __name__ == "__main__":
    main()
