# Situational gear in Forever

Use **Discover → Creatures & areas** to find items across slots. Use the **Targets** and **Areas & time** rows beside your stats to compare outfits and filter the current slot. The [player guide](player.md#compare-target-bonuses) covers the controls.

## Coverage in 1.14.0

On build 71542 the reviewed corrections resolve the 16 disputed creature bonuses in the original snapshot. The set of searchable items and their target and area tags stays the same.

The build 71427 snapshot contains **262 distinct items** with at least one supported condition. The [coverage report](../data/coverage.json) lists the 43 filter counts under `contributors.situation`. Before eligibility checks there are 34 Beast items, one Giant item, 45 Undead items and 11 Forest / grassland items. Counts overlap. A set member, an occasional effect or a narrow restriction can qualify an item for discovery. Only supported passive damage modifiers enter the hit calculation.

The sheet compares eight creature types and **Other**. One optional area, season or time applies to every target. The 17 area and time rows show the effects of each condition independently. Narrow families such as Trolls and Wolves have their own filters. A Troll-only proc cannot apply to all Humanoids. Choose the area manually. The addon does not infer biome from the zone name, poll the current target or subscribe to combat events.

| Example | How Gearbrew handles it |
| --- | --- |
| Webwoven Sash, The Tangleclaw and Wild God's Blessing | Add 28, 19 and 53 spell damage respectively against Beasts. The three together add 100 against Beasts and zero against other types. |
| Strataspike, 278614 | Add 42 attack power against Giants. Other targets keep their ordinary attack power. |
| Beastslayer, 11907 | Keep the ordinary 36 AP in the sheet. Add another 36 AP only against Beasts. At 3.3 seconds, this adds 8.49 raw damage to one normal swing. |
| Predaceous Band, 287043 | Index the Beast bonus of 18 AP independently of the forest movement effect. Show both in the tooltip. |
| Graverobber's Shovel, 273817 | The item's AP doubles from 12 to 24 against Undead. The conditional increment is 12. Never double the character's AP. |
| Wraith Scythe, 11920 | The life drain goes from 49 to 98 against Undead. A normal swing gains no passive damage from this proc. |
| Seal / Rune of the Dawn, 13209 / 19812 | The seal grants 78 AP against Undead. The rune grants up to 46 spell damage. Both point to quest 5213 and share equip category 498. The preview allows one. |
| Tenets of the Silver Hand, 249397 | A Paladin's 1% modifier multiplies the eligible hit after the power increment. |
| Scarlet Crusade, set 163 | Three distinct pieces add 30 AP against Undead once. Four pieces also unlock a Holy damage proc with triple damage against Undead. The proc stays out of the hit estimate. |
| Beastbreaker, 278222 | The pinned database and comparison disagree (24 vs. 15). The item is visible. The affected AP and hit comparisons show **?**. |

## What the numbers mean

Each side starts with the assembled equipment for that side. The same effect cannot count twice through duplicated evidence. Swaps, empty slots, enchants, two-handed displacement, unique limits and locks go through the ordinary outfit evaluator. Both tables share one pass over up to 19 slots per outfit and check individual set members by ID. The area list can show movement, healing, set conditions and procs that do not enter passive hit damage.

For matching passive attack power `A`, base weapon interval `s` in seconds and a damage bonus `p` in percentage points, the additional damage on an example hit is

    (100 + A × s / 14) × (1 + p / 100) − 100

The main-hand and ranged examples use their respective base intervals. Haste does not change the interval used here. Wands and relics supply no ranged interval. The **Raw swing estimate** instead uses the mean main-hand weapon damage `W` and the equipped or preview sheet attack power `P` for that side.

    (W + (P + A) × s / 14) × (1 + p / 100)

For example, with the same 3.3 second weapon, losing 10 ordinary AP to gain 18 Beast AP changes an average raw swing by **+1.89 against Beasts** and **−2.36 against other creatures**, assuming no other modifiers. The isolated bonus view shows the full conditional increment of 4.24 against Beasts. The two views answer different questions.

These are transparent weapon estimates before mitigation. They exclude ability coefficients, shapeshift attacks, extra flat weapon effects, proc uptime, crits, target defenses and talent-specific multipliers. The sheet can reflect existing buffs. Spell damage is an upper bound and stays separate. The raw estimate needs a known weapon range, speed and sheet power for each side. A missing or disputed input can leave one column or one creature unknown. Zero in the bonus view means no additional modeled bonus. Catalog coverage is partial.

## Research and patch checks

The primary reference is the [WoWSims Forever database](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/assets/database/db.json) pinned in [the source lock](../tools/forever.json). The [credits](credits.md#creature-and-area-bonuses) identify the secondary comparison and licenses. These are community sources. No combat logs or live client checks were performed here.

- The [type definitions](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/proto/common.proto) distinguish creature types, creature families and areas. [Area spell groups](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/core/spelldata/area.go) include terrain conditions. Use phase-one base scaling option zero, keeping ordinary stats separate from the extra rows.
- [Tooltip review EV-0111](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/docs/evidence/EV-0111-seal-of-the-dawn-tooltip-creature-type-stats.md) checks creature power and the two Dawn rewards. Its test build is unspecified. The [Paladin modifier test](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/paladin/retribution/items_versus_test.go#L72-L83) checks the Undead percentage.
- [Weapon arithmetic](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/core/attack.go#L157-L167) and the [default divisor](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/core/constants.go#L33) support a normal weapon swing. Two inputs agree on 793 weapon intervals and on the usable mean damage for 500 melee weapons. Disputed endpoints do not invalidate an agreed interval.
- Review [spell records](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/core/spelldata/spells_auto_gen.go), [authored set effects](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/common/forever/items_sets.go) and [generated set effects](https://github.com/wowsims/forever/blob/30719d894e2140f8041bc0dbc976c8dfafbecade/sim/common/forever/item_sets_auto_gen.go) when revising [the importer](../tools/situations.py). The four situational AP thresholds belong to sets 161, 163, 261 and 2099. The normal stat evaluator's set coverage is tracked separately.

The [existing maintenance job](maintenance.md) regenerates these facts during the browse import without another scheduled job. Check the affected presets, 16 current disputed IDs under `situationalUnknowns`, newly named types, explicit spell notes and set thresholds when reviewing a patch. New spells or rule changes can require manual review even when an item ID survives. Verify against live tooltips before publication.

## Check in game

1. With filters reset, find **Vs. Beasts** and hover Predaceous Band. Confirm the two independent conditions. Select Ring 2 and check the same filter on Equipment.
2. Try Beastslayer on a trained character, then swap a ring. Check **Targets**, **Attack power** and **Raw swing estimate**. Toggle the forest setting and compare the Other row with a forest AP item equipped.
3. Lock a trinket. Try the Undead Slayer preset, then Undo. Try each Dawn trinket individually and confirm the simultaneous preview is refused. Replace one of three Scarlet pieces and verify the 30 AP disappears.
4. Compare a doubled proc and a passive percentage on an eligible character. Check the affected tooltip amounts, combat pause and the restored preview after combat.
