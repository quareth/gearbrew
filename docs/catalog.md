# Maintaining the Gearbrew catalog

The offline builder covers D1–D8 and L4. [Coverage](../data/coverage.json) identifies the build, source terms, measured scope, missing routes and unresolved claims. [Evidence](evidence.md) describes the specific upstream checks. The `corroboratedEquipmentRecords` count describes source agreement on selected facts. Live-client checks are separate. A source clue for an item ID cannot establish its properties or whether a particular player can use it.

The [weekly workflow](maintenance.md) compares the active source files in `tools/forever.json`. It builds candidate changes in isolation. The steps below also apply to a manual review or a new client build.

## Update procedure

1. Confirm the Forever project, build, APIs and hotfix history. Keep one compatible build per snapshot. Change the build in `tools/forever.json` and the runtime compatibility guard together only after revalidation. For a new provider, inspect the terms for each field and upstream dependency. A code license alone grants no general permission to redistribute data or artwork.
2. Retain permitted, normalized observations under `data/*.json`. Keep private exports, logs and raw third-party caches outside the checkout. Require an attributable, independently reviewed source for every claim. Inspect unknown or changed effects against the supported client. Do not certify a mechanic from an interpretation or Classic estimate.
3. Run the following from the repository root using Python 3.9 or later. For new upstream snapshots, first review the [source terms](credits.md), update the pinned hashes and follow the [reproduction procedure](evidence.md#reproduce-and-review). When changing normalized data, keep the previous checkout intact. After running the five imports, run `python3 tools/legacy.py /path/to/previous/data` to preserve the 71427 snapshot. The command also reads the previous checkout’s `tools/legacy71427.json` if its main data is already on 71542. The builder uses the standard library. The integration tests also require the Lua 5.1 runtime from the Python package `lupa`.

```sh
python3 tools/catalog.py
python3 tools/catalog.py --check
python3 -m unittest discover -s tests -p 'test_*.py'
python3 tools/test.py
```

4. To inspect changes against an earlier single-build snapshot with a compatible schema, run `python3 tools/catalog.py --check --compare /path/to/previous/data`. Review changed, added and removed identities, sources and set thresholds, plus the attribution and coverage diff. Ensure the packaged credits name all contributors and transformations.
5. Exercise V19, V21, V29–V32 and V40. Independently list expected IDs from the evidence. Compare every page for both a plate wearer and a cloth wearer. Check unknown sources, exclusions, equal-value swaps, owned copies, enchant and set matches, and source filters. Repeat with different suggestion limits. Record missing and unexpected IDs. Use real-client observations for claims about live mechanics.

The `partial` flag stays on while any source lacks explicit `coverageReviewed` approval, any supported data is missing, or a conflict or estimate remains. Set that approval only after reviewing full release coverage against independent evidence. The current snapshot has known gaps and retains the partial flag.

## Trace a missing item

After the [pinned imports](evidence.md#reproduce-and-review), run `python3 tools/import_forever.py /tmp/gearbrew-source --check --explain 12587`. Replace 12587 with the item ID. This prints its selection or exclusion reason and instance link count without rewriting the source. If it was already present, check the existing item and acquisition records. An ID outside the simulator still needs independent review. In the game, compare `/gc 12587` on a leather wearer with a fresh Head search, then check filters, class, slot, training and the local cache.

Inspect `referenceAudit.forever` in the [report](../data/coverage.json). Review any `missingTier1` IDs against the Raid filter before release. The `instanceItems` map counts pieces with explicit instance IDs. Older clues without map IDs and tier-only clues do not contribute to those counts. `statHints` records searchable stat fields with no assigned quantity. Each must also occur in `unknown`. An unverified speed effect cannot enter this index.

The [Forever importer](../tools/import_forever.py) uses the pinned Spyglass reports only when other evidence gives no acquisition route. Unknown or conflicting bosses get an instance-only clue. Source reports never relax item identity, equip restrictions or withdrawal checks. Gear in `REVIEWED_UNPLACED` requires a matching build, a valid named hotfix and both equipment references before it can appear with **Source unknown**. Recheck these IDs on each update. A reported drop takes precedence once available.

In `referenceAudit.forever`, `spyglassFallbackIDs` lists equipment whose only encounter clue came from Spyglass. The `reviewedUnplacedIDs` list tracks reviewed equipment from this importer that still has no source. Neither list is loaded by the addon.

## Rebuild Equipment search

After the other imports, run `python3 tools/import_browse.py /tmp/gearbrew-source --fetch --check`. For an approved update remove `--check`, then regenerate the catalog. The browse supplement must match every equipment ID exactly. It adds item level, reported level flags, name order and normalized search terms to existing records. No new equipment, stat values, wearer requirements or ownership flags come from this step. Check `reportedItemLevels` and `searchableEquipment` in the report. Run `python3 tools/test.py tests/browse.lua tests/client.lua tests/ui.lua` for the slot, copy and interface regressions.

## Input contract

Each source file supplies a `build` string and a `provenance` object. Include owner, HTTPS url, version or commit, ISO date, license, attribution, transformations, fields, units and restrictions. Use `unsupported` for a list of known gaps. The source basename becomes the origin of included equipment records. Version and review evidence with the input so later changes remain attributable.

- **Items** use the `items` array. Supply a stable string `key`, numeric client `id`, numeric `slot` (11 for rings, 13 for trinkets, 16 for either-hand weapons) and `status`. Only `verified` records enter the catalog. Mark disputed records `conflict` and estimates `estimated`, with a `reason`. Keep disputed values out of confirmed stats, mark affected fields in `unknown` and preserve separate evidence. Supply `eligibilityUnknown` if requirements cannot be established. Use distinct keys and `variant` identifiers for different variants. A non-enchant item may reference a `kind` of `enchant` by its `enchant` key. Exclude that enchant's contribution from base stats.
- **Eligibility** uses `level` for required character level. Include applicable class token, race, faction, armorType, proficiency, profession to equip, prerequisite, binding, unique group, twoHand and eitherHand. An acquisition profession belongs to the source. Keep unreleased and unavailable records out.
- **Properties** use the runtime keys in `Gearbrew/Core.lua`. Enter signed stat amounts in the documented units. Keep percentage points separate from ratings. A rating can surface in the corresponding search without being converted. For permanent on-foot movement only, use `stats.speed` with `speedMeaning` set to `permanentOnFoot`. Weapon swing speed never belongs there. Use `effects` flags for searchable labels and `conditionals` for triggers, activity, requirements and uncertain effects. Keep restrictions and cooldowns attached. Do not infer uptime.
- **Sets** map a stable set identifier in `sets` to a list of threshold objects with `count` and properties. Each member's `set` identifies that definition. Indexes include contributors even when a threshold is currently inactive.
- **Acquisition** allows `sources` directly on a variant or `acquisitions` containing `id` and `sources` for routes that apply by item ID. Each clue has `kind` and `label`. A route can carry its own `faction`. The optional `routeFactions` table supplies additional checked quest or vendor restrictions. An acquisition restriction alone never makes an owned piece unwearable. Omit unsubstantiated routes. Include `rate` only with explicit `unit` of `fraction` or `percent`. Percentages require a reviewed `publishRate` flag, positive sample count in `samples`, `period` and explicit `estimated: false`. Preserve the original observations. Never total overlapping provider counts. Ambiguous duplicate rates lose the percentage and enter the conflict report.

The builder computes item, slot, property, effect, condition, class and source indexes once. It shares repeated acquisition lists and uses stable variant keys to settle ordering ties. Generated Lua contains local data only. No provider, Python process, cache warming or network access is needed during play.
