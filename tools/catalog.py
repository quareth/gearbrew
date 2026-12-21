"""Build the offline Forever snapshot. No network or client data access."""

import argparse
import datetime
import json
import math
import re
from collections import Counter, defaultdict
from copy import deepcopy
from pathlib import Path

if __package__:
    from .sources import BUILD, ROOT
    from . import situations
else:
    from sources import BUILD, ROOT
    import situations
KINDS = {"Dungeon", "Raid", "Quest", "Craft", "Vendor", "Reputation", "PvP", "World", "Trade"}
PROVENANCE = ("owner", "url", "version", "date", "license", "attribution",
              "transformations", "fields", "units", "restrictions")


def require(ok, message):
    if not ok:
        raise ValueError(message)


def positive(n):
    return type(n) is int and 0 < n < 2**53


def text(s):
    return isinstance(s, str) and s.strip() and "\0" not in s


def route(source):
    """Do not infer a probability or sum counts across overlapping providers."""
    s = dict(source)
    require(s.get("kind") in KINDS and text(s.get("label")), "invalid source clue")
    require(s.get("faction") in (None, "Alliance", "Horde"), "invalid source faction")
    require("percent" not in s, "supply rate and unit before normalization")
    if "rate" in s:
        rate, unit = s.pop("rate"), s.pop("unit", None)
        require(type(rate) in (int, float) and unit in ("fraction", "percent"), "invalid rate unit")
        percent = rate * 100 if unit == "fraction" else rate
        require(0 <= percent <= 100, "rate outside 0..100%")
        if (s.pop("publishRate", False) is True and s.get("estimated") is False
                and positive(s.get("samples")) and text(s.get("period"))):
            s["percent"] = percent
    return s


def merge_route(clues, candidate, item_id, report):
    """A second witness to a route cannot establish sample independence."""
    for old in clues:
        if not all(old.get(k) == candidate.get(k) for k in ("kind", "label", "questID", "uiMapID")):
            continue
        if old != candidate and ("percent" in old or "percent" in candidate):
            detail = {"id": item_id, "route": old["label"], "detail": "overlapping rate evidence"}
            if detail not in report["conflicts"]:
                report["conflicts"].append(detail)
            for field in ("percent", "samples", "period", "estimated"):
                old.pop(field, None)
        return
    clues.append(candidate.copy())


def movement_tag(record):
    """Separate permanent sources from use, proc, zone and mount clues."""
    if record.get("speedMeaning") == "permanentOnFoot":
        record.setdefault("effects", {})["permanentSpeed"] = True
    for cond in record.get("conditionals", []):
        if (cond.get("stat") == "speed" and cond["kind"] in ("equip", "permanent")
                and not any(cond.get(k) for k in ("zone", "activity", "form", "duration"))
                and cond.get("permanent") is not False):
            cond.setdefault("effect", "permanentSpeed")


def properties(record):
    for key, value in record.get("stats", {}).items():
        require(text(key) and type(value) in (float, int) and math.isfinite(value)
                and abs(value) < 2**53, f"invalid stat {key}")
        if key == "speed":
            require(record.get("speedMeaning") == "permanentOnFoot",
                    "speed must explicitly describe permanent on-foot movement")
    for prop in ("effects", "unknown", "statHints"):
        require(all(text(k) and v is True for k, v in record.get(prop, {}).items()),
                f"invalid {prop} flags")
    for key in record.get("statHints", {}):
        require(key in record.get("unknown", {}) and key not in record.get("stats", {}) and key != "speed",
                f"unverified presence must have no quantity: {key}")
    for cond in record.get("conditionals", []):
        require(text(cond.get("kind")), "conditional missing kind")
        if "value" in cond:
            require(text(cond.get("stat")) and type(cond["value"]) in (int, float)
                    and math.isfinite(cond["value"]), "invalid conditional stat")


def indexes(items, sets):
    """Include indirect contributors. Eligibility and effective gains are player-dependent."""
    channels = {"hitRating": ("offHandHit", "rangedHit", "spellHit"),
                "critRating": ("rangedCrit", "spellCrit"),
                "hasteRating": ("rangedHaste", "spellHaste"),
                "expertiseRating": ("offHandExpertise", "rangedExpertise")}
    idx = {k: defaultdict(list) for k in ("stat", "slot", "armorType", "condition", "effect", "source", "class", "situation")}
    complex_stats = set()
    for key, item in items.items():
        slot = item["slot"]
        idx["slot"][slot].append(key)
        if "armorType" in item:
            require(item["armorType"] in ("Cloth", "Leather", "Mail", "Plate"), "invalid armor type")
            idx["armorType"][item["armorType"]].append(key)
        for context in item.get("situations", {}):
            idx["situation"][context].append(key)
        if slot in (11, 13) or item.get("eitherHand") or (
                slot == 16 and item.get("kind") == "enchant" and not item.get("requiresTwoHand")):
            idx["slot"][slot + 1].append(key)
        for kind in {s["kind"] for s in item["sources"]}:
            idx["source"][kind].append(key)
        if "class" in item:
            idx["class"][item["class"]].append(key)
        parts = [item] + sets.get(item.get("set"), [])
        if "enchant" in item:
            parts.append(items[item["enchant"]])
        stats, effects, conditions = set(), set(), set()
        for part in parts:
            # A current stat with a disputed amount can be found, but
            # cannot enter a sorted numeric run or satisfy a minimum.
            for stat in part.get("statHints", {}):
                stats.add(stat)
                if not part.get("attackTypeSpecific"):
                    for channel in channels.get(stat, ()):
                        stats.add(channel+"Rating")
                        complex_stats.add(channel+"Rating")
            for stat, amount in part.get("stats", {}).items():
                stats.add(stat)
                if not part.get("attackTypeSpecific"):
                    for channel in channels.get(stat, ()):
                        stats.add(channel+"Rating")
                        complex_stats.add(channel+"Rating")
                if (len(parts) > 1 or amount < 0 or item.get("kind") == "enchant"
                        or part.get("requiresShield") or stat in part.get("stackGroups", {})):
                    complex_stats.add(stat)
            effects.update(part.get("effects", {}))
            complex_stats.update(part.get("unknown", {}))
            for cond in part.get("conditionals", []):
                conditions.add(cond["kind"])
                if cond.get("stat"):
                    stats.add(cond["stat"])
                    complex_stats.add(cond["stat"])
                if cond.get("effect"):
                    effects.add(cond["effect"])
        # Search for crit also finds printed crit rating. No conversion is implied.
        aliases = {k[:-6] for k in stats if k.endswith("Rating")}
        stats.update(aliases)
        complex_stats.update(aliases)
        for name, values in (("stat", stats), ("effect", effects), ("condition", conditions)):
            for prop in values:
                idx[name][prop].append(key)
    for group in idx.values():
        for keys in group.values():
            keys.sort()
    # Only the two leading Equipment sort fields are static. The player,
    # ownership and eligibility still decide ties at runtime.
    for keys in idx["slot"].values():
        keys.sort(key=lambda k: (-items[k].get("itemLevel", 0), -items[k].get("quality", 0)))
    idx["slotByLevel"] = True
    for stat, keys in idx["stat"].items():
        keys.sort(key=lambda k: -items[k].get("stats", {}).get(stat, -math.inf))
    idx["ranked"] = True
    idx["all"] = sorted(items)
    # A small, contiguous prefilter for all-slot searches. A block can
    # match words from different items. Lua still checks each candidate.
    size = idx["nameBlockSize"] = 32
    idx["nameBlocks"] = []
    for start in range(0, len(items), size):
        words = set()
        for key in idx["all"][start:start + size]:
            row = items[key]
            words.update(row.get("words", "").split())
            words.update(re.findall(r"[a-z0-9]+", row.get("name", "").lower().replace("'", "")))
            if "id" in row:
                words.add(f"#{row['id']}#")
        idx["nameBlocks"].append(" ".join(sorted(words)))
    idx["statSimple"] = {k: True for k in idx["stat"] if k not in complex_stats}
    # Set-only contributors have no printed stat. A high-volume primary
    # posting must not starve them out of the bounded combination pool.
    idx["thresholds"] = {}
    for family in ("stat", "effect"):
        groups = {}
        for prop, posting in idx[family].items():
            pieces = [key for key in posting if items[key].get("set")]
            if pieces:
                groups[prop] = sorted(pieces, key=lambda k: (items[k]["set"], items[k]["slot"], k))
        if groups:
            idx["thresholds"][family] = groups
    # Ordered runs store integer positions into the stat posting, never
    # duplicate item records. A run replaces the same slot under the same
    # wear rules. Interacting items stay in the ordinary evaluator path.
    idx["runs"] = {}
    for stat, posting in idx["stat"].items():
        if len(posting) < 48:
            continue
        groups, other = defaultdict(list), []
        for i, key in enumerate(posting, 1):
            row = items[key]
            if (stat not in row.get("stats", {}) or any(row.get(field) for field in (
                    "kind", "set", "enchant", "unique", "stackGroups", "conditionals",
                    "requiresShield", "effects", "copy", "classes", "races"))):
                other.append(i)
                continue
            fields = ("slot", "twoHand", "eitherHand", "shield", "armorType", "class", "race",
                      "faction", "profession", "proficiency", "usable", "eligibilityUnknown",
                      "professionRank", "requiresDualWield", "requiresWeapon", "available", "boundElsewhere")
            group = tuple(row.get(field) for field in fields) + (
                bool(row.get("prerequisite")), bool(row.get("unresolved")), tuple(sorted(row.get("unknown", {}))),
                stat == "armor" and "agility" in row["stats"])
            groups[group].append(i)
        runs = []
        for group in sorted(groups.values(), key=len, reverse=True):
            if len(group) < 3 or len(runs) >= 64:
                other.extend(group)
                continue
            fields = {k for i in group for k in items[posting[i-1]]["stats"] if k != stat}
            order = sorted(group, key=lambda i: posting[i-1])
            run = {"raw": group, "also": sorted(fields)}
            if order != group:
                run["byKey"] = order
            runs.append(run)
        if runs:
            idx["runs"][stat] = {"groups": runs, "other": sorted(other)}
    return idx


def compile_catalog(inputs, *, build=BUILD):
    items, sets, observations, ids = {}, {}, defaultdict(list), defaultdict(list)
    restrictions = defaultdict(dict)
    for doc in inputs.values():
        for field, entries in doc.get("routeFactions", {}).items():
            require(field in ("questID", "npcID"), "invalid route identity")
            for key, side in entries.items():
                require(side in ("Alliance", "Horde") and positive(int(key)), "invalid route restriction")
                require(restrictions[field].setdefault(int(key), side) == side, "conflicting route restriction")

    def restrict(source):
        clue = route(source)
        for field, mapping in restrictions.items():
            if clue.get(field) in mapping:
                side = mapping[clue[field]]
                require(clue.setdefault("faction", side) == side, "conflicting source faction")
        return clue

    report = {"build": build, "sources": {}, "estimated": [], "conflicts": [], "unsupported": []}
    for source, doc in inputs.items():
        require(doc["build"] == build, f"{source}: wrong Forever build")
        provenance = doc["provenance"]
        for field in PROVENANCE:
            require(text(provenance.get(field)), f"{source}: missing {field}")
        require(provenance["url"].startswith("https://"), f"{source}: invalid source URL")
        datetime.date.fromisoformat(provenance["date"])
        report["sources"][source] = provenance
        if "referenceAudit" in doc:
            report.setdefault("referenceAudit", {})[source] = doc["referenceAudit"]
        report["unsupported"].extend(doc.get("unsupported", []))
        for record in doc.get("acquisitions", []):
            require(positive(record["id"]) and record["sources"], "invalid acquisition")
            for s in record["sources"]:
                merge_route(observations[record["id"]], restrict(s), record["id"], report)
        for name, thresholds in deepcopy(doc.get("sets", {})).items():
            require(text(name) and name not in sets and thresholds, f"duplicate/empty set {name}")
            counts = set()
            for threshold in thresholds:
                n = threshold["count"]
                require(positive(n) and n not in counts, f"bad threshold in {name}")
                counts.add(n)
                movement_tag(threshold)
                properties(threshold)
            sets[name] = thresholds
        for row in doc.get("items", []):
            item = deepcopy(row)
            key = item["key"]
            require(text(key) and key not in items, f"duplicate or invalid item key {key}")
            status = item.pop("status")
            if status in ("estimated", "conflict"):
                report["estimated" if status == "estimated" else "conflicts"].append(
                    {"source": source, "key": key, "detail": item["reason"]})
                continue
            require(status == "verified", f"unknown verification status {key}")
            require(positive(item["id"]) and positive(item["slot"]) and item["slot"] <= 19
                    and item["slot"] not in (12, 14), f"invalid identity or slot {key}")
            level = item.get("level", 0)
            require(not item.get("unreleased") and item.get("available", True) is True
                    and type(level) is int and 0 <= level <= 60,
                    f"unavailable {key}")
            require(not any(k in item for k in ("owned", "copy", "lastSeen")),
                    "ownership cannot be imported")
            require(item.get("faction") in (None, "Alliance", "Horde"), f"invalid faction {key}")
            if item.get("eitherHand") or item.get("twoHand"):
                require(item["slot"] == 16 and not (item.get("eitherHand") and item.get("twoHand")),
                        f"invalid hands {key}")
            movement_tag(item)
            properties(item)
            item["origin"] = source
            item["sources"] = []
            for s in row.get("sources", []):
                merge_route(item["sources"], restrict(s), item["id"], report)
            items[key] = item
            if item.get("kind") != "enchant":
                ids[item["id"]].append(key)
    identities = set()
    for key, item in items.items():
        identity = (item.get("kind", "item"), item["id"], item.get("variant"), item.get("enchant"))
        require(identity not in identities, f"duplicate identity {key}")
        identities.add(identity)
        require("set" not in item or item["set"] in sets, f"unknown set on {key}")
        if "enchant" in item:
            enchant = items.get(item["enchant"])
            require(enchant and enchant.get("kind") == "enchant" and "enchant" not in enchant
                    and enchant["slot"] == item["slot"], f"invalid enchant on {key}")
        if item.get("kind") != "enchant":
            for s in observations.get(item["id"], []):
                merge_route(item["sources"], s, item["id"], report)
            sides = {s.get("faction") for s in item["sources"]}
            if len(sides) == 1 and None not in sides:
                item["routeFaction"] = sides.pop()
    if "browse" in inputs:
        browse = inputs["browse"]["browse"]
        require(set(browse) == {str(k) for k in ids}, "Stale Equipment search data")
        for item_id, keys in ids.items():
            fields = browse[str(item_id)]
            require(set(fields) <= {"words", "nameOrder", "itemLevel", "reportedLevel", "situations", "interval", "weaponMean"}
                    and situations.valid(fields)
                    and text(fields.get("words")) and positive(fields.get("nameOrder"))
                    and positive(fields.get("itemLevel")) and fields.get("reportedLevel", True) is True,
                    f"invalid Equipment search data for {item_id}")
            for key in keys:
                items[key].update(fields)
        report["searchableEquipment"] = len(browse)
        report["situationalEquipment"] = sum(bool(row.get("situations")) for row in browse.values())
        report["situationalUnknowns"] = sorted(
            int(k) for k, row in browse.items() if any(b.get("unknownAP") or b.get("unknownSpell")
                                                      for b in row.get("situations", {}).values()))
        report["weaponIntervals"] = sum("interval" in row for row in browse.values())
        report["meanWeaponDamage"] = sum("weaponMean" in row for row in browse.values())
        report["reportedItemLevels"] = sorted(int(k) for k, row in browse.items() if row.get("reportedLevel"))
    instances = defaultdict(set)
    for key, item in items.items():
        for clue in item["sources"]:
            if clue.get("instanceID"):
                instances[str(clue["instanceID"])].add(key)
    report.update(equipment=sum(i.get("kind") != "enchant" for i in items.values()),
                  instanceItems={k: len(v) for k, v in instances.items()},
                  statHints=sum(bool(i.get("statHints")) for i in items.values()),
                  enchants=sum(i.get("kind") == "enchant" for i in items.values()),
                  sets=len(sets), thresholds=sum(map(len, sets.values())),
                  unresolvedInteractions=sorted(k for k, v in items.items() if v.get("unresolved")),
                  recordsBySource={source: sum(i["origin"] == source for i in items.values())
                                   for source in inputs},
                  corroboratedEquipmentRecords=sum(i.get("kind") != "enchant" for i in items.values()),
                  observedItemIDs=len(observations),
                  missingRoutes=sorted(k for k, v in items.items() if not v["sources"]),
                  unknownFields={k: sorted(v["unknown"]) for k, v in items.items() if v.get("unknown")})
    if not items:
        report["unsupported"].append(
            "No build-verified equipment properties imported. Acquisition observations alone "
            "cannot establish equipment eligibility, stats or complete search coverage.")
    # Complete coverage requires positive review, not just an empty list of known gaps.
    gap_fields = ("estimated", "conflicts", "unsupported", "missingRoutes", "unknownFields", "unresolvedInteractions")
    reviewed = all(doc.get("coverageReviewed") is True for doc in inputs.values())
    report["partial"] = not reviewed or any(report[k] for k in gap_fields)
    catalog = dict(build=build, count=len(items), partial=report["partial"],
                   items=items, sets=sets, index=indexes(items, sets),
                   byId={i: keys[0] for i, keys in ids.items() if len(keys) == 1
                         and not (items[keys[0]].get("variant") or items[keys[0]].get("enchant"))},
                   sourcesById=dict(observations))
    report["contributors"] = {kind: {k: len(rows) for k, rows in catalog["index"][kind].items()}
                              for kind in ("stat", "source", "effect", "situation", "armorType")}
    return catalog, report


def lua(value):
    """Emit literal tables only. Lua 5.1 accepts decimal byte escapes, not JSON unicode escapes."""
    if isinstance(value, dict):
        return "{" + ",".join(f"[{lua(k)}]={lua(v)}" for k, v in sorted(value.items())) + "}"
    if isinstance(value, list):
        return "{" + ",".join(map(lua, value)) + "}"
    if isinstance(value, str):
        escaped = value.replace("\\", "\\\\").replace('"', '\\"')
        return '"' + "".join(f"\\{ord(c):03d}" if ord(c) < 32 else c for c in escaped) + '"'
    if isinstance(value, bool):
        return str(value).lower()
    require(isinstance(value, (float, int)) and math.isfinite(value), f"invalid value {value!r}")
    return str(value)


def emit(catalog, report):
    # Identical sources and lists are immutable and shared across items.
    output = ["-- Generated by tools/catalog.py. See data/coverage.json for provenance."]
    for src in report["sources"].values():
        for key in ("attribution", "license", "url", "transformations"):
            output.extend("-- " + line for line in src[key].splitlines())
    output.append("local routes = {")
    routes = {}
    ids = []
    def intern(clues):
        literal = lua(clues)
        if literal not in routes:
            routes[literal] = len(routes) + 1
            output.append("  " + literal + ",")
        return f"routes[{routes[literal]}]"

    for item_id, clues in sorted(catalog["sourcesById"].items()):
        ids.append(f"    [{item_id}]={intern(clues)},")
    item_routes = {key: intern(row["sources"]) for key, row in sorted(catalog["items"].items())}
    # Intern only repeated immutable stat maps. Live item records are
    # deep-copied before client observations can change their values.
    fields_to_share = ("stats", "statHints", "unknown")
    counts = Counter((field, lua(item[field])) for item in catalog["items"].values()
                     for field in fields_to_share if field in item)
    shared = {key: i for i, key in enumerate(sorted(k for k, n in counts.items() if n > 1), 1)}
    output += ["}", "local facts = {"]
    output.extend(f"  {literal}," for _, literal in shared)
    output += ["}", "GearbrewCatalog = {"]
    for key in ("build", "count", "partial", "sets", "byId"):
        output.append(f"  {key} = {lua(catalog[key])},")
    output.append("  index = {")
    for key, group in catalog["index"].items():
        if isinstance(group, dict):
            output.append(f"    {key} = {{")
            for prop, keys in sorted(group.items()):
                output.append(f"      [{lua(prop)}]={lua(keys)},")
            output.append("    },")
        else:
            output.append(f"    {key} = {lua(group)},")
    output.extend(["  },", "  items = {"])
    for key, item in sorted(catalog["items"].items()):
        fields = item.copy()
        fields.pop("sources")
        refs = ""
        for field in fields_to_share:
            if field in fields and (i := shared.get((field, lua(fields[field])))):
                fields.pop(field)
                refs += f",{field}=facts[{i}]"
        source = item_routes[key]
        record = lua(fields)[:-1] + refs + ",sources=" + source + "}"
        output.append(f"    [{lua(key)}]={record},")
    output += ["  },", "  sourcesById = {", *ids, "  },", "}"]
    if catalog["build"] == "1.60.1.71427" and "forever" in report["sources"]:
        if __package__:
            from . import patch71542
        else:
            import patch71542
        output.extend(patch71542.emit(catalog, lua, indexes, properties))
    return "\n".join(output) + "\n"


def read(path, *, comparison=False):
    docs = {p.stem: json.loads(p.read_text(encoding="utf-8"))
            for p in sorted(path.glob("*.json")) if p.name != "coverage.json"}
    require(docs, f"No catalog data in {path}")
    # Only the comparison side can use another build. Still reject a mixed snapshot.
    build = next(iter(docs.values()))["build"] if comparison else BUILD
    return compile_catalog(docs, build=build)


def changes(old, new):
    for group in ("items", "sets", "sourcesById"):
        before, after = old[group], new[group]
        for key in sorted(before.keys() | after.keys()):
            if before.get(key) != after.get(key):
                yield group, key, "removed" if key not in after else "added" if key not in before else "changed"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="fail if generated outputs are stale")
    parser.add_argument("--compare", type=Path, help="compare against a prior input directory")
    args = parser.parse_args()
    data = ROOT / "data"
    catalog, report = read(data)
    if args.compare:
        old, _ = read(args.compare, comparison=True)
        for diff in changes(old, catalog):
            print(*diff)
    outputs = {ROOT / "Gearbrew_Catalog/Data.lua": emit(catalog, report),
               data / "coverage.json": json.dumps(report, indent=2, sort_keys=True, ensure_ascii=False) + "\n"}
    for path, content in outputs.items():
        if args.check:
            if not path.exists() or path.read_bytes() != content.encode():
                raise SystemExit(f"Stale {path.name}. Run python3 tools/catalog.py")
        else:
            path.write_bytes(content.encode())
    print(f"{BUILD}: {catalog['count']} items, {len(catalog['sourcesById'])} observed source IDs")


if __name__ == "__main__":
    main()
