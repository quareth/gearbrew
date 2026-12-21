# Forever client and data evidence

## What the catalog establishes

Gearbrew 1.14.0 targets WoW Forever **1.60.x** with reviewed item data for builds **71427 and 71542**. It includes 4,434 equipment records, 27 enchant choices by slot, and seven thresholds for four sets. The supplemental acquisition index covers 3,674 distinct IDs including non-equipment. These counts overlap. A matching ID can give an owned item a source clue without establishing its properties.

| Input | Scope and checks |
| --- | --- |
| EG Link | 263 items from player stat and tooltip observations, plus 2,265 IDs with source clues. See the base procedure below. |
| [Acquisition supplement](routes.md) | 2,813 additional clues for 1,497 IDs, including faction-specific quests and dated vendor or drop observations. |
| [Additional numeric facts](credits.md) | 2,291 items from corroborated equipment and recipe records. The importer keeps raw ratings separate from percentages. |
| [Forever gear and raid coverage](#forever-gear-and-raid-coverage) | 1,812 additional pieces and new instance clues for 64 existing IDs. |
| [Reviewed effects](effects.md) | 48 pieces, 26 enchant choices, four sets and their triggers. A separate mobility review covers 20 pieces and one boot enchant. |

The [coverage report](../data/coverage.json) counts each indexed contributor before player-specific eligibility checks. Its 326 melee crit candidates include printed points, raw ratings and items whose rating amount needs confirmation. Its 31 movement candidates include indirect set contributors. No live stacking claim follows from a printed bonus.

The report identifies 123 records without a route, 608 with unresolved fields and 1,149 with unresolved interactions. The categories can overlap. The source label `verified` refers to retained facts. Some items, variants, effects, enchantments, class mechanics and source routes remain outside the supported snapshot. World drops and exact raid sources remain incomplete. Data agreement cannot certify an item's entire tooltip, availability to a particular character or effective character-sheet contribution. No rates are published.

These restrictions matter for **D1–D8, V01, V19, V21, V29–V35, V40, L3–L5 and Q3**. Passing a synthetic test or a catalog comparison does not demonstrate complete Forever coverage.

## Situational gear

The [target and area review](situations.md) covers 262 pieces with conditional facts, including four supported creature-specific AP thresholds. These are separate from the ordinary stat evaluator. The browse importer reuses the same phase-one and comparison snapshots.

## Forever gear and raid coverage

The earlier selection relied on a recorded acquisition or recipe for most additional equipment. A missing player observation excluded Eye of Rend even though both numeric references agreed. The [Forever supplement](credits.md#forever-instance-and-tier-references) compares phase-one data with build 71427 loot, item checks and tier membership independently of that sample.

- **Eye of Rend, 12587.** The references agree on a level-58 leather helm with 21 crit rating and 5 hit rating. Gearbrew retains ratings, leaving conversion to the character's supported rules. Upper and Lower Blackrock Spire share map 229. Encounter 3063 and NPC 10429 identify Warchief Rend Blackhand in Upper Blackrock Spire. The importer corrects the library's wing label.
- **Raid discovery.** The Raid index contains 424 equipment IDs. The importer checks that each of 382 IDs from the pinned Tier 1 list appears there, including 108 pieces from 18 six-piece sets. The other 42 have raid evidence outside that list. For 111 of the 424 pieces the raid clue is limited to Tier 1 membership. A reported encounter carries a qualifier. Conflicting NPCs keep an instance clue. A token drop does not establish a direct drop of the finished armor. Set membership alone never activates bonuses.
- **Changed quantities.** The [simulator correction](https://github.com/wowsims/forever/commit/ec42bd7a3d745f0c1d15307345b7112d498dc1e3) and [December 15 community digest](https://github.com/Everloot/everloot/blob/a13d4eea50d2014fc3fdf63d2416a455c41ca381/kb/news/wow-forever-raid-nerfs-loot-buffs-healer-tuning.md) report higher raid item levels within this build. The comparison still lists many at 65. For raid items raised to 68, 70 or 72, include the matched identity and only agreed amounts. Across the catalog, 422 pieces have at least one searchable stat awaiting confirmation, including 346 raid pieces. Of the 424 raid pieces, 74 have no agreed flat amounts. The game can provide individual fields when a player tries a piece. Unreported fields and unsupported interactions stay unresolved.
- **Limits.** These are pinned community references. Blizzard's live service and the player's installed build have not been verified. The [coverage report](../data/coverage.json) records a decision for each of 7,875 simulator IDs in aggregate. Cases still outside the catalog include 996 random variants, 115 unreviewed equip limits and 1,570 entries without a supported route. Those groups can include placeholders. They are not a count of missing wearable pieces.

### December 16 raid review

The Raid filter gained six Hyjal Summit pieces and 17 Barrow Deeps pieces. [WoWSims](https://github.com/wowsims/forever/pull/1637) supplies three Hyjal routes. [Spyglass](credits.md#forever-instance-and-tier-references) supplies the remaining 20 reported encounters, including [14 Barrow entries](https://github.com/Karl-HeinzSchneider/WoW-Spyglass/pull/82) and [three Umbrinoth entries](https://github.com/Karl-HeinzSchneider/WoW-Spyglass/pull/83) awaiting scans. No new Onyxia equipment IDs were found. Valiant’s Waistguard keeps its existing vendor clue. Gift of Cenarius lacks an equipment slot.

The [new simulator snapshot](https://github.com/wowsims/forever/pull/1636) and earlier same-build updates added 37 item records. In addition to the 17 Barrow entries, 14 identities match valid EG Link hotfix names and both gear references. These appear with **Source unknown** under V21. They carry no assumed raid, boss or drop rate. EG Link marked 278678, 278925, 278970 and 280212 invalid. IDs 278944 and 278968 lacked a matching comparison. All six stay out pending review. Eighteen existing raid pieces moved from reported level 68 to 70 and four from 65 to 72.

### Equipment search coverage

The [Equipment search facts](credits.md#equipment-search-facts) cover 4,434 pieces. Of these, 4,145 have matching item levels. The other 289 have a reported raid increase from 65 to 68, 70 or 72. Gearbrew uses the newer level for browsing and marks it with `~`. This flag is independent of disputed stat values. A client-read copy can supply its own level. Enchants have no equipment item level. Their available names remain searchable.

## Sources and permitted uses

**Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).** The adapted subset combines [earlier evidence](https://github.com/JIVESCORP/eg-link-output-wowf/tree/4b50025901f5978b3316423de0987830645e38ad/data/wowf) with the [EG Link Forever data revision of 16 December 2026](https://github.com/JIVESCORP/eg-link-output-wowf/tree/10a59951564df3202e9765eb305c0465c7966eb0/data/wowf). See the [license and game content notice](https://github.com/JIVESCORP/eg-link-output-wowf/blob/10a59951564df3202e9765eb305c0465c7966eb0/README.md#license). Credit covers the selection, compilation and contributed observations. Blizzard retains ownership of game content. No tooltip prose, quest text, item-name list, art or other source assets are bundled. Item names, links and visuals come from the local client when available. The fallback labels and short source descriptions are original.

The following transformations apply to the base EG Link subset. The [additional numeric subset and license notices](credits.md) and [effect checks](effects.md) have separate evidence.

- Equipment identity, quality, level, hand, slot, requirement and selected numeric properties come from the 1.60.1.71139 player observations in `stat_scan.enUS` and `tooltip_scan.enUS`. Where both have the item, the weapon scan takes precedence. The newer scan is outside this historical stat sample. The importer matches observations by item ID, requires matching slot, subclass, item level, quality and required level on 71427, and excludes estimated, class-restricted, race-restricted and set records. It rejects unrecognized requirements. Percentage points come directly from the observed tooltip and must agree with the newer build. No conversion from ratings, weapon speed or character averages is inferred. Flat amounts retain the original units.
- Cross-check only against [Zenial Gear Data](https://github.com/KennoBe/Zenial-Gear-Data/tree/516e03ad1c775226994972b71effb7327cefa791) revision `53ee3c60e8df1a1c` for 71427. Its game-table calculations can reject a value or mark it unknown. No values, database rows, source routes, estimates, code or text from that project enter the export. Its GPLv3 code license does not establish rights to redistribute upstream game assets. This comparison cannot replace a live-client measurement.
- To keep source-unknown equipment discoverable, the qualifying pool also includes items with actual player durability or drop observations on 71139, 71309, 71346 or 71427, subject to the same field checks and exclusions. Previous possession supports existence on Forever. It cannot prove that the item remains obtainable today. Earlier drops alone do not create confirmed source clues.
- Routes use EG Link's 71427 observations. Extract explicit quest reward or choice IDs, vendor offers and UI map positions, confirmed group rolls for the reviewed dungeon encounters and recorded raid loot for NPC 10184. Exclude explicitly removed or invalid IDs, flagged test quests, quest levels above 60 and restricted race masks. Convert fractional map coordinates to rounded percentages. Login, faction, class, reputation, profession, previous rewards or other requirements may still restrict the route.
- Two crafting facts were checked individually against [LibForeverRecipes](https://github.com/Spotnick2/LibForeverRecipes/tree/12986f758ed879e1117b11ca5842502467039c95), 16 December 2026, build 71427, and the current build comparison above. Leatherworking spell 9145 produces item 7348 and Blacksmithing spell 3497 produces item 3854. Both observations show bind on equip. Only these factual associations were used. No library, recipe database or third-party code is included. Credit to Spotnick2, [MIT](https://github.com/Spotnick2/LibForeverRecipes/blob/12986f758ed879e1117b11ca5842502467039c95/LICENSE).

## Preset evidence

The [outfit guide](presets.md) lists the role references and alternatives. The [effect review](effects.md) includes ten relics, five trinkets and one additional acquisition clue. All 291 distinct preset items have at least one source in the bundled data. Observed availability, active training and resolving every modifier are separate checks.

The observed equipment importer now handles weapons 20647, 20724, 275647, 275648 and 275698 previously in the base subset. The comparison file lacks their spell fields. For phase-one weapons already passing the item checks, the importer can supplement both missing fields when the EG Link weapon scan matches the level, item level and quality, and agrees exactly with both simulator numbers. This also covers 22383 and 249454. A conflicting comparison prevents the supplement. Combined spell power contributes to both fields. Separate healing and spell damage keep their respective amounts.

## Manually reviewed movement clues

[Mobility annotations](../data/eg-mobility.json) contain selected, independently written item facts and source descriptions. They use original fallback labels. The accompanying sources are checks for these individual facts. No upstream table, rankings, art, tooltip descriptions or code are reproduced. Credit to the [WoW Forever Simulator](https://github.com/wowsims/forever/tree/958a29775e6d7964f329f4f13c4669b814796a5b) team and [Zenial Gear Data](https://github.com/KennoBe/Zenial-Gear-Data/tree/516e03ad1c775226994972b71effb7327cefa791). Neither their code licenses nor agreement between community projects independently establishes redistribution rights in Blizzard content. For each build, review the fields again against primary evidence. The projects may use overlapping game files.

- **Boot enchant** — EG Link's 71427 `item_hotfixes.enUS` entry 289560 records the formula and its printed 8% movement effect in hotfix push 114095. Spell 1328948 appears in `hotfixes.enUS` push 114720. LibForeverRecipes at the revision above corroborates that spell as an enchanting recipe, and the simulator's `assets/database/db.json` identifies the corresponding effect 8737. The record's client ID refers to the formula for native display, while the saved enchant key uses the effect identity. The evaluator withholds a net speed claim.
- **Battleground boots** — the two community references above agree on the level-58 boots, armor category, minor speed effect and vendors 15127 and 15126. The 71346 EG Link observations also include vendor 15126. The selection comprises Alliance IDs 20048–20054 and Horde IDs 20154, 20159, 20167, 20181, 20186, 20199 and 20208. These leads require checking the player's reputation and access. Spell 23990 supplies a nominal 8% bonus. Exact standing, set thresholds and net speed remain unresolved. Unresolved contributions block a quantified recommendation.
- **Temporary and conditional gear** — EG Link's 71427 item and quest records identify items 2820, 4984, 18410, 2042, 251533 and 251534. Consult quest IDs 778, 737, 7441, 166 and 92422 respectively, with the last quest offering either of the last two items. The community references identify the trigger, duration and context. Use bursts, triggers and location effects contribute no permanent speed. The sprint provided by item 4984 also consumes health and mana. No activation rates or stacking interactions are assumed.

The lead for item 13505 comes from the two encounter references in the [effect review](effects.md). The hotfix entry alone cannot substantiate a current drop or stacking rule.

## Numeric review for 71542

The base catalog and acquisition evidence remain pinned to 71427. The separate 71542 review compared all 4,434 IDs with the new reference. Of 361 changed reference records, the revised simulator values confirm previously uncertain stats for 338 items and correct two staff stat lines (266151 and 266153). Equipment levels are now corroborated for the 289 previously reported entries. Weapon and creature data also change. The categories overlap across 354 distinct revised records. No IDs or routes were added in this review.

Reproduce the numeric changes with `python3 tools/patch71542.py /tmp/gearbrew-71542 --fetch --check`. The script verifies pinned SHA-256 digests and applies the same stat and situation checks to the existing selection. The offline catalog compiler uses `tools/patch71542.json` to rebuild affected search lists. The client activates these corrections once on 71542. Retire this temporary step when the complete acquisition feed and the other inputs move to the same reviewed build.

## Reproduce and review

In the repository with Python 3.9 or later, use an external directory for the reviewed upstream inputs. Only the commands using `--fetch` can download material. The importer verifies pinned SHA-256 hashes, client identifiers and EG Link license metadata before processing. It leaves source files outside the repository.

```sh
python3 tools/import_eg.py /tmp/gearbrew-source --fetch --check
python3 tools/import_routes.py /tmp/gearbrew-source --fetch --check
python3 tools/import_observed.py /tmp/gearbrew-source --fetch --check
python3 tools/import_forever.py /tmp/gearbrew-source --fetch --check --explain 12587
python3 tools/import_browse.py /tmp/gearbrew-source --fetch --check
python3 tools/catalog.py --check
python3 -m unittest discover -s tests -p 'test_*.py'
```

For a reviewed update, preserve the previous input JSON files outside the repository. Verify any changes in provenance, game build, field units, access restrictions and permitted redistribution. Review new file hashes against the exact upstream commit. Revisit the two hand-checked recipes and encounter IDs. Review the separately maintained mobility annotations against the newly pinned sources. Regenerate the base, routes, observed, Forever and browse inputs in that order without `--check`, then use `python3 tools/catalog.py --compare /path/to/previous-input-directory` to inspect changed facts and rebuild the Lua snapshot and report. Check every page against independently enumerated expected IDs, including disallowed equipment and empty queries. Changing the combination budget must leave the result IDs unchanged. Keep uncorroborated claims out of the release.

## Client reference and remaining checks

The inspected [UI export](https://github.com/Gethe/wow-ui-source/commit/28a0b3411eda620d36866662e04400b8d27cdd2f) identifies build 1.60.1 (71427). Its [project constants](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ProjectConstants/Camelot/ProjectConstants.lua) assign Camelot project 18. [PaperDollFrameStats](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua) corroborates signed defense modifiers, separate melee, off-hand, ranged and spell hit modifiers, and separate expertise percentages. [Compatibility notes](https://github.com/daniam-dev/wow-forever-addons/blob/main/docs/compatibility.md) report interface 16001 and Lua 5.1 on 71139.

For **A1–A5 and Q3**, confirm the installed build, interface and restrictions in the actual game. Compare the sheet before removal, after removal and after restoring a known item. For movement, compare the baseline, each source alone and their combination with form, mount, zone and temporary effects controlled. Record unresolved interactions instead of extrapolating. No game client was exercised during the source review.
