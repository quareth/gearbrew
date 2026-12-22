"""Synthetic catalog tests for D1–D8 and V19, V21, V29–V32, V40."""
import copy
import json
import unittest
from pathlib import Path

from tools import catalog


def item(key, client_id, slot, **fields):
    return dict(key=key, id=client_id, slot=slot, status="verified", **fields)


def snapshot():
    provenance = {k: "test only" for k in catalog.PROVENANCE}
    provenance.update(date="2026-10-01", url="https://example.org")
    return {
        "build": catalog.BUILD, "provenance": provenance,
        "sets": {"watch": [{"count": 2, "stats": {"crit": 2}, "effects": {"reflect": True}}]},
        "items": [
            item("a", 100, 11, stats={"hit": 1, "crit": 1}),
            item("b", 101, 8, stats={"crit": 2}, enchant="e"),
            item("c", 102, 16, eitherHand=True, stats={"crit": 2}),
            item("d", 103, 13, set="watch"),
            item("e", 104, 8, kind="enchant", stats={"speed": 4}, speedMeaning="permanentOnFoot"),
            item("f", 105, 5, set="watch", conditionals=[dict(kind="proc", stat="defense", value=5)]),
        ],
        "acquisitions": [{"id": 101, "sources": [{"kind": "Quest", "label": "Quest → boots"}]}],
    }


def build(doc):
    return catalog.compile_catalog({"fixture": doc})


class CatalogTests(unittest.TestCase):
    def test_index_coverage_and_order(self):
        generated, report = build(snapshot())
        index = generated["index"]
        self.assertEqual(index["stat"]["crit"], ["b", "c", "a", "d", "f"])
        self.assertEqual(index["stat"]["speed"], ["e", "b"])
        self.assertEqual(index["statSimple"], {"hit": True})
        self.assertEqual(index["effect"]["reflect"], ["d", "f"])
        self.assertEqual(index["condition"]["proc"], ["f"])
        self.assertEqual(index["stat"]["defense"], ["f"])
        self.assertEqual(index["source"]["Quest"], ["b"])
        for slot, expected in ((11, ["a"]), (13, ["d"]), (16, ["c"])):
            self.assertEqual(index["slot"][slot], expected)
            self.assertEqual(index["slot"][slot + 1], expected)
        self.assertEqual(report["missingRoutes"], ["a", "c", "d", "e", "f"])

    def test_reject_invalid_items(self):
        for patch in (dict(key="a"), dict(id=100), dict(slot=21), dict(id=-10), dict(level=61),
                      dict(unreleased=True), dict(stats={"speed": 2.7}), dict(stats={"crit": True}),
                      dict(stats={"hit": float("inf")}), dict(set="missing"), dict(owned="bags"),
                      dict(enchant="a"), dict(enchant="absent")):
            doc = snapshot()
            doc["items"].append(item("x", 109, 1) | patch)
            with self.subTest(patch=patch), self.assertRaises(ValueError):
                build(doc)

    def test_rating_alias_not_a_percentage(self):
        doc = snapshot()
        doc["items"].append(item("g", 106, 2, stats={"hitRating": 14}))
        data, _ = build(doc)
        self.assertEqual(data["index"]["stat"]["hit"], ["a", "g"])
        self.assertNotIn("hit", data["index"]["statSimple"])
        self.assertEqual(data["items"]["g"]["stats"], {"hitRating": 14})

    def test_provenance_and_build_required(self):
        for field in catalog.PROVENANCE:
            doc = snapshot()
            del doc["provenance"][field]
            with self.subTest(field=field), self.assertRaises(ValueError):
                build(doc)
        with self.assertRaises(ValueError):
            build(snapshot() | {"build": "unknown"})

    def test_rates_and_overlap(self):
        clue = dict(kind="Raid", label="Raid drop", samples=100, period="2026-11",
                    estimated=False, publishRate=True)
        a = dict(clue, rate=.05, unit="fraction")
        b = dict(clue, rate=5, unit="percent")
        self.assertEqual(catalog.route(a), catalog.route(b))
        self.assertEqual(catalog.route(a)["percent"], 5)
        for case in (clue, dict(a, estimated=True), dict(b, samples=0), dict(b, publishRate=False)):
            self.assertNotIn("percent", catalog.route(case))
        with self.assertRaises(ValueError):
            catalog.route(dict(a, rate=5))
        doc = snapshot()
        doc["acquisitions"].append(dict(id=100, sources=[a, b, dict(b, rate=10)]))
        data, report = build(doc)
        self.assertEqual(data["items"]["a"]["sources"], [{"kind": "Raid", "label": "Raid drop"}])
        self.assertEqual(len(report["conflicts"]), 1)

    def test_no_unverified_imports(self):
        doc = snapshot()
        doc["items"].extend([dict(key="h", reason="classic", status="estimated"),
                             dict(key="i", reason="conflicting tooltip", status="conflict")])
        data, report = build(doc)
        self.assertEqual(data["count"], 6)
        self.assertEqual(report["estimated"][0]["key"], "h")
        self.assertEqual(report["conflicts"][0]["key"], "i")

    def test_partial_until_reviewed(self):
        doc = snapshot()
        for row in doc["items"]:
            row["sources"] = [dict(label="Test drop", kind="Raid")]
        self.assertTrue(build(doc)[0]["partial"])
        doc["coverageReviewed"] = True
        self.assertFalse(build(doc)[0]["partial"])
        doc["items"][0]["unknown"] = {"stamina": True}
        output, report = build(doc)
        self.assertTrue(output["partial"])
        self.assertEqual(report["unknownFields"], {"a": ["stamina"]})

    def test_variant_identity_and_fact_diff(self):
        doc = snapshot()
        before, _ = build(doc)
        doc["items"].append(item("variant", 100, 11, variant="suffix"))
        doc["items"][0]["stats"]["crit"] = 3
        doc["items"].pop(2)
        after, _ = build(doc)
        self.assertNotIn(100, after["byId"])
        self.assertEqual(list(catalog.changes(before, after)),
                         [("items", "a", "changed"), ("items", "c", "removed"),
                          ("items", "variant", "added")])

    def test_reproducible_and_preserves_input(self):
        doc = snapshot()
        original = copy.deepcopy(doc)
        data = catalog.emit(*build(doc))
        self.assertEqual(original, doc)
        doc["items"].reverse()
        self.assertEqual(data, catalog.emit(*build(doc)))
        self.assertIn("Quest → boots", data)
        self.assertEqual(catalog.lua('"\n\\'), '"\\"\\010\\\\"')

    def test_generated_files(self):
        root = Path(__file__).resolve().parents[1]
        data, coverage = catalog.read(root / "data")
        self.assertEqual(json.loads((root / "data/coverage.json").read_text()), coverage)
        self.assertEqual((root / "Gearbrew_Catalog/Data.lua").read_text(), catalog.emit(data, coverage))

    def test_real_crit_search(self):
        """V01, V31, V40. Reviewed 71542 craft and quest matches across both inputs."""
        from lupa.lua51 import LuaRuntime

        root = Path(__file__).resolve().parents[1]
        runtime = LuaRuntime()
        namespace = runtime.table()
        for module in ("Core", "Builds", "Evaluator", "Search"):
            runtime.execute((root / "Gearbrew" / f"{module}.lua").read_text(), "Gearbrew", namespace)
        runtime.execute((root / "Gearbrew_Catalog/Data.lua").read_text())
        # The original observations contain only Horde quest 7491. A later
        # snapshot adds 7496, corroborated by Zenial and both simulator inputs.
        observations = json.loads((root / "data/eg-link.json").read_text())["acquisitions"]
        alliance_pendant = any(row["id"] == 18404 and any(r.get("questID") == 7496
                               for r in row["sources"]) for row in observations)
        runtime.execute("""
            local G, alliancePendant = ...
            local s = {class="PALADIN",level=60,race="Human",faction="Alliance",equipped={},owned={},
                proficiencies={["Two-Handed Swords"]=true},stats={crit=10,parry=5}}
            local p = G.blank("Retribution")
            p.query.stat, p.query.sources = "crit", {Craft=true}
            local function pages()
                local found, cursor, steps = {}, nil, 0
                repeat
                    local rows, nextCursor, pending = G.page(s,p,GearbrewCatalog,cursor,1,1)
                    if not pending then
                        for _, row in ipairs(rows) do
                            assert(not found[row.item.id])
                            found[row.item.id] = row
                        end
                    end
                    cursor, steps = nextCursor, steps + 1
                    assert(steps <= 4000, "no progress")
                until not cursor
                return found
            end
            local found = pages()
            assert(found[3854].source:find("3497"))
            assert(found[7348].source:find("9145"))
            assert(found[7348].result.delta.parry == -1)
            assert(found[7348].result.delta.crit == 1)
            local function exact(expected)
                for _,id in ipairs(expected) do
                    assert(found[id], "missed "..id)
                    found[id] = nil
                end
                for id in pairs(found) do error("unexpected item "..id) end
            end
            assert(found[15062].item.stats.critRating==14)
            assert(not found[14152], "restricted to Mage")
            exact({3854,7348,12639,12640,12774,15056,15057,15058,15062,15063,
                18238,18405,18509,19050,20551,21278,22385,250598,252483,252484,252486,
                252605,252606,279253,279262,279269,7927,7935,7937,8347,15141,22384})
            s.class, s.proficiencies = "MAGE", {Staves=true}
            p.query.sources = {Quest=true}
            found = pages()
            assert(found[275648].source:find("92533"))
            assert(not found[13959] and not found[18366], "plate reached Mage")
            assert(found[13965].source:find("5102"))
            local alliance={275648,12548,13217,13965,15411,18369,260214,12752,18403,260219,270276,276786}
            if alliancePendant then
                assert(found[18404].route.questID==7496 and found[18404].route.faction=="Alliance")
                table.insert(alliance,18404)
            end
            exact(alliance)
            s.race,s.faction="Undead","Horde"
            found = pages()
            assert(found[13965].source:find("4974"))
            assert(found[18404].route.questID==7491 and found[18404].route.faction=="Horde")
            exact({275648,12110,13217,13965,15411,18369,18404,260214,270119,12752,18403,260219,270225,276786})
        """, namespace, alliance_pendant)


if __name__ == "__main__":
    unittest.main()
