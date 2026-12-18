# Effects, sets and enchant evidence

Reviewed 15 December 2026 for **WoW Forever 1.60.1.71427**. [The reviewed records](../data/effects.json) add 48 equipment choices, 26 enchant choices and seven thresholds across four sets. They give each effect filter an example a player can search. These are selected facts with original annotations. The [catalog report](../data/coverage.json) describes coverage across all inputs.

## How to read the records

- `key` identifies the choice. Equipment uses the item ID. An enchant uses the applied effect ID and, where needed, a distinguishing slot. The wrist spell 13646 and neck spell 1249060 both apply effect 925. The spell the client should display is `spellID`. An enchant's `id` identifies the quest reward or formula item when available. Other enchant records use the spell ID.
- `stats` holds nominal amounts. Defense, attack power, school damage and healing use points. Ratings stay raw. Direct hit, crit and movement amounts use percentage points. Durations and cooldowns use seconds. `unknown` prevents an unsupported total even if the underlying amount is known.
- A verified trigger means the item can grant the effect. A triggered effect, a form, a sprint or a mounted bonus cannot add a permanent running-speed contribution. Conditional crit on item 13965 applies to a marked enemy for 20 seconds. Its separate passive melee and ranged crit are one point each. The triggered bonus has no effect on that passive amount. No proc frequencies or combat forecasts enter the plan.
- Sources are leads. Crafting a tradable item and equipping it are different actions. Item 18639 flags Engineering for a separate check. Item 14153 is a Warlock robe that binds on pickup. For items 13965 and 17705, Horde quest leads are 4974 and 7064, Alliance leads are 5102 and 7065. Hunter item 19992 points to quest 8232. The lead for item 13505 comes from two references naming NPC 10440. The valid hotfix alone cannot establish current availability. No drop rates are included.

For the head or leg enchant, EG Link records quest 4481 granting item 11642. Spell 15389 and SpellItemEnchantment 1503 in push 114776 agree with spell 15388 on a flat 150 health. The two eligible slots have separate keys and the same effect ID. The other enchant on the selected slot is replaced in the preview.

The other head or leg option is a mana enchant. EG Link quest 4463 awards item 11622. The Forever simulator links that same quest and item to effect 1483, application 15340 and aura 15345. It identifies the aura as a maximum mana increase. Both quests require level 50 and have item and currency turn-ins. Only one reference supplies a mana amount. Keep the mana change unknown in both slots until independently verified. This allows a mana search without crediting any points toward a minimum.

## Set and movement checks

| Set | Members | Thresholds and spell references |
| --- | --- | --- |
| 41 | 12939, 12940 | Two pieces grant 50 melee and ranged attack power (14056). The off-hand piece requires dual wield. |
| 81 | 13388–13392 | Two pieces list 8% running speed (1302376). Three give 23 spell damage and healing (14047). Four grant conditional reflection below 25% health (1302380). Five give one percentage point of hit (432639). |
| 143 | 15062, 15063 | Two pieces give two percentage points of hit (460230). |
| 144 | 15066, 15067 | Two pieces give 20 spell damage and healing (14799). |

Count distinct set members. If the threshold depends on wearing two copies of ring 13392, the result stays unresolved. A single piece remains searchable by the threshold it helps complete. The Postmaster reflection trigger has a six-second window and a 180-second cooldown. Its effect requires the four-piece threshold.

| Movement source | Evidence on this build | Treatment |
| --- | --- | --- |
| Enchants 911 and 8737 | Application spells 13890 and 1328948 reference 13889 and 1328947 respectively. EG Link SpellEffect records 690199 and 1368222 agree with the spell data on 4% and 8%. | Use the nominal bonus in the marked estimate. Keep verified net speed unknown. |
| Arathi Basin boots in [the movement records](../data/eg-mobility.json) | Alliance 20048–20054 and Horde 20154, 20159, 20167, 20181, 20186, 20199, 20208 all map to spell 23990 in the simulator. Its base amount is 8%. Zenial corroborates a passive speed bonus without specifying its size. | Preserve the access prerequisite, unresolved set details and unknown net speed for all 14. |
| Item 13505 and set 81 | Spell 17625 lists 8% and periodic healing. Set spell 1302376 also lists 8%. | Include the printed amounts in the estimate only. |
| Items 282631 and 287010 | EG Link SpellEffect 1345748 and spell 1314065 agree on a 5% mounted effect that excludes similar bonuses. | They share the same mounted group. Neither affects running on foot. |
| Item 280074 | Spell 1309551 lists 14% for 20 seconds and increased Fire damage taken. The item and spell cooldowns disagree. | Show the burst and drawback. Omit the disputed cooldown. |
| Items 10776 and 2280 | Spells 1293819 and 1292546 reduce root and snare duration by 7% and 10%. | Searchable under slow reduction. Item 278236 instead has resistance to application. |

The [ground-speed estimate](client.md#ground-speed-and-permanent-goals) uses the strongest listed passive gear bonus on each side of a swap. The server stacking rule remains unverified.

Spells 13889, 1328947, 23990 and 17625 share the aura type `A_MOD_INCREASE_SPEED`. This identifies the effect family. It does **not** establish how the server combines gear, a set, talents or other movement effects. The mounted aura explicitly identifies a non-stacking effect. Applying that rule to permanent running would be unsupported. During client checks compare each source alone, then each pair, with the same talents, form, zone and buffs. Check removal in both orders. Preserve uncertainty until the combination is verified.

## Equipment preset additions

**D1–D8, I5–I8, V15–V19, V29–V32.** The [pinned sources](credits.md) supply the following checks. The [outfit guide](presets.md) explains how the items are used.

- EG Link records vendor 227853 on map 1434 for 272427–272440. The simulator and the 71427 comparison agree on the level, quality, slot and subclass of the four Druid idols, three Shaman totems and three Paladin librams. Their ability-specific effects have no direct sheet amount. The class checks use the relic subclass. The simulator's ability references are 1291059, 1291060, 1291075, 1291061, 1291076–1291078, 1291083, 1291086 and 1291089 in item order.
- The EG Link scan for 272439 specifies one Undermine trinket. The simulator assigns category 707 to 272437–272440. All four use the same unique group, including client copies with that category. The respective passive values are 11 expertise rating, 18 spell power, 21 healing with 7 damage, and 13 defense rating. Activations stay out of permanent totals.
- Item 13968 has one point of spell crit in simulator pseudo-stat 15 and the comparison. The on-use hit effect stays conditional. Its faction quests 4974 and 5102 also offer 13965. Item 22321 has 13 Fire resistance and a triggered Fire effect. The acquisition index includes a 71346 route for NPC 9568.
- Item 18758 was already present from player observations. The simulator ties it to NPC 14516 in Scholomance, zone 2057, and the 71427 comparison corroborates the NPC. The new clue supplies no rate and assumes no access to the encounter.

## Evidence and rights

**Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).** [EG Link, pinned revision](https://github.com/JIVESCORP/eg-link-output-wowf/tree/4b50025901f5978b3316423de0987830645e38ad/data/wowf/1.60.1.71427) supplies the observed build context. The review selected individual facts, grouped them by item, spell or set, converted timing units and wrote short descriptions. The [license notice](https://github.com/JIVESCORP/eg-link-output-wowf/blob/4b50025901f5978b3316423de0987830645e38ad/README.md#license) distinguishes contributor observations from Blizzard content.

- Look up `item_hotfixes.enUS.json` by item ID, `hotfixes.enUS.json` by spell or effect ID and `quests.enUS.json` by quest ID. The valid hotfix entries cover 27 equipment IDs. The remaining six are crafted items checked by recipe. EG Link loot includes the two pieces of set 41.
- [WoW Forever Simulator contributors](https://github.com/wowsims/forever/tree/958a29775e6d7964f329f4f13c4669b814796a5b) provide references for each reviewed item and enchant in `assets/database/db.json`. Check base equipment values under scaling option 0, attack-type distinctions against `proto/common.proto`, set thresholds against `sim/common/forever/item_sets_auto_gen.go`, and corresponding auras in `sim/core/spelldata/spells_auto_gen.go`. The simulator's unsupported mechanics and comments alone cannot validate a live interaction.
- [Zenial Gear Data](https://github.com/KennoBe/Zenial-Gear-Data/tree/5431c036a40ff7ccfbd7d14b1c129c00d7a2f9b4), data revision `6aab543f49cb5e4b`, gave a separate check of item identity, binding, properties, triggers and routes for 71427. The projects can share underlying game data. Differences leave the affected fields unknown, including block value for 1168, spell damage and healing for 2280, and stamina, intellect and hit for 278236. No Classic estimate is promoted.
- [Spotnick2, LibForeverRecipes](https://github.com/Spotnick2/LibForeverRecipes/tree/12986f758ed879e1117b11ca5842502467039c95) provided checks by recipe ID for 22 crafted enchant choices and recipes 19097, 19084, 19086, 19062, 18458 and 23082. [Forever Drop Tables contributors](https://github.com/valcheffnet/DropTables/tree/79a4970b14e7a8b10710a33c8ad50701355eef31) provided additional encounter checks in `data/shared.json`, including NPCs 10429, 11143 and 247234.

The latter references were used for individual factual checks. No third-party software, table, list of item names, tooltip text, image or scoring system is included in these annotations. Code licenses do not grant permission to distribute Blizzard assets. Further automated imports require their own rights review.

## Reproduce offline

The checked-in JSON is the editable input. Rebuild from it and the other catalog files using the commands below. Review the coverage diff on every change. The test exercises real catalog keys with synthetic players and verifies filter postings, source selection, class restrictions, changes at set thresholds, enchant slot constraints and uncertain speed results.

```sh
python3 tools/catalog.py
python3 tools/catalog.py --check
python3 tools/test.py tests/effects.lua tests/mobility.lua
```

This supports **C3, D1–D8, R2, R7–R8, I1, I4–I5, I8, A4–A5, V08–V09, V19, V31, V34, V39 and V40**. Live measurements, client compatibility, source access and complete equipment coverage remain separate checks.
