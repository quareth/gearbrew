"""Equipment browsing metadata. I1–I4, D5–D8, V01, V29–V32."""
import unittest

from tools import catalog, import_browse, situations


class BrowseFacts(unittest.TestCase):
    def setUp(self):
        self.items = [{"id": 5, "sources": [{"kind": "Raid"}]}, {"id": 8, "kind": "enchant"},
                      {"id": 4, "sources": []}]
        self.sim = {5: {"name": "Vale-Watcher's Hood", "scalingOptions": {"0": {"ilvl": 70}}}}
        self.checks = {"5": {"n": "Vale-Watcher's Hood", "il": 65}, "4": {"n": "Amber Ring", "il": 20}}
        self.scans = [{"4": {"name": "Amber Ring", "itemLevel": 20}}]

    def generate(self):
        return import_browse.generate(self.items, self.sim, self.checks, self.scans)

    def test_deterministic_search_facts(self):
        entries = self.generate()
        self.assertEqual(entries, {"4": dict(itemLevel=20, words="amber ring", nameOrder=1),
                                   "5": dict(itemLevel=70, words="hood vale watchers", nameOrder=2,
                                             reportedLevel=True)})
        self.items.reverse()
        self.assertEqual(self.generate(), entries)

    def test_no_unreviewed_levels_labels_or_ids(self):
        for field in ({"il": 60}, {"n": "Other item"}):
            check = self.checks["5"]
            self.checks["5"] = check | field
            with self.assertRaises(ValueError):
                self.generate()
            self.checks["5"] = check
        self.items[0]["sources"] = []
        with self.assertRaises(ValueError):
            self.generate()
        self.items = self.items[2:] * 2
        with self.assertRaises(ValueError):
            self.generate()

    def test_contexts_stay_independent_and_disputes_are_local(self):
        base = {"stats": {"14": 12}, "weaponDamageMin": 100, "weaponDamageMax": 140,
                "mobTypeStats": [{"mobTypes": [1, 8], "stats": {"14": 12, "15": 12}}],
                "areaStats": [{"areaType": 1, "stats": {"5": 18}}]}
        phase = {"type": 13, "weaponSpeed": 2.8, "scalingOptions": {"0": base}}
        check = {"d": [100, 140, 2.8], "fx": [{"en": "+15 Attack Power against Beasts"}]}
        record = situations.facts(1, phase, check)
        self.assertEqual(record["interval"], 2.8)
        self.assertEqual(record["weaponMean"], 120)
        self.assertEqual(record["situations"], {"Beasts": {"unknownAP": True}, "Undead": {"ap": 12},
                                                 "Forest / grassland": {"spell": 18}})
        self.assertEqual(base["stats"], {"14": 12})
        self.assertNotIn("interval", situations.facts(1, phase | {"weaponSpeed": 3}, check))
        self.assertNotIn("weaponMean", situations.facts(1, phase, check | {"d": [101, 142, 2.8]}))
        self.assertNotIn("interval", situations.facts(1, phase | {"type": 14, "rangedWeaponType": 5}, check))
        base["mobTypeStats"][0]["stats"]["15"] = 16
        with self.assertRaisesRegex(ValueError, "Review situational stats"):
            situations.facts(1, phase, check)

    def test_unit_stats_vectors_preserve_targets_and_keep_areas_conditional(self):
        def read(bonus):
            base = {"mobTypeStats": [{"mobTypes": [1, 8], **bonus}],
                    "areaStats": [{"areaType": 2, "unitStats": {"stats": [6]}},
                                  {"areaType": 1, "unitStats": {"stats": [0]*32 + [7]*5}}]}
            return situations.facts(1, {"scalingOptions": {"0": base}}, {})
        row = read({"unitStats": {"stats": [0]*14 + [24, 24]}})
        self.assertEqual(row, read({"stats": {"14": 24, "15": 24}}))
        self.assertEqual(row["situations"], {"Beasts": {"ap": 24}, "Undead": {"ap": 24},
                                             "Mountains": {"strength": 6}, "Forest / grassland": {"resist": 7}})
        for bonus in ({"stats": {"14": 10}, "unitStats": {"stats": [6]}},
                      {"unitStats": {"stats": [0]*14 + [24, 20]}},
                      {"unitStats": {"stats": [0]*32 + [7]}},
                      {"unitStats": {"stats": [False]}}, {"unitStats": {"newFormat": [6]}},
                      {"unitStats": {"pseudoStats": [1]}}, {"unitStats": {}}, {}):
            with self.subTest(bonus=bonus), self.assertRaisesRegex(ValueError, "Review situational stats"):
                read(bonus)

    def test_snow_crit_does_not_stack_attack_channels(self):
        values = [0]*14 + [1, 1] + [0]*9 + [1]
        effect = {"areaType": 3, "unitStats": {"pseudoStats": values}}
        phase = {"scalingOptions": {"0": {"areaStats": [effect]}}}
        fact = situations.facts(278611, phase, {})
        self.assertEqual(fact, {"situations": {"Snow": {"note": "Item crit doubles from 1% to 2%"}}})
        values[15] = 2
        with self.assertRaisesRegex(ValueError, "Review situational stats"):
            situations.facts(278611, phase, {})

    def test_reject_bad_situational_facts(self):
        for bad in ({"ap": -5}, {"pct": True}, {"unknownAP": True, "ap": 45}, {"need": 4},
                    {"group": 163, "need": 2, "setAP": 300}, {"note": "|Tfake:12|t"}):
            self.assertFalse(situations.valid({"situations": {"Undead": bad}}))
        self.assertFalse(situations.valid({"interval": float("nan")}))
        self.assertFalse(situations.valid({"situations": {"Invented": {"ap": 42}}}))
        with self.assertRaisesRegex(ValueError, "set membership"):
            situations.facts(1, {"setId": 163, "scalingOptions": {"0": {}}}, {})

    def test_entire_release_has_separate_item_levels(self):
        c, report = catalog.read(catalog.ROOT / "data")
        self.assertEqual(report["searchableEquipment"], report["equipment"])
        self.assertEqual(report["situationalEquipment"], sum("situations" in i for i in c["items"].values()))
        # The two reviewed snapshots differ by seven new level conflicts
        # and one resolution. Maintenance also checks every ID against Zenial.
        revision = report["sources"]["browse"]["version"].split(",")[0].split("/")[-1]
        if revision == "731bf6b47cc797969b1bc514d54811bf213bf96c":
            self.assertEqual(len(report["reportedItemLevels"]), 282)
        elif revision == "0413794df13ccefc801c7fd2b789ecb720919c76":
            self.assertEqual(len(report["reportedItemLevels"]), 288)
            added = {280450, 278446, 280208, 280912, 280883, 280919, 278495}
            self.assertTrue(added.issubset(report["reportedItemLevels"]))
            self.assertNotIn(280207, report["reportedItemLevels"])
        self.assertEqual(report["reportedItemLevels"], sorted(
            {i["id"] for i in c["items"].values() if i.get("reportedLevel")}))
        eye = c["items"]["item:12587"]
        self.assertEqual((eye["level"], eye["itemLevel"]), (58, 63))
        for item in c["items"].values():
            if item.get("kind") == "enchant":
                self.assertNotIn("itemLevel", item)
                continue
            self.assertGreater(item["itemLevel"], 0)
            self.assertTrue(item["words"])
            self.assertGreater(item["nameOrder"], 0)
            if item.get("reportedLevel"):
                self.assertIn(item["itemLevel"], (68, 70, 72))
                self.assertIn(item["key"], c["index"]["source"]["Raid"])
