"""D1–D8. Deliberately small numeric fixtures independent of external caches."""
from pathlib import Path
import json
import unittest

from tools import import_observed as obs
from tools import catalog


class ObservedFacts(unittest.TestCase):
    def setUp(self):
        self.input = dict(id=45, type=10, armorType=1, quality=3, reqLvl=55, phase=1,
                          scalingOptions={"0": dict(ilvl=63, stats={"0": 8, "18": 21, "27": 54})})
        self.comparison = dict(q=3, rl=55, il=63, c=4, k=1, s=8, ar=54,
                               st=dict(str=8, crit=1.5, sta=-4))

    def test_agreement_and_omitted_downside(self):
        item = obs.select(self.input, self.comparison, [])
        self.assertEqual(item["stats"], {"strength": 8, "critRating": 21, "armor": 54})
        self.assertEqual(item["unknown"], {"stamina": True})
        self.assertNotIn("speed", item["stats"])
        self.assertEqual(item["armorType"], "Cloth")
        self.comparison["st"]["crit"] = 15
        changed = obs.select(self.input, self.comparison, [])
        self.assertIn("critRating", changed["unknown"])
        self.assertNotIn("critRating", changed["stats"])

    def test_release_and_restrictions(self):
        for update in (dict(phase=2), dict(reqLvl=61), dict(randomSuffixOptions=[1]),
                       dict(armorType=4), dict(classAllowlist=[8]), dict(setId=2),
                       dict(quality=4), dict(unique=True), dict(limitCategory=12)):
            with self.subTest(update=update):
                self.assertIsNone(obs.select(self.input | update, self.comparison, []))
        for update in (dict(e=1), dict(ra=20), dict(cl=16), dict(il=37), dict(s=1)):
            self.assertIsNone(obs.select(self.input, self.comparison | update, []))
        mage = obs.select(self.input | dict(classAllowlist=[8]), self.comparison | dict(cl=128), [])
        self.assertEqual(mage["class"], "MAGE")

    def test_no_unobserved_simulator_items(self):
        raw = {"item_hotfixes.enUS": {"items": {}}, "zen": {"items": {"45": self.comparison}},
               "quests.enUS": {"quests": {}}, "vendors": {"vendors": {}},
               "loot": {"rolls": {}, "sources": {"npc:10184|group": {"items": {}}}}}
        def select(known, reserved=set()):
            return obs.generate(raw, [self.input], {}, known, reserved)
        self.assertFalse(select(set()))
        self.assertTrue(select({45}))
        self.assertFalse(select({45}, {45}))
        raw["item_hotfixes.enUS"]["items"]["45"] = {"status": "removed"}
        self.assertFalse(select({45}))

    def test_missing_weapon_spell_fields_require_a_matching_scan(self):
        weapon = dict(id=45, type=13, handType=1, weaponType=2, quality=2, phase=1,
                      scalingOptions={"0": dict(ilvl=59, stats={"13": 4, "4": 97, "5": 32})})
        check = dict(q=2, rl=0, il=59, c=2, k=15, s=21, st={"spi": 4})
        scan = dict(itemLevel=59, minLevel=0, quality=2,
                    stats={"ITEM_MOD_SPELL_DAMAGE_DONE_SHORT": 32, "ITEM_MOD_SPELL_HEALING_DONE_SHORT": 97})
        result = obs.select(weapon, check, [], scan)
        self.assertEqual(result["stats"], {"healing": 97, "spellDamage": 32, "spirit": 4})
        for bad in (None, scan | {"quality": 3}, scan | {"itemLevel": 58},
                    scan | {"stats": {"ITEM_MOD_SPELL_POWER_SHORT": 97}}):
            self.assertTrue(obs.select(weapon, check, [], bad)["unknown"]["spellDamage"])
        conflict = check | {"st": {"spi": 4, "heal": 31}}
        self.assertTrue(obs.select(weapon, conflict, [], scan)["unknown"]["healing"])

    def test_recipe_requires_matching_profession_output_and_spell(self):
        records = obs.recipes("[9145]={165,100,100,125,137,150,7348,20,0},")
        sample = dict(id=7348, sources=[dict(crafted=dict(profession=8, spellId=9145))])
        self.assertEqual(next(obs.crafted(sample, records))["recipeID"], 9145)
        for bad in ({9145: (164, 7348)}, {1: (165, 7348)}, {9145: (165, 300)}):
            self.assertFalse(list(obs.crafted(sample, bad)))

    def test_routes_require_agreement(self):
        sample = dict(id=1, sources=[dict(quest=dict(id=7, faction=1))])
        for check, expected in (("A", {"7": "Alliance"}), ("H", {}), (None, {})):
            factions = obs.faction_checks([sample], {"quests": {"7": {"f": check}}}, {1})
            self.assertEqual(factions["questID"], expected)
        self.assertFalse(obs.faction_checks([sample], {}, set())["questID"])

    def test_real_release(self):
        folder = Path(__file__).resolve().parents[1] / "data"
        doc = json.loads((folder / "observed.json").read_text())
        self.assertEqual(doc["build"], catalog.BUILD)
        live = {item["id"]: item for item in doc["items"]}
        for i, stat, value in ((4746, "stamina", -11), (274043, "stamina", -10),
                               (9646, "agility", -5), (13359, "spirit", -10), (273646, "armor", 43)):
            self.assertNotIn(stat, live[i].get("unknown", {}))
            self.assertEqual(live[i]["stats"][stat], value)
        self.assertEqual(live[18807]["class"], "SHAMAN")
        self.assertEqual(live[14146]["classes"], {"MAGE": True, "PRIEST": True, "WARLOCK": True})
        self.assertEqual(live[14152]["profession"], "Tailoring")
        self.assertEqual(live[22383]["stats"]["spellDamage"], 94)
        self.assertEqual(live[275698]["stats"]["healing"], 94)
        self.assertTrue(all("name" not in item for item in live.values()))
        self.assertEqual({i["slot"] for i in live.values()}, set(range(1, 19)) - {4, 12, 14})
