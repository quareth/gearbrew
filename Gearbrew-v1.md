# Gearbrew v1

**Original product brief for World of Warcraft: Forever · 15 December 2026**

The [player guide](docs/player.md) describes the current interface. Planning now lives in Equipment, and Builds supports sharing. See [acceptance evidence](docs/acceptance.md) for what has been tested.

> “I want to run 10 percentage points faster in battlegrounds. What can I wear, where can I get it, and what would I give up?”

Gearbrew helps casual players answer questions like this inside the game. A player can look up one stat, try a few gear changes or save an unusual build. They choose what matters, how much is enough and which tradeoffs they accept. The addon finds usable items, shows where to get them and does the arithmetic.

**The simplest successful visit is a single lookup.** Someone who wants crit can open the addon, choose crit, see every matching item their character can use in the supported catalog and find the source of a promising piece. They can leave without creating a build, entering numbers or reading a guide.

| Task | What the player does | What Gearbrew returns |
| --- | --- | --- |
| **Discover** | Pick a stat, effect or slot. | All known eligible matches under the visible filters, ordered for convenience. Each has a short source line. |
| **Plan** | Set a target, lock a favorite item or try a replacement. | Net gains and losses, a few possible combinations and any remaining gaps. |
| **Builds** | Open an editable preset or save a personal plan. | Reusable goals, filters and chosen pieces that can be checked against current gear. |

This document defines one complete v1. Use its requirement IDs in subsequent design, implementation and test documents. Layout, algorithms and internal architecture remain open. The release includes all level-60 Forever classes and specializations.

## Contents

- [1. Player goals and examples](#1-player-goals-and-examples)
- [2. Scope and boundaries](#2-scope-and-boundaries)
- [3. Class and build coverage](#3-class-and-build-coverage)
- [4. Using the addon](#4-using-the-addon)
- [5. Targets and comparisons](#5-targets-and-comparisons)
- [6. Items and combinations](#6-items-and-combinations)
- [7. Client behavior and API requirements](#7-client-behavior-and-api-requirements)
- [8. Performance and repository rules](#8-performance-and-repository-rules)
- [9. Data sources and reuse](#9-data-sources-and-reuse)
- [10. Acceptance scenarios](#10-acceptance-scenarios)
- [11. Release deliverables and quality](#11-release-deliverables-and-quality)
- [12. Decisions and prototype evidence](#12-decisions-and-prototype-evidence)

## 1. Player goals and examples

**G1. Make the first search useful.** Aim for an unfamiliar player to find a usable item, understand its main tradeoff and identify one place to get it within 30 seconds when data exists. Keep this path available even with an empty plan.

**G2. Let the player set the terms.** “Show me all movement speed items” is a complete request. “Keep at least 6% melee hit and 19% melee crit” adds two explicit requirements. The addon may show a loss of health or armor. The player decides whether that loss rules a piece out.

**G3. Show where to get it.** A useful answer can be a ring in the player's bag, an enchant or a dungeon boss worth visiting. Show one acquisition line. Keep the long explanation in the native tooltip or optional details.

**G4. Keep choices open.** The complete filtered item list remains accessible alongside suggestions. Let players try a piece that misses one target, see the deficit and use another slot to recover it. No gear changes happen in the game.

### A speed search from start to finish

1. A level-60 Paladin selects **Movement speed**. Show eligible options across armor types, accessories, enchants and relevant set effects. Separate permanent on-foot speed from temporary, mounted and conditional effects.
2. The player selects **Battlegrounds** and wants to go from 100% to 110% of normal run speed. Show the requested increase as **+10 percentage points**. Adding a hit minimum is optional.
3. A pair of cloth boots would gain 6 points of speed and cost 1 point of melee hit. The player can inspect the boots even if that breaks the chosen hit floor. A plate-only item never appears as wearable for a Mage.
4. The player previews the boots. The target remains 110%. A ring with no speed can restore the lost hit. Show the combined result and the remaining 4 points of speed. A temporary sprint stays separate.
5. The player locks the ring they already wear. Remove combinations that require replacing it. Keep the boots visible in Discover. If the remaining deficit cannot be filled by the options checked, say so and let the player change the plan.

The quantities in both examples are test inputs. They establish neither live item properties nor recommended class targets.

### A helmet changes the ring choice

A Protection Paladin sets two minimums, 440 defense skill and 8% melee hit. The player has left Holy spell damage unconstrained.

| State | Defense | Melee hit | Holy spell damage | What to show |
| --- | ---: | ---: | ---: | --- |
| Equipped | 428 | 8% | 245 | 12 defense short. Hit met. |
| Preview helmet | 440 | 7% | 230 | Defense met. Hit short by 1 point. Lose 15 Holy damage. |
| Add ring | 440 | 8% | 230 | Both minimums met. The Holy damage loss remains. |
| Clear preview | 428 | 8% | 245 | The equipped baseline and original gap return. |

A second tank at 442 defense already meets the same floor. The helmet remains discoverable. It gets no credit for solving a missing 12 points on that character. Removing the hit minimum removes the reason to require a repair ring. The hit loss stays visible.

## 2. Scope and boundaries

**S1. Players.** Cover all nine level-60 Forever classes, all 27 talent trees and distinct roles within a tree, including Feral Cat and Bear. Include both factions, eligible races, hybrid talent distributions, a new level 60 and an experienced player with several sets. Every supported character gets the same core tools.

**S2. Included.** Discover, Plan and Builds work together. Include eligible gear and enchants, live and planned stats, simple source and ownership filters, optional sliders and effect filters, ordering, item and multi-slot previews, locks, undo, editable presets, saved custom builds, native tooltip support and clear handling of incomplete information.

**S3. Activity and acquisition are independent.** Support general searches plus raid bosses, dungeons, solo farming and battlegrounds. Activity supplies context for known conditions and relevant shortcuts. A player can plan for a raid using only dungeon drops, or search PvP rewards for solo play. Activity never adds a minimum silently. Changing a source filter leaves the equipped stats and goals intact.

**S4. Outside v1.** Exclude automatic character diagnosis, compulsory stat weights, viability scores, invented minimums, DPS or healing forecasts, combat simulation, predictions of PvP success, guaranteed optimal sets and exhaustive searches. Also exclude leveling, other WoW editions, automatic equipping, loot choices, purchasing, live auction scanning, quest walkthroughs, community publishing and build sharing services. A normal addon installation works locally without accounts, telemetry, runtime AI, uploads, a companion program or a remote service.

## 3. Class and build coverage

**C1. Read the actual character.** Use class, race, faction, level, learned proficiencies, active talents and equipped items where permitted. Suggest relevant shortcuts for the active specialization. Let the player correct the role or continue browsing if it is unclear. Inspecting another player, changing form briefly or editing inactive talents never switches the plan.

**C2. Keep the catalog open to unconventional builds.** Class and equipment rules determine wearability. Specialization affects shortcuts, labels, verified interactions and tie-breaking. A guide's preferred armor type, ideal stat order or build list cannot remove a usable item. A Paladin searching for movement speed sees eligible cloth, leather, mail and plate. A Mage never gets plate as a wearable result. Count a shield-only bonus only when the planned set can use it.

**C3. Roster checklist.** Exercise the following searches in addition to the shared release tests. These examples identify what a player should be able to look for. They assign no stat priorities. Distinguish an empty result from incomplete data.

| Class | Sample searches by talent tree |
| --- | --- |
| Druid | **Balance** school damage and spell hit. **Feral Cat** form-relevant attack power. **Feral Bear** armor and dodge. **Restoration** healing and mana regeneration. |
| Hunter | **Beast Mastery** distinguish pet effects from player effects. **Marksmanship** ranged hit. **Survival** stamina and melee or ranged crit. |
| Mage | **Arcane** mana and intellect. **Fire** Fire-only versus general spell damage. **Frost** conditional crit and Frost damage. |
| Paladin | **Holy** healing and mana per five seconds. **Protection** defense and block chance. **Retribution** run speed with a melee hit floor. |
| Priest | **Discipline** absorb effects. **Holy** healing with a mana floor. **Shadow** Shadow damage and spell hit. |
| Rogue | **Assassination** poison-related effects. **Combat** hand-specific weapon options. **Subtlety** movement bonuses with a locked weapon. |
| Shaman | **Elemental** spell crit and school damage. **Enhancement** eligible weapon setups and hit. **Restoration** healing and mana recovery. |
| Warlock | **Affliction** periodic damage effects. **Demonology** pet-specific effects. **Destruction** school-specific damage and crit. |
| Warrior | **Arms** two-handed weapons. **Fury** replacement choices for either hand. **Protection** shield block value versus chance. |

**C4. Verify what varies.** For each role record the useful shortcuts, valid slots, units, relevant talent or racial interactions and any restrictions on the calculation. Verify them on the supported build. Use shared behavior wherever the rules agree. A pet effect, a school restriction or an uncertain interaction can be useful as a searchable label without assigning it a numerical value.

**C5. Keep the response dynamic.** Recalculate when a player changes an item, target, filter, talent or lock. The player controls the goals. Automatic diagnosis and a separate Dynamic mode are outside the scope.

### Examples of editable presets

| Working name | Starting point | What the player can change |
| --- | --- | --- |
| Windrunner | Browse permanent run speed for battlegrounds. | Add a melee hit minimum or inspect sprint effects separately. |
| Shadow Ward | Explore Shadow resistance and reflection effects. | Choose a resistance target, exclude unavailable professions or pin a trinket. Reflection is temporary and grants no assumed immunity. |
| Maraudon Bastion | Explore block, self-healing and reactive area damage for solo pulls. | Keep an existing shield, compare another or inspect bonuses that apply in the selected area. |
| Guardian, Avenger, Untouchable | Protection Paladin shortcuts for defense, Holy damage and dodge respectively. | Combine these interests or remove any suggested setting. |

Presets contain editable selections. Their names are illustrative. Include only choices that lead to useful, distinct searches for the character. Never require a particular helmet or present a preset as proof of performance.

## 4. Using the addon

**U1. Open directly into Discover.** On first use show a small set of relevant stat shortcuts, an obvious way to find more, and a slot selector. No setup wizard, role quiz, weights or target entry is required. Keep the existing `/gearbrew` and `/gc` entry points where available. Explain an unsupported level or unavailable data briefly.

**U2. Add only the controls the player uses.** Selecting a stat shows matching items immediately. Let the player add a target with a slider, adjust it precisely, then add or remove more targets. Show current, requested and preview values with units. Keep effect filters distinct from numbers. Make active filters, locks and reset discoverable without filling the screen with controls.

**U3. Move between three tasks without losing work.** Discover answers “Where can I find this stat?” Plan answers “What changes if I wear this?” Builds answers “Can I start from an example or reuse my idea?” Selecting a result opens a reversible preview. Returning to the search preserves filters, position and the active plan. A player can always get back to all matching items from a combination. Show Items and Combinations as clear choices wherever a plan has results.

**U4. Use WoW's own presentation.** Use client item icons, links, item quality colors, spell and class icons, item comparisons and native tooltips. Keep the window compact, movable, easy to dismiss and recoverable if moved off screen. Use legible text and the game's visual conventions. Avoid custom item illustrations, dense dashboards and decorative clutter.

**U5. Show the useful difference first.** A typical result reads “+6 percentage points of run speed · −1 point of melee hit” with the dungeon and boss underneath. Provide details on demand. Use words and signs as well as color. Respect UI scale, long translated names and native link gestures. Preserve enough precision for small fractional changes.

**U6. Save a build intentionally.** Let the player start blank, edit a preset, save under a name, load, rename, update and delete personal builds. Preserve the original preset. Save goals, primary objective, role, context, effects, source filters, locks and any explicitly chosen preview pieces per character and specialization. Preserve item identities where possible. Recheck every choice on load. Flag changed or unavailable pieces. Keep live inventory, calculated totals and stale recommendations out of saved intent. Distinguish undo, clear preview, reset filters and reset goals. None deletes a saved build.

**U7. Respond quietly.** As a slider moves, update the requested value and visible gap immediately when safe. Refresh items and combinations together after a short pause or release. Supersede older requests and mark pending comparisons until fresh. Refresh affected results on relevant changes while open. Offer manual refresh. Avoid chat spam, forced opening, unsolicited sounds or popups.

## 5. Targets and comparisons

**R1. Start from equipment.** Show the actual equipped baseline, the chosen targets and the proposed totals separately. For each affected slot account for its exact variant, enchant, set membership, paired equipment, applicable talents and racials. Count effects already in character-sheet totals once. Keep a verifiable raw item stat visible even when its net effect cannot be calculated.

**R2. Separate permanent and conditional benefits.** Distinguish always-on bonuses, mounted speed, on-use bursts, effects triggered by hits or blocks, set thresholds, forms, buffs and zone conditions. List each relevant route, including the required number of set pieces. Never add a sprint to permanent run speed. If the current sheet includes temporary bonuses that cannot be separated, label it and leave the permanent comparison unresolved.

**R3. Use the simplest control that fits the property.**

| Control | Meaning |
| --- | --- |
| Browse | Find every eligible source of a property. No numerical target is necessary. |
| At least | Set a minimum with a slider or precise adjustment. A full match must meet it. Additional points beyond it earn no extra credit for that goal. |
| Maximize | Prefer a larger verified net gain among the options checked, subject to chosen minimums. There is no invented perfect value. |
| Ignore | Remove the constraint and its ranking influence. Continue to show material gains and losses. |
| Effect filter | Find an effect such as life stealing or reflection. Require a verified matching effect in a full plan when explicitly selected as required. A browse filter alone creates no plan constraint. |

Keep the primary interest visible. If several quantities are being maximized, let the player choose which leads the order. A combination may satisfy all minimums while another offers more of the primary stat at a cost. Show the difference. A personal minimum is never a mechanical cap. A known limit only affects the specific outcome for which it is verified. No maximum-limit editor is required for v1.

**R4. Make the number unambiguous.** Use final totals by default. A request for +10 points from 105% run speed sets a target of 115% of normal speed. Show that final target and keep it fixed through previews, gear changes and saved-build reloads until edited. A change from 8% to 7% hit costs one percentage point. Distinguish defense skill, ratings, flat amounts and percentages. Convert only with substantiated Forever rules. Compare before rounding. Never describe a tiny remaining shortfall as zero.

**R5. Keep the stat picker practical.** Offer a few shortcuts first and a searchable or categorized list for other relevant choices. Establish supported units and useful ranges per class. Allow small steps for percentage targets and whole steps for integer stats. A slider endpoint says nothing about the maximum attainable in the game. If a property has no reliable numerical interpretation, offer an effect search or explain the missing evidence.

| Family | Candidate controls where verified |
| --- | --- |
| Offensive | Attack power, hit, crit, haste and expertise. Distinguish melee, ranged, individual hands and attack types where relevant. |
| Spell and healing | General and school-specific damage, healing, spell hit and spell crit. |
| Survival | Health, armor, defense, dodge, parry, block chance and block value. |
| Attributes and sustain | Strength, agility, stamina, intellect, spirit, mana and mana per five seconds. |
| Resistance | Each supported magic school separately. |
| Mobility and special effects | Permanent run speed when measurable. Separate filters for speed bursts, mounted movement, slow reduction, absorption, life stealing, reactive or area damage, mana restoration and extra attacks. |

**R6. Show what remains.** A full match satisfies every selected minimum with verified values in the stated context. A partial match shows the remaining shortfall for each missed target. If a required value cannot be established, mark it unknown and withhold a full-match claim. With no minimum, show gains. If filters or the limited combination search yield no full match, explain what was checked. Never claim a target is impossible based on that search alone.

**R7. Recompute the affected set.** Remove displaced effects, apply the proposed changes together, then recalculate each selected target and show the other meaningful losses. Apply verified stacking restrictions, activation requirements and thresholds once. A listed +4 can yield zero extra speed. Show why. A newly equipped helmet can change the useful ring without changing the player's goal.

**R8. Match the wording to the evidence.** “Contains hit” needs a verified property. “Adds 1 point of hit” also needs a known replacement and units. “Meets your targets” requires all selected constraints to be satisfied. None of these claims establishes damage output, encounter readiness or the best possible build. Leave those judgments to the player.

## 6. Items and combinations

**I1. Make every match reachable.** Search by property, effect or equipment slot. Include usable armor, accessories, both ring and trinket positions, weapons, off-hands, shields, ranged and class-specific gear, applicable enchants and set bonuses. With several goals, show contributors to any active goal in the item list and identify which they help. Allow narrowing to one. Keep every eligible result under the selected filters reachable by browsing or paging, including low-level pieces, zero net gains and items outside suggested combinations.

**I2. Order results without hiding options.** Order comparable items by confirmed ownership, contribution to several chosen goals, useful net gain toward the primary interest, preservation of other minimums and fewer required changes. A partial result never outranks a full match in the combination view. Use stable ties. Let the player sort by the selected stat amount, slot, source or quality. Show the difference between a stat printed on the item and a gain after replacing a specific piece. A row needs a native icon and name, slot, useful change or effect, principal downside when known, ownership and one source line.

**I3. Track real copies.** Distinguish equipped, in bags, accessible bank, last seen in bank and unknown. Read only requested, accessible inventory. Count physical copies once. Show the age of retained bank information and allow clearing it. An inaccessible bank cannot establish present ownership or absence. Treat two variants or enchants on the same base item as distinct when comparing.

**I4. Show where to get it.** Default to all supported sources. Offer simple toggles for dungeons, raids, quests, crafting, vendors, reputation, PvP, world drops and tradeable items. Owned only uses actual confirmed possessions regardless of original source. Keep the acquisition filter settings for when Owned only is turned off. One permitted route is enough to keep an item visible. Show a matching route first. Keep other permitted routes and prerequisites in details. Reset filters easily.

| Source | One-line pattern |
| --- | --- |
| Drop | Stratholme → Maleki the Pallid |
| Quest | Quest reward → Quest name |
| Craft or enchant | Profession → Recipe or enchant |
| Vendor or reputation | Location → Vendor · Required standing |
| PvP or token | Reward vendor → Rank or currency |
| World drop or trade | World drop · Tradeable when unbound |
| Owned | In your bags |
| Unresolved | Source unknown |

A short clue is sufficient. Avoid walkthroughs, fabricated prices, guaranteed drops and assumed Auction House listings. If the source is unknown, preserve a verified item in an unrestricted search. A positive source filter requires evidence of a matching route.

**I5. Separate usability from acquisition.** Apply level, class restriction, race, faction, armor and learned weapon proficiencies, profession-to-equip, unique limits, binding, slot compatibility and release availability. Check quest and reputation access where relevant. Distinguish “can equip now”, “requires a prerequisite” and “already owned”. Keep obtainable prerequisites visible separately from currently usable choices. A crafter's profession need not be the wearer's. Exclude confirmed impossible choices. Uncertain eligibility cannot qualify as a confirmed match.

**I6. Preview safely.** Choose the exact replacement slot. Toggle pieces on or off, lock a slot, undo the last change or clear the whole preview. A lock protects its chosen piece from automatic replacement, including changes in linked slots. It does not erase the slot's items from Discover. Show why a two-hander would displace a shield. Never duplicate a unique item or assign one physical copy twice.

**I7. Suggest a few understandable combinations.** Start with the equipped set plus the player's explicit preview choices. Show straightforward single swaps and useful pairs. Include a complementary piece that has none of the primary stat when it restores another chosen minimum. Keep a selected helmet in place while looking for its partner. Prefer a qualifying single swap to an equivalent pair. Show what each piece contributes and the resulting totals. Allow longer manual previews. Do not silently relax targets, change locks, broaden filters or present the shortlist as exhaustive.

**I8. Preserve item interactions.** Name gained and lost set bonuses separately from base stats. Account for changed enchants and weapon setups. A new item does not inherit its predecessor's enchant. Show known use requirements, restrictions, triggers and cooldowns. An unknown activation rate stays unknown. Skip speculative damage or uptime estimates.

**I9. Revalidate the preview.** On real equipment, talent, role, ownership or filter changes, keep the goals and recheck affected results. Show when a preview piece falls outside a filter. Flag or clear invalid choices with a reason. Never substitute a different piece silently or treat a saved plan as equipped.

**I10. Keep tooltips quiet.** Use native item comparisons in the planner. If enabled, a fresh, unambiguous comparison may add one brief note to a supported bag, loot, reward, merchant or Auction House tooltip while the panel is active. For example, “Costs your four-piece bonus.” Preserve other addons' lines. Suppress hints for stale or ambiguous data, while closed, restricted or in combat. Never initiate a scan on hover.

## 7. Client behavior and API requirements

**A1. Verify the actual client.** Support WoW Forever using Lua 5.1-compatible source and native client facilities. The [1.60.1 build 71427 UI export](https://github.com/Gethe/wow-ui-source/commit/28a0b3411eda620d36866662e04400b8d27cdd2f) is the pinned reference below. [Live compatibility notes](https://github.com/daniam-dev/wow-forever-addons/blob/main/docs/compatibility.md) report interface 16001 and Lua 5.1 on an earlier 1.60.1 build. Confirm the installed build with `GetBuildInfo()`, the [project identity](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_ProjectConstants/Camelot/ProjectConstants.lua#L1-L2), the interface number, exported API and current restrictions. The prototype’s TOC is a starting point. Neither Classic Era nor current Retail is a safe substitute for Forever.

**A2. Respect the boundary between UI display and readable data.** Before collecting stats or items, check combat and applicable restrictions, including [`C_Secrets.ShouldUnitStatsBeSecret()`](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/SecretPredicateAPIDocumentation.lua#L388-L395) when supported. Check individual returns for secret values before attempting a comparison, conditional, arithmetic, conversion, serialization or logging. If the client cannot provide a safe answer, pause that operation. Do not scrape protected frames, work around restrictions or treat a successful protected call as permission to use its result.

**A3. Capabilities the release must prove.** These references identify client behavior to inspect. They do not mandate a particular implementation. Operate on the player’s own active state only.

| Capability | Client evidence and required outcome |
| --- | --- |
| Identity and actual talents | Use stable class, race, faction and level identifiers. Inspect the [active talent group](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_PlayerSpells/Camelot/ClassTalents/Blizzard_ClassTalentsFrame.lua#L111-L124), [active configuration](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ClassTalentsDocumentation.lua#L73-L85) and [trait tree data](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/SharedTraitsDocumentation.lua). A group number is a loadout index. It cannot identify the role by itself. If the configuration is missing, allow manual role correction and safe browsing. |
| Stats and units | Follow the character sheet’s [defense calculation](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua#L749-L765), [hit calculations](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua#L521-L527) and [expertise display](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrameStats.lua#L626-L632). Verify health, armor, stamina, dodge, block, parry, healing, mana, spell school, crit, attack power and other class-specific inputs against the live sheet. |
| Movement and resistances | Check the target build’s [unit API definitions](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/UnitDocumentation.lua) for `GetUnitSpeed` and `UnitResistance`. Verify the meaning and restrictions of each return. A stationary reading, mount or active sprint cannot establish permanent on-foot speed. Separate base and effective resistance by school. |
| Equipped variants | Inspect the [equipped item link for the exact slot](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua#L2170-L2175). Keep enough identity to distinguish variants and enchants. [`C_Item.GetItemStats` and `GetItemStatDelta`](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L987-L1018) may return nothing. A stat table cannot establish every unique effect, use condition, set interaction or enchant. |
| Bags and bank | Use permitted [`C_Container` slot information](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L192-L223) and the [bank visibility check](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/BankDocumentation.lua#L91-L105) with [bank events](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/BankDocumentation.lua#L392-L421). Respect accessible tabs and actual copies. Opening an owned-items view must not assume bank access. |
| Native presentation | Prefer [`C_Item` icons and item metadata](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L611-L645), real hyperlinks, the client’s item colors and `GameTooltip`. Check the supported [tooltip post-call mechanism](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_SharedXMLGame/Tooltip/TooltipDataHandler.lua#L199-L201) for optional hints. Preserve other addons’ tooltip content and avoid protected modifications. |
| Data arrival | Check [item cache readiness](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L1520-L1534) and use [targeted requests](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L1710-L1725) only for visible information when necessary. Match [`ITEM_DATA_LOAD_RESULT`](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ItemDocumentation.lua#L1857-L1867) to the requested item and still-active preview. Discard obsolete results. Handle failure without retries in a loop. |
| Changes and cancellation | Verify [equipment, rating and talent events](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_UIPanels_Game/Camelot/PaperDollFrame.lua#L325-L341), [trait updates](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/SharedTraitsDocumentation.lua#L870-L883), [delayed bag updates](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/ContainerDocumentation.lua#L674-L683), world entry and combat transitions (`PLAYER_REGEN_DISABLED` and `PLAYER_REGEN_ENABLED`) on the intended build. Observe only changes relevant to the open task. On show or resume, take a fresh snapshot when safe. |
| Settings and diagnostics | Use per-character SavedVariables for preferences and named plans with safe defaults and migration checks. Diagnostics must be opt-in, local, bounded and free of secret values and account identifiers. Use the [client profiler](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/AddOnProfilerDocumentation.lua) and [metric definitions](https://github.com/Gethe/wow-ui-source/blob/28a0b3411eda620d36866662e04400b8d27cdd2f/Interface/AddOns/Blizzard_APIDocumentationGenerated/AddOnProfilerConstantsDocumentation.lua) only where supported. |

**A4. Check the numbers against the player’s UI.** In the pinned export, defense uses base and a signed modifier from `UnitDefenseSkill`. Honor a negative modifier. The character sheet adds the matching combat-rating bonus and hit modifier for each attack type. The expertise display consumes separate percentage values. Confirm the result with a known item removed and restored. Do not add a talent again because it appears in the talent tree. Do not discard an unusual value solely because it falls below an assumed normal range.

Test supported speed stacking with a controlled baseline, each source alone and both together, holding form, mount, zone and other effects constant. If readings are restricted or results conflict, keep the individual effect descriptions and omit the unverified combined number.

**A5. Failure behavior.** Distinguish an empty slot, true zero, unreadable stat, uncached item, unknown source, unverified effect and restricted state. Keep independently verified search results available when safe. A missing optional provider must leave the core addon usable. After a patch, suppress affected claims until compatible rules and data are available. Show one clear, actionable message and avoid repeated errors.

## 8. Performance and repository rules

**P1. The game takes priority.** The addon may do work when the player uses it and when a relevant input changes during that use. It must not compete with combat or keep background work running simply because it is installed.

| State | Required behavior |
| --- | --- |
| Login and reload | Initialize only the essentials. No bag, bank or catalog traversal, mass item-cache requests or automatic panel opening. |
| Closed | No recurring work, planner subscriptions to gameplay events, queued refreshes, stat reads, item scans or planning calculations. Ignore late callbacks. |
| Open and unchanged | No polling. Reuse the visible information until a relevant input changes or the player requests refresh. |
| Several changes together | Coalesce the burst into one refresh of the final valid state. Keep at most one pending cancelable one-shot refresh. A deliberate refresh supersedes queued work. |
| Slider drag | Update the local value immediately. Coalesce expensive work. A newer target supersedes older results, including late item data. Release or a short pause resolves the latest value without a second identical refresh. |
| Gear browsing | Query only relevant, pre-indexed candidates. Bound the work per visible result page and number of affected slots. Inventory reads are limited to requested, accessible containers. Reuse rows and frames. |
| Tooltip | Adopt the strict closed-window rule. While the planner is active and hints are enabled, allow a bounded lookup of fresh information. No scans, character re-evaluation or cache fetches on hover. Suppress hints while closed, stale, restricted or in combat. |
| Combat or unavailable protected data | Cancel pending evaluation. No stat or item collection, recommendation work, preview work or tooltip hints. Display a quiet paused state if visible. Resume once only if still visible and safe. |
| Close during pending work | Stop subscriptions and scheduled work. Ignore delayed results for the old session. Reopening must see the actual equipment. |

**P2. Hard limits on the implementation.** No per-frame `OnUpdate` work, repeating timers, combat-log processing, aura polling, broad high-frequency subscriptions, background scans, forced cache warming, exhaustive gear permutations or full-catalog sorts during play. No network calls or required remote services. Prepare normalized, indexed catalog data outside the game. Include indirect contributors to secondary goals. A limit on combination work must never truncate the browsable results. Bound cache growth, outstanding requests and retained inventory history. Prevent stale callbacks from starting new work after cancellation. Do not hide recurring work inside a dependency.

**P3. Proposed acceptance budgets.** These are engineering targets to test, never claimed results. The existing prototype proposes a 150 ms coalescing window, **under 2 ms median and under 5 ms at the 95th percentile** for snapshot plus a normal visible refresh, and **under 1 MiB** initial core memory excluding the catalog. Measure the delay separately from calculation time. An explicit click should respond promptly. The delay must not multiply with each event. Measure slider feedback, time to settled results and combination search separately. The refresh figures make no claim about full search cost.

**P4. Measure the cost that players actually experience.** Record the client build, CPU, display settings, other addons, dataset size and scenario. Compare identical runs with Gearbrew disabled and enabled. Report first open, repeat open, refresh, filtered search, paging, rapid slider movement, changing gear, multi-item previews, tooltip activity, idle and combat separately. Include catalog memory, total live memory and peak allocations. The 1 MiB core target cannot excuse an oversized catalog. Flag visible hitches, recurring idle work and unexplained growth even when averages look good.

For reproducible evidence, collect at least 100 warm refresh observations per reference workload for median and p95, plus separate cold runs. Test rapid changes, repeated open/close cycles and representative full bags. Compare a small and a full catalog with the same visible options to detect work that scales with the whole database. Report session peaks and frame spikes separately from per-action timings. Mocks can establish scheduling behavior. In-game measurements establish actual cost. The sample count is a proposed test convention.

**P5. Keep the repository small and understandable.** Favor the simplest readable implementation that meets the observable requirements. Prefer native facilities and zero mandatory third-party runtime dependencies. Keep WoW access separate from rule evaluation so mechanics can be tested outside the client. Avoid duplicate logic, speculative frameworks, global namespace pollution and per-item frame creation. Any added dependency needs a purpose, version, license, measured cost, absence behavior and compatibility check.

**P6. Keep changes accountable.** Every behavior change needs a regression case. Run Lua 5.1 syntax checks, rule tests, mocked client tests, manifest and runtime checks before committing. Verify the packaged addon matches the tested source. Keep credentials, character exports, local caches, personal information, generated logs and unrelated dependencies out of Git. Do not publish externally without an authorized destination. Preserve source and attribution records for generated data.

**P7. Respect the game and the player.** Follow the [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534) and applicable terms. Distribution must be free, code readable and unobfuscated, with no in-game advertising, donation requests, offensive content or harmful impact on play, other users or services. Respect disabled functionality. Keep personal data on the client. Never automate gameplay, loot rolls, purchases, trades or equipment changes.

## 9. Data sources and reuse

**D1. What the catalog must know.** Aim to cover all obtainable level-60 equipment options for the supported Forever content, including lower-required-level items that remain useful. Include eligible uncommon gear, crafted pieces, quest rewards, PvP gear and enchants alongside well-known raid items. Preserve identity and variant, usable slot, relevant stats and units, quality, requirements, binding, effects, set and thresholds, availability, source route, provenance and build. Track a property back to the item, enchant or set that grants it. Index triggers and conditions explicitly. A field named `speed` in the Knowledge Base describes weapon swing speed. It cannot identify movement bonuses.

**D2. How to judge evidence.** Start with the target client, its exported UI and [Blizzard’s Forever hotfix notes](https://worldofwarcraft.blizzard.com/en-us/news/24315281/wow-forever-hotfixes-november-17-2026). Use current, attributable Forever observations for available sources and corroborate disputed rules with independent references and in-game evidence. Guide preferences are not mechanical limits. Keep unverified Classic values out of definitive Forever comparisons. Preserve real unknowns and record conflicts by field.

**D3. Where reuse can save work.** These are research leads for the December 2026 brief. Recheck the actual versions before use. No third-party component or bulk import is preapproved. A code license does not necessarily cover its data, artwork, dependencies or upstream sources.

| Candidate | What to evaluate | Limitation or condition |
| --- | --- | --- |
| [LibItemDB](https://www.curseforge.com/wow/addons/libitemdb) | Inspect `LibItemDB-1.0`, readiness, `GetStats`, `GetSources`, `CanUse`, `GetSetBonusStats` and `HasUnscoredProc`. A candidate for item facts, set metadata and effect flags. | Listed as MIT. Its description says Forever scoring uses Classic weights and some sources use Classic fallbacks. Do not import rankings. Check actual release data and [required dependencies](https://www.curseforge.com/wow/addons/libitemdb/relations/dependencies) including Ace3, LibAceGUIWidgets and LibVersionCheck before considering runtime use. |
| [EG Link Forever data](https://github.com/JIVESCORP/eg-link-output-wowf) | Evaluate build-specific records for loot, vendors, quests and observed character/stat conversions. A useful first candidate for acquisition data. | Contributor data is presented under CC BY 4.0. Preserve credit and identify changes. Check the scope of Blizzard-owned content separately. A stat sample is not a full item database. |
| [Forever DB API](https://github.com/foreverfraddons/forever-db/blob/main/API.md) | `ForeverDBAPI.GetSources` and `GetDrops` can connect drops, recipes, quest rewards and vendors. Inspect source type and sample size. | The [data notice](https://github.com/foreverfraddons/forever-db/blob/main/LICENSE-DATA.txt) describes a GPLv3 merged dataset and multiple upstream terms. Check the exact subset, origin and age. Rates are fractions from 0 to 1. Missing rates are unknown. |
| [Everloot](https://github.com/Everloot/everloot) | Compare verified community acquisition evidence and sample coverage. Use eligible published data only. | AGPL code and CC BY-SA community data are distinct. The [third-party inventory](https://github.com/Everloot/everloot/blob/main/THIRD_PARTY.md) excludes client-extracted item facts from that CC license and identifies a non-redistributable Battle.net cache. |
| [WoW Forever Knowledge Base](https://github.com/gBlaku/wow-forever-kb) | Check structured records, effects, [proficiency tables](https://gblaku.github.io/wow-forever-kb/api/proficiency.json) and [coverage metadata](https://gblaku.github.io/wow-forever-kb/api/meta.json). | Mixed upstream data. The `estimated` flag identifies Classic fallback values. Verify class rules and missing variants separately. Verify rights and live values before inclusion. |
| [Forever Drop Tables](https://github.com/valcheffnet/DropTables) | The optional `DropTablesData.GetChance` interface returns a percentage and a sample count. Consider it only where those observations clarify a source. | Code is all rights reserved. Published shared data is labeled CC BY-SA 4.0. It aggregates other providers including EG Link and Everloot. Overlapping observations cannot count as independent confirmation. |

**D4. Related addons and tools.** Study their public behavior and test cases. Reuse implementation material only after checking the exact version and rights.

- [GearQuest Forever](https://www.curseforge.com/wow/addons/gearquest-forever) is a reference for finding a source and filtering by acquisition route. Use the idea of a short source clue. Verify terms and upstream ownership before adapting code or data. Its rankings do not determine our results.
- [GearSetImprover Forever](https://www.curseforge.com/wow/addons/gearsetimprover) lists MIT and demonstrates bag comparisons, locks, procs and set thresholds. Study edge cases and avoid importing its score or equip behavior.
- [Forever Gear Database](https://www.curseforge.com/wow/addons/forever-gear-database) demonstrates planned sets, caps, sources and filters. Its listing reserves all rights. [MaxDPS Upgrades](https://maxdps.com/forever/upgrades-addon) illustrates activity-aware comparisons. Treat both as behavioral references.
- [RatingBuster](https://github.com/raethkcj/RatingBuster) is a GPL-2.0 comparison reference for rating conversions and item tooltips. Check the Forever branch or release and each relevant rule before relying on it.
- [WoWSims Forever](https://github.com/wowsims/forever) lists MIT and requests visible credit if reused. Compare individual supported mechanics offline. Its [proc research](https://github.com/wowsims/forever/issues/964) illustrates why a known trigger can still have an uncertain rate. The addon needs no simulator.
- [Forever Addon Kit](https://github.com/Thunderz96/forever-addon-kit) records early API findings. Its beta notes can suggest compatibility tests. Resolve conflicts in favor of the actual supported client build.

Blizzard’s class discussions provide context for [Hunter and Druid](https://worldofwarcraft.blizzard.com/en-gb/news/24301515/world-of-warcraft-forever-class-deep-dives-hunter-and-druid), [Mage and Shaman](https://worldofwarcraft.blizzard.com/en-us/news/24302097), [Priest and Warrior](https://worldofwarcraft.blizzard.com/en-us/news/24301514/), [Paladin](https://worldofwarcraft.blizzard.com/en-us/news/24302099/world-of-warcraft-forever-class-deep-dives-paladin) and [Rogue and Warlock](https://worldofwarcraft.blizzard.com/en-us/news/24310968). Recheck talent behavior after hotfixes.

**D5. Evidence required for imports.** Record owner, exact version or commit, build, date, source URL, fields used, units, restrictions, attribution, transformations and redistribution basis. Keep a reproducible import and coverage report. Reject duplicate identities, impossible stats, broken references and unreleased content. Detect changed or removed facts between snapshots. Do not scrape or ship proprietary lists. A source that cannot be redistributed may inform research only to the extent permitted.

**D6. Avoid false precision.** A provider’s 0.05 fraction and another provider’s 5 percent may mean the same thing. Normalize those units once. Keep sample count, time period and observed versus estimated status when showing rates. Suppress biased or weak percentages when a source name is more reliable. A missing rate is never 0%. Use a dated, compatible local snapshot so the player can search without a separate network connection.

**D7. Account for missing records.** For each catalog release, report the client build, sources, counts of verified and estimated records, missing acquisition routes, unsupported properties and unresolved conflicts. Compare every page of representative searches to an independently enumerated fixture. Check both recall and erroneous inclusions. A complete result means every qualifying match in the stated catalog and filters. Never imply that unpublished or undiscovered items are covered.

**D8. Keep interpretation reviewable.** Development tools may help classify otherwise unstructured descriptions. Prefer direct fields for numbers. Preserve the exact origin of each claim, including whether it came from a tooltip, game data, guide or observation. Review new interactions, test changed effects and quarantine conflicts. A comment, Classic estimate or AI interpretation alone cannot certify a Forever mechanic. No AI workflow is required to run or maintain the addon.

## 10. Acceptance scenarios

These are release checks. Use synthetic values for arithmetic and verified Forever examples for live mechanics. All targets below are player choices.

### Player decisions

| ID | Situation | Pass condition |
| --- | --- | --- |
| V01 | A new level-60 player wants crit. | Within 30 seconds they can find an eligible item in Discover, identify a source and preview the tradeoff without a guide. |
| V02 | Two tanks choose at least 440 defense. | At 428 the gap is 12. At 442 the target is met. The same helmet shows the relevant net change for each. |
| V03 | A tank starts at 428 defense, 8% hit and 245 Holy spell damage. | For minimums of 440 defense and 8% melee hit, the helmet gives 440 / 7% / 230. Adding the ring gives 440 / 8% / 230. Show the remaining loss of 15. Clear restores the baseline. |
| V04 | At 8% hit and 200 strength, two swaps change hit by +2 and −2 percentage points and strength by −5 and +30. | Plan shows 8% hit and 225 strength together. |
| V05 | A tank switches between two experimental presets. | Display the changed targets and filters. Both remain editable. Equipped gear stays unchanged. |
| V06 | A player switches from raids to solo farming to battlegrounds. | Recheck conditional effects. Preserve explicit targets and source choices. No activity imposes a stat minimum. |
| V07 | A Retribution player reaches a personal 20% crit target. | Further crit items remain browsable. No universal cap warning appears. |
| V08 | A swap completes one set bonus and breaks another. | Show both changes. Flag unresolved effects separately from known totals. |
| V09 | A talent, racial, buff and proc contribute to a stat. | Count each contribution once. Temporary benefits cannot satisfy permanent targets. |
| V10 | Compare values just below, at and above a minimum. | Evaluate before rounding. Preserve a valid zero. |
| V11 | A healer adds a mana regeneration minimum to a healing goal. | Show the effect on both stats without predicting healing output. |
| V12 | A Druid selects Cat instead of Bear. A Paladin switches to healing. | Refresh relevant choices. Temporary forms and inactive talent edits leave the chosen role intact. |

### Items and previews

| ID | Situation | Pass condition |
| --- | --- | --- |
| V13 | A bag item, enchant and raid drop offer equal gains. | The owned option is easy to spot. All permitted alternatives remain accessible. |
| V14 | A bank item was seen yesterday. | Show its age or mark ownership unknown. Recheck when accessible. |
| V15 | Only dungeon and quest sources are enabled. All matching slots are locked. | Respect filters, explain locks, retain the gap and allow manual unlocking. |
| V16 | One unique ring fits either finger. Repeat for trinkets. | Compare legal slots, identify the displaced item and prevent duplicate use. |
| V17 | A two-hander displaces an enchanted weapon and shield. | Include both losses. Either lock blocks the swap. |
| V18 | Two copies differ by enchant or variant. | Compare each copy separately. Never transfer an enchant implicitly. |
| V19 | Candidates include unreleased gear, forbidden classes or factions and reputation rewards. | Exclude impossible options. Label attainable prerequisites and distinguish crafting from wearing requirements. |
| V20 | Hover with another tooltip addon active. | Preserve existing content. Add one enabled hint only for a fresh, safe, unambiguous comparison while open. |
| V21 | An item’s source is unknown. | Keep the eligible item visible in unfiltered results and identify the missing source. |
| V22 | Real equipment or talents change during a preview. | Revalidate affected choices and explain invalidations. After reload distinguish planned from equipped gear. |

### Client safety and load

| ID | Situation | Pass condition |
| --- | --- | --- |
| V23 | A stat becomes restricted or secret. | Pause affected work. No unsafe access, arithmetic, persistence or logging. |
| V24 | Uncached data arrives after a slot change, close or combat entry. | Ignore obsolete results. Never restart canceled work or loop on failure. |
| V25 | A burst produces 1,000 equipment notifications within one refresh window. | Queue at most one refresh and evaluate the final state once. Reuse frames. |
| V26 | Combat interrupts queued work. The window closes. | Cancel reads, previews and hints. Stay idle after combat. A window left open resumes once safe. |
| V27 | Repeatedly open, browse, hover and close with full bags and catalog. | Measure stable memory, bounded page work and idle behavior. Check for stalls and full scans. |
| V28 | Test malformed settings, unsupported levels, absent optional dependencies, changed APIs and long localized names. | Recover safely without errors, clipping or misleading values. |
| V29 | Providers disagree or share observations. | Normalize units, check origin, isolate conflicts and avoid counting evidence twice. |
| V30 | Repeat identical queries. | Ordering, totals and explanations are stable, including ties. |

### Discover, Plan and Builds

| ID | Situation | Pass condition |
| --- | --- | --- |
| V31 | Browse speed items across several pages as a Paladin and a Mage. | Compare the complete filtered ID list against a known catalog. Include eligible cloth for both and eligible plate only for the Paladin. Include matches beyond suggested combinations. |
| V32 | A replacement grants the same speed bonus as the equipped item. | Discover lists its property. Plan shows zero net gain. |
| V33 | At 100% run speed request +10 percentage points. Preview 104%. | The target stays 110%. The remaining gap is six points. Undo restores the ten-point gap. |
| V34 | Two verified non-stacking effects compete alongside a sprint, mount bonus and zone bonus. | Use the verified interaction. Distinguish temporary, mounted and conditional effects from permanent running speed. |
| V35 | Speed boots cost hit. A ring without speed restores it. | Offer the pair for the chosen speed and hit targets. Locking the ring removes that solution. |
| V36 | Maximize speed with hit set to At least and crit set to Ignore. | Preserve the hit minimum in full matches. A crit loss stays visible without disqualifying a match. |
| V37 | Edit a preset, save a named build and reopen after changing gear. | Keep the original preset intact. Restore saved choices and recalculate against actual equipment. |
| V38 | Drag a slider rapidly while older results are pending. | Update the displayed value immediately. Coalesce expensive work. Only the latest selection can update settled results. |
| V39 | Compare a known shortfall, missing interaction data and a limited search with no full match. | Show the gap, uncertainty or search limitation separately. Never infer impossibility from a limited search. |
| V40 | Browse a quest reward, dungeon drop and crafted item. | Each row gives one short acquisition clue such as “Quest reward → Quest name”. Details stay optional. |

## 11. Release deliverables and quality

A successful release lets a casual player find equipment, understand a tradeoff and try a personal build across the confirmed roster. The following deliverables belong to the same v1.

| Deliverable | Evidence |
| --- | --- |
| **L1. Installable addon** | A clean versioned archive with correct folder and TOC. Test install, update, reload, reset and removal on the supported Forever build. |
| **L2. Player experience** | Discover works without targets. Plan responds to sliders, effect filters, locks and previews. Builds saves and restores editable choices. Sources, ownership and native tooltips remain available throughout. |
| **L3. Class coverage** | Document the class, tree and role checks in section 3, applicable restrictions, supported properties, units and evidence for each special case. |
| **L4. Catalog and attribution** | Reproducible, versioned data with credits, permitted uses, patch coverage and known gaps. Show that changing the size of the suggestion list never changes catalog coverage. |
| **L5. Quality evidence** | Rule, search, preview, persistence, UI, API failure, performance and package checks. Separate automated outcomes from measured in-game results. |
| **L6. Guidance** | Short installation and usage notes, example searches, reset and uninstall instructions, known limitations, privacy, changelog, issue reporting and a maintainer guide to data updates. |

**Q1. Check the whole roster.** For each tree and distinct role test empty or incomplete slots, mixed gear and a near-target case. Exercise an eligible unconventional choice, an unusable piece, a relevant stat or effect, a lost benefit and a saved plan. Cover both factions and all four activities. Document the class-specific cases that apply. Shared behavior can use shared tests.

**Q2. Check usability.** Give unfamiliar players a stat to find, a slot to keep and a source to exclude. Observe whether they find the acquisition clue, distinguish printed from net gains, recognize a partial match, undo a preview and reopen a custom build. Test long names, different UI scales, color-independent feedback, and coexistence with common tooltip and bag addons.

**Q3. State the limits of testing.** Label each result as automated, mocked, observed in the supported client or unverified. Record the version and inputs. Treat inaccessible matches, incorrect unit conversion, lost personal builds, hidden constraints, combat work and misleading results as release defects. A successful Paladin test alone cannot establish roster coverage.

## 12. Decisions and prototype evidence

**Settled direction.** Gearbrew is the product name. The player's judgment determines what makes an experiment worthwhile. A browse-only user and a player making a detailed build are equally important. Preserve lightweight operation, the full level-60 roster and native WoW presentation. A prompt that still asks for automatic weakness detection, compulsory viability rules, a fixed number of priorities or best-in-slot verdicts describes the earlier concept.

**Working decisions.** Use English working copy with localized game names where available. First open goes to Discover. Saved target totals stay fixed until the player changes them. Treat maximum limits, build-string sharing and long acquisition guides as outside the required scope. Preset names, target examples, timing budgets and usability goals are proposals to test. No particular dependency, provider or data license is selected.

**Historical prototype.** The following paths refer to the early `0.1.0-dev` prototype. The public addon is self-contained.

| Evidence | What to carry forward or check |
| --- | --- |
| `AGENTS.md`, `README.md`, `docs/` | Retain the engineering and safety rules. Flag product wording about a Protection-only start, automatic priorities or specialization-based exclusion for reconciliation before implementing the new behavior. |
| `Gearbrew/Core/Character.lua`, `Gearbrew/Core/Advisor.lua`, `Gearbrew/Profiles/ProtectionPaladin.lua` | The prototype has selected character reads, manual tank confirmation and a few advisory rules. Verify reusable reads and conversions. Its priorities cannot define v1 goals. |
| `Gearbrew/UI/Window.lua`, `Gearbrew/Core/Controller.lua`, `Gearbrew/Gearbrew.lua` | Check saved preferences, UI reuse, event coalescing and combat pause. The old panel demonstrates neither the new workflow nor measured performance. |
| `Gearbrew/Data/Catalog.lua` | Empty in the reference snapshot. Equipment discovery, source coverage and combined previews remain to be demonstrated. |
| `tests/`, `tools/check_runtime.py`, `.github/workflows/check.yml` | Retain relevant checks. Add coverage for the player decisions in section 10 before claiming support. |

**For later documents.** Cite the relevant IDs from this revision. Distinguish a settled choice, an example, a proposed test and a verified fact. Record gaps between a checkout and this brief. If a game mechanic changes, update its evidence and preserve the underlying player task.
