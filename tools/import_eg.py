"""Reproduce the reviewed numeric EG Link subset. No downloads unless --fetch is used."""
import argparse
import hashlib
import json
import re
from collections import defaultdict
from pathlib import Path
from urllib.request import urlopen

if __package__:
    from . import sources
else:
    import sources

ROOT, BUILD = sources.ROOT, sources.BUILD
EARLIER = "1.60.1.71139"
# Historical observations are separate evidence. They do not follow HEAD.
HISTORY = "4b50025901f5978b3316423de0987830645e38ad"
EG, COMMIT = sources.revision("eg").rsplit("/", 1)
REVISION = COMMIT if COMMIT == HISTORY else f"{COMMIT}, historical observations at {HISTORY}"
CHECK = sources.revision("comparison")
HASHES = {
    **{Path(path).stem: info["sha256"] for path, info in sources.TARGET["sources"]["eg"]["files"].items()},
    "stat_scan.enUS": "013588b58fb8dda94ba3639216509b1a503785716e361dd264dd84f78630983f",
    "tooltip_scan.enUS": "100b9b905631246e8bd1d52d1074af0e83bcb9a7221521b440d28b20a01b2c2b",
    "durability.71346": "bf03f10014dc712eab4c38688bca966d0c5b085a21ff3a28f6e2c4b43ce2dab5",
    "durability.71309": "49ed833fb39874a81e8301ed1e8601cf224292b7dbe953c6458a1cb1f5cb60b7",
    "durability.71139": "8f1cc0f9eec8196d51ed842fdd3d39017c2fe47d57ac38b3025f09e1933b1e1a",
    "loot.71346": "d7cb78fd78ac6fd8c402a0a082df66452b284786a5132fc6c4905f12ab31b8c2",
    "loot.71309": "a3d6b81939d199eaeeed49b3062c50441f77d69199548522598316e3f8456bce",
    "loot.71139": "2b7fa82fa171d5e5a21d7c561b6d90ed36fb120cb05103f808f0c52f5b30cf3b",
    "zen": sources.single_file("comparison")[1],
}

# Short player-facing clues keyed by the confirmed encounter, not an item name.
ENCOUNTERS = {
    2796: "Stratholme → Crimson Hammersmith",
    3062: "Upper Blackrock Spire → Emberseer",
    3063: "Upper Blackrock Spire → Rend",
    3068: "Upper Blackrock Spire → The Beast",
    3069: "Upper Blackrock Spire → Drakkisath",
    472: "Stratholme → The Unforgiven",
    473: "Stratholme → Forresten",
    474: "Stratholme → Timmy",
    475: "Stratholme → Willey",
    476: "Stratholme → Malor",
    477: "Stratholme → Galford",
    478: "Stratholme → Balnazzar",
}


def load(cache, name, fetch):
    path = cache / (name + ".json")
    build = EARLIER if "_scan." in name else BUILD
    commit = COMMIT if build == BUILD else HISTORY
    uri = f"{EG}/{commit}/data/wowf/{build}/{path.name}"
    if name.startswith(("durability.", "loot.")):
        dataset, version = name.split(".")
        build = "1.60.1." + version
        uri = f"{EG}/{HISTORY}/data/wowf/{build}/{dataset}.json"
    if name == "zen":
        uri = f"{CHECK}/data/gear.json"
    if path.is_file():
        buf = path.read_bytes()
    elif fetch:
        with urlopen("https://raw.githubusercontent.com/" + uri, timeout=30) as response:
            buf = response.read(sources.MAX_INPUT + 1)
    else:
        raise SystemExit(f"Missing {path}. Use --fetch with an empty cache outside the checkout.")
    if hashlib.sha256(buf).hexdigest() != HASHES[name]:
        raise SystemExit(f"Unreviewed or damaged input: {path}")
    doc = json.loads(buf)
    if name == "zen":
        ok = doc["game"] == BUILD
    else:
        m = doc["meta"]
        ok = (m["product"], m["clientBuild"], m["license"]) == ("wowf", build, "CC BY 4.0")
    if not ok:
        raise SystemExit(f"Unexpected build or license: {path}")
    if not path.exists():
        path.write_bytes(buf)
    return doc


def acquisitions(raw):
    routes = defaultdict(list)
    unavailable = {int(k) for k, v in raw["item_hotfixes.enUS"]["items"].items()
                   if v["status"] != "valid"}

    def add(i, kind, label, **extra):
        route = dict(kind=kind, label=label, **extra)
        if i > 0 and i not in unavailable and route not in routes[i]:
            routes[i].append(route)

    # Require an explicit reward, ignore text-only references and test content.
    for qid, quest in raw["quests.enUS"]["quests"].items():
        if (quest["raceMask"] != "ffffffffffffffff" or max(quest["minLevel"], quest["level"]) > 60
                or re.search(r"unused|obsolete|test quest|debug", quest["title"], re.I)):
            continue
        for field in ("choices", "items"):
            for item in quest["rewards"].get(field, []):
                if item["count"] > 0:
                    add(item["itemId"], "Quest", f"Quest reward → #{qid}", questID=int(qid))

    for npc, vendor in raw["vendors"]["vendors"].items():
        # EG Link can list a repair service with no merchandise (e.g. NPC 265883).
        entries = vendor.get("entries", {})
        if not isinstance(entries, dict):
            raise ValueError(f"Unexpected merchandise for vendor {npc}")
        if not entries:
            continue
        pos = vendor["positions"][0]
        x, y = round(100 * pos["mapX"]), round(100 * pos["mapY"])
        for entry in entries.values():
            if "itemId" in entry:
                add(entry["itemId"], "Vendor", f"Vendor #{npc} → map {pos['uiMap']} ({x}, {y})",
                    uiMapID=pos["uiMap"])

    # Hand-reviewed encounter IDs in this exact build. Suppress sparse drop rates.
    for key, encounter in raw["loot"]["rolls"].items():
        boss = int(key.split("|")[0].split(":")[1])
        if boss in ENCOUNTERS and encounter["kills"] and not encounter["unconfirmed"]:
            for item, count in encounter["items"].items():
                if count["drops"]:
                    add(int(item), "Dungeon", ENCOUNTERS[boss], encounterID=boss)
    for item, count in raw["loot"]["sources"]["npc:10184|group"]["items"].items():
        if count["drops"] and not count.get("quest"):
            add(int(item), "Raid", "Onyxia's Lair → Onyxia")
    # Preserve reviewed rewards missing from the newer observation sample.
    # Require the old reward identity and a current item record. A historic
    # clue must never override a withdrawal or a current quest change.
    for quest, rewards in ((1370, (3463,)), (92873, (271796, 271797))):
        if str(quest) not in raw["quests.enUS"]["quests"]:
            for item in rewards:
                if str(item) in raw.get("zen", {}).get("items", {}):
                    add(item, "Quest", f"Quest reward → #{quest} (seen 71427)", questID=quest)
    # Quest 286 is absent from the latest observations. Its two 71427
    # rewards still match the Alliance quest in the current comparison.
    zen = raw.get("zen", {})
    if ("286" not in raw["quests.enUS"]["quests"]
            and zen.get("quests", {}).get("286", {}).get("f") == "A"):
        for item in (2949, 2950):
            check = zen["items"].get(str(item), {})
            if any(r.get("t") == "quest" and r.get("id") == 286 for r in check.get("src", [])):
                add(item, "Quest", "Alliance quest → #286 (seen 71427)", faction="Alliance", questID=286)
    # Two separately reviewed BoE craft routes. See docs/evidence.md.
    add(7348, "Craft", "Leatherworking → recipe #9145", recipeID=9145)
    add(3854, "Craft", "Blacksmithing → recipe #3497", recipeID=3497)
    return routes


# Derive slot and proficiency from the EG observation. Match the numeric
# inventory type, class and subclass on the newer build before using them.
HANDS = {"Two-Hand": (16, 17), "Main Hand": (16, 21), "One-Hand": (16, 13),
         "Off Hand": (17, 22), "Thrown": (18, 25), "Ranged": (18, 26)}
WEAPONS = {"Sword": (7, "Swords"), "Axe": (0, "Axes"), "Dagger": (15, "Daggers"),
           "Mace": (4, "Maces"), "Staff": (10, "Staves"), "Crossbow": (18, "Crossbows"),
           "Gun": (3, "Guns"), "Polearm": (6, "Polearms"), "Bow": (2, "Bows"),
           "Wand": (19, "Wands"), "Thrown": (16, "Thrown"), "Fist Weapon": (13, "Fist Weapons")}
ARMOR = {"Shoulder": 3, "Chest": 5, "Legs": 7, "Hands": 10, "Finger": 11, "Trinket": 13, "Back": 15}


def identify(lines, check):
    for line in lines:
        pos, _, material = line.partition(" | ")
        if pos in HANDS and material in WEAPONS:
            slot, inv = HANDS[pos]
            subclass, skill = WEAPONS[material]
            if material == "Bow":
                inv = 15
            two = pos == "Two-Hand"
            if two and material in {"Axe", "Sword", "Mace"}:
                subclass += 1
                skill = "Two-Handed " + skill
            if (2, subclass, inv) == (check["c"], check["k"], check["s"]):
                return dict(slot=slot, proficiency=skill, twoHand=two, eitherHand=pos == "One-Hand")
        if pos in ARMOR and check["c"] == 4:
            slot = ARMOR[pos]
            if check["s"] != {13: 12, 15: 16}.get(slot, slot):
                continue
            if slot in (11, 13, 15):
                return dict(slot=slot)
            if check["k"] == {"Cloth": 1, "Leather": 2}.get(material):
                return dict(slot=slot, armorType=material)


# Preserve percentage points only when the observed tooltip explicitly
# includes them. Never guess a conversion from a rating or weapon speed.
FLAT = {
    "STRENGTH": ("strength", "str"), "AGILITY": ("agility", "agi"),
    "STAMINA": ("stamina", "sta"), "INTELLECT": ("intellect", "int"),
    "SPIRIT": ("spirit", "spi"), "ATTACK_POWER": ("attackPower", "ap"),
    "RANGED_ATTACK_POWER": ("rangedPower", "rap"), "SPELL_HEALING_DONE": ("healing", "heal"),
    "MANA_REGENERATION": ("mp5", "mp5"), "SPELL_POWER": ("spellDamage", "sp"),
}
for school in ("fire", "frost", "arcane", "shadow", "nature"):
    FLAT[school.upper()+"_RESISTANCE"] = (school+"Resistance", "r_"+school)
PERCENT = {"critical strike": "crit", "hit": "hit", "Parry an attack": "parry",
           "Dodge an attack": "dodge"}


def properties(o, check):
    numeric, unknown = {}, {}
    comparison = check.get("st", {})
    for tag, (target, field) in FLAT.items():
        n = o["stats"].get(f"ITEM_MOD_{tag}_SHORT")
        if n is not None:
            targets = [target] if tag != "SPELL_POWER" else [target, "healing"]
            for prop in targets:
                if comparison.get(field) == n:
                    numeric[prop] = n
                else:
                    unknown[prop] = True
    damage = o["stats"].get("ITEM_MOD_SPELL_DAMAGE_DONE_SHORT")
    if damage:
        schools = ("arcane", "fire", "frost", "holy", "nature", "shadow")
        if all(comparison.get("sp_" + school) == damage for school in schools):
            numeric["spellDamage"] = damage
        else:
            unknown["spellDamage"] = True
    armor = o["stats"].get("RESISTANCE0_NAME")
    if armor and armor == check.get("ar", 0) + comparison.get("barmor", 0):
        numeric["armor"] = armor
    for line in o["tooltip"]:
        for phrase, stat in PERCENT.items():
            match = re.search(r"chance to (?:get a )?" + phrase + r" by (\d+(?:\.\d+)?)%", line)
            if match:
                amount = float(match[1]) * (-1 if "Decreases" in line else 1)
                if comparison.get(stat) == amount:
                    numeric[stat] = amount
                else:
                    unknown[stat] = True
    return numeric, unknown


def observed(raw):
    # Seeing an actual held piece or drop is independent of knowing how
    # to acquire it now. Historic observations never establish a new route.
    available = set()
    for dataset, doc in raw.items():
        if dataset.startswith("durability"):
            available.update(int(i) for i, v in doc["items"].items()
                             if v.get("max", 0) > 0 and not v.get("disagree"))
        if dataset.startswith("loot"):
            for group in ("sources", "rolls"):
                for entry in doc[group].values():
                    available.update(int(i) for i, v in entry.get("items", {}).items()
                                     if v.get("drops") and not v.get("quest"))
    return available - {int(i) for i, v in raw["item_hotfixes.enUS"]["items"].items()
                        if v["status"] != "valid"}


def equipment(raw, routes):
    old = {**raw["stat_scan.enUS"]["items"], **raw["tooltip_scan.enUS"]["items"]}
    for i in sorted(set(routes) | observed(raw)):
        o = old.get(str(i))
        check = raw["zen"]["items"].get(str(i))
        if not o or not check or any(check.get(k) for k in ("e", "ra", "cl", "set")):
            continue
        if (o["itemLevel"], o["quality"], o["minLevel"]) != (check["il"], check["q"], check["rl"]):
            continue
        lines = o["tooltip"]
        if any(re.match(r"Classes:|Races:|Requires (?!Level )", ln) for ln in lines):
            continue
        item = identify(lines, check)
        if not item:
            continue
        stats, unknown = properties(o, check)
        # Reviewed caster weapons with omitted spell fields in the
        # comparison file use import_observed's scan/simulator agreement.
        # Rock Pulverizer also needs the ranged portion of its AP bonus.
        if not stats or i in {4983, 20647, 20724, 275647, 275648, 275698}:
            continue
        item.update(id=i, key=f"item:{i}", name=f"Item #{i}", status="verified",
                    level=o["minLevel"], quality=o["quality"], stats=stats)
        # EG's one-item tooltip limit and the Forever category for all
        # four Undermine trinkets agree. Match the live client's group key.
        if i in (272437, 272438, 272439, 272440) and "Unique-Equipped: Undermine Trinkets (1)" in lines:
            item["unique"] = "group:707"
        elif any(ln.startswith("Unique") for ln in lines):
            item["unique"] = f"unique:{i}"
        if "Binds when equipped" in lines:
            item["binding"] = "equip"
            routes[i].append({"kind": "Trade", "label": "Tradeable when unbound"})
        elif "Binds when picked up" in lines:
            item["binding"] = "pickup"
        if unknown:
            item["unknown"] = unknown
        yield item


def generate(raw):
    routes = acquisitions(raw)
    items = list(equipment(raw, routes))
    return dict(build=BUILD, items=items, acquisitions=[dict(id=i, sources=routes[i]) for i in sorted(routes)],
                provenance=dict(
                    owner="Efficient Games", url=f"https://github.com/{EG}/tree/{COMMIT}/data/wowf",
                    version=REVISION, date=sources.DATE, license="CC BY 4.0",
                    attribution="Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/).",
                    transformations="Selected numeric player observations from 71139 corroborated against the target build. Joined current routes, added original labels. No copied tooltip text or names.",
                    fields="Item identity, slot, requirements, selected printed properties and route IDs. See docs/evidence.md.",
                    units="Flat values, displayed percentage points, UI map coordinates in percent. Rates omitted.",
                    restrictions="CC BY covers contributor observations only. Blizzard owns game content. See docs/evidence.md."),
                unsupported=["Limited observations only. Missing items, class restrictions, variants, effects, sets, enchants and routes. No live-client validation.",
                             "Quest and vendor clues do not establish availability to the current character. Verify prerequisites in game.",
                             "Equipment stats require matching earlier observed and current build values. No inferred speed or rating conversion."])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path, help="External source cache directory")
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.cache.resolve().is_relative_to(ROOT):
        parser.error("Select a cache directory outside the repository.")
    if args.fetch:
        args.cache.mkdir(parents=True, exist_ok=True)
    doc = generate({k: load(args.cache, k, args.fetch) for k in HASHES})
    destination = ROOT / "data/eg-link.json"
    # One record per line for reviewable changes between snapshots.
    def encode(row):
        return json.dumps(row, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    fields = []
    for key, rows in doc.items():
        value = ("[\n    " + ",\n    ".join(map(encode, rows)) + "\n  ]"
                 if isinstance(rows, list) else encode(rows))
        fields.append(encode(key) + ": " + value)
    content = "{\n  " + ",\n  ".join(fields) + "\n}\n"
    if args.check:
        if destination.read_bytes() != content.encode():
            raise SystemExit("Stale EG Link subset")
    else:
        destination.write_bytes(content.encode())
    print(f"{len(doc['items'])} equipment records, {len(doc['acquisitions'])} source IDs")


if __name__ == "__main__":
    main()
