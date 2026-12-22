"""Reconcile released Forever gear with instance loot independently of player sample size."""
import argparse
from collections import Counter, defaultdict
import json
import re
from pathlib import Path

if __package__:
    from . import import_eg as eg, import_observed as observed, import_routes as routes
else:
    import import_eg as eg, import_observed as observed, import_routes as routes

SIM = eg.sources.revision("simulator")
LOOT = eg.sources.revision("loot")
TIER = eg.sources.revision("tier")
SPYGLASS = eg.sources.revision("spyglass")
RAID_FILES = {"hyjal_summit.json": 2981, "the_barrow_deeps.json": 3052, "onyxias_lair.json": 249}
FILES = {
    "tier1.lua": eg.sources.single_file("tier"),
    "phase1.json": eg.sources.single_file("simulator"),
    "forever-loot.json": eg.sources.single_file("loot"),
    **{Path(path).name: (SPYGLASS + "/" + path, pin["sha256"])
       for path, pin in eg.sources.TARGET["sources"]["spyglass"]["files"].items()},
}
RAIDS = {2981: "Hyjal Summit", 3052: "Barrow Deeps", 249: "Onyxia's Lair"}
# V21. Newly observed 71542 identities reviewed against the Dec 22 hotfix
# snapshot and both gear references. None establishes a raid or a boss.
REVIEWED_UNPLACED = {
    "1.60.1.71542": {278948, 278989, 286014},
}
# WoWSims uses zone IDs. LibForeverLoot and EG encounter observations use map IDs.
ZONES = {16597: 2981, 16871: 3052, 2159: 249, 1583: 229, 1584: 230, 2557: 429,
         16667: 3001, 16919: 3065, 2057: 289, 2017: 329, 16544: 2959, 16550: 2970,
         16611: 2999, 16554: 2974, 16842: 3039, 16620: 2994, 16732: 2998}
AREAS = {**routes.DUNGEONS, **RAIDS, 3001: "Shaper's Terrace"}
# Authored short labels for matched map/creature pairs. Do not copy
# names, translations, layout or percentages from the library.
HINT = {**routes.HINT,
        8923: "Panzor", 8929: "Moira", 9016: "Bael'Gar", 9018: "Gerstahn", 9024: "Loregrain",
        9025: "Roccor", 9027: "Arena, Gorosh", 9028: "Arena, Grizzle", 9029: "Arena, Eviscerator",
        9030: "Arena, Ok'thor", 9031: "Arena, Anub'shiah", 9032: "Arena, Hedrum", 9034: "The Seven",
        9041: "Stilgiss", 9042: "Verek", 9056: "Fineous", 9156: "Flamelash", 9196: "Omokk",
        9217: "Spirestone magus", 9218: "Spirestone lord", 9219: "Spirestone butcher",
        9319: "Grebmar", 9476: "Vault", 9502: "Phalanx", 9537: "Guzzler", 9596: "Bannok",
        9718: "Ghok", 9938: "Magmus", 10220: "Halycon", 10263: "Felguard", 10376: "Crystal Fang",
        10393: "Skul", 10433: "Marduk", 10435: "Barthilas", 10505: "Malicia", 10509: "Jed",
        10584: "Urok", 10809: "Stonespine", 10899: "Goraluk", 11143: "Malown", 11467: "Tsu'zee",
        11486: "Tortheldrin", 11487: "Kalendris", 11488: "Illyanna", 11489: "Tendris",
        11490: "Zevrim", 11492: "Alzzin", 11496: "Immol'thar", 11501: "Gordok", 13280: "Hydrospawn",
        14322: "Kreeg", 14324: "Cho'Rush / tribute", 14325: "Kromcrush", 14327: "Lethtendris",
        14506: "Hel'nurath", 14516: "Darkreaver", 16042: "Valthalak", 16059: "Theldren",
        16080: "Grayhoof", 16097: "Isalien", 16118: "Kormok",
        249790: "Bandalar", 250070: "Gloomlurker", 250081: "Time-Lost Battalion",
        257638: "Sylvestris", 249787: "Anara", 253861: "Minderel", 250074: "Stillwind",
        250076: "Ancient of Decay", 250075: "Gharalis", 250077: "Kathris", 250078: "Nythus",
        250079: "Wild King", 259867: "Chillhowl", 259866: "Well of Sorrow", 259907: "Amethrax",
        259911: "Del'lynar Songwood", 259905: "Ravus and Darlissa", 259912: "Sonya Darkhallow",
        259913: "Umbrinoth",
        259902: "Khalith", 259904: "Tangleclaw", 253201: "Titanosaur", 272561: "Vitrix",
        261809: "Nanaya", 261812: "Thunderhoof", 261813: "Venomridge", 261974: "Cinder",
        261993: "King Op", 262081: "Bolt", 262127: "Direhorn Matriarch", 262297: "Snowtalon"}
SIDES = {1: "Alliance", 2: "Horde"}


def tier_ids(text):
    # Read only numeric membership in the reviewed tier. Never run addon
    # code or copy its Classic comparisons, item lines or descriptions.
    section = text.split("ft1 = {", 1)[1].split("\n    },", 1)[0]
    ids = [int(x) for x in re.findall(r'^\s*\{ (\d+), "', section, re.M)]
    if not ids or len(ids) != len(set(ids)):
        raise ValueError("Check raid reference format or duplicate IDs")
    return set(ids)


def instance_index(loot):
    if loot["build"] != eg.BUILD:
        raise ValueError("Wrong Forever loot build")
    result = defaultdict(list)
    for area in loot["instances"]:
        zone = area["map"]
        if zone not in AREAS or (zone in RAIDS) != (area["kind"] == "raid"):
            raise ValueError(f"Review instance {zone} and release status")
        for boss in area["bosses"]:
            for item_id, _ in boss["loot"]:  # A zero is not a measured drop rate.
                result[item_id].append((zone, boss))
    return result


def reported_drop(zone, hints):
    # A single report is a clue, never a verified NPC link or a probability.
    hint = next(iter(hints)) if len(hints) == 1 else None
    detail = hint + " (reported)" if hint else "reported drop"
    return dict(kind="Raid", instanceID=zone, label=RAIDS[zone] + " → " + detail)


def raid_reports(documents):
    """Read only item and encounter IDs from the three reviewed Spyglass maps."""
    reports = defaultdict(lambda: defaultdict(set))
    encounters = {1084: "Onyxia", 3339: "Time-Lost Battalion", 3347: "Council of Thorns"}

    def record(zone, entry, hint):
        item = entry["item"]
        if type(item) is not int or item <= 0:
            raise ValueError(f"Invalid Spyglass item in {zone}")
        reports[item][zone].add(hint)

    for zone, data in documents.items():
        if zone not in RAIDS or data["map"] != zone:
            raise ValueError(f"Unexpected Spyglass raid map for {zone}")
        for boss in data["encounters"]:
            hint = encounters.get(boss["id"]) or HINT.get(boss.get("npc"))
            for entry in boss["loot"]:
                record(zone, entry, hint)
        for entry in data.get("trash", []):
            record(zone, entry, "trash")
    return {item: [reported_drop(zone, hints) for zone, hints in sorted(areas.items())]
            for item, areas in reports.items()}


def instance_clues(w, instances):
    drops = [s["drop"] for s in w.get("sources", []) if "drop" in s]
    areas = {ZONES[d["zoneId"]] for d in drops if d.get("zoneId") in ZONES}
    npcs = {d["npcId"] for d in drops if d.get("npcId")}
    for zone, boss in instances:
        # Keep a disputed boss at the instance level. A world drop in a
        # boss's loot window is not necessarily a targeted boss drop.
        if areas and zone not in areas:
            continue
        ids = boss.get("creatures", [])
        npc = next((i for i in ids if i in npcs), None)
        encounter = boss.get("encounter")
        label = AREAS[zone]
        if zone == 229 and encounter in (3062, 3063, 3068, 3069) and npc:
            label = "Upper Blackrock Spire"
        if npc and npc in HINT:
            label += " → " + HINT[npc]
        elif encounter == 3347 and any(d.get("otherName") == "Council of Thorns" for d in drops):
            label += " → Council of Thorns"
        elif boss["kind"] == "trash":
            label += " → trash"
        elif boss["kind"] == "shared":
            label += " → shared loot"
        elif zone in RAIDS and not npcs and len(ids) == 1 and ids[0] in HINT:
            label += " → " + HINT[ids[0]] + " (reported)"
        elif not npc:
            label += " → check source"
        clue = dict(kind="Raid" if zone in RAIDS else "Dungeon", label=label, instanceID=zone)
        if npc:
            clue["npcID"] = npc
        if encounter and npc:
            clue["encounterID"] = encounter
        yield clue
    # Some reported drops have no corresponding library entry yet.
    for zone in sorted(areas - {z for z, _ in instances}):
        if zone in RAIDS:
            hints = {"Council of Thorns" if d.get("otherName") == "Council of Thorns" else HINT.get(d.get("npcId"))
                     for d in drops if ZONES.get(d.get("zoneId")) == zone}
            yield reported_drop(zone, hints)
        else:
            yield dict(kind="Dungeon", instanceID=zone, label=AREAS[zone] + " → reported drop")


def other_clues(w, check):
    # The comparison database can reject a relationship but contributes
    # no labels, probabilities or property values to the export.
    refs = check.get("src", [])
    for s in w.get("sources", []):
        for name, kind, field, ref, column in (
                ("quest", "Quest", "id", "quest", "id"), ("soldBy", "Vendor", "npcId", "vendor", "id"),
                ("rep", "Reputation", "repFactionId", "rep", "f"), ("crafted", "Craft", "spellId", "craft", "sp")):
            entry = s.get(name, {})
            key = entry.get(field)
            if not key or not any(a["t"] == ref and a.get(column) == key for a in refs):
                continue
            if name == "quest":
                route = dict(questID=key, label=f"Quest reward → #{key}")
            elif name == "soldBy":
                route = dict(npcID=key, label=f"Vendor → NPC #{key}")
            elif name == "rep":
                route = dict(label=f"Reputation → faction #{key}")
            else:
                prof = observed.PROFESSIONS.get(entry.get("profession"))
                if not prof:
                    continue
                route = dict(recipeID=key, label=f"{prof[1]} → recipe #{key}")
            faction = SIDES.get(entry.get("faction") or entry.get("factionId"))
            if faction:
                route["faction"] = faction
            yield dict(kind=kind, **route)
        if "pvp" in s and any(a["t"] == "pvp" for a in refs):
            yield dict(kind="PvP", label="PvP → check rank rewards")
        if s.get("drop", {}).get("otherName") == "World Drop" and any(a["t"] == "world" for a in refs):
            yield dict(kind="World", label="World drop")


def use_fallback(w, check, instances, observed_source, reports):
    # Do not turn an incidental item in a loot window into a farmable boss drop.
    return bool(reports) and not (instances or observed_source or w.get("sources") or check.get("src"))


def select(w, check, hotfix, instances, observed_source=False, tier=False, reports=()):
    """Return one normalized record or the exact reason for its exclusion."""
    if w.get("phase") != 1 or w.get("reqLvl", 0) > 60:
        return None, "outside release"
    if hotfix and hotfix["status"] != "valid":
        return None, "invalid or removed"
    if not check or check.get("e") or check.get("ra"):
        return None, "missing or estimated comparison"
    if ((check.get("n") and check["n"] != w.get("name"))
            or (hotfix and hotfix.get("name") and hotfix["name"] != w.get("name"))):
        return None, "identity conflict"
    if w.get("randomSuffixOptions"):
        return None, "random variants"
    # The two Argent Dawn rewards share one equip group. Do not assume a
    # limit for other items added to this category in a future patch.
    dawn = w["id"] in (13209, 19812) and w.get("limitCategory") == 498
    if w.get("limitCategory") and w["limitCategory"] != 721 and not dawn:
        return None, "unreviewed equip limit"
    level, quality = w.get("reqLvl", 0), w["quality"]
    facts = observed.identify(w, check)
    if not facts or (level, quality, w.get("setId")) != (check["rl"], check["q"], check.get("set")):
        return None, "identity conflict"
    drops = list(instance_clues(w, instances))
    if use_fallback(w, check, instances, observed_source, reports):
        drops.extend(reports)
    # A tier association supports discovery even without an identified
    # boss. Never assign finished set armor to the boss dropping a token.
    if tier and not drops:
        drops.append(dict(kind="Raid", label="Tier 1 → route unconfirmed"))
    other = list(other_clues(w, check))
    clues = drops + other
    if not clues and not observed_source:
        if (w["id"] not in REVIEWED_UNPLACED.get(eg.BUILD, ()) or not hotfix
                or not w.get("name") or hotfix.get("name") != w["name"] or check.get("n") != w["name"]
                or w.get("sources") or check.get("src")):
            return None, "no supported route"
    raid = any(r["kind"] == "Raid" for r in clues)
    if not hotfix and not (instances or tier or observed_source or other):
        # Also retain the evidence if WoWSims later names this same raid.
        reported_maps = {r["instanceID"] for r in reports}
        if not any(r.get("instanceID") in reported_maps for r in drops):
            return None, "no current evidence"
    base = w["scalingOptions"]["0"]
    # The raid hotfix changed item levels within build 71427. Never treat
    # an older level-65 projection as the current stat line.
    raised = raid and check["il"] == 65 and base["ilvl"] in (68, 70, 72)
    if base["ilvl"] != check["il"] and not raised:
        return None, "item level conflict"
    if bool(w.get("unique")) != bool(check.get("u")) and not w.get("unique"):
        return None, "unique conflict"
    values = base.get("stats", {})
    stats, unknown, extra = observed.properties(values, check)
    hints = {observed.FIELDS[int(k)][0]: True for k, v in values.items()
             if v and int(k) in observed.FIELDS and observed.FIELDS[int(k)][0] in unknown}
    item_id = w["id"]
    facts.update(key=f"item:{item_id}", id=item_id, status="verified", quality=quality, level=level,
                 stats=stats)
    if clues:
        facts["sources"] = clues
    if w.get("unique"):
        facts["unique"] = f"unique:{item_id}"
    if w.get("limitCategory"):
        facts["unique"] = "group:" + str(w["limitCategory"])
        facts["unresolved"] = True
    if w.get("requiredProfession"):
        facts["profession"] = observed.PROFESSIONS[w["requiredProfession"]][1]
        facts["eligibilityUnknown"] = True
    if any(s.get("crafted", {}).get("profession") == 4 for s in w.get("sources", [])):
        facts["prerequisite"] = "Check Engineering requirement"
    if w.get("setId"):
        facts["unverifiedSet"] = w["setId"]
    if unknown:
        facts["unknown"] = unknown
    if hints:
        facts["statHints"] = hints
    if (extra or not stats or check.get("fx") or check.get("st", {}).get("wskill")
            or any(w.get(k) for k in ("setId", "itemEffects", "pseudoStats", "areaTypes", "mobTypes",
                                      "creatureFamilies")) or base.get("areaStats") or base.get("mobTypeStats")):
        facts["unresolved"] = True
    return facts, "included"


def generate(db, loot, checks, hotfixes, existing, tiers, explain=None, reports=None):
    instances = instance_index(loot)
    reports = reports or {}
    reserved = {i["id"]: i for doc in existing for i in doc.get("items", []) if i.get("kind") != "enchant"}
    sources = {i["id"] for doc in existing for i in doc.get("acquisitions", [])}
    items, additions, audit = [], [], Counter()
    supplemental, unplaced = [], []
    seen = set()
    for w in sorted(db, key=lambda a: a["id"]):
        k = w["id"]
        if k in seen:
            raise ValueError(f"Duplicate upstream ID {k}")
        seen.add(k)
        hotfix = hotfixes.get(str(k))
        if k in reserved:
            reason = "already in catalog"
            if hotfix and hotfix["status"] != "valid":
                raise ValueError(f"Existing item {k} was withdrawn")
            if w.get("phase") == 1 and k not in sources and not reserved[k].get("sources"):
                clues = list(instance_clues(w, instances[k]))
                # A player observation can establish the item but miss its
                # source. Apply the same identity and route checks as for
                # new gear before filling a gap. Never replace a known clue.
                if not clues:
                    candidate, _ = select(w, checks.get(str(k)), hotfix, [])
                    if candidate:
                        clues = candidate.get("sources", [])
                if clues:
                    additions.append(dict(id=k, sources=clues))
        else:
            check = checks.get(str(k))
            clues = reports.get(k, ())
            row, reason = select(w, check, hotfix, instances[k], k in sources, k in tiers, clues)
            if row:
                items.append(row)
                if not row.get("sources") and k not in sources:
                    unplaced.append(k)
                elif use_fallback(w, check, instances[k], k in sources, clues):
                    supplemental.append(k)
        audit[reason] += 1
        if explain == k:
            print(k, reason, "instance links", len(instances[k]), "Spyglass reports", len(reports.get(k, ())))
    if explain and explain not in seen:
        print(explain, "already in catalog" if explain in reserved else "outside the simulator reference")
    raid_linked = {x["id"] for doc in [*existing, {"items": items, "acquisitions": additions}]
                   for group in ("items", "acquisitions") for x in doc.get(group, [])
                   if any(r["kind"] == "Raid" for r in x.get("sources", []))}
    review = dict(simulatorIDs=len(seen), outcomes=dict(sorted(audit.items())),
                  tier1IDs=len(tiers), missingTier1=sorted(tiers - raid_linked),
                  spyglassFallbackIDs=supplemental, reviewedUnplacedIDs=unplaced)
    return items, additions, review


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--explain", type=int, help="trace one item ID through the import")
    args = parser.parse_args()
    cache = args.cache.resolve()
    if cache.is_relative_to(eg.ROOT):
        parser.error("Choose a cache outside the checkout")
    if args.fetch:
        cache.mkdir(parents=True, exist_ok=True)
    def load(name):
        return observed.external(cache, name, args.fetch, FILES)

    db, loot = json.loads(load("phase1.json")), json.loads(load("forever-loot.json"))
    tiers = tier_ids(load("tier1.lua"))
    reports = raid_reports({zone: json.loads(load(name)) for name, zone in RAID_FILES.items()})
    checks = eg.load(cache, "zen", args.fetch)["items"]
    hotfixes = eg.load(cache, "item_hotfixes.enUS", args.fetch)["items"]
    data = eg.ROOT / "data"
    inputs = [json.loads((data / (name + ".json")).read_text()) for name in
              ("eg-link", "observed", "eg-mobility", "effects", "routes")]
    items, additions, audit = generate(db["items"], loot, checks, hotfixes, inputs, tiers,
                                       args.explain, reports)
    doc = dict(build=eg.BUILD, provenance=dict(
        owner="Gearbrew contributors, Danpiel, Karl-HeinzSchneider, Rothirr, Efficient Games and the wowsims team",
        version=f"{SIM}, {LOOT}, {SPYGLASS}, {TIER}, {eg.EG}/{eg.COMMIT}, {eg.CHECK}", date=eg.sources.DATE,
        url="https://github.com/Danpiel/LibForeverLoot/tree/" + LOOT.split("/")[-1],
        license="LibForeverLoot, Spyglass and Forever Gear Database MIT, EG Link observations CC BY 4.0, WoWSims software MIT. See docs/credits.md.",
        attribution="LibForeverLoot by Danpiel. Spyglass by Karl-HeinzSchneider. Tier associations checked against Forever Gear Database by Rothirr. Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). WoW Forever Simulator (https://wowsims.com/forever).",
        fields="Released item IDs, slot, quality, restrictions, stat presence and agreed values, loot associations.",
        units="Flat amounts, raw ratings, regeneration per five seconds. No percentages inferred.",
        transformations="Reconciled phase 1 item identities and build-specific loot. Authored short clues, omitted rates and withheld disputed quantities.",
        restrictions="No art, localized names, descriptions, estimates, scoring or raw upstream tables. See docs/credits.md."),
        unsupported=["Partial phase 1 sample. Missing routes, random suffixes, unconfirmed equip limits and unsupported sets and effects remain."],
        referenceAudit=audit)
    content = json.dumps(doc, ensure_ascii=False, indent=2)[:-2]
    for field, records in (("acquisitions", additions), ("items", items)):
        content += ',\n  "' + field + '": [\n    ' + ',\n    '.join(
            json.dumps(r, sort_keys=True, ensure_ascii=False, separators=(",", ":")) for r in records) + '\n  ]'
    content += '\n}\n'
    path = data / "forever.json"
    if args.check:
        if path.read_text() != content:
            raise SystemExit("Stale Forever supplement")
    elif not args.explain:
        path.write_text(content)
    print(audit, len(additions), "additional clues for existing gear")


if __name__ == "__main__":
    main()
