# Forever client and data evidence

## What the catalog establishes

Gearbrew 1.14.1 targets WoW Forever **1.60.x** with reviewed item data for builds **71427 and 71542**. The 71542 catalog includes 5,049 equipment records, 27 enchant choices by slot, and seven thresholds for four sets. The supplemental acquisition index covers 4,195 distinct IDs including non-equipment. These counts overlap. A matching ID can give an owned item a source clue without establishing its properties.

| Input | Scope and checks |
| --- | --- |
| EG Link | 272 items from player stat and tooltip observations, plus 2,641 IDs with source clues. See the base procedure below. |
| [Acquisition supplement](routes.md) | 2,805 additional clues for 1,500 IDs, including faction-specific quests and dated vendor or drop observations. |
| [Additional numeric facts](credits.md) | 2,460 items from corroborated equipment and recipe records. The importer keeps raw ratings separate from percentages. |
| [Forever gear and raid coverage](#forever-gear-and-raid-coverage) | 2,249 additional pieces and 226 additional clues for existing gear. |
| [Reviewed effects](effects.md) | 48 pieces, 26 enchant choices, four sets and their triggers. A separate mobility review covers 20 pieces and one boot enchant. |

The [coverage report](../data/coverage.json) counts each indexed contributor before player-specific eligibility checks. Its 356 melee crit candidates include printed points, raw ratings and items whose rating amount needs confirmation. Its 31 movement candidates include indirect set contributors. No live stacking claim follows from a printed bonus.

The report identifies 20 records without a route, 313 with unresolved fields and 1,215 with unresolved interactions. The categories can overlap. The source label `verified` refers to retained facts. Some items, variants, effects, enchantments, class mechanics and source routes remain outside the supported snapshot. World drops and exact raid sources remain incomplete. Data agreement cannot certify an item's entire tooltip, availability to a particular character or effective character-sheet contribution. No rates are published.

These restrictions matter for **D1–D8, V01, V19, V21, V29–V35, V40, L3–L5 and Q3**. Passing a synthetic test or a catalog comparison does not demonstrate complete Forever coverage.

## Situational gear

The [target and area review](situations.md) covers 273 pieces with conditional facts, including four supported creature-specific AP thresholds. These are separate from the ordinary stat evaluator. The browse importer reuses the same phase-one and comparison snapshots.

## Forever gear and raid coverage

The earlier selection relied on a recorded acquisition or recipe for most additional equipment. A missing player observation excluded Eye of Rend even though both numeric references agreed. The [Forever supplement](credits.md#forever-instance-and-tier-references) compares phase-one data with build 71542 loot, item checks and tier membership independently of that sample.

- **Eye of Rend, 12587.** The references agree on a level-58 leather helm with 21 crit rating and 5 hit rating. Gearbrew retains ratings, leaving conversion to the character's supported rules. Upper and Lower Blackrock Spire share map 229. Encounter 3063 and NPC 10429 identify Warchief Rend Blackhand in Upper Blackrock Spire. The importer corrects the library's wing label.
- **Raid discovery.** The Raid filter covers 460 items. It includes all 382 IDs from the pinned Tier 1 list. A reported encounter carries a qualifier. Conflicting NPCs keep an instance clue. A token drop alone cannot establish a direct drop of the finished armor.
- **Changed quantities.** The two sources now agree on all equipment levels. Across the catalog, 126 items have searchable stat hints awaiting confirmation. The client can resolve individual fields when a player tries a piece. Unsupported interactions stay unresolved.
- **Limits.** The [coverage report](../data/coverage.json) groups 7,899 simulator IDs by review outcome. Exclusions include 996 random variants, 117 unreviewed equip limits and 991 entries without a supported route. Some are placeholders. The counts cannot establish how many wearable pieces remain outside the catalog.

### December 16 raid review (historical)

The Raid filter gained six Hyjal Summit pieces and 17 Barrow Deeps pieces. [WoWSims](https://github.com/wowsims/forever/pull/1637) supplies three Hyjal routes. [Spyglass](credits.md#forever-instance-and-tier-references) supplies the remaining 20 reported encounters, including [14 Barrow entries](https://github.com/Karl-HeinzSchneider/WoW-Spyglass/pull/82) and [three Umbrinoth entries](https://github.com/Karl-HeinzSchneider/WoW-Spyglass/pull/83) awaiting scans. No new Onyxia equipment IDs were found. Valiant’s Waistguard keeps its existing vendor clue. Gift of Cenarius lacks an equipment slot.

The [new simulator snapshot](https://github.com/wowsims/forever/pull/1636) and earlier same-build updates added 37 item records. In addition to the 17 Barrow entries, 14 identities match valid EG Link hotfix names and both gear references. These appear with **Source unknown** under V21. They carry no assumed raid, boss or drop rate. EG Link marked 278678, 278925, 278970 and 280212 invalid. IDs 278944 and 278968 lacked a matching comparison. The December 16 selection withheld all six. Build 71542 rechecks them against updated data. Eighteen existing raid pieces moved from reported level 68 to 70 and four from 65 to 72.

### Equipment search coverage

The [Equipment search facts](credits.md#equipment-search-facts) cover 5,049 pieces on 71542. A client-read copy can supply its own level. Enchants have no equipment item level. Their available names remain searchable. The historical 71427 data retains the original labels on 289 reported raid levels.

## Sources and permitted uses

**Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).** The adapted subset combines [earlier evidence](https://github.com/JIVESCORP/eg-link-output-wowf/tree/4b50025901f5978b3316423de0987830645e38ad/data/wowf) with the [EG Link Forever data revision of 22 December 2026](https://github.com/JIVESCORP/eg-link-output-wowf/tree/36695d3301cdd49d4787ae2cca20547ae95e7a7e/data/wowf). See the [license and game content notice](https://github.com/JIVESCORP/eg-link-output-wowf/blob/36695d3301cdd49d4787ae2cca20547ae95e7a7e/README.md#license). Credit covers the selection, compilation and contributed observations. Blizzard retains ownership of game content. No tooltip prose, quest text, item-name list, art or other source assets are bundled. Item names, links and visuals come from the local client when available. The fallback labels and short source descriptions are original.

The following transformations apply to the base EG Link subset. The [additional numeric subset and license notices](credits.md) and [effect checks](effects.md) have separate evidence.

- Equipment identity, quality, level, hand, slot, requirement and selected numeric properties come from the 1.60.1.71139 player observations in `stat_scan.enUS` and `tooltip_scan.enUS`. Where both have the item, the weapon scan takes precedence. The newer scan is outside this historical stat sample. The importer matches observations by item ID, requires matching slot, subclass, item level, quality and required level on 71542, and excludes estimated, class-restricted, race-restricted and set records. It rejects unrecognized requirements. Percentage points come directly from the observed tooltip and must agree with the newer build. No conversion from ratings, weapon speed or character averages is inferred. Flat amounts retain the original units.
- Cross-check only against [Zenial Gear Data](https://github.com/KennoBe/Zenial-Gear-Data/tree/9af1cc2f0424630e45b16c87e1d813965566a64a) revision `9af1cc2` for 71542. Its game-table calculations can reject a value or mark it unknown. No values, database rows, source routes, estimates, code or text from that project enter the export. Its GPLv3 code license does not establish rights to redistribute upstream game assets. This comparison cannot replace a live-client measurement.
- To keep source-unknown equipment discoverable, the qualifying pool also includes items with actual player durability or drop observations on 71139, 71309, 71346 or 71542, subject to the same field checks and exclusions. Previous possession supports existence on Forever. It cannot prove that the item remains obtainable today. Earlier drops alone do not create confirmed source clues.
- Routes use EG Link’s 71542 observations. For missing quest records 286, 1370 and 92873, the importer retains the previously observed rewards with a dated 71427 clue. Extract explicit quest reward or choice IDs, vendor offers and UI map positions, confirmed group rolls for the reviewed dungeon encounters and recorded raid loot for NPC 10184. Exclude explicitly removed or invalid IDs, flagged test quests, quest levels above 60 and restricted race masks. Convert fractional map coordinates to rounded percentages. Login, faction, class, reputation, profession, previous rewards or other requirements may still restrict the route.
- Two crafting facts were checked individually against [LibForeverRecipes](https://github.com/Spotnick2/LibForeverRecipes/tree/1b4c41c64374dd047ac4e013cff7f5598b1e5aa0), 22 December 2026, build 71542, and the current build comparison above. Leatherworking spell 9145 produces item 7348 and Blacksmithing spell 3497 produces item 3854. Both observations show bind on equip. Only these factual associations were used. No library, recipe database or third-party code is included. Credit to Spotnick2, [MIT](https://github.com/Spotnick2/LibForeverRecipes/blob/1b4c41c64374dd047ac4e013cff7f5598b1e5aa0/LICENSE).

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

The full 71542 import replaces the interim numeric corrections in 1.14.0. It retains all 4,434 previously searchable pieces and adds 615, including 511 with world drop clues. This measures the change in coverage. Some items existed in earlier patches.

- **Missing observations.** If the player scan lacks a source, the importer now checks existing gear against the same source and identity rules used for new pieces. This fills 103 world drops, two quests and one recipe. The earlier Necklace of the Dawn clue is withheld because the comparison marks quest 5530 as unimplemented.
- **Barrow Deeps.** Pit Lord Pauldrons (278613) and Armplates of Dominion (278685) have a reported Umbrinoth source.
- **Source unknown.** Destructive Bindings (278948), Worldbreaker Belt (278989) and Ravenlock’s War Horn (286014) have matching item identities and valid hotfix entries. Their sources remain unconfirmed. Doomwarden Spaulders (278987) remains excluded due to invalid status.
- **Penalties.** Thirteen previously omitted penalties agree across sources. The two references disagree on the Stamina penalty for Sonya’s Darkened Glaive (269027), −11 versus −10. The field stays unknown pending confirmation. The [situational review](situations.md) covers conditional bonuses.
- **Older clients.** The compiler verifies the original 71427 item, set, lookup and source data against the preserved checksum and builds its indexes offline. The addon applies those differences once when loading the catalog on an older build.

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

For a reviewed update, preserve the previous checkout, including its data and tools. Verify any changes in provenance, game build, field units, access restrictions and permitted redistribution. Review new file hashes against the exact upstream commit. Revisit the two hand-checked recipes and encounter IDs. Review the separately maintained mobility annotations against the newly pinned sources. Regenerate the base, routes, observed, Forever and browse inputs in that order without `--check`. Run `python3 tools/legacy.py /path/to/previous/data` to refresh the differences for 71427. Use `python3 tools/catalog.py --compare /path/to/previous/data` to inspect changed facts and rebuild the Lua snapshot and report. Check every page against independently enumerated expected IDs, including disallowed equipment and empty queries. Changing the combination budget must leave the result IDs unchanged. Keep uncorroborated claims out of the release.

## Client reference and remaining checks

The inspected [UI export](https://github.com/Gethe/wow-ui-source/commit/28a0b3411eda620d36866662e04400b8d27cdd2f) identifies build 1.60.1 (71427). Its [project constants](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ProjectConstants/Camelot/ProjectConstants.lua) assign Camelot project 18. [PaperDollFrameStats](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua) corroborates signed defense modifiers, separate melee, off-hand, ranged and spell hit modifiers, and separate expertise percentages. [Compatibility notes](https://github.com/daniam-dev/wow-forever-addons/blob/main/docs/compatibility.md) report interface 16001 and Lua 5.1 on 71139.

For **A1–A5 and Q3**, confirm the installed build, interface and restrictions in the actual game. Compare the sheet before removal, after removal and after restoring a known item. For movement, compare the baseline, each source alone and their combination with form, mount, zone and temporary effects controlled. Record unresolved interactions instead of extrapolating. No game client was exercised during the source review.
