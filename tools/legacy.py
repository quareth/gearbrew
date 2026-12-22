"""Preserve the reviewed 71427 catalog while weekly imports update the live one.

Only the build tools read this sparse reverse diff. The game selects prebuilt
lists once when the catalog loads. Empty slots, sources and sort order matter.
"""
import argparse
from hashlib import sha256
import json
from pathlib import Path

if __package__:
    from . import catalog
else:
    import catalog

BUILD = "1.60.1.71427"
PATH = catalog.ROOT / "tools/legacy71427.json"
GROUPS = ("items", "sets", "byId", "sourcesById")


def signature(data):
    facts = {k: data[k] for k in GROUPS}
    return sha256(json.dumps(facts, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def delta(live, old):
    if old["build"] != BUILD or live["build"] != "1.60.1.71542":
        raise ValueError("Check legacy and live builds")
    result = {"build": BUILD, "sha256": signature(old)}
    # Alphabetical rank shifts are numerous and independent of item facts.
    # Keep one vector in the old all-items order, including empty enchant ranks.
    result["ranks"] = [old["items"][k].get("nameOrder", 0) for k in old["index"]["all"]]
    for group in GROUPS:
        left, right = live[group], old[group]
        changes = {}
        for key in sorted(left.keys() | right.keys()):
            if left.get(key) == right.get(key):
                continue
            if group == "items" and key in left and key in right:
                a, b = left[key], right[key]
                fields = {k: b.get(k) for k in sorted(a.keys() | b.keys())
                          if k != "nameOrder" and a.get(k) != b.get(k)}
                if fields:
                    changes[key] = fields
            else:
                changes[key] = right.get(key)
        result[group] = changes
    return result


def write(live, old, destination=PATH):
    data = delta(live, old)
    # One change per line makes the regenerated difference reviewable.
    rows = [f'  "build": "{BUILD}"', f'  "sha256": "{data["sha256"]}"']
    rows.append('  "ranks": ' + json.dumps(data["ranks"], separators=(",", ":")))
    for group in GROUPS:
        lines = [json.dumps(str(k)) + ":" + json.dumps(v, ensure_ascii=False, separators=(",", ":"))
                 for k, v in data[group].items()]
        body = "\n    " + ",\n    ".join(lines) + "\n  " if lines else ""
        rows.append(f'  "{group}": {{{body}}}')
    destination.write_text("{\n" + ",\n".join(rows) + "\n}\n")


def restore(live, diff):
    old = {"build": diff["build"], "partial": True}
    for group in GROUPS:
        entries = old[group] = live[group].copy()
        for key, patch in diff[group].items():
            if group in ("byId", "sourcesById"):
                key = int(key)
            if patch is None:
                del entries[key]
            elif group == "items":
                record = entries.get(key, {}) | patch
                entries[key] = {k: v for k, v in record.items() if v is not None}
            else:
                entries[key] = patch
    if len(diff["ranks"]) != len(old["items"]):
        raise ValueError("Check legacy item count and alphabetical ranks")
    for key, rank in zip(sorted(old["items"]), diff["ranks"]):
        if rank:
            old["items"][key] = old["items"][key] | {"nameOrder": rank}
    if old["build"] != BUILD or signature(old) != diff["sha256"]:
        raise ValueError("Legacy facts changed. Rebase the 71427 differences against the new import.")
    old["count"] = len(old["items"])
    old["index"] = catalog.indexes(old["items"], old["sets"])
    return old


def emit(live):
    diff = json.loads(PATH.read_bytes())
    old = restore(live, diff)
    lua = catalog.lua
    lines = ["-- 71427 only. Precomputed by tools/legacy.py from the 1.14.0 snapshot.",
             "function GearbrewCatalog:apply71427()", "  local item", f'  self.count={old["count"]}']

    def assign(table, key, value):
        lines.append(f'  {table}[{lua(key)}]=' + ("nil" if value is None else lua(value)))

    for group in GROUPS:
        for key, values in diff[group].items():
            if group in ("byId", "sourcesById"):
                key = int(key)
            if group == "items" and values and key in live[group]:
                lines.append(f"  item=self.items[{lua(key)}]")
                for field, value in values.items():
                    assign("item", field, value)
            else:
                assign("self." + group, key, values)
    for group in sorted(live["index"].keys() | old["index"].keys()):
        before, after = live["index"].get(group), old["index"].get(group)
        if before == after:
            continue
        if isinstance(before, dict) and isinstance(after, dict):
            for key in sorted(before.keys() | after.keys()):
                if before.get(key) != after.get(key):
                    assign("self.index." + group, key, after.get(key))
        else:
            assign("self.index", group, after)
    lines.extend(["  local ranks=" + lua(diff["ranks"]),
                  "  for i,key in ipairs(self.index.all) do",
                  "    if ranks[i]>0 then self.items[key].nameOrder=ranks[i] end",
                  "  end", "end"])
    return lines


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previous", type=Path, help="Data directory of the previously reviewed checkout")
    args = parser.parse_args()
    prior, _ = catalog.read(args.previous, comparison=True)
    if prior["build"] != BUILD:
        prior = restore(prior, json.loads((args.previous.parent / "tools" / PATH.name).read_bytes()))
    write(catalog.read(catalog.ROOT / "data")[0], prior)
