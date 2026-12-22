"""D1–D8, V19, V29–V32 and V40. Independent import gates and release checks."""
from collections import Counter
import json
import unittest

from tools import catalog, import_forever as importer


class ForeverImport(unittest.TestCase):
    def setUp(self):
        self.row = dict(id=12587, type=1, armorType=2, phase=1, reqLvl=58, quality=3,
                        sources=[dict(drop=dict(zoneId=1583, npcId=10429, difficulty=1))],
                        scalingOptions={"0": dict(ilvl=63, stats={"17": 5, "18": 21})})
        self.check = dict(rl=58, il=63, q=3, c=4, k=2, s=1, st={"hit": .5, "crit": 1.5})
        self.boss = dict(kind="boss", creatures=[10429], encounter=3063, loot=[[12587, 0]])
        self.loot = dict(build=catalog.BUILD, instances=[dict(kind="dungeon", map=229, bosses=[self.boss])])

    def select(self, row=None, check=None, status="valid"):
        instances = importer.instance_index(self.loot)[12587]
        return importer.select(row or self.row, check or self.check, {"status": status}, instances)[0]

    def test_loot_identity_does_not_require_a_sample_or_rate(self):
        row = self.select()
        self.assertEqual(row["stats"], {"hitRating": 5, "critRating": 21})
        self.assertEqual(row["sources"], [dict(kind="Dungeon", label="Upper Blackrock Spire → Rend",
                                                encounterID=3063, npcID=10429, instanceID=229)])
        self.boss["creatures"] = [999]
        self.assertNotIn("npcID", self.select()["sources"][0])
        self.assertNotIn("Rend", self.select()["sources"][0]["label"])

    def test_build_and_identity_guards(self):
        for fields in (dict(phase=2), dict(reqLvl=61), dict(armorType=4), dict(limitCategory=92),
                       dict(randomSuffixOptions=[1]), dict(classAllowlist=[2])):
            self.assertIsNone(self.select(self.row | fields))
        for fields in (dict(e=1), dict(ra=1), dict(s=3), dict(q=4), dict(il=64), dict(n="Another item")):
            self.assertIsNone(self.select(check=self.check | fields))
        self.assertIsNone(self.select(status="removed"))
        self.loot["build"] = "wrong"
        with self.assertRaises(ValueError):
            importer.instance_index(self.loot)

    def test_disputed_value_can_be_found_but_has_no_amount(self):
        row = self.select(check=self.check | {"st": {"crit": 2, "hit": .5, "sta": 10}})
        self.assertEqual(row["statHints"], {"critRating": True})
        self.assertEqual(row["unknown"], {"critRating": True, "stamina": True})
        self.assertEqual(row["stats"], {"hitRating": 5})
        index = catalog.indexes({row["key"]: row}, {})
        for key in ("critRating", "crit", "spellCrit", "rangedCrit"):
            self.assertEqual(index["stat"][key], ["item:12587"])
        self.assertNotIn("stamina", index["stat"])
        with self.assertRaises(ValueError):
            catalog.properties(row | {"statHints": {"hitRating": True}})
        with self.assertRaises(ValueError):
            catalog.properties(dict(statHints=dict(speed=True), unknown=dict(speed=True)))

    def test_tier_and_route_are_distinct(self):
        candidate = self.row | dict(sources=[], scalingOptions={"0": {"ilvl": 70, "stats": {"18": 28}}})
        check = self.check | {"il": 65}
        hotfix = {"status": "valid"}
        self.assertIsNone(importer.select(candidate, check, hotfix, [])[0])
        tier = importer.select(candidate, check, hotfix, [], tier=True)[0]
        self.assertEqual(tier["sources"], [dict(kind="Raid", label="Tier 1 → route unconfirmed")])
        self.assertNotIn("critRating", tier["stats"])
        self.assertTrue(tier["unknown"]["critRating"])
        self.assertTrue(tier["unresolved"])

    def test_supplemental_reports_cannot_override_acquisition_or_item_checks(self):
        boss = dict(id=3487, npc=259911, name="untrusted label", loot=[dict(item=12587, chance=1)])
        raid = dict(map=3052, encounters=[boss, boss])
        reports = importer.raid_reports({3052: raid})[12587]
        self.assertEqual(reports, [dict(instanceID=3052, kind="Raid",
                                       label="Barrow Deeps → Del'lynar Songwood (reported)")])
        item = self.row | dict(sources=[])
        def select(w=item, check=self.check, hotfix=None):
            return importer.select(w, check, hotfix, [], reports=reports)[0]
        self.assertEqual(select()["sources"], reports)
        corroborated = select(w=item | dict(sources=[dict(drop=dict(zoneId=16871, npcId=259911))]))
        self.assertEqual(corroborated["sources"], reports)
        self.assertIsNone(select(w=item | dict(sources=[dict(drop=dict(zoneId=16597, npcId=250079))])))
        self.assertIsNone(select(hotfix={"status": "invalid"}))
        self.assertIsNone(select(check=self.check | dict(s=3)))
        self.assertIsNone(select(w=item | dict(phase=2)))
        self.assertIsNone(select(w=item | dict(sources=[dict(soldBy=dict(npcId=1))])))
        self.assertEqual(select(w=self.row, hotfix={"status": "valid"})["sources"][0]["kind"], "Dungeon")
        disputed = raid | dict(encounters=[boss, boss | dict(id=3490, npc=259912)])
        self.assertEqual(importer.raid_reports({3052: disputed})[12587][0]["label"],
                         "Barrow Deeps → reported drop")
        with self.assertRaisesRegex(ValueError, "map"):
            importer.raid_reports({249: raid})
        with self.assertRaisesRegex(ValueError, "item"):
            importer.raid_reports({3052: raid | dict(trash=[dict(item=-1)])})

    def test_reviewed_unplaced_requires_current_evidence(self):
        row = self.row | dict(id=278948, name="Fixture", sources=[])
        check = self.check | dict(n="Fixture")
        valid = dict(status="valid", name="Fixture")
        self.assertNotIn("sources", importer.select(row, check, valid, [])[0])
        self.assertIsNone(importer.select(row, check, None, [])[0])
        self.assertIsNone(importer.select(row, check, valid | dict(status="invalid"), [])[0])
        self.assertIsNone(importer.select(row | dict(id=23232), check, valid, [])[0])

    def test_observed_piece_keeps_only_corroborated_fallback_sources(self):
        item = self.row | dict(name="Fixture", sources=[dict(drop=dict(otherName="World Drop"))])
        check = self.check | dict(n="Fixture", src=[dict(t="world")])

        def supplement(comparison, existing=None):
            docs = [dict(items=[dict(id=12587, sources=existing or [])])]
            return importer.generate([item], dict(build=catalog.BUILD, instances=[]),
                                     {"12587": comparison}, {}, docs, set())[1]

        self.assertEqual(supplement(check), [dict(id=12587, sources=[dict(kind="World", label="World drop")])])
        self.assertEqual(supplement(check | dict(src=[])), [])
        self.assertEqual(supplement(check | dict(n="Other")), [])
        self.assertEqual(supplement(check | dict(e=True)), [])
        self.assertEqual(supplement(check, [dict(kind="Dungeon")]), [])

    def test_december_raid_drops_and_bonuses(self):
        c, _ = catalog.read(catalog.ROOT / "data")
        raid = {c["items"][key]["id"]: c["items"][key] for key in c["index"]["source"]["Raid"]}
        for zone, ids in (
                (2981, [266151, 278446, 278488, 278495, 280208, 280209]),
                (3052, [278670, 278671, 278913, 278916, 278937, 278940, 278941, 278943, 278945,
                        278946, 278957, 278964, 278967, 278969, 278975, 278977, 278988])):
            for item_id in ids:
                self.assertTrue(any(r.get("instanceID") == zone and r["kind"] == "Raid"
                                    for r in raid[item_id]["sources"]), item_id)
        self.assertEqual(raid[266151]["proficiency"], "Staves")
        self.assertEqual(raid[278969]["class"], "DRUID")
        self.assertNotIn(279519, c["byId"])  # No equipment type
        self.assertNotIn(272403, raid)  # Vendor listing
        for item, level in ((280450, 72), (280455, 70)):
            self.assertEqual(raid[item]["itemLevel"], level)
        for item, target, key, amount in ((278659, "Beasts", "spell", 28), (278668, "Beasts", "spell", 19),
                                           (291869, "Beasts", "spell", 53), (278614, "Giants", "ap", 42)):
            self.assertEqual(raid[item]["situations"][target][key], amount)
            self.assertIn(raid[item]["key"], c["index"]["situation"][target])

    def test_release_snapshot(self):
        c, report = catalog.read(catalog.ROOT / "data")
        for item, kind in ((2820, "Quest"), (11263, "Quest"), (10032, "Craft"), (8289, "World")):
            self.assertIn(c["byId"][item], c["index"]["source"][kind])
        self.assertIn("item:13811", report["missingRoutes"])
        audit = report["referenceAudit"]["forever"]
        self.assertEqual(sum(audit["outcomes"].values()), audit["simulatorIDs"])
        self.assertEqual(audit["tier1IDs"], 382)
        self.assertEqual(audit["missingTier1"], [])
        self.assertTrue(report["partial"])
        raid = [c["items"][key] for key in c["index"]["source"]["Raid"]]
        self.assertEqual(len(raid), len({i["id"] for i in raid}))
        counts = Counter(i["unverifiedSet"] for i in raid if 2098 <= i.get("unverifiedSet", 0) <= 2115)
        self.assertEqual(counts, {k: 6 for k in range(2098, 2116)})
        for item_id, npc in ((278203, 249790), (278555, 259867), (17067, 10184)):
            self.assertTrue(any(i["id"] == item_id and any(r.get("npcID") == npc for r in i["sources"])
                                for i in raid))
        for i in json.loads((catalog.ROOT / "data/forever.json").read_text())["items"]:
            if not c["items"][i["key"]]["sources"]:
                self.assertIn(i["id"], importer.REVIEWED_UNPLACED[catalog.BUILD])
                self.assertIn(i["key"], report["missingRoutes"])
            self.assertNotIn("name", i)
            self.assertFalse(any("percent" in r or "rate" in r for r in i.get("sources", [])))

    def test_live_corrections_and_disputed_glaive(self):
        data, _ = catalog.read(catalog.ROOT / "data")
        for item, changes in {
                6440: dict(stamina=-10), 9243: dict(strength=-5, spirit=-5), 18425: dict(intellect=-20),
                274380: dict(stamina=-6, spirit=-6), 274753: dict(intellect=-1), 278239: dict(stamina=-20),
                278475: dict(spirit=-5), 287034: dict(spirit=-10), 4746: dict(stamina=-11),
                9646: dict(agility=-5), 13359: dict(spirit=-10), 273646: dict(armor=43),
                274043: dict(stamina=-10)}.items():
            row = data["items"][data["byId"][item]]
            for key, amount in changes.items():
                self.assertEqual(row["stats"][key], amount)
                self.assertNotIn(key, row.get("unknown", {}))
                self.assertIn(row["key"], data["index"]["stat"][key])
        glaive = data["items"][data["byId"][269027]]
        self.assertNotIn("stamina", glaive["stats"])
        self.assertTrue(glaive["statHints"]["stamina"] and glaive["unknown"]["stamina"])
        self.assertNotIn(278987, data["byId"])

    def test_all_raid_pages_against_independent_slot_and_class_scan(self):
        from lupa.lua51 import LuaRuntime

        # No generated indices or runtime eligibility functions on the expected side.
        root = catalog.ROOT
        docs = [json.loads(p.read_bytes()) for p in (root / "data").glob("*.json") if p.stem != "coverage"]
        raid_ids = {row["id"] for doc in docs for rows in ("items", "acquisitions")
                    for row in doc.get(rows, []) if any(r["kind"] == "Raid" for r in row.get("sources", []))}
        pieces = [i for doc in docs for i in doc.get("items", []) if i["id"] in raid_ids and not i.get("kind")]
        weapons = {
            "PALADIN": {"Axes", "Maces", "Swords", "Polearms", "Two-Handed Axes", "Two-Handed Maces",
                        "Two-Handed Swords"},
            "MAGE": {"Staves", "Daggers", "Swords", "Wands"},
        }
        lua = LuaRuntime()
        ns = lua.table()
        for module in ("Core", "Builds", "Evaluator", "Search"):
            lua.execute((root / "Gearbrew" / f"{module}.lua").read_text(), "Gearbrew", ns)
        lua.execute((root / "Gearbrew_Catalog/Data.lua").read_text())
        pages = lua.eval("""
            function(G,player)
                local s={class=player,level=60,stats={},owned={},equipped={},proficiencies={}}
                local p=G.blank()
                p.query.sources={Raid=true}
                local found,cursor,n={},nil,0
                repeat
                    local rows,after,pending=G.page(s,p,GearbrewCatalog,cursor,11,57)
                    if not pending then
                        for _,row in ipairs(rows) do
                            assert(not found[row.item.id], "duplicate result")
                            found[row.item.id]=true
                        end
                    end
                    cursor,n=after,n+1
                    assert(n<1000)
                until not cursor
                return found
            end
        """)
        for player, allowed in weapons.items():
            expected = {i["id"] for i in pieces if i.get("class", player) == player
                        and ("classes" not in i or player in i["classes"])
                        and ("proficiency" not in i or i["proficiency"] in allowed)
                        and (player != "MAGE" or (not i.get("shield") and i.get("armorType", "Cloth") == "Cloth"))}
            self.assertEqual(set(pages(ns, player)), expected)
