# Data sources and credits

Gearbrew is an independent addon. Its original code is available under the MIT License. See `LICENSE` at the repository root or `Gearbrew/LICENSE` in the install ZIP. Keep the copyright and permission notice with copies or substantial portions of the software. Artwork remains with its respective creators. Data and third-party material have the separate terms described below. References to source files refer to the development repository.

Gearbrew 1.13.3 targets WoW Forever **1.60.x** with reviewed item data for builds **71427 and 71542**. The acquisition snapshot is from 71427. This selection was reviewed on 16 December 2026. Blizzard retains ownership of the game and its content. Names, item art, links, tooltips and localized quest titles come from the player's client. Gearbrew contains original clues and selected numeric facts. It uses no external game database, executable library, simulation or scoring service at runtime.

Gearbrew’s original artwork in `Media/Folio.tga` includes the controls, corner ornaments, portrait frame, divider and wax seal. `Media/Gearbrew.tga` contains the original minimap flask. The editable SVGs live in `tools/art/` in the repository. The game supplies the window’s parchment texture, fonts and character art at runtime.

## Build 71542 corrections

On 18 December 2026 Gearbrew compared the existing equipment against [Zenial Gear Data for 71542](https://github.com/KennoBe/Zenial-Gear-Data/tree/537cb80bef54b49131235bad91a63ce5c846a233). The [wowsims team’s Forever Simulator data](https://github.com/wowsims/forever/tree/50a41dde69561c2b34c49141a60b592b0ccd10bb) supplies the numeric revisions under the terms below. Gearbrew checks the identity, level and units, keeps uncertain effects separate and precomputes new search orders. The comparison contributes no standalone values, code or tooltip text. Original acquisition clues retain their original attribution.

## Observations and numerical checks

**Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).** The [current EG Link revision](https://github.com/JIVESCORP/eg-link-output-wowf/tree/10a59951564df3202e9765eb305c0465c7966eb0/data/wowf) supplies the current observations. [Historical EG Link data](https://github.com/JIVESCORP/eg-link-output-wowf/tree/4b50025901f5978b3316423de0987830645e38ad/data/wowf) supplies earlier observations. Gearbrew selects, cross-checks, reformats and combines these contributions with the facts below. Follow the base evidence (`docs/evidence.md`) and route checks (`docs/routes.md`) for the observations and restrictions.

The [WoW Forever Simulator](https://wowsims.com/forever) by the wowsims team provides numeric simulation inputs in [revision 958a297](https://github.com/wowsims/forever/tree/958a29775e6d7964f329f4f13c4669b814796a5b). [LibForeverRecipes](https://github.com/Spotnick2/LibForeverRecipes/tree/12986f758ed879e1117b11ca5842502467039c95) by Spotnick2 provides recipe associations for 71427. Their MIT software notices are reproduced below. The redistribution basis for the combined data is the licensed selection of player observations, individually matched nonexpressive numbers and relationships, and Gearbrew's own normalization and labels. The MIT licenses apply to the authors' software. They convey no separate rights to redistribute Blizzard assets or upstream game tables. No provider list, source repository, raw cache, translated prose, guide recommendation or combat model is distributed.

[Zenial Gear Data revision 516e03a](https://github.com/KennoBe/Zenial-Gear-Data/tree/516e03ad1c775226994972b71effb7327cefa791) supplies a separate 71427 comparison. Its game-file calculations can reject a candidate, identify uncertainty or corroborate a route. No table, code or values sourced solely from this comparator enter the catalog. Projects can share underlying game data. Agreement cannot prove independent observation or live behavior.

## Reproducing the observed equipment subset

The importer selects EG Link observed IDs and corroborated crafting outputs. It reads the simulator's `assets/database/db.json` using its `proto/common.proto` stat, slot and proficiency definitions, and parses numeric fields of `LibForeverRecipes.lua` as text. A crafting clue requires agreement on recipe spell, profession and product. It never executes downloaded code. The catalog guide (`docs/catalog.md`) gives the ordered commands. Exact input digests live in `tools/import_eg.py`, `tools/import_routes.py` and `tools/import_observed.py`.

- Retain phase-one, level-60-accessible candidates with matching slot, subclass, quality, level requirements, item level, unique status, restrictions and set identity. Exclude Classic estimates, invalidated records, unsupported suffixes, ambiguous groups and conflicting identities. Earlier observations cannot prove current availability. Only supported numeric fields of base scaling option 0 can qualify. The reviewed effect and movement records (`docs/effects.md`) have priority.
- Compare attributes, armor and bonus armor, powers, school damage, resistances, regeneration and ratings individually. Check general spell damage across all schools. Check healing including applicable spell power and ranged attack power including general attack power. Keep regeneration per five seconds. Keep raw rating units and compare only against the equivalent displayed value using the 71427 scales (`docs/client.md`). Only the client adapter can establish whether to apply a rating conversion in a particular session.
- A disputed property or missing downside is marked unknown. Missing effects, unsupported set interactions and unclear requirements restrict comparison claims. Original fallback names use item IDs. A source may remain unknown. Route faction annotations require corroboration on the same quest or vendor. Neither a route nor a crafting profession establishes wearer eligibility.
- D1–D8, V19, V29–V32, V40 and L4 require this review again for each updated source. The report (`data/coverage.json`) lists the counts and unresolved entries. Do not use the code licenses as blanket authorization to add other upstream material.

## Forever instance and tier references

The offline catalog procedure (`docs/evidence.md`) uses these additional inputs for build 71427.

- [LibForeverLoot by Danpiel, revision cb424b6](https://github.com/Danpiel/LibForeverLoot/tree/cb424b66751cbef48a3e5ad8b0df72f93f21f058) supplies instance, encounter, creature and loot associations in `dataset/forever-loot.json`. Gearbrew matches IDs to a reviewed map list, filters entries, reconciles conflicts and writes its own short clues. It omits chances, localized name tables, artwork and addon code.
- The [upstream notice](https://github.com/Danpiel/LibForeverLoot/blob/cb424b66751cbef48a3e5ad8b0df72f93f21f058/NOTICE.md) credits Blizzard client tables and hotfixes, [AllTheThings](https://github.com/ATTWoWAddon/AllTheThings), [OpenMap](https://github.com/Danpiel/openmap), Efficient Games observations and selected item-to-creature facts from [AtlasLoot Forever by Sliccer](https://www.curseforge.com/wow/addons/atlasloot-forever) (GPLv2). **Data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).** The adaptations above apply to this subset.
- [Forever Gear Database by Rothirr, revision 7e7f6e3](https://github.com/Marantle/ForeverGearDatabase/blob/7e7f6e34c4707af39c8c497ecc6109a4693880c6/Data/Raid.lua) supplies the Tier 1 reference. The importer reads numeric membership from text without running the Lua or taking Classic stats, descriptions or code.
- [WoW Forever Simulator, revision 30719d8](https://github.com/wowsims/forever/commit/30719d894e2140f8041bc0dbc976c8dfafbecade) supplies phase, slot, restrictions, stat fields and source IDs for this supplement. See the [item level correction](https://github.com/wowsims/forever/commit/ec42bd7a3d745f0c1d15307345b7112d498dc1e3) and simulator license below. We keep only agreed amounts, flag uncertain fields and exclude unreviewed variants. The earlier observed subset retains its own pinned revision.
- [Spyglass by Karl-HeinzSchneider](https://github.com/Karl-HeinzSchneider/WoW-Spyglass/tree/d71af821afa7935829f5b4de035d5412e17ab32e/.contribute/data/raids) supplies supplemental item, encounter and map associations. Gearbrew uses its own short clues and marks these routes as reported. No code, art, names, rates or tooltip text from Spyglass is bundled.

The following MIT terms cover Spyglass, LibForeverLoot, Forever Gear Database and the two MIT sources identified by LibForeverLoot.

```text
MIT License

Copyright (c) 2026 Karl-HeinzSchneider
Copyright (c) 2026 Danpiel
Copyright (c) 2026 Rothirr
Copyright (c) 2026 AllTheThings WoW Addon
Copyright (c) 2026 OpenMap contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Equipment search facts

For all-slot searches, the offline generator groups English search words and item IDs into blocks of 32 entries. These blocks use the same sources and attribution as the per-slot search.

The browse importer uses the phase-one simulator revision and EG Link sources credited above. Gearbrew matches 4,301 simulator entries and 133 additional observed pieces to catalog IDs, checks English identity and level against the 71427 comparison and computes normalized word membership and alphabetical position. Search keys remove punctuation and discard word order. Gearbrew uses its own index and client-supplied display labels. Level differences are limited to the reported raid adjustments described in the evidence (`docs/evidence.md`). The same numeric fact, attribution, game content and redistribution limits above apply.

## Creature and area bonuses

Gearbrew uses numerical facts from [the pinned Forever simulator database](https://github.com/wowsims/forever/tree/30719d894e2140f8041bc0dbc976c8dfafbecade). Its creature, family and area codes are translated into filters. Base weapon intervals and damage endpoints require agreement with the comparison above. Gearbrew isolates the additional passive amount and checks known tooltip disagreements. Selected effect IDs and set thresholds have independently written descriptions. Gearbrew calculates raw hit examples from weapon seconds and the standard 14 AP divisor. The addon includes no simulator engine, source tables or tooltip text.

## WoW Forever Simulator license

```text
MIT License

Copyright (c) 2022 wowsims team

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

```

## LibForeverRecipes license

```text
MIT License

Copyright (c) 2026 Spotnick2

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

```
