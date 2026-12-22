"""Select eligible, cross-checked numeric item facts for observed Forever IDs.

D1–D8. No addon code runs during import. External evidence stays in the cache.
"""
import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path
import re
from urllib.request import urlopen

if __package__:
    from . import import_eg as eg
else:
    import import_eg as eg

SIM = eg.sources.revision("simulator")
LIB = eg.sources.revision("recipes")
FILES = {
    "phase1.json": eg.sources.single_file("simulator"),
    "recipe": eg.sources.single_file("recipes"),
}
PROFESSIONS = {1: (171, "Alchemy"), 2: (164, "Blacksmithing"), 3: (333, "Enchanting"),
               4: (202, "Engineering"), 8: (165, "Leatherworking"), 11: (197, "Tailoring")}
CLASSES = {1: "WARRIOR", 2: "PALADIN", 3: "HUNTER", 4: "ROGUE", 5: "PRIEST",
           7: "SHAMAN", 8: "MAGE", 9: "WARLOCK", 11: "DRUID"}
ARMOR = {1: "Cloth", 2: "Leather", 3: "Mail", 4: "Plate"}
WEAPONS = {1: (0, "Axes"), 2: (15, "Daggers"), 3: (13, "Fist Weapons"),
           4: (4, "Maces"), 6: (6, "Polearms"), 8: (10, "Staves"), 9: (7, "Swords")}
RANGED = {1: (2, "Bows"), 2: (18, "Crossbows"), 3: (3, "Guns"), 4: (16, "Thrown"), 5: (19, "Wands")}
RELICS = {6: (8, "DRUID"), 7: (7, "PALADIN"), 8: (9, "SHAMAN")}
SLOTS = (0, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 13, 16, 18)
SCHOOLS = ("arcane", "fire", "frost", "holy", "nature", "shadow")
# Proto Stat -> normalized stat and independent comparison field. Scale is
# ONLY for comparing units. Export the raw rating, never the divided value.
FIELDS = {
    0: ("strength", "str"), 1: ("agility", "agi"), 2: ("stamina", "sta"),
    3: ("intellect", "int"), 4: ("healing", "heal"), 5: ("spellDamage", "sp"),
    13: ("spirit", "spi"), 14: ("attackPower", "ap"), 15: ("rangedPower", "rap"),
    17: ("hitRating", "hit"), 18: ("critRating", "crit"), 19: ("hasteRating", "haste"),
    21: ("expertiseRating", "exp"), 22: ("defenseRating", "def"),
    23: ("blockRating", "block"), 24: ("blockValue", "bv"),
    25: ("dodgeRating", "dodge"), 26: ("parryRating", "parry"),
    27: ("armor", "ar"), 28: ("armor", "barmor"), 29: ("health", "hp"),
    30: ("mana", "mana"), 31: ("mp5", "mp5"), 39: ("hp5", "hp5"),
}
for idx, school in enumerate(SCHOOLS):
    FIELDS[idx + 6] = (school + "Damage", "sp_" + school)
for idx, school in enumerate(("arcane", "fire", "frost", "nature", "shadow")):
    FIELDS[idx + 32] = (school + "Resistance", "r_" + school)
SCALE = {17: 10, 18: 14, 23: 5, 25: 12, 26: 15}


def external(cache, name, fetch, files=FILES):
    uri, expected = files[name]
    path = cache / name
    if path.is_file():
        buf = path.read_bytes()
    elif fetch:
        with urlopen("https://raw.githubusercontent.com/" + uri, timeout=40) as response:
            buf = response.read(eg.sources.MAX_INPUT + 1)
    else:
        raise SystemExit(f"Missing {path}. Use --fetch.")
    if hashlib.sha256(buf).hexdigest() != expected:
        raise SystemExit(f"Unreviewed or damaged input: {path}")
    if not path.is_file():
        path.write_bytes(buf)
    return buf.decode()


def recipes(text):
    pattern = r"^\[(\d+)\]=\{(\d+),(?:[^,]*,){5}(\d+),"
    return {int(s): (int(p), int(i)) for s, p, i in re.findall(pattern, text, re.M)}


def crafted(w, recipe):
    for source in w.get("sources", []):
        craft = source.get("crafted", {})
        prof = PROFESSIONS.get(craft.get("profession"))
        spell = craft.get("spellId")
        if prof and recipe.get(spell) == (prof[0], w["id"]):
            yield dict(kind="Craft", label=f"{prof[1]} → recipe #{spell}", recipeID=spell)


def identify(w, check):
    t = w.get("type", 0)
    if not 1 <= t < len(SLOTS):
        return
    slot = SLOTS[t]
    item = dict(slot=slot)
    if t == 13:
        hand, weapon = w.get("handType"), w.get("weaponType")
        if hand == 3:
            item["slot"] = 17
        if weapon in WEAPONS and hand in (1, 2, 3, 4):
            sub, prof = WEAPONS[weapon]
            if hand == 4:
                item["twoHand"] = True
                if weapon in (1, 4, 9):
                    sub, prof = sub + 1, "Two-Handed " + prof
            elif hand == 2:
                item["eitherHand"] = True
            elif hand == 3:
                item["requiresDualWield"] = True
            item["proficiency"] = prof
            expected = (2, sub, (0, 21, 13, 22, 17)[hand])
        elif hand == 3 and weapon == 7:
            item["shield"] = True
            expected = (4, 6, 14)
        elif hand == 3 and weapon == 5:
            expected = (4, 0, 23)
        else:
            return
    elif t == 14:
        weapon = w.get("rangedWeaponType")
        if weapon in RANGED:
            sub, item["proficiency"] = RANGED[weapon]
            expected = (2, sub, {1: 15, 4: 25}.get(weapon, 26))
        elif weapon in RELICS:
            sub, item["class"] = RELICS[weapon]
            expected = (4, sub, 28)
        else:
            return
    elif slot in (2, 11, 13, 15):
        expected = (4, 1 if slot == 15 else 0, {13: 12, 15: 16}.get(slot, slot))
    elif w.get("armorType") in ARMOR:
        item["armorType"] = ARMOR[w["armorType"]]
        expected = (4, w["armorType"], 20 if slot == 5 and check["s"] == 20 else slot)
    else:
        return
    if expected != (check["c"], check["k"], check["s"]):
        return
    classes = set(w.get("classAllowlist", []))
    allowed = {i for i in CLASSES if check.get("cl", 0) & (1 << (i-1))}
    # The class restriction is on the Helm of Latent Power quest (7668).
    # Its item mask is empty. Require the exact reported restriction and
    # matching quest before allowing the narrower eligibility.
    if (w["id"] == 18807 and classes == {7} and not allowed
            and any(s.get("quest", {}).get("id") == 7668 for s in w.get("sources", []))
            and any(s.get("t") == "quest" and s.get("id") == 7668 for s in check.get("src", []))):
        allowed = {7}
    if classes != allowed and not (item.get("class") and not allowed and
                                   classes == {i for i, cls in CLASSES.items() if cls == item["class"]}):
        return
    if len(classes) == 1:
        item["class"] = CLASSES[next(iter(classes))]
    elif classes:
        item["classes"] = {CLASSES[i]: True for i in classes}
    if w.get("factionRestriction"):
        item["faction"] = {1: "Alliance", 2: "Horde"}[w["factionRestriction"]]
    return item


def properties(values, check):
    other = check.get("st", {})
    stats, unknown = {}, {}
    extra = False
    for key, n in values.items():
        k = int(key)
        if not n:
            continue
        if k not in FIELDS:
            extra = True
            continue
        stat, column = FIELDS[k]
        expected = other.get(column, 0)
        if k == 4:
            expected += other.get("sp", 0)
        if k == 5:
            school = {other.get("sp_" + name, 0) for name in SCHOOLS}
            if len(school) == 1:
                expected += school.pop()
        if k == 15:
            expected += other.get("ap", 0)
        if k == 27:
            expected = check.get("ar", 0)
        if round(n / SCALE.get(k, 1), 2) == expected:
            stats[stat] = stats.get(stat, 0) + n
        else:
            unknown[stat] = True
    # A missing modifier, especially a negative one, must never turn
    # into an implied zero. Keep the comparison number out of the output.
    for k, (stat, column) in FIELDS.items():
        if k in (4, 5, 27, 28) or 6 <= k <= 11:
            continue
        if other.get(column) and not values.get(str(k)):
            unknown[stat] = True
            if k in SCALE:
                unknown[stat[:-6]] = True
    for stat in unknown:
        stats.pop(stat, None)
    return stats, unknown, extra


def weapon_power(w, check, scan, values, stats, unknown):
    # Some weapon comparisons omit both spell fields. Require agreement
    # with a matching EG scan, never fill over a conflicting comparison.
    if not scan or w["type"] != 13 or not {"healing", "spellDamage"} <= unknown.keys():
        return
    if (scan.get("itemLevel"), scan.get("minLevel"), scan.get("quality")) != (
            check["il"], check["rl"], check["q"]):
        return
    if any(k in ("sp", "heal") or k.startswith("sp_") for k in check.get("st", {})):
        return
    fields = scan.get("stats", {})
    power = fields.get("ITEM_MOD_SPELL_POWER_SHORT", 0)
    damage = fields.get("ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", 0) + power
    healing = fields.get("ITEM_MOD_SPELL_HEALING_DONE_SHORT", 0) + power
    if damage and healing and (damage, healing) == (values.get("5"), values.get("4")):
        stats.update(spellDamage=damage, healing=healing)
        del unknown["spellDamage"], unknown["healing"]


def select(w, check, routes, scan=None):
    base = w.get("scalingOptions", {}).get("0", {})
    level = w.get("reqLvl", 0)
    if (not check or check.get("e") or check.get("ra") or w.get("phase") != 1 or level > 60
            or w.get("randomSuffixOptions") or w.get("limitCategory")
            or (level, base.get("ilvl"), w["quality"]) != (check["rl"], check["il"], check["q"])
            or bool(w.get("unique")) != bool(check.get("u"))
            or w.get("setId") != check.get("set")):
        return
    item = identify(w, check)
    if not item:
        return
    stats, unknown, extra = properties(base.get("stats", {}), check)
    if not stats:
        return
    weapon_power(w, check, scan, base.get("stats", {}), stats, unknown)
    i = w["id"]
    item.update(key=f"item:{i}", id=i, level=level, quality=w["quality"], status="verified", stats=stats)
    if w.get("unique"):
        item["unique"] = f"unique:{i}"
    if w.get("requiredProfession"):
        item["profession"] = PROFESSIONS[w["requiredProfession"]][1]
        item["eligibilityUnknown"] = True
    if routes:
        item["sources"] = routes
        if any(r["label"].startswith("Engineering") for r in routes):
            item["prerequisite"] = "Check Engineering requirement"
    if any("rep" in s for s in w.get("sources", [])):
        item["prerequisite"] = "Check reputation and vendor access"
    if unknown:
        item["unknown"] = unknown
    if extra or check.get("fx") or check.get("st", {}).get("wskill") or any(
            w.get(k) for k in ("itemEffects", "setId", "pseudoStats", "areaTypes", "mobTypes")):
        item["unresolved"] = True
    return item


def generate(raw, db, recipe, available, reserved):
    invalid = {int(k) for k, v in raw["item_hotfixes.enUS"]["items"].items() if v["status"] != "valid"}
    available = available | eg.observed(raw) | set(eg.acquisitions(raw))
    # Preserve the previously observed necklace but drop its old quest clue.
    # The target comparison labels quest 5530 as NYI.
    if raw["zen"]["items"].get("13811", {}).get("n") == "Necklace of the Dawn":
        available.add(13811)
    items = []
    for w in sorted(db, key=lambda x: x["id"]):
        i = w["id"]
        if i in invalid or i in reserved:
            continue
        craft = list(crafted(w, recipe))
        if i not in available and not craft:
            continue
        scan = raw.get("tooltip_scan.enUS", {}).get("items", {}).get(str(i))
        row = select(w, raw["zen"]["items"].get(str(i)), craft, scan)
        if row:
            items.append(row)
    return items


def faction_checks(db, comparison, known):
    """Limit a specific observed route, never infer an armor restriction."""
    sides = {1: "Alliance", 2: "Horde"}
    factions = {"questID": {}, "npcID": {}}
    for w in db:
        if w["id"] not in known:
            continue
        for entry in w.get("sources", []):
            for field, source, key, group in (("questID", "quest", "id", "quests"),
                                               ("npcID", "soldBy", "npcId", "npcs")):
                route = entry.get(source, {})
                side = sides.get(route.get("faction"))
                if not side or not route.get(key):
                    continue
                source_id = str(route[key])
                if comparison.get(group, {}).get(source_id, {}).get("f") == side[0]:
                    previous = factions[field].setdefault(source_id, side)
                    if previous != side:
                        raise ValueError(f"Conflicting faction for {field} {source_id}")
    return factions


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    if args.cache.resolve().is_relative_to(eg.ROOT):
        parser.error("Select an external cache.")
    if args.fetch:
        args.cache.mkdir(parents=True, exist_ok=True)
    raw = {k: eg.load(args.cache, k, args.fetch) for k in eg.HASHES}
    db = json.loads(external(args.cache, "phase1.json", args.fetch))["items"]
    recipe = recipes(external(args.cache, "recipe", args.fetch))
    data = eg.ROOT / "data"
    existing = [json.loads((data / (file + ".json")).read_text())
                for file in ("eg-link", "eg-mobility", "effects", "routes")]
    reserved = {x["id"] for doc in existing for x in doc.get("items", []) if x.get("kind") != "enchant"}
    available = {x["id"] for doc in existing for x in doc.get("acquisitions", [])}
    rows = generate(raw, db, recipe, available, reserved)
    meta = dict(build=eg.BUILD, provenance=dict(
        owner="Gearbrew contributors, Efficient Games, wowsims team and Spotnick2",
        url="https://github.com/wowsims/forever/tree/" + SIM.split("/")[-1],
        version=f"{eg.REVISION}, {SIM}, {LIB}", date=eg.sources.DATE,
        license="CC BY 4.0 for EG player observations. MIT for simulator and recipe software. See docs/credits.md.",
        attribution="Data from Efficient Games (https://efficient.games), licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). WoW Forever Simulator (https://wowsims.com/forever), LibForeverRecipes (https://github.com/Spotnick2/LibForeverRecipes).",
        transformations="Matched observed IDs and recipe outputs to corroborated numeric simulation inputs. Original source clues. No names, art or tooltip text.",
        fields="Slot, proficiency, class, level, unique restriction, numeric item properties, crafting associations.",
        units="Flat values, raw ratings, mana or health per five seconds. No rating-to-percentage conversion exported.",
        restrictions="Only matched facts. No upstream game content license implied. See docs/credits.md."),
        unsupported=["Observed subset excludes unsupported variants and unmatched facts. Some effects, set thresholds, bindings and equip requirements are unknown."])
    meta["routeFactions"] = faction_checks(db, raw["zen"], available)
    content = json.dumps(meta, indent=2, ensure_ascii=False)[:-2] + ',\n  "items": [\n    '
    content += ",\n    ".join(json.dumps(r, sort_keys=True, ensure_ascii=False, separators=(",", ":")) for r in rows)
    content += "\n  ]\n}\n"
    dest = data / "observed.json"
    if args.check:
        if dest.read_bytes() != content.encode():
            raise SystemExit("Stale observed gear")
    else:
        dest.write_bytes(content.encode())
    print(len(rows), "gear records", Counter(r["slot"] for r in rows))


if __name__ == "__main__":
    main()
