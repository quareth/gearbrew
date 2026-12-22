"""Reviewed Forever condition keys. Keep these facts out of unconditional stat maps."""
import re

# WoWSims Forever proto/common.proto. Families are narrower than creature types.
TARGETS = dict(enumerate(("Beasts", "Demons", "Dragonkin", "Elementals", "Giants",
                          "Humanoids", "Mechanical", "Undead"), 1))
AREAS = dict(enumerate(("Forest / grassland", "Mountains", "Snow", "Desert", "Swamp",
                        "Wasteland", "Haunted", "Caverns", "Volcanic", "Cities / strongholds",
                        "Day", "Night", "Water", "Spring", "Summer", "Autumn", "Winter"), 1))
FAMILIES = dict(enumerate(("Naga", "Satyrs", "Aquatic", "Earth elementals", "Fire elementals",
                           "Mountain giants", "Swine", "Plants", "Trolls", "Orcs", "Ogres",
                           "Wolves", "Worgen", "Murlocs", "Furbolgs", "Dwarves", "Dinosaurs",
                           "Serpentine", "Elves", "Winged"), 1))
KEYS = set(TARGETS.values()) | set(AREAS.values()) | set(FAMILIES.values())
STATS = {"14": "ap", "5": "spell", "4": "healing", "31": "mp5", "23": "blockRating",
         "18": "critRating", "12": "spellPenetration", "0": "strength", "13": "spirit"}
# Only these thresholds grant passive power against a specific creature.
# Other parts of the same sets stay outside the arithmetic.
POWER_SETS = {
    161: ("Humanoids", 3, 15), 163: ("Undead", 3, 30),
    261: ("Humanoids", 2, 30), 2099: ("Humanoids", 4, 36),
}
SET_NOTES = {
    261: "3 pieces • set crit bonus x2",
    2133: "4 pieces • low-mana restoration x2",
    2134: "4 pieces • casting regen proc x2",
    2135: "4 pieces • block heal proc x2",
    2136: "5 pieces • temporary crit buff x2",
}
# Authored descriptions keyed by equip/use spell, restricted to the tagged
# context. No assumed frequency. Numbers refer to one activation of the effect.
NOTES = {
    12257: ("Plants", "Fire breath x2"),
    1322218: ("Earth elementals|Fire elementals", "Holyfire proc x3"),
    12731: ("Earth elementals", "Physical proc x3"),
    3742: ("Aquatic", "Nature effect x2"),
    1294339: ("Trolls", "Damage and stun time x2"),
    12766: ("Trolls", "Poison cloud damage x2"),
    1293782: ("Swine", "Nature damage on spells and attacks"),
    10368: ("Wasteland|Haunted", "Absorb proc chance x2"),
    15494: ("Orcs", "Extra attacks proc chance x2"),
    1300782: ("Plants", "Fire proc x3"),
    15601: ("Dwarves", "Extra attack proc chance x3"),
    1300783: ("Orcs|Trolls", "Physical proc x2 and fear"),
    15604: ("Mountains", "Mana restored on use x2"),
    17283: ("Plants", "Fire cone x2"),
    17351: ("Undead", "Block buff proc chance x2"),
    6251: ("Undead", "Cannon damage x2"),
    1318944: ("Orcs|Ogres", "Mark crit bonus x2"),
    1287842: ("Cities / strongholds", "Temporary health bonus x2"),
    18946: ("Cities / strongholds", "Party armor proc chance x2"),
    1294794: ("Earth elementals", "Mana proc amount x3"),
    1302166: ("Aquatic", "Nature proc x3"),
    1302279: ("Earth elementals", "Physical proc x3"),
    1302344: ("Plants", "Arcane proc x3"),
    1302354: ("Plants", "Fire proc x3"),
    23682: ("Cities / strongholds", "Self-heal proc chance x2"),
    23687: ("Aquatic", "Lightning proc x2"),
    24865: ("Wasteland|Haunted", "Mana restored on use x2"),
    27655: ("Orcs", "Fire proc x3"),
    1249110: ("Snow", "Temporary Frost and Shadow bonus x2"),
    1265634: ("Naga|Satyrs", "Arcane proc x2"),
    1282503: ("Wolves|Worgen", "Holystorm proc x3"),
    1318324: ("Furbolgs", "Nature proc and charm"),
    1287571: ("Forest / grassland", "Attribute buff and duration x2"),
    1291105: ("Cities / strongholds", "On use block bonus x2"),
    1292675: ("Murlocs", "Shadow effect x4"),
    1293568: ("Plants", "Nature proc x3"),
    1293820: ("Cities / strongholds", "On use dodge bonus x2"),
    1295744: ("Aquatic", "Disease damage x2"),
    1302833: ("Desert", "Extra movement out of combat"),
    1306676: ("Spring|Summer|Autumn|Winter", "Season changes damage on block"),
    1308128: ("Elves", "Nature or Arcane proc x3"),
    1311505: ("Dinosaurs", "Nature proc x3"),
    1315878: ("Elementals", "Nearby elemental doubles agility on use"),
    16414: ("Undead", "Life drain x2 (49 to 98)"),
    1299869: ("Undead", "Life drain x3 (21 to 63)"),
    17352: ("Undead", "Proc grants another 100 AP"),
    1292851: ("Mechanical", "Lightning x2 (28 to 56)"),
    1293787: ("Undead|Swine", "Holy strike x3 (42 to 126)"),
    14118: ("Dragonkin", "Bleed damage x2"),
    1318930: ("Dragonkin", "Proc spell damage bonus x2"),
    1249113: ("Volcanic", "On use AP x2 (55 to 110)"),
    1307288: ("Undead", "Shadow proc x3 (98 to 294)"),
    1299631: ("Undead", "Holy proc x2 (105 to 210)"),
    1306622: ("Plants|Undead", "Nature proc x3 (126 to 378)"),
    1295039: ("Beasts|Serpentine", "Fire effect x2"),
    1307696: ("Dragonkin|Winged", "Nature proc x3 (61 to 183)"),
    1307940: ("Undead|Demons", "Holy proc x3 (168 to 504)"),
    1307400: ("Beasts", "Insect Swarm extension +2 sec"),
    1308939: ("Beasts", "Flame Shock extension +2 sec"),
    1306786: ("Beasts", "Judgement shortens Holy Strike cooldown"),
    1307208: ("Undead", "Shocks shorten Stormstrike cooldown"),
    1308520: ("Forest / grassland", "+2% movement"),
    1306076: ("Forest / grassland", "+5% movement"),
    1306908: ("Snow", "+3% movement"),
    1294646: ("Desert", "+7% mount speed"),
    1308022: ("Forest / grassland", "Stealth bonus"),
    1306672: ("Swamp", "Health regeneration"),
}


def valid_set(key, row):
    if not {"group", "need", "setAP"}.intersection(row):
        return True
    return (all(type(row.get(k)) is int for k in ("group", "need", "setAP"))
            and POWER_SETS.get(row["group"]) == (key, row["need"], row["setAP"]))


def valid(entry):
    speed = entry.get("interval", 1)
    damage = entry.get("weaponMean", 1)
    rows = entry.get("situations", {})
    return (type(speed) in (int, float) and 0 < speed <= 10 and isinstance(rows, dict)
            and type(damage) in (int, float) and 0 < damage < 10000
            and ("weaponMean" not in entry or "interval" in entry)
            and all(key in KEYS and isinstance(row, dict) and row and valid_set(key, row) and all(
                (field == "note" and isinstance(v, str) and 0 < len(v) <= 96 and "|" not in v)
                or (field in {"unknownAP", "unknownSpell"} and v is True)
                or (field in {*STATS.values(), "resist", "pct", "group", "need", "setAP"} and type(v) is int and 0 < v < 10000)
                for field, v in row.items()) and not ("unknownAP" in row and "ap" in row)
                and not ("unknownSpell" in row and "spell" in row) for key, row in rows.items()))


def condition_stats(item_id, bonus):
    """Decode legacy sparse maps or the new zero-based WoWSims UnitStats vectors."""
    problem = f"Review situational stats for {item_id}"
    if "unitStats" not in bonus:
        raw = bonus.get("stats")
        if not isinstance(raw, dict) or not raw or any(type(v) is not int or v <= 0 for v in raw.values()):
            raise ValueError(problem)
        stats = dict(raw)
    else:
        unit = bonus["unitStats"]
        if "stats" in bonus or not isinstance(unit, dict) or set(unit) - {"stats", "pseudoStats"}:
            raise ValueError(problem)

        def vector(name):
            values = unit.get(name, [])
            if not isinstance(values, list) or any(type(v) is not int or v < 0 for v in values):
                raise ValueError(problem)
            return {str(i): v for i, v in enumerate(values) if v}

        stats, pseudo = vector("stats"), vector("pseudoStats")
        # Legguards of Bitter Cold grant a single crit bonus in Snow. The
        # three channels are alternatives, never three stacking bonuses.
        if pseudo and (item_id != 278611 or bonus.get("areaType") != 3
                       or pseudo != {"14": 1, "15": 1, "25": 1} or stats):
            raise ValueError(problem)
        if not (stats or pseudo):
            raise ValueError(problem)
    if stats.pop("15", None) != stats.get("14"):
        raise ValueError(problem)
    resist = [stats.pop(str(n), 0) for n in range(32, 37)]
    if not stats.keys() <= STATS.keys() or len(set(resist)) != 1:
        raise ValueError(problem)
    fields = {STATS[n]: value for n, value in stats.items()}
    if resist[0]:
        fields["resist"] = resist[0]
    return fields


def facts(item_id, phase, check):
    result, rows = {}, {}
    base = phase["scalingOptions"]["0"]
    bounds = [base.get("weaponDamageMin"), base.get("weaponDamageMax")]
    reference = check.get("d") or []
    # A wand does not use ranged attack power. No client haste or normalized
    # ability speed belongs in an unmodified weapon interval.
    if (phase.get("weaponSpeed") and len(reference) >= 3 and reference[2] == phase["weaponSpeed"]
            and (phase.get("type") == 13 or phase.get("rangedWeaponType") in (1, 2, 3, 4))):
        result["interval"] = phase["weaponSpeed"]
        if (phase.get("type") == 13 and not base.get("reducedCasterWeaponDamage")
                and reference[:2] == bounds and all(bounds) and 0 < bounds[0] <= bounds[1]):
            result["weaponMean"] = sum(bounds) / 2
    for prop, names in (("mobTypes", TARGETS), ("areaTypes", AREAS), ("creatureFamilies", FAMILIES)):
        for number in phase.get(prop, []):
            rows[names[number]] = {}
    # The targeting restriction is on the triggered root (1300493), absent
    # from the item's top-level mobTypes list.
    if item_id == 19991 and any(e.get("buffId") == 24352 for e in phase.get("itemEffects", [])):
        rows["Beasts"] = {"note": "Beast-only root"}
    set_id = phase.get("setId")
    if set_id in POWER_SETS or set_id in SET_NOTES:
        if check.get("set") != set_id:
            raise ValueError(f"Review situational set membership for {item_id}")
        if set_id in POWER_SETS:
            target, need, amount = POWER_SETS[set_id]
            rows.setdefault(target, {}).update(group=set_id, need=need, setAP=amount)
            if set_id == 163:
                rows[target]["note"] = "4 pieces • Holy proc damage x3"
    for group in ("mobTypeStats", "areaStats"):
        for bonus in base.get(group, []):
            keys = ([TARGETS[n] for n in bonus["mobTypes"]] if group == "mobTypeStats"
                    else [AREAS[bonus["areaType"]]])
            stats = condition_stats(item_id, bonus)
            for key in keys:
                row = rows.setdefault(key, {})
                for name, value in stats.items():
                    if name in row:
                        raise ValueError(f"Review stacking for {item_id}")
                    row[name] = value
    if not rows:
        return result
    # A comparator can disprove a quantity, never supply an exported one.
    for effect in check.get("fx", []):
        line = effect.get("en", "")
        for value, stat, target in re.findall(
                r"(\d+) (Attack Power|spell damage) against (\w+)", line, re.I):
            row = rows.get(target.capitalize(), {})
            field = "ap" if stat.lower() == "attack power" else "spell"
            if field in row and row[field] != int(value):
                del row[field]
                row["unknownAP" if field == "ap" else "unknownSpell"] = True
    for effect in phase.get("itemEffects", []):
        spell = effect.get("buffId")
        if spell == 1302545 and item_id == 249397 and "Undead" in rows:
            rows["Undead"]["pct"] = 1
        if spell in NOTES:
            targets, note = NOTES[spell]
            for key in targets.split("|"):
                if key in rows:
                    rows[key]["note"] = note
    # These tooltips explicitly double the item's bonus. Only the extra
    # portion belongs to this view. Keep the regular baseline independent.
    if item_id in (273817, 18537):
        row = rows.get("Undead" if item_id == 273817 else "Mechanical", {})
        if row.get("ap") and row["ap"] == base.get("stats", {}).get("14"):
            row["note"] = f'Item AP doubles from {row["ap"]} to {2 * row["ap"]}'
    if item_id == 278611 and "Snow" in rows and not rows["Snow"]:
        rows["Snow"]["note"] = "Item crit doubles from 1% to 2%"
    for key, row in rows.items():
        if not row:
            row["note"] = SET_NOTES.get(set_id, "Conditional effect • check tooltip")
    result["situations"] = rows
    if not valid(result):
        raise ValueError(f"Review situational data for {item_id}")
    return result
