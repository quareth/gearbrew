"""D5–D7 and V19, V29, V40. Offline checks for supplemental acquisition routes."""
import json
import unittest

from tools import import_eg, import_routes as routes


def comparison(kind, npc):
    return {"c": 4, "rl": 60, "src": [{"t": kind, "id": npc}]}


def roll():
    return {"kills": 1, "unconfirmed": 0, "items": {"15": {"drops": 1}}}


def sample():
    position = {"mapX": .6, "mapY": .9, "uiMap": 1417}
    return {
        "encounters.71346": {"9": {"kills": 1, "map": 329, "bosses": [10438]}},
        "loot.71346": {"rolls": {"encounter:9|threshold:2": roll()},
                       "sources": {"npc:10438|group": roll()}},
        "vendors.71346": {"15126": {"entries": {"item:16": {"itemId": 16}},
                                    "positions": [position]}}
    }


class SupplementalRoutes(unittest.TestCase):
    def setUp(self):
        self.checks = {"15": comparison("drop", 10438), "16": comparison("vendor", 15126)}

    def test_current_repair_service_without_merchandise(self):
        vendors = sample()["vendors.71346"]
        vendors["265883"] = {"repairs": True}
        raw = {"item_hotfixes.enUS": {"items": {}}, "quests.enUS": {"quests": {}},
               "vendors": {"vendors": vendors},
               "loot": {"rolls": {}, "sources": {"npc:10184|group": {"items": {}}}}}
        offers = [(item, clue["label"]) for item, clues in import_eg.acquisitions(raw).items()
                  for clue in clues if clue["kind"] == "Vendor"]
        self.assertEqual(offers, [(16, "Vendor #15126 → map 1417 (60, 90)")])
        vendors["265883"]["entries"] = []
        with self.assertRaisesRegex(ValueError, "vendor 265883"):
            import_eg.acquisitions(raw)

    def test_reject_unsupported(self):
        for unsupported in ({"e": 1}, {"rl": 61}, {"c": 0}, {"src": []},
                            {"src": [{"t": "vendor", "id": 10438}]},
                            {"src": [{"t": "drop", "id": 1111}]}):
            check = {"15": self.checks["15"] | unsupported}
            with self.subTest(unsupported=unsupported):
                self.assertEqual(routes.generate(sample(), check, set(), [], set()), [])
        self.assertEqual(routes.generate(sample(), self.checks, {15, 16}, [], set()), [])

    def test_deduplicate_and_preserve_age(self):
        data = sample()
        data["vendors.71139"] = data["vendors.71346"]
        data["loot.71139"] = data["loot.71346"]
        drop, vendor = routes.generate(data, self.checks, set(), [], set())
        self.assertEqual(len(drop["sources"]), 1)
        self.assertEqual(drop["sources"][0]["label"], "Stratholme → Maleki · seen 71346")
        self.assertEqual({r["kind"] for r in vendor["sources"]}, {"Vendor", "Reputation", "PvP"})
        self.assertTrue(all(r["observedBuild"] == 71346 for r in vendor["sources"]))
        existing = [{"id": 15, "sources": [{"kind": "Dungeon", "encounterID": 9}]},
                    {"id": 16, "sources": [{"kind": "Vendor", "label": "Vendor #15126"}]}]
        self.assertEqual(routes.generate(data, self.checks, set(), existing, set()), [])

    def test_ignore_quest_harvesting_and_unconfirmed(self):
        data = sample()
        loot = data["loot.71346"]
        loot["rolls"]["encounter:9|threshold:2"]["unconfirmed"] = 1
        for tag in ("npc:10438|quest|group", "npc:10438|spell:123", "object:10438"):
            loot["sources"] = {tag: roll()}
            self.assertEqual(routes.generate(data, {"15": self.checks["15"]}, set(), [], set()), [])

    def test_craft_exact_match(self):
        check = {"3488": {"src": [{"t": "craft", "sk": 164, "sp": 3293}]}}
        result = routes.generate({}, check, set(), [], {3488})
        self.assertEqual(result[0]["sources"][0]["label"], "Blacksmithing → recipe #3293")
        check["3488"]["src"][0]["sp"] += 1
        self.assertEqual(routes.generate({}, check, set(), [], {3488}), [])

    def test_restricted_quest_needs_confirmation(self):
        quest = {"raceMask": "aa2aaaaa4e0ab3b2", "level": 55, "minLevel": 44, "title": "Fixture",
                 "rewards": {"choices": [{"itemId": 17, "count": 1}]}}
        data = {"items": {"17": comparison("quest", 501)}, "quests": {}}
        def clues(faction):
            simulator = [{"id": 17, "sources": [{"quest": {"id": 501, "faction": faction}}]}]
            return list(routes.quest_clues({"501": quest}, data, simulator, set()))
        self.assertEqual(clues(None), [])
        self.assertEqual(clues(1), [])
        self.assertEqual(clues(2)[0][1]["faction"], "Horde")
        data["quests"]["501"] = {"f": "H"}
        self.assertEqual(clues(None)[0][1]["questID"], 501)
        self.assertEqual(clues(1), [])
        quest["raceMask"] = "0000000000000020"
        self.assertEqual(clues(2), [])

    def test_snapshot(self):
        folder = routes.eg.ROOT / "data"
        def clues(name):
            data = json.loads((folder / name).read_text())
            return {x["id"]: x["sources"] for x in data["acquisitions"]}
        base = clues("eg-link.json")
        extra = clues("routes.json")
        # EG samples vary. Retain the corroborated earlier sighting when
        # this client has no new Emberseer observation.
        sightings = base.get(12929, []) + extra.get(12929, [])
        self.assertEqual(len(sightings), 1)
        self.assertEqual(sightings[0]["label"].split(" · ")[0], "Upper Blackrock Spire → Emberseer")
        self.assertEqual(extra[13524][0]["npcID"], 10438)
        self.assertEqual(extra[11287][0]["recipeID"], 14293)
        self.assertEqual({r["faction"] for r in extra[17743]}, {"Horde", "Alliance"})
        for records in extra.values():
            identities = set()
            for r in records:
                self.assertTrue("rate" not in r and "percent" not in r)
                if r["kind"] == "Craft":
                    self.assertIn("recipeID", r)
                    continue
                if r["kind"] == "Quest":
                    self.assertIn("questID", r)
                    self.assertIn(r["faction"], {"Horde", "Alliance"})
                    continue
                self.assertIn(f"seen {r['observedBuild']}", r["label"])
                key = (r["kind"], r["npcID"])
                self.assertNotIn(key, identities)
                identities.add(key)
