# Gearbrew v1 acceptance evidence

**Version 1.14.2 · Offline evidence.** The [catalog](../data/coverage.json) contains 5,049 pieces, 27 enchant choices and seven thresholds for four sets. The acquisition index covers 4,195 IDs including non-equipment. Coverage is partial. The maintainer reported a successful in-game test of an earlier beta. The 1.14.2 client checks are offline only. The build, character and individual [acceptance scenarios](../Gearbrew-v1.md#10-acceptance-scenarios) were not recorded. The automated results below cover offline checks. Verifying permanent movement goals requires a clean baseline. The sheet can display live ground speed independently. Multiple movement bonuses have no verified stacking rule. The speed arithmetic below uses synthetic inputs.

## Reproduce the local checks

Run from the repository root. These results used Python 3.12.14 and Lupa 2.8 with Lua 5.1.

| Command | Observed result |
| --- | --- |
| `python3 tools/test.py` | Sixteen suites passed in fresh VMs. Evaluator, search, roster, browsing, Forever, outfits, effects, situations and mobility cover fixtures and release data. Bootstrap, client, intent, session, sharing, wishlist and UI mock game facilities. |
| `python3 -m unittest discover -s tests` | 75 tests passed, including repair-only vendors, simulated main and tag uploads to CurseForge, maintenance, package reproducibility, listing and license files, catalog generation, import rules, source checks, optimized ordering and ID comparisons on all pages. |
| `python3 tools/check.py --package` | Both TOCs and Lua 5.1 syntax passed. The ZIP matched the tested files. All sixteen Lua suites passed again after extraction into an empty directory. |
| [Pinned import checks](evidence.md#reproduce-and-review) | All five importers reproduced the normalized inputs byte for byte using checksum-verified external caches. |

## What the tests establish

Each row maps assertions to related scenarios. Coverage extends only to the stated inputs. The full pass conditions still apply.

| Scenarios | Requirements | Evidence from the local run |
| --- | --- | --- |
| V01, V13–V16, V21, V27–V28, V35, V37, V40 | U2–U6, I2–I4, I10, P1–P4 | Wishlist checks resolve all catalog item and enchant keys and cover copy identity, persistence, invalid records, missing items and export privacy. Mocked clicks cover stars, ring position, locks, paging, empty states, reopening and unchanged previews. Source checks cover crafting, quests, dungeon observations, vendor locations, ownership tooltips and missing routes. |
| V01, V03–V05, V15–V18, V28, V33, V35, V37–V39 | U1–U6, R1–R4, I5–I9, P1–P4 | Mocked clicks keep Discover open, edit targets beside the sheet, try a pair from either view and save from page two without losing the list. Tests cover typing during an inventory update, replacement confirmation, load and undo, a changed enchanted item, an empty slot, shield restoration, older builds and damaged records. |
| V01, V13–V16, V22–V24, V27–V32 | I1–I6, A1–A5, P1–P4, D5–D8 | Equipment checks compare the level index against exhaustive passes for all 19 slots on Paladin and Mage, including owned items and ties. Tests compare each Head page to a single pass in five orders. Fixtures separate required level and item level, individual and set gains, ratings, losses, zero and unknowns. Name and ID checks cover Eye of Rend, class restrictions, typing, Escape and interrupted searches. Badge tests cover carried gear, an open bank, dated history, API failure and 20 notifications coalesced on page two. |
| V01, V19, V27–V32, V40 | I1–I7, D1–D8, P1–P4 | The Forever suites check Eye of Rend with a warm and cold cache, raid membership, class exclusions, uncertain values and on-demand readings. A separate scan of the input files matched all paged raid IDs for Paladin and Mage without duplicates. The bag regression checks all 120 copies across shorter passes. |
| V05, V12, V15–V19, V22–V28, V37 | C1–C5, U3–U6, I5–I9, A1–A3 | All 56 presets round-trip on both factions using synthetic recipients with different stamina and equipped gear. Sharing fixtures cover exact enchants, empty slots, locks, two hands, unique items, unavailable IDs, canceled imports, bad codes with valid checksums, saved copies and undo. Client fixtures confirm a suffix survives transfer and a different returned suffix blocks it. |
| V01, V28, V37 | U3–U6, I10 | Mock clicks export a named build, reject a truncated paste, apply a good code with Enter, reopen Builds and save a copy. Tests check quest textures, icon color restoration, focus, selection and cleanup in combat. Native clipboard transfer, artwork and UI scaling require the game. |
| V01, V28 | U4–U5, I10 | Mock UI checks cover the 1140 × 642 window, six parchment tiles, portrait and 19 slot surrounds, item quality colors, button states, filter highlights, compact menus, search and paging, close control and six resistance icons. The package check verifies the dimensions, format and contents of the included texture against the checkout. Check font widths, texture rendering and legibility in game at different UI scales. |
| V01, V27–V28 | U1, U7, P1–P2 | The UI suite loads Bootstrap with a mock minimap. It checks the single compact icon, removal of the old scroll preference, the saved angle, drag release, resizing, tooltip, reset, visibility from chat and Options, and opening and closing Equipment. The catalog stays unloaded until the first left-click. The bootstrap suite also runs without a minimap. |
| V01, V40 | G1–G3, U1–U5, I1–I4, L2 | The revised landing screen opens Equipment without targets. Discover is one click away, superseding U1’s original landing screen. The crafted crit query returns 32 Paladin IDs, including 3854 and 7348. Item 7348 points to recipe 9145 and previews +1 point of crit and −1 of parry. The Mage quest query returns 13 Alliance IDs and 14 Horde IDs, including 275648 on both sides. Item 13965 gives a different quest per faction. Search fixtures cover dungeon clues. |
| V01, V09, V15–V19, V23–V24, V28, V39 | U1–U5, R1–R8, I1, I3, I5–I10, A1–A3, P1–P4 | Mocked clicks replace worn gear with an unowned cloth cap, then boots and a second ring. Checks cover six effective resistances, base tooltips, signed net changes, stat filters, two-hand restore, locks, undo, reset, preserved Discover filters, paging and widget reuse. Client fixtures cover resources, damage ranges, regen, threshold crossings and restricted values. Estimated totals cannot satisfy goals. For a synthetic Alliance character of each class with empty inventory, the Equipment path and full evaluation produce the same ordered item keys across 171 class and slot lists, with no duplicates. |
| V09, V15–V19, V23–V24, V28, V39 | R1, R6–R8, I6, I8, A5, P1–P2 | The UI suite runs a simulated character through the native adapter, controller and right-side list. Replacing an enchanted cap with 8 stamina by one with 12 displays ~94 from 90, +5 armor, −3 Fire resistance and estimated health. A second swap reaches ~96 stamina. Checks cover an unknown set, Undo, missing data, a late cache notification, explicit zero IDs and a return to exact totals. The evaluator also rejects uncertain goals and withholds disputed values. |
| V02–V04, V08–V11 | R1–R8, I8 | Evaluator checks both defense baselines, the helmet and ring with a remaining 15 Holy damage loss, combined swaps, set changes, conditional effects, precision near a minimum and a healing plan with a mana gap. |
| V05, V12, V15–V19, V28, V37 | C1–C5, U6, I5–I8, D1–D8, Q1 | All 56 [equipment presets](presets.md) were evaluated for both synthetic faction inputs with class-specific training. The checks cover resolved IDs, slot completeness, unique groups, incompatible quest choices, distinct variants, save and reload, missing data, locks and one-step undo. The Paladin widget test opens both pickers, switches roles and checks healing, stamina, weapons and a relic. |
| V05–V07, V12, V22, V37 | S1–S3, C1–C5, U3, U6, I9, L3, Q1 | Session and roster check editable presets, independent activity and source choices, role changes and saved intent against new totals. The shared crit exercise covers nine classes, 27 trees and 28 roles including Cat and Bear, with both faction inputs and all activities. Every [role example and search idea](roster.md) also finds catalog candidates. Changed lock identities block comparisons until reviewed. Reloading a saved bag choice requests inventory again. |
| V13–V19, V21 | I1–I6, I8, D1 | Search, evaluator and client check ownership, bank history, source restrictions, locks, physical copies, linked hands, enchant replacement, prerequisites, excluded gear and unknown sources. |
| V20, V23–V28, V38 | U4, U7, I10, A1–A5, P1–P4 | Mocks check hint suppression, secret returns, stale data, one refresh for 1,000 equipment events, slider cancellation, combat interruption, invalid settings and widget reuse across 25 refreshes. They cannot establish live cost or rendering. |
| V01, V15–V17, V20, V23–V24, V28, V35 | U1–U5, I2–I3, I6–I7, I10, A3, P1–P2 | Mocked client and UI tests verify cached, instant, equipped, spell and empty slot textures, the portrait call, quality frames and each of the 19 positions. The paired boots and ring have different links. The slot picker opens the exact finger, supports locks and preserves modified clicks. Reusing an equipped copy shows no swap. A two-handed preview clears the shield and marks two slots. Combat clears slot callbacks. |
| V29–V32 | C2, I1–I2, P2, D1–D8, L4 | Catalog tests check units, overlapping rates and conflicts. Search compares all pages against expected IDs, includes cloth for both classes and plate only for the Paladin, retains zero gains and reaches all 220 fixture items despite five suggestions. An independent sorted list of 5,000 items matched all 417 pages. |
| V09, V32–V34, V39 | R1–R4, R6–R8, I8, A2–A5, P1–P2 | The real adapter and UI with mocked APIs show 95% at rest, ~103% after a swap, 105% and ~113% after a speed event, and 105% after Undo. A separate Goals case estimates 116% from 108% and keeps the +10 target at 118%. Catalog tests replace a 4-point enchant with 8, remove bonuses, cross the Postmaster threshold, retain a stronger source, and exclude sprints and mounts. Missing and restricted inputs remain unavailable. |
| V33–V36, V39 | G4, R2–R8, I6–I9 | At 100% a 110% goal stays fixed. A 104% preview leaves six points. In a separate case, boots give 106% and reduce hit from 8% to 7%. A hit-only ring restores 8%, still four speed points short. Locking the available finger removes the pair. A second test pairs real item 13505 with a synthetic hit ring, keeps verified net speed unknown and respects the ring lock. Tests distinguish a known gap, unknown value and limited search. |

## CurseForge compatibility in 1.14.2

**A1–A5, L1, L4–L6, V20, V22–V24, V39.** The simulated 1.60.2 clients (71567 and 72000) exercise catalog selection, provisional previews, Undo, wishlist and build sharing. Upload tests use a fake service and verify one Release ZIP for both declared patches. Mismatched TOCs, ambiguous or missing versions and duplicate IDs stop the upload. Check the [file listing](https://www.curseforge.com/wow/addons/gearbrew/files/all) for both Forever versions after approval. Verify installation and upgrades on each client separately.

## Forever 71542 catalog in 1.14.1

**D1–D8, I1–I4, V01, V13–V16, V19–V24, V29–V32.** The offline checks cover five newly reviewed IDs, both reported Umbrinoth routes, three unknown sources, signed stats and separate Winged and Dragonkin searches. All 4,434 earlier pieces remain in the 71542 selection. A separate comparison against 1.14.0 reproduced the complete 71427 items, sets, sources and search indexes in Python and Lua 5.1.

In game, use a level-60 plate wearer to search Shoulders and Wrists for the two [Umbrinoth items](evidence.md#numeric-review-for-71542). Check the source, preview and Undo. On an eligible character, check Winged and Dragonkin separately for item 278461. Confirm its proc stays out of passive damage. Compare the Stamina penalty on Sonya’s Darkened Glaive with the native tooltip.

## Caster stats and armor filters in 1.14.0

**C2, U1–U5, R1, I1–I2, V01, V09, V13–V16, V28–V32.** The mock sheet shows all four spell stats across all 28 roles and checks each filter on a melee role. A swap adds 15 spell damage, 22 healing and one percentage point each of spell crit and spell hit. Without a verified conversion the item shows 14 rating. Catalog checks cover all pages of Paladin searches for all four armor types, Cloth and Plate eligibility on Mage, and combining a source, name, stat and armor type. Sorting fixtures cover shared and attack-specific ratings. Sharing tests exercise old codes and the optional Discover armor filter.

In game, choose **Equipment → Head → Armor → Cloth**, click **Spell damage**, then try a helm. Check the preview against its tooltip and use **Undo**. Move to a ring, then to Hands. Cloth should return on Hands. In **Discover**, choose **Leather** and **Spell crit** on a Paladin and search for `eye rend`. Switch to **Mail** to exclude that helm. Check the new rows at your UI scale.

## Compatible patch behavior in 1.13.3

**A1–A5, I1, I10, R1, P1–P2, V20, V22–V24, V28–V32, V39.** Mocked clients exercise 1.60.1 builds 71091, 71427, 71541, 71542 and 71601 and a synthetic 1.60.2 build 72000. Tests cover catalog selection, item preview, wishlist, save, export and import. A separate UI fixture changes an item from 12 to 15 Stamina, checks the estimated preview, then removes the item stat API to exercise fallback. Wrong projects, incompatible interfaces, combat and restricted reads remain guarded.

On a later compatible client, check the footer, compare equipped values with the WoW sheet, then select an item with a known stat change. Confirm the estimate, try Undo, and reopen a saved build. This remains a live check.

## Build compatibility in 1.13.2

**A1–A5, D1–D8, I1, R1, V20, V22–V24, V28–V32, V39.** The player’s GetBuildInfo output identifies 1.60.1, build 71542, interface 16001. Mocked snapshots and the real addon's UI cover equipped health, strength, resistances, preview changes, item browsing and the new patch. Tests keep 71427 values separate, check every corrected stat and slot list for order and withhold previews on an unknown build. In game, compare the live values against WoW’s character sheet outside combat, try a different item and use Undo. Confirm the creature table and item lists respond.

## Wishlist and build tooltips in 1.13.1

**U4–U6, I10, A1–A3, P1–P2, V20, V26–V28, V37.** Mocked hovers check independent comparison frames, the yellow title, wishlist text directly below it, preview membership, saved names, updates, renames and deletion. Fixtures include duplicate rings, multiple roles, long names, shared variants, unchanged gear and enchants. The processor checks preserve other addons’ text and suppress repeated, restricted, paused and closed output.

## Inline bonuses and item tooltips in 1.13.0

**U1–U5, I1–I4, I8, I10, V01, V13–V21, V23–V28.** The mocked UI selects all eight creature and 17 area rows, checks slot persistence, toggles a filter off and checks that Discover keeps a separate selection. A ring adds 18 Beast AP and a separate 2% forest movement effect. The setup covers both columns, unknown inputs, combined area and target bonuses, presets, Undo and reuse when changing a star. Tooltip tests check the yellow heading, two wishlist states, native item comparison, preservation of another addon's line, suppression on our own links and no optional hints during combat or after closing.

## Equipment stat filters in 1.12.2

**U1–U5, I1, V01, V28.** In the UI fixture, moving from Feet to Ring 2 clears the boots search and keeps Melee hit, its highlight and Stat gain. Head has no matches. Clicking Melee hit again restores both helmets. Frost resistance and Listed amount survive a trip through an empty result list and back. Discover retains its own filter.

## Raid catalog in 1.12.1

**I1–I2, D1–D8, P5–P7, V01, V19, V21, V29–V32, V40.** Compared with 1.12.0, the generated Raid index retains all 401 earlier IDs and adds exactly the 23 audited pieces. The [import tests](../tests/test_forever.py) cover the reported encounters, disputed labels, rejected IDs and class restrictions. The Lua tests check a name search and preview for Umbrinoth’s Heart, unfiltered discovery of Sayaadstep Sandals, and target-specific bonuses for Beasts and Giants. The isolated maintenance build identified 20 new IDs without a supported source.

**Live checks still needed.** On a level-60 character, try `/gc 278913` and check its necklace slot, Umbrinoth clue and stat changes. Try `/gc 278556` with sources cleared, then use the Raid filter in Discover and confirm it is excluded. On a character trained in polearms compare `/gc 278614` against Giants and Other. Verify the reported raid drops and disputed stats with the target client.

## Equipment and Builds in 1.12.0

**U1–U6, I5–I6, I10, A1–A5, P1–P4, V01, V05, V12, V15–V19, V23–V28, V35–V39.** The [UI suite](../tests/ui.lua) opens Builds from Discover and Equipment. It checks that the 19-slot sheet and comparison remain usable, searches and pages saved builds, renames a same-name build in another role, loads it, and restores the previous role and outfit with Undo. A counter verifies zero new evaluator calls when opening, filtering and closing the panel from the Equipment list. Tests also cover preserving the selected slot and page, renaming or deleting without loading, exporting under a separate name, a failed import, a successful import and a combat pause. [Intent tests](../tests/intent.lua) check that resetting in Discover preserves a locked physical copy just as Equipment does.

## Search and release review in 1.11.0

**G1, G3–G4, U1–U6, I1–I6, I10, V01, V13–V19, V27–V32, V37, V40.** The [browsing suite](../tests/browse.lua) checks all-slot name and ID queries against individual eligibility checks across the catalog. It exercises small page budgets, a Mage exclusion, source restrictions, owned-only results, and the distinction between unresolved, worn and inspected copies. The [UI suite](../tests/ui.lua) covers rapid changes, switching tabs mid-search, recovering Eye of Rend from a Feet filter, finding the five Deathbone pieces from a partial name, scrolling, popup isolation, portrait reuse and restoring a preset's prior view.

An additional local comparison against commit `9cfe228` used the first eight pages where available for Beasts, rings, crit and two stamina/crit searches with and without a locked slot and preview. Across nine synthetic classes, the same 302 pages and 3,560 rows agreed on item order, slots, source routes, rank, reasons and compared stat values.

**A1–A5, P1–P7, D1–D8, L1, L4–L6, V23–V32.** Run `python3 tools/bench.py` for standalone Lua 5.1 timings. The table compares 100 warm runs per case on the same AMD EPYC 9V74 host. Values are in milliseconds. Multi-pass timings sum the work across passes and exclude the 150 ms input delay, continuation timers, game APIs and rendering. One run showed higher tail latency on the crit searches. Live frame-time budgets remain unverified.

| Workload | 1.10 median | 1.10 p95 | 1.11 median | 1.11 p95 |
| --- | ---: | ---: | ---: | ---: |
| Hands, settled first page | 0.224 | 0.306 | 0.226 | 0.272 |
| Discover, `eye rend` across slots | — | — | 0.127 | 0.188 |
| Head by crit gain | 0.680 | 1.322 | 0.724 | 2.767 |
| Beasts, first page | 0.298 | 0.631 | 0.245 | 0.281 |
| Crit page | 1.606 | 2.492 | 1.436 | 3.023 |
| Two goals, settled first page | 41.715 | 48.538 | 35.035 | 39.819 |
| Two goals, all sheet fields | 33.940 | 39.042 | 30.080 | 35.021 |
| Two goals, suggestions only | 1.934 | 2.938 | 2.072 | 3.429 |

Core modules excluding Bootstrap measured 766.8 KiB, previously 755.8 KiB. The optional load-on-demand catalog increased from 8,291.5 to 8,390.1 KiB with the name index. The verified ZIP increased from 619,064 to 657,204 bytes. The release tests now check that the archive name, player and release guides, credits and changelog agree with the manifests.

## Situational gear in 1.10.0

G1–G4, S3, U1–U6, R1–R4, R7–R8, I1–I8, P1–P4, D1–D8 and V01, V05–V06, V08–V09, V15–V19, V27–V32, V37. The [situational suite](../tests/situations.lua) compared all 42 indexed filters with a full eligible Paladin scan, checked paired slots, locks, conditional set thresholds, percentage and power arithmetic, and tried the four situational presets on all nine synthetic classes. The UI suite clicked through Discover, Equipment, area and metric selection, a preset and Undo. The [research notes](situations.md) give the inputs and pending in-game checks.

In a standalone Lua 5.1 run, 100 warm samples of the Beast query had a median of 0.288 ms and p95 of 0.390 ms. Comparing known AP bonuses for two outfits had a median of 0.015 ms and p95 of 0.016 ms. The measured core excluding Bootstrap used 755.4 KiB. The on-demand catalog used 8,291.5 KiB. These figures exclude client APIs and rendering.

## Historical 1.9.0 costs for P1–P4 and V27

The 1.9.0 benchmark harness ran on the 1.8.0 and 1.9.0 source, using the same AMD EPYC 9V74 cloud CPU and Lua 5.1. Each workload records the first call and 100 further calls. The synthetic level-60 Paladin has 19 equipped slots. Hands displays 11 rows and the swap tries item 7348. Head searches for `eye rend` or orders by crit gain. The Holy preset case includes validation, a sheet comparison and the first Head pass. Full bags add 120 repeated or distinct copies. Two goals maximize stamina while keeping 10% melee crit. The expanded sheet supplies all selectable stats and enables the build-specific conversion guards.

The measured core excluding Bootstrap grew from 714.6 to 718.8 KiB. The on-demand catalog fell from 8,329.4 to 8,085.5 KiB. The largest sampled increase across a workload was 12,745 KiB before garbage collection. Retained growth after collection was at most 14.5 KiB per workload. These figures exclude native frames, art and actual client API costs.

| Workload | 1.8 median, ms | 1.8 p95, ms | 1.9 first, ms | 1.9 median, ms | 1.9 p95, ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Hands, first bounded pass | 0.647 | 1.343 | 0.379 | 0.241 | 0.316 |
| Hands, settled first page | 1.583 | 2.845 | 1.229 | 0.221 | 0.251 |
| Glove swap and visible rows | 0.209 | 0.229 | 1.234 | 0.172 | 0.220 |
| Head, name search, all passes | 0.239 | 0.266 | 1.303 | 0.212 | 0.290 |
| Head, crit gain, all passes | 0.694 | 1.010 | 0.792 | 0.696 | 2.836 |
| Holy preset and first Head pass | 1.230 | 1.465 | 1.081 | 0.956 | 1.153 |
| Crit subset, first pass | 1.620 | 3.635 | 1.794 | 1.572 | 2.478 |
| Crit in full catalog, first pass | 1.635 | 4.246 | 1.695 | 1.636 | 2.195 |
| Repeated bag items, first pass | 0.511 | 0.727 | 0.600 | 0.442 | 0.585 |
| Distinct bag items, first pass | 1.085 | 1.933 | 2.247 | 0.920 | 1.677 |
| Two goals, settled first page | 48.626 | 59.122 | 34.635 | 43.737 | 63.835 |
| Two goals, all sheet fields, settled first page | 54.098 | 61.527 | 31.543 | 36.906 | 42.094 |
| Two goals, suggestions alone | 2.155 | 3.070 | 2.152 | 2.279 | 3.651 |

Hands settled in one pass. The full two-goal workload still spans many passes. Those totals exclude the 30 ms between continuations and the 150 ms input delay. The crit-gain median was effectively flat, while its p95 and the smaller two-goal workload's p95 were higher in this run. Suggestions alone took 2.279 ms at the median. Keep these cases in the live profiling pass. The proposed P3 target covers a normal visible refresh including a client snapshot. Standalone timings cannot establish it or the player's time to first result.

### Additional 1.9.0 review

A separate Lua comparison against the pre-change checkout confirmed equal item, source, set and ID records and equal slot membership after sorting. All 4,348 item and enchant choices were evaluated once each for synthetic Paladin, Mage, Rogue and Shaman sheets with stamina and crit goals. The 17,392 outcomes, including rejection reasons, matched the earlier evaluator. This comparison covers the bundled catalog. A separate mobility regression checks an unchanged item with only an 8% listed bonus and a new 4% bonus. The estimated change is zero and the permanent target remains unverified.

The [release review](curseforge.md) records packaging and rights checks. The upload ZIP contains the tested addon files and two player documents. The 1.9.0 build was 602,429 bytes compared with 757,856 bytes for the previous local ZIP.

## Outstanding live checks

- **Inline bonuses and tooltips (U4–U5, I10, V20, V28).** At the intended UI scale, check that the full sheet and all 25 filters fit together. In Ring 1, select Beasts and try Predaceous Band. Confirm the forest movement line updates. Click Forest to change the list, then try another slot. Hover a starred and unstarred item with GearQuest active. Check for one yellow Gearbrew heading on each item tooltip and its own wishlist status directly below. Try a ring, save the outfit, then Undo. Only the saved name should remain under the wishlist line. Check both comparison panes with numeric hints off.

- **Builds panel (U3–U6, I5–I6, V05, V15–V19, V28, V37).** Open Builds on page two of a slot. Check the paper doll and stat columns at two UI scales. Return via Items and check the same page. Save two different outfits under the same name in different roles. Search, rename one, load it and undo. Confirm the other copy is untouched. Check that the Import and Export dialogs release keyboard focus on close and when combat starts.

- **Discover and Undo (U1–U6, I1–I6, V01, V15–V19, V23–V28).** On a level-60 Paladin, select Feet in Discover and search for `eye rend`. Click **Clear filters, keep search** and check the Head slot, Rend source and hover link. Type `deathbone cuirass` and try the shorter suggestion. Page through a long search with the wheel. Verify a popup blocks paging beneath it. Try Undead Slayer from a different slot and click Undo. Check that the old slot, stat category, filters and preview return. Repeat during a combat transition and check for stale results.

- **Wishlist (U2–U5, I2–I4, I10, V01, V13–V14, V21, V27–V28, V40).** Star an item on page two in Equipment. Confirm the page, preview and locks stay put. Open Wishlist, try a ring, remove its wish and check the preview remains. Reload, check the first wish in Discover, then switch characters and confirm independent lists. Verify the dim and gold stars at different scales and hover a green dot to check the location. Check long translated source names and unknown sources.

- **Equipment (I1–I4, V01, V13–V14, V27–V32).** With a Paladin, type `rend` in Head, select Melee crit, then check the change against the worn helm. Verify the default order on a fresh slot. Move a known item between backpack and bank, close the bank and check the age. Clear history, then close Gearbrew before emptying a bag. Check that location reads stop.

- **Package and safety (S4, P5–P7, L1, L5–L6).** The local package check verifies archive contents against tested source. On a clean profile install both folders, update, reload, reset and remove them using the player guide. Test missing catalog and incompatible settings. Verify local-only behavior, no automated actions, no private data in diagnostics, and review credits and redistribution terms against the [source evidence](evidence.md).
- **Client and roster (A1–A5, C1–C5, Q1).** Confirm project 18 and record the installed build and interface for 1.60.1 (16001) and 1.60.2 (16002). Record differences before trusting any affected claims. Repeat the [tree-specific searches](../Gearbrew-v1.md#3-class-and-build-coverage) with eligible races and factions, hybrid talents, incomplete and mixed equipment, near-target stats, locks and saved plans. Compare the sheet before removing, after removing and after restoring a known item. Control form, mount, zone and buffs when checking each speed source alone and together. Keep conflicting results unknown.
- **Save an outfit (U2–U6, I5–I9, V05, V15–V18, V28, V35, V37–V39).** Pick two items in Discover and check the page stays open. Open Equipment and set optional goals beside the same sheet. Try a combination, undo, then use Save build. Check the name and current slot. Reload the client after changing a previously unchanged piece. Open Builds and click the named outfit. Verify all unlocked positions, including empty slots, against the saved outfit and check the net changes against the new live stats. Verify lock warnings and Undo. Rename a copy and confirm the original is intact.
- **Presets (C1–C5, U6, I5–I8, V05, V12, V15–V19, V37).** Follow the [outfit checks](presets.md#verification) on trained and untrained characters. Verify slot art, sheet changes and specific quest and vendor access on live characters.
- **Minimap (U1, U7, P1–P2, V01, V27–V28).** Install over a profile with the old name enabled. Confirm only the flask appears until hover. Left-click to open and close, drag around the rim, reload and check the angle. Hide and reload, then use `/gc minimap reset` to restore it. Check multiple UI scales and a rotating minimap.
- **Run speed (R1–R4, R7–R8, A4–A5, V32–V34, V39).** At rest and running on foot, check the equipped reading against the native sheet. Repeat below and above 100%. Try a speed enchant, a replacement and Undo. Verify that only net changes appear and a relative goal stays fixed. Test overlapping passives against actual equipment changes in both orders. Record any difference from the estimate. Confirm that mounted readings and temporary effects cannot verify permanent goals.
- **Equipment (U1–U5, R1–R8, I5–I6, V01, V09, V15–V19, V28, V39).** Open `/gc` with no plan. Compare all six resistances, primary stats, resources, weapon ranges and secondary pages with the client. Try a glove change and a second swap. Check that the selected slot, current gear, whole preview and source clues remain visible. Check signed changes against manual swaps under the same buffs and form. Verify estimates and question marks, then restore one slot, undo, lock, reset and return to Discover.
- **Art and slots (U4–U5, I6, I10, V20, V28).** Use `/gc 7348` on an eligible character with cold and warm caches. Compare the icon, color, link and tooltip with the client. Check an enchant's spell art separately. In Discover → Preview compare the portrait, background, empty positions, relic, two rings and trinkets against the character sheet. Preview a swap, lock the slot and hover each partner of a suggestion. Check that only the preview changes and that indicators clear on undo and combat.
- **Discovery and usability (G1–G4, L2–L4, Q2).** Check every page against independently listed eligible IDs with different suggestion limits. Time an unfamiliar player from opening Gearbrew to finding usable crit gear, naming a source and previewing the tradeoff. Aim for 30 seconds without a guide. Ask them to exclude a source, lock a slot, identify a partial result, undo and reload a saved build after changing gear. Repeat with long localized names, different UI scales and other tooltip and bag addons.
- **Client load (P1–P4, V23–V27, V38).** Use the supported client profiler with Gearbrew disabled and enabled under matching conditions. Record CPU, display settings, other addons, bag contents and catalog size. Compare small and full catalogs with identical visible results. Separate cold opens from at least 100 warm samples per workload. Measure snapshot plus visible refresh, paging, gear swaps, combinations, hover, slider feedback and time to settled results separately. Report the 150 ms scheduling delay apart from computation. Proposed normal refresh targets are median under 2 ms and p95 under 5 ms. Track initial core memory (target under 1 MiB), catalog, total and peak memory, frame spikes and growth across repeated open and close cycles. Verify zero recurring work while idle or closed, cancellation during combat or restrictions, and a single safe resume only if still open.

For **Q3**, record the addon revision, client build, inputs, expected and observed results per scenario. Label evidence automated, mocked, observed in the supported client or unverified. Treat missing matches, wrong units, lost builds, hidden constraints, combat work and misleading claims as release defects.
