"""V27, V30–V32. Check production indexes against unoptimized query results."""
from pathlib import Path
import unittest

from lupa.lua51 import LuaRuntime

from tools.catalog import indexes, lua

ROOT = Path(__file__).resolve().parents[1]


def fixture(count):
    items = {}
    for i in range(count):
        slot = (i % 11) + 1
        key = f"eq{i:05}"
        items[key] = dict(key=key, slot=slot, stats={"hit": (i * 19) % 24 + 1},
                          armorType="Cloth" if slot < 8 else "Plate",
                          sources=[dict(kind="Quest" if i % 3 else "Raid", label="Test")])
    return items


class SearchIndexTests(unittest.TestCase):
    def setUp(self):
        self.runtime = LuaRuntime()
        self.g = self.runtime.table()
        for module in ["Core", "Builds", "Evaluator", "Search"]:
            chunk = (ROOT / "Gearbrew" / f"{module}.lua").read_text()
            self.runtime.execute(chunk, "Gearbrew", self.g)

    def check(self, items, program):
        idx = indexes(items, {})
        data = self.runtime.execute("return " + lua(dict(items=items, index=idx, sets={})))
        self.runtime.execute("""
            local G,c = ...
            local s = {class="PALADIN",level=60,stats={hit=8},owned={},equipped={}}
            local p = G.blank()
            p.query.stat = "hit"
            local function read(size, budget)
                local seen, seq, cursor, pending, rows, steps = {}, {}, nil, nil, nil, 0
                repeat
                    rows, cursor, pending = G.page(s,p,c,cursor,size,budget)
                    if not pending then
                        for _,row in ipairs(rows) do
                            local id = row.item.key
                            assert(not seen[id], "duplicate "..id)
                            seen[id] = true
                            seq[#seq+1] = id
                        end
                    end
                    steps = steps + 1
                    assert(steps < 20000, "search did not advance")
                until not cursor
                return table.concat(seq,","), steps
            end
        """ + program, self.g, data)

    def test_first_result_and_deep_pages(self):
        items = fixture(5000)
        expected = sorted(items, key=lambda k: (-items[k]["stats"]["hit"], k))
        self.check(items, """
            local calls, evaluate = 0, G.evaluate
            G.evaluate = function(...)
                calls = calls + 1
                return evaluate(...)
            end
            local result, steps = read(12,128)
            assert(steps == 417, steps)
            assert(calls < 20000, calls)
            assert(result == """ + lua(",".join(expected)) + """)
        """)

    def test_mixed_interactions_caps_and_links(self):
        items = fixture(154)
        items["eq00020"]["unknown"] = {"hit": True}
        items["eq00000"]["unique"] = "exclusive"
        self.check(items, """
            s.equipped[1] = {slot=1,key="old",stats={hit=5}}
            s.owned.new = {key="new", slot=11, stats={hit=3}, owned="bags"}
            local function same()
                local fast = read(7,5)
                local runs = c.index.runs
                c.index.runs = nil
                local regular = read(11,256)
                c.index.runs = runs
                assert(fast==regular,fast.." vs "..regular)
            end
            same()
            p.query.armorType="Cloth"
            same()
            p.query.armorType="Plate"
            same()
            p.query.armorType=nil
            p.locks[2] = true
            same()
            p.query.sources={Quest=true}
            same()
            p.query.sort="slot"
            same()
            p.goals.hit = {mode="min",value=14}
            p.primary="hit"
            same()
            p.query.sort="default"
            same()
            s.class="MAGE"
            same()
            p.query.sort="stat"
            same()
            p.query.slot=6
            same()
        """)

    def test_unknown_generic_ratings_and_large_remainder(self):
        items = fixture(171)
        for i in range(35):
            key = "rating" + str(i)
            items[key] = dict(key=key, slot=5, stats={"hitRating": i+1}, sources=[])
        self.check(items, """
            assert(c.index.runs.hit)
            s.build="71427"
            local actual = read(7,10)
            c.index.runs = nil
            assert(actual == read(13,256))
            assert(actual:find("rating34"))
            local result = G.evaluate(s,p,c,{[5]="rating34"})
            assert(result.unknown.hit and not result.delta.hit)
        """)

    def test_spell_crit_orders_printed_ratings_across_pages(self):
        items = {}
        for i in range(1, 86):
            key = f"item{i:03}"
            stat = "critRating" if i % 2 else "spellCritRating"
            items[key] = dict(key=key, slot=1, armorType="Cloth", stats={stat: i}, sources=[])
        items["physical"] = dict(key="physical", slot=1, armorType="Cloth",
                                 stats={"critRating": 99}, attackTypeSpecific=True, sources=[])
        expected = ",".join(f"item{i:03}" for i in range(85, 0, -1))
        self.check(items, """
            for _,key in ipairs({"spellCrit", "spellCritRating"}) do
                p.query={armorType="Cloth",stat=key,sort="stat"}
                assert(read(7,11)==""" + lua(expected) + """, key)
            end
        """)

    def test_aliases_and_weapon_enchants(self):
        items = {
            "crit": dict(key="crit",slot=1,stats={"critRating": 18},sources=[]),
            "hit": dict(key="hit",slot=16,kind="enchant",stats={"hitRating": 15},sources=[]),
            "two": dict(key="two",slot=16,kind="enchant",requiresTwoHand=True,
                        stats={"hitRating": 15},attackTypeSpecific=True,sources=[]),
        }
        self.check(items, """
            for _,key in ipairs({"rangedCrit", "spellCrit", "spellCritRating"}) do
                p.query.stat=key
                assert(read(5,1)=="crit", key)
            end
            p.query.stat="spellHit"
            assert(read(5,1)=="hit")
            s.dualWield=true
            p.query={slot=17}
            assert(read(5,1)=="hit")
        """)


if __name__ == "__main__":
    unittest.main()
