"""Import earlier Forever source observations with corroboration on the target build.

Run with --fetch only to populate an external cache. No addon dependencies.
"""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
from urllib.request import urlopen

if __package__:
    from . import import_eg as eg
    from . import import_observed as observed
else:
    import import_eg as eg
    import import_observed as observed

# SHA-256 checksums pinned to the historical EG commit in import_eg.py.
DIGESTS = {
    "encounters.70790": "49ad0c8080821a8ccee7e6d714ad27f04f72c85d4eff88223be520c4060cf600",
    "encounters.70862": "6a0aa51ef84bf7e003439bc0ae6ac7dbb5ef9411e70f3e920cfbeb4c91006ad0",
    "encounters.70888": "72ad74380dac607bc8511fe0f2e078bd48cb3815c6c5858fdd61377aecfcbc71",
    "encounters.70938": "2baba6a581429e5b8612cf4b82189f9e3cba4b3dbd46e6fedd8da05f8f8af359",
    "encounters.70959": "b4c4471103360064c1b607954d599413df275d6caf9561aa34e10d85134845cc",
    "encounters.71037": "d92f9c791cf3fa55b60082e8f081813d62c55df57325d2fe25c1808ea439842e",
    "encounters.71091": "4308b044043d718b184aee4536b2f988b810fc210b6089a98e21abbb64c4773a",
    "encounters.71139": "35f33623c930203df382e46a3d9c770ab32034623fa643acbf017067dc69be79",
    "encounters.71309": "edba09f18d36f7c5eb1d61dbfba49047cf1807c890c0d5e26e57afef7aaa64d1",
    "encounters.71346": "f838075279d3f223056853ac223492bf5893746688d2aff4c2f39e789f768ae3",
    "loot.70790": "34e139f15333c0ac12fbdb0d65f2b297f764ccff70969d12c1823f1ed9be06fc",
    "loot.70840": "74e369fea75bdaf976877015802280411566e73da000fb8108643b35cf0addd6",
    "loot.70862": "4cc7fdbfe691b20b029d4417a5d6354637ac3890647b700f45046e5576cb6585",
    "loot.70888": "abe9293f45806c82d9c483aa97566a3c70ae47824a2aaaaf8b5d49387e737e71",
    "loot.70938": "d4878eadaa1a33daeab2425ff5a7d8808e33b53686d82ec842403c9b6f1e8ea0",
    "loot.70959": "e7dde9dd20be29b9eac3b67adb9c3ba885aee40f244644ac67e51e4e98b370a0",
    "loot.71037": "f80d0f67ebbccdf3c17f1533780b57047da15242b7a59b1d4e8c182dcc6901e4",
    "loot.71091": "49b41835dae25ab26d02b6f40014065f9b3448b813324a53529c9e634f67b59c",
    "loot.71139": "2b7fa82fa171d5e5a21d7c561b6d90ed36fb120cb05103f808f0c52f5b30cf3b",
    "loot.71309": "a3d6b81939d199eaeeed49b3062c50441f77d69199548522598316e3f8456bce",
    "loot.71346": "d7cb78fd78ac6fd8c402a0a082df66452b284786a5132fc6c4905f12ab31b8c2",
    "vendors.70790": "ec485be4a11e31370d028f012ee3c8a60bd6a76402baf907de3de68a72f7d6da",
    "vendors.70840": "351300cfc7c8f0c640a3305c7985daeae7e8b30c1244462dbd9703a9b02a825e",
    "vendors.70862": "7d87dd1b6bfef2236883d07e49fe21f4b1a9437d71aae4a85d470c3196537095",
    "vendors.70888": "1b5b94179bb9d839d7e15264c89b68028cc572fe7bc6c6bdfd45807b13cf8300",
    "vendors.70938": "5681d56f4a010e9948be2ee0628cdd418c94d88c8b3c8b1ac95b439ebae0165b",
    "vendors.70959": "0bab9c949e60477d88341b3039cc121930e2afcc49bc708a1c40dc1a398abe0c",
    "vendors.71037": "410b7d278f04ae7521862b766e3a82eb4830f38be896c3737d0d016dd31a2b65",
    "vendors.71091": "cf21e8da320de0f39b250e87d3a190581aeab293b71e035159c18ef03dd43b0c",
    "vendors.71139": "64680d39bee2d88e44bd34d52f6e103a23f220de32bbeba6554188d9867ddd9a",
    "vendors.71309": "43a443c64d4b0248bdfc633109a2adf287341b9c4857fb7ac59dc6b785774470",
    "vendors.71346": "cf83e487b9c0b2b970693d15cd748078906a16c03bc6cbf110cc9a914c2821d1",
}

# Player-facing location hints. Associate areas manually, using the encounter
# maps rather than copying names, titles or descriptions out of game files.
DUNGEONS = {
    33: "Shadowfang Keep", 34: "Stockades", 36: "Deadmines", 43: "Wailing Caverns",
    47: "Razorfen Kraul", 48: "Blackfathom Deeps", 70: "Uldaman", 90: "Gnomeregan",
    109: "Sunken Temple", 129: "Razorfen Downs", 189: "Scarlet Monastery",
    209: "Zul'Farrak", 229: "Blackrock Spire", 230: "Blackrock Depths",
    249: "Onyxia's Lair", 289: "Scholomance", 329: "Stratholme", 349: "Maraudon",
    389: "Ragefire Chasm", 429: "Dire Maul", 2959: "Dalaran", 2970: "Drowned City",
    2974: "Blackmaw Hold", 2994: "Alcaz Prison", 2998: "Wetlands excavation",
    2999: "Ruins of Lordaeron", 3039: "Krol'dok Stronghold", 3065: "Hall of Thanes",
}
# Short, manually checked hints for common encounters. Use numeric identifiers
# for unreviewed names, and obtain map names from the client where possible.
HINT = {
    10363: "Drakkisath", 10429: "Rend", 10430: "The Beast", 9816: "Emberseer",
    9237: "Voone", 9568: "Wyrmthalak", 9736: "Zigris", 10596: "Smolderweb",
    10339: "Gyth", 10264: "Solakar", 9236: "Vosh'gajin", 10268: "Gizrul",
    10440: "Baron Rivendare", 10438: "Maleki", 10437: "Nerub'enkan", 10439: "Ramstein",
    10436: "Anastari", 10997: "Willey", 10808: "Timmy", 10812: "Dathrohan",
    10558: "Forresten", 10811: "Galford", 10813: "Balnazzar", 11032: "Malor",
    11058: "Fras Siabi", 10516: "The Unforgiven", 11120: "Crimson Hammersmith",
    1853: "Gandling", 10506: "Kirtonos", 10432: "Vectus", 10504: "Alexei Barov",
    10502: "Illucia Barov", 10508: "Ras Frostwhisper", 11261: "Krastinov",
    10503: "Jandice Barov", 11622: "Rattlegore", 10901: "Polkelt",
    9019: "Dagran", 9017: "Incendius", 9033: "Angerforge", 8983: "Argelmach",
    3976: "Mograine", 3977: "Whitemane", 3975: "Herod", 6487: "Doan", 4543: "Thalnos",
    7358: "Amnennar", 1716: "Thredd", 3673: "Serpentis", 639: "VanCleef",
    4275: "Arugal", 7800: "Thermaplugg", 12201: "Theradras", 2748: "Archaedas",
    246020: "Archmage shade", 247126: "Atrexis", 10184: "Onyxia",
}
# A creature can occur in a loot window without a corresponding boss event.
EXTRA_MAPS = {
    36: {594, 625, 634, 636, 642, 1731, 1732, 4416}, 34: {1708, 1720},
    33: {3864, 3872, 4627}, 43: {3840, 5912}, 47: {4425, 4438}, 48: {4814, 6243, 12902},
    70: {6906, 6907, 6908}, 109: {5708, 5711, 5712, 5713, 5714, 5715, 5716},
    129: {7341}, 189: {3976, 4295, 6489}, 209: {7604, 7797, 10082},
    229: {9096, 9097, 9098, 9217, 9218, 9219, 9262, 9264, 9268, 9716, 9718,
          9817, 10083, 10264, 10319, 10339, 10509, 10899},
    230: {8923, 9027, 9030, 9032, 9042}, 289: {10432, 10469, 10506, 10508},
    329: {10398, 10406, 10418, 10420, 10423, 10812, 11143}, 349: {12237},
    429: {11464, 16097}, 2959: {246016}, 2999: {250660}, 3039: {258968, 259281},
}
PVP = {15126: "Arathi Basin", 14754: "Warsong", 13219: "Alterac Valley", 13217: "Alterac Valley"}
FACTIONS = {"aa2aaaaa4e0ab3b2": "Horde", "55155555b1354c4d": "Alliance"}
# Individually reviewed craft associations on retained EG equipment only.
# See docs/routes.md for the recipe revision and independent check.
RECIPES = {
    164: ("Blacksmithing", {3488: 3293, 3853: 3496, 3855: 3498, 5540: 6517,
                           7941: 9993, 7945: 10001, 250615: 1252364}),
    202: ("Engineering", {4362: 3925, 4369: 3936, 4379: 3949, 10510: 12614}),
    197: ("Tailoring", {10007: 12056}),
    333: ("Enchanting", {11287: 14293, 11288: 14807, 217287: 14810}),
}


def load(cache, key, fetch):
    dataset, version = key.split(".")
    filename = cache / (key + ".json")
    build = "1.60.1." + version
    if filename.exists():
        content = filename.read_bytes()
    elif fetch:
        with urlopen(f"https://raw.githubusercontent.com/{eg.EG}/{eg.HISTORY}/data/wowf/"
                     f"{build}/{dataset}.json", timeout=30) as response:
            content = response.read(eg.sources.MAX_INPUT + 1)
    else:
        raise SystemExit(f"Missing {filename}. Use --fetch to populate the external cache.")
    if hashlib.sha256(content).hexdigest() != DIGESTS[key]:
        raise SystemExit(f"Unexpected checksum for {key}")
    raw = json.loads(content)
    meta = raw["meta"]
    if (meta["product"], meta["clientBuild"], meta["license"]) != ("wowf", build, "CC BY 4.0"):
        raise SystemExit(f"Release or license mismatch for {key}")
    if not filename.exists():
        filename.write_bytes(content)
    return raw if dataset == "loot" else raw[dataset]


def encounter_maps(history):
    by_npc = {npc: area for area, members in EXTRA_MAPS.items() for npc in members}
    by_encounter = defaultdict(set)
    for key, encounters in history.items():
        if key.startswith("encounters."):
            for eid, encounter in encounters.items():
                if encounter.get("kills"):
                    for npc in encounter.get("bosses", []):
                        by_npc[npc] = encounter["map"]
                        by_encounter[int(eid)].add(npc)
    return by_npc, by_encounter


def corroborated(item_id, npc, kind, comparison, banned):
    # The other project is only a rejection filter for the observed pair.
    item = comparison.get(str(item_id))
    return (item and not item.get("e") and 0 <= item["rl"] <= 60 and item["c"] in (2, 4)
            and item_id not in banned
            and any(s["t"] == kind and s.get("id") == npc for s in item.get("src", [])))


def position(record):
    for p in record.get("positions", []):
        if p.get("uiMap", 0) > 0 and 0 < p.get("mapX", 0) < 1 and 0 < p.get("mapY", 0) < 1:
            return p["uiMap"], f"{round(100*p['mapX'])}, {round(100*p['mapY'])}"


def vendor_clues(npc, pos):
    if not pos:
        return []
    area, coords = pos
    kinds = ["Vendor"]
    title = f"Vendor #{npc}"
    if npc in PVP:
        kinds.append("PvP")
        title = f"{PVP[npc]} vendor"
        if npc == 15126:
            title += " · check rep"
            kinds.append("Reputation")
    return [dict(kind=k, label=f"{title} ({coords})", uiMapID=area) for k in kinds]


def drop_clue(npc, by_npc, pos):
    hint = HINT.get(npc, f"NPC #{npc}")
    area = by_npc.get(npc)
    if area in DUNGEONS:
        name = "Upper Blackrock Spire" if area == 229 and npc in (9816, 10429, 10430, 10363) else DUNGEONS[area]
        return dict(kind="Raid" if area == 249 else "Dungeon", label=f"{name} → {hint}")
    if pos:
        return dict(kind="World", uiMapID=pos[0], label=f"World drop → {hint} ({pos[1]})")


def observed_drops(loot, encounters):
    for key, source in loot["sources"].items():
        if not key.startswith("npc:") or any(k != "group" for k in key.split("|")[1:]):
            continue
        npc = int(key.split("|")[0][4:])
        for item, count in source.get("items", {}).items():
            if count.get("drops", 0) > 0 and not count.get("quest"):
                yield int(item), npc, position(source)
    for key, roll in loot["rolls"].items():
        if not key.startswith("encounter:") or not roll["kills"] or roll["unconfirmed"]:
            continue
        encounter = int(key.split("|")[0].split(":")[1])
        for npc in sorted(encounters.get(encounter, [])):
            for item, count in roll.get("items", {}).items():
                if count.get("drops", 0) > 0 and not count.get("quest"):
                    yield int(item), npc, None


def quest_clues(quests, zen, simulator, banned):
    """Only attach a side to a quest if the same quest, item and side agree."""
    confirmations = defaultdict(set)
    for item in simulator:
        for s in item.get("sources", []):
            q = s.get("quest", {})
            side = {1: "Alliance", 2: "Horde"}.get(q.get("faction"))
            if side and q.get("id"):
                confirmations[q["id"], item["id"]].add(side)
    for key, q in quests.items():
        faction = FACTIONS.get(q["raceMask"])
        if (not faction or max(q["minLevel"], q["level"]) > 60
                or re.search(r"unused|obsolete|test quest|debug", q["title"], re.I)):
            continue
        quest = int(key)
        side = zen["quests"].get(key, {}).get("f")
        if side and side != faction[0]:
            continue
        for group in ("choices", "items"):
            for reward in q["rewards"].get(group, []):
                item = reward["itemId"]
                check = zen["items"].get(str(item))
                if (not check or item in banned or check.get("e") or check["c"] not in (2, 4)
                        or check["rl"] > 60 or reward["count"] <= 0):
                    continue
                agreed = confirmations[quest, item]
                if side == faction[0] and any(s["t"] == "quest" and s.get("id") == quest
                                               for s in check.get("src", [])):
                    agreed.add(faction)
                if agreed == {faction}:
                    yield item, dict(kind="Quest", questID=quest, faction=faction,
                                     label=f"{faction} quest → #{quest}")


def generate(history, comparison, banned, existing, equipment, quests=()):
    by_npc, by_encounter = encounter_maps(history)
    output = defaultdict(list)
    seen = set()
    for row in existing:
        for clue in row.get("sources", []):
            if clue["kind"] == "Vendor":
                # Existing records give a numbered vendor or a reviewed reward faction.
                if "#" in clue["label"]:
                    npc = int(clue["label"].split("#")[1].split()[0])
                    seen.add((row["id"], "vendor", npc))
            if clue.get("encounterID"):
                for npc in by_encounter[clue["encounterID"]]:
                    seen.add((row["id"], "drop", npc))
            if clue["kind"] == "Raid" and clue["label"].endswith("Onyxia"):
                seen.add((row["id"], "drop", 10184))

    def accept(item, npc, source, clues, build):
        key = item, source, npc
        if not clues or key in seen or not corroborated(item, npc, source, comparison, banned):
            return
        seen.add(key)
        for clue in clues:
            clue.update(npcID=npc, observedBuild=int(build), label=f"{clue['label']} · seen {build}")
            output[item].append(clue)

    versions = sorted({key.split(".")[1] for key in history}, reverse=True)
    for version in versions:
        for k, vendor in history["vendors." + version].items():
            npc = int(k)
            for entry in vendor.get("entries", {}).values():
                if entry.get("itemId"):
                    accept(entry["itemId"], npc, "vendor", vendor_clues(npc, position(vendor)), version)
        for item, npc, pos in observed_drops(history["loot." + version], by_encounter):
            clue = drop_clue(npc, by_npc, pos)
            if clue:
                accept(item, npc, "drop", [clue], version)
    for skill, (profession, recipes) in RECIPES.items():
        for item, recipe in recipes.items():
            check = comparison.get(str(item), {})
            if item not in equipment or item in banned or check.get("e"):
                continue
            if any(s["t"] == "craft" and s.get("sk") == skill and s.get("sp") == recipe
                   for s in check.get("src", [])):
                output[item].append(dict(kind="Craft", label=f"{profession} → recipe #{recipe}",
                                         recipeID=recipe))
    for item, route in quests:
        if route not in output[item]:
            output[item].append(route)
    return [dict(id=i, sources=routes) for i, routes in sorted(output.items())]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.cache.resolve().is_relative_to(eg.ROOT):
        parser.error("Keep the input cache outside the checkout.")
    if args.fetch:
        args.cache.mkdir(parents=True, exist_ok=True)
    history = {k: load(args.cache, k, args.fetch) for k in DIGESTS}
    zen = eg.load(args.cache, "zen", args.fetch)
    simulator = json.loads(observed.external(args.cache, "phase1.json", args.fetch))["items"]
    quests = eg.load(args.cache, "quests.enUS", args.fetch)["quests"]
    current = eg.load(args.cache, "item_hotfixes.enUS", args.fetch)["items"]
    banned = {int(k) for k, v in current.items() if v["status"] != "valid"}
    folder = eg.ROOT / "data"
    base = json.loads((folder / "eg-link.json").read_text())
    mobility = json.loads((folder / "eg-mobility.json").read_text())
    existing = base["acquisitions"] + mobility["items"]
    routes = generate(history, zen["items"], banned, existing, {item["id"] for item in base["items"]},
                      quest_clues(quests, zen, simulator, banned))
    metadata = dict(
        build=eg.BUILD,
        provenance=dict(owner="Efficient Games", url=f"https://github.com/{eg.EG}/tree/{eg.COMMIT}/data/wowf",
                        version=eg.REVISION, date=eg.sources.DATE, license="CC BY 4.0 for EG observations. Additional factual recipe annotations.",
                        attribution="Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).",
                        transformations="Selected earlier vendor offers and confirmed drops with target build agreement. Original labels, 15 craft associations checked with LibForeverRecipes and faction-specific quest rewards checked against Zenial Gear Data or WoW Forever Simulator. See docs/routes.md.",
                        fields="Item, NPC, encounter, recipe, quest, faction, map, route, coordinates and observed Forever build.",
                        units="Map positions as rounded percentages. No prices or drop chances.",
                        restrictions="CC BY covers contributed observations. Game content belongs to Blizzard."),
        unsupported=["Earlier source observations show the build last seen. Check current supply, faction, reputation and prerequisites in game."],
    )
    rows = ",\n".join("    " + json.dumps(row, separators=(",", ":"), ensure_ascii=False) for row in routes)
    output = json.dumps(metadata, indent=2, ensure_ascii=False).removesuffix("\n}")
    output += ',\n  "acquisitions": [\n' + rows + '\n  ]\n}\n'
    dest = folder / "routes.json"
    if args.check:
        if dest.read_bytes() != output.encode():
            raise SystemExit("Stale supplemental routes")
    else:
        dest.write_bytes(output.encode())
    print(f"{len(routes)} item IDs, {sum(len(row['sources']) for row in routes)} supplemental clues")


if __name__ == "__main__":
    main()
