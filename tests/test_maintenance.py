"""D1–D8, P5–P7, L1, L4–L5. Maintenance never needs the network during CI tests."""
import copy
import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from tools import catalog, legacy, maintenance as m, sources


class MaintenanceTests(unittest.TestCase):
    def setUp(self):
        self.source = copy.deepcopy(sources.TARGET["sources"]["eg"])
        self.target = {"build": sources.BUILD, "sources": {"eg": self.source}}
        self.tree = [{"path": path.format(build=sources.BUILD), "type": "blob",
                      "mode": "100644", "sha": pin["blob"]} for path, pin in self.source["files"].items()]
        self.tree.extend({"path": k, "sha": v, "type": "blob", "mode": "100644"}
                         for k, v in self.source["notices"].items())

    def probe(self):
        return m.probe(self.target, lambda src: ("c" * 40, self.tree))

    def test_unchanged_heads_use_one_small_request_per_provider(self):
        with patch.object(m, "fetch", return_value=self.source["commit"].encode()) as get:
            plan = m.probe(self.target)
        self.assertEqual(get.call_count, 1)
        self.assertFalse(plan["changes"] or plan["holds"])
        self.tree.append({"path": "README.md", "sha": "d" * 40, "type": "blob", "mode": "100644"})
        self.assertEqual(self.probe(), plan)
        with self.assertRaises(ValueError):
            m.candidate_lock(plan, lambda _: self.fail("download on no-op"))

    def test_changed_file_only_and_idempotent_key(self):
        raw = b'{"meta":{}}'
        self.tree[0]["sha"] = hashlib.sha1(b"blob %d\0" % len(raw) + raw).hexdigest()
        plan = self.probe()
        calls = []
        lock, _ = m.candidate_lock(plan, lambda url: calls.append(url) or raw)
        self.assertEqual(len(calls), 1)
        self.assertIn("/" + "c" * 40 + "/", calls[0])
        self.assertIn(sources.BUILD, calls[0])
        self.assertEqual(lock["build"], sources.BUILD)
        self.assertNotEqual(lock["sources"]["eg"], self.source)
        self.assertEqual(sources.TARGET["sources"]["eg"], self.source)
        later = copy.deepcopy(plan)
        later["changes"]["eg"]["commit"] = "d" * 40
        self.assertEqual(m.fingerprint(plan), m.fingerprint(later))
        later["changes"]["eg"]["files"]["another"] = "d" * 40
        self.assertNotEqual(m.fingerprint(plan), m.fingerprint(later))
        with self.assertRaisesRegex(ValueError, "Source changed"):
            m.candidate_lock(plan, lambda _: b"wrong file")

    def test_holds_cannot_update_the_release(self):
        self.tree.pop(0)
        self.tree[-1]["sha"] = "e" * 40
        self.tree.append({"path": "data/wowf/1.100.0.12345", "type": "tree"})
        self.tree[0]["sha"] = "f" * 40
        plan = self.probe()
        self.assertTrue(plan["changes"])
        self.assertEqual(len(plan["holds"]), 3)
        self.assertIn("1.100.0.12345", m.summary(plan))
        with self.assertRaises(ValueError):
            m.candidate_lock(plan, lambda _: self.fail("download during hold"))

    def test_truncated_metadata_is_an_error(self):
        with patch.object(m, "fetch", side_effect=[b"d"*40, b'{"truncated":true}']):
            with self.assertRaisesRegex(ValueError, "Incomplete"):
                m.upstream(self.source)

    def test_isolated_stage_has_release_inputs_and_changed_raid_files(self):
        source = sources.TARGET["sources"]["spyglass"]
        raid = ".contribute/data/raids/the_barrow_deeps.json"
        uri = f"{source['repo']}/{source['commit']}/{raid}"
        with TemporaryDirectory() as folder, patch.object(m.subprocess, "run"):
            work, cache = Path(folder) / "copy", Path(folder) / "cache"
            cache.mkdir()
            m.stage(work, sources.TARGET, {uri: b"fixture"}, cache)
            for name in ("README.md", "LICENSE"):
                self.assertEqual((work / name).read_bytes(), (m.ROOT / name).read_bytes())
            self.assertEqual((cache / "the_barrow_deeps.json").read_bytes(), b"fixture")

    def test_only_new_unplaced_equipment_is_reported(self):
        equipment = dict(phase=1, type=1, reqLvl=60)
        previous = dict(items=[equipment | dict(id=1)])
        rows = [equipment | dict(id=k) for k in range(1, 6)]
        rows.extend([dict(id=6, phase=1), equipment | dict(id=7, phase=2),
                     equipment | dict(id=8, reqLvl=61)])
        snapshot = dict(items={"a": dict(id=2, sources=[dict(kind="Raid")]),
                               "b": dict(id=3, sources=[]),
                               "c": dict(id=4, kind="enchant", sources=[dict(kind="Craft")])},
                        sourcesById={5: [dict(kind="Vendor")]})
        self.assertEqual(m.unplaced_items(previous, dict(items=rows), snapshot), [3, 4])

    def test_cross_build_comparison_never_relaxes_packaging(self):
        with TemporaryDirectory() as folder:
            root = Path(folder)
            older = dict(build="1.60.1.71139", provenance={k: "test" for k in catalog.PROVENANCE})
            older["provenance"].update(url="https://example.org", date="2026-01-01")
            (root / "a.json").write_text(json.dumps(older))
            self.assertEqual(catalog.read(root, comparison=True)[0]["build"], older["build"])
            with self.assertRaisesRegex(ValueError, "wrong Forever build"):
                catalog.read(root)
            (root / "b.json").write_text(json.dumps(older | {"build": sources.BUILD}))
            with self.assertRaisesRegex(ValueError, "wrong Forever build"):
                catalog.read(root, comparison=True)

    def test_report_excludes_index_noise_but_includes_sets_and_routes(self):
        old = {"items": {"a": {"id": 1, "nameOrder": 1}, "b": {"id": 2, "set": "x"},
                         "c": {"id": 3, "stats": {"crit": 2}}}, "sets": {"x": []}, "sourcesById": {}}
        new = copy.deepcopy(old)
        new["items"]["a"]["nameOrder"] = 5
        del new["items"]["c"]
        new["sets"]["x"] = [{"count": 2}]
        new["sourcesById"][4] = [{"kind": "Quest"}]
        gaps = {k: [] for k in ("conflicts", "missingRoutes", "unknownFields", "unresolvedInteractions")}
        gaps.update(equipment=3, enchants=0)
        changes, note = m.impact(old, new, gaps, [(f"preset{x}", {x}) for x in range(1, 5)])
        self.assertEqual(len(changes), 3)
        self.assertNotIn("preset1", note)
        for i in (2, 3, 4):
            self.assertIn(f"preset{i}", note)
        presets = dict(m.presets())
        self.assertEqual(len(presets), 60)
        self.assertIn(13209, presets["Undead Slayer"])
        self.assertIn(11629, presets["Beastslayer"])

    def test_legacy_rebase_keeps_exact_release_facts(self):
        live, _ = catalog.read(catalog.ROOT / "data")
        diff = json.loads(legacy.PATH.read_bytes())
        old = legacy.restore(live, diff)
        # All 71427 item fields, sets, clues and lookups from 1.14.0.
        self.assertEqual(legacy.signature(old), "576995e7bb9f6321bea73f273d8b3ca24ef9f6ddd13da69d010ea2bc1a9903e8")
        self.assertEqual(len(old["byId"]), 4434)
        self.assertNotIn(278613, old["byId"])
        self.assertIn("tools/legacy71427.json", m.CANDIDATE)
        live["items"].pop("item:12587")
        live["byId"].pop(12587)
        with self.assertRaises(ValueError):
            legacy.restore(live, diff)
        with TemporaryDirectory() as folder:
            output = Path(folder) / "legacy.json"
            legacy.write(live, old, output)
            self.assertEqual(legacy.restore(live, json.loads(output.read_bytes())), old)

    def test_pins_and_runtime_guards_match(self):
        self.assertEqual(catalog.BUILD, sources.BUILD)
        for name, src in sources.TARGET["sources"].items():
            self.assertTrue(m.SHA.fullmatch(src["commit"]), name)
            for path, info in src["files"].items():
                self.assertTrue(m.SHA.fullmatch(info["blob"]), path)
                self.assertRegex(info["sha256"], "^[0-9a-f]{64}$")
        version, build = sources.BUILD.rsplit(".", 1)
        client = (sources.ROOT / "Gearbrew/Client.lua").read_text()
        self.assertIn(f'project ~= {sources.TARGET["project"]}', client)
        # Exercise the shared item/snapshot guard rather than its spelling.
        from lupa.lua51 import LuaRuntime
        lua = LuaRuntime()
        namespace = lua.table()
        lua.execute(client, "Gearbrew", namespace)
        lua.execute('function InCombatLockdown() return false end')
        lua.globals().WOW_PROJECT_ID = sources.TARGET["project"]
        lua.globals().GetBuildInfo = lua.eval("function(v,b,i) return function() return v,b,'',i end end")(
            version, build, sources.TARGET["interface"])
        self.assertTrue(namespace.Client.safe()[0])
        choose = namespace.Client.catalogBuild
        for reviewed in ("71427", build):
            self.assertEqual(choose(reviewed, version), (reviewed, False))
        for number in ("71091", "71428", "71541"):
            self.assertEqual(choose(number, version), ("71427", True))
        self.assertEqual(choose("99999", version), ("71542", True))
        self.assertEqual(choose("71600", "1.60.2"), ("71542", True))
        self.assertIsNone(choose("bad", version))
        self.assertIsNone(choose("71542", "1.61.0"))
        bootstrap = (sources.ROOT / "Gearbrew/Bootstrap.lua").read_text()
        self.assertIn(f'c.build ~= "{sources.BUILD}"', bootstrap)
