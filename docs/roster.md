# Role checks for Gearbrew 1.14.1

**S1–S3, C1–C5, R1–R5, I1–I5, L3, Q1.** These are starting searches. Every role also has melee crit, run speed and hit shortcuts, with duplicates removed. Choose **Role** to change the shortcut list or return to **Automatic**. A tied or unavailable tree can be corrected manually. Switching a temporary form should leave the selected role intact.

The [outfit guide](presets.md) covers both equipment presets for each role. The common rules in [the adapter](client.md) and [the evaluator](runtime.md) apply to the whole roster. Each class can use lower armor categories up to the listed limit. A class label, race, actual training, hand requirements, unique limit or profession restriction can narrow the usable choices. The profession used to make a piece alone has no such effect. Known training gaps and uncertain requirements are listed with reasons. Source restrictions apply per route. An inaccessible vendor cannot rule out an owned piece.

| Class and armor limit | Tree or role | Shortcuts | Special case to inspect |
| --- | --- | --- | --- |
| Druid · leather | Balance | Spell damage, spell hit | General damage and school-specific bonuses |
| Druid | Feral Cat | Attack power, melee crit | A form-dependent gain needs an applicable interpretation |
| Druid | Feral Bear | Armor, dodge | Check mitigation values separately from Cat, including agility changes |
| Druid | Restoration | Healing, mana per five seconds | Separate spell power, healing alone and regeneration |
| Hunter · mail | Beast Mastery | Ranged power, ranged crit | Pet effect on item 19992 applies to Revive Pet |
| Hunter | Marksmanship | Ranged hit, ranged crit | Check learned ranged weapon type and ranged modifiers |
| Hunter | Survival | Stamina, ranged crit | Compare melee and ranged values separately |
| Mage · cloth | Arcane | Intellect, mana | Mana enchant amount remains unknown |
| Mage | Fire | Fire damage, spell damage | Compare Fire-only and general contributions |
| Mage | Frost | Frost damage, spell crit | Inspect temporary crit triggers without adding passive points |
| Paladin · plate | Holy | Healing, mana per five seconds | Check heal-only versus general spell power |
| Paladin | Protection | Defense, block chance | A two-handed weapon can displace an enchanted shield |
| Paladin | Retribution | Run speed, melee hit | Try Windrunner, add a hit minimum and inspect both fingers |
| Priest · cloth | Discipline | Intellect, mana | Inspect conditional absorption |
| Priest | Holy | Healing, mana | Preserve a chosen mana minimum |
| Priest | Shadow | Shadow damage, spell hit | Compare Shadow-only and general bonuses |
| Rogue · leather | Assassination | Melee crit, melee hit | Poison effects are triggers |
| Rogue | Combat | Melee hit, attack power | Try the same one-handed weapon in each legal hand |
| Rogue | Subtlety | Run speed, agility | Lock a weapon and check the movement alternatives |
| Shaman · mail | Elemental | Spell crit, Nature damage | Keep school modifiers separate |
| Shaman | Enhancement | Melee hit, attack power | Check weapon training, shields and off-hand permission |
| Shaman | Restoration | Healing, mana per five seconds | Compare spell power and mana recovery |
| Warlock · cloth | Affliction | Shadow damage, spell hit | Separate periodic effects from direct stats |
| Warlock | Demonology | Stamina, intellect | Robe 14153 restores pet health |
| Warlock | Destruction | Fire damage, spell crit | Inspect school coverage and conditional crit |
| Warrior · plate | Arms | Strength, melee crit | Compare two-handed choices and displaced effects |
| Warrior | Fury | Attack power, melee hit | Compare either hand without duplicating a physical copy |
| Warrior | Protection | Block value, block chance | The absolute shield value and chance are distinct |

Health, mana, powers, attributes, armor, resistances, block value and defense skill are points. Health and mana regeneration use five-second intervals. Energy regeneration uses one second. Raw ratings have their own controls. Hit, crit, haste, expertise, avoidance and speed use percentages with changes in percentage points. Slider endpoints in `Core.lua` are starting ranges. Precise entry supports larger values. Use one tenth of a point for percentage sliders and whole steps for other stats.

The [shared cases](acceptance.md) use simulated players and the release catalog. The character sheet anchors contributions from racials, talents and active effects. The evaluator can represent known conditional rules. This snapshot does not certify individual racial or talent coefficients, form multipliers, conversions from attributes to derived stats, or every proc. Uncertain derived values stay unknown. No test here establishes live class mechanics. For client checks use actual eligible race and faction combinations, move an item by hand and compare the affected sheet fields before and after.
