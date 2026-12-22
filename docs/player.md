# Using Gearbrew

## Install or update

In the CurseForge app, select your Forever installation and the **Release** channel for Gearbrew. For a manual install, exit the game. Extract the [GitHub ZIP](https://github.com/quareth/gearbrew/archive/refs/heads/main.zip) and open `gearbrew-main`, or extract the packaged `Gearbrew-1.14.2.zip`. Copy only `Gearbrew` and `Gearbrew_Catalog` into the Forever installation's `Interface/AddOns` directory. Check that each folder directly contains its matching `.toc` file. Enable both addons on the character screen. For updates, replace the two addon folders together. Keep your per-character settings.

Gearbrew targets level 60 on WoW Forever 1.60.x. After a routine update, open **/gc** as usual. If WoW marks Gearbrew out of date, the character selection screen may offer **Load out of date AddOns**. This option affects other enabled addons too.

### After a patch

On builds other than 71427 and 71542, the footer shows which item data Gearbrew is using. The Equipped column uses your live stats. Gearbrew checks selected pieces against available client data. **~** marks estimated changes and **Estimated match** means the preview appears to meet your goals. Check items and conditional bonuses in the game before relying on them. New drops or changed sources may need a catalog update.

Your wishlist and builds stay on your character. If WoW changes the interface or restricts data, some features may still pause.

## Open Gearbrew

Look for a red flask inside a brass gear on the upper-left rim of your minimap. Left-click the flask to open or close Gearbrew. You can also type `/gearbrew` or `/gc`.

Drag the flask to move it around the rim. Hover to see the name and controls. Gearbrew remembers the position and visibility for this character.

Use **Discover → Options** or `/gc minimap` to hide or show the entire button. If it gets covered, `/gc minimap reset` restores the icon at the upper left.

## Try gear on your character

Open Gearbrew outside combat. **Equipment** opens with your character on the left, your stats and conditional bonuses in the center and the highlighted slot’s items on the right. You can try eligible items from the catalog without owning them, checking bags or setting a goal.

1. Click a slot such as **Hands**. Hover over a pair of gloves for its tooltip and source. Click to try it. Your real equipment stays on.
2. Try another pair on the same page or choose a second slot. **Equipped** stays at the live value. **Preview** and **+/−** show the total and net change for the whole outfit, including what you took off. Green means an increase, red a decrease. Percentage changes are in percentage points.
3. Click a stat or resistance to filter the list. Switch slots to keep looking for that stat in the same sort order. Click the highlighted stat again or choose **All stats** to clear it. Discover filters and goals stay separate.
4. Click **Save build** at the top, type a name and press Enter. You can keep trying pieces on the same page.
5. Choose **Restore Hands** to restore just those gloves. **Undo** steps back through previews and locks. **Reset gear** goes back to your current gear. With locks, **Reset unlocked** keeps the locked choices. Right-click a slot to manage its lock.

### Save and reopen an outfit

**Save build** keeps all 19 positions as you see them, including gear you kept, empty slots, shirt and tabard. You can even save your current equipment before trying anything. Gearbrew also keeps the role, activity, Discover filters, locks and any goals. The slot search and the displayed numbers stay out of the save.

Click **Builds** at the top. Your equipment and stats stay visible while the right column lists your saved outfits. The build you are editing appears first, followed by other builds for your role and the remaining roles on this character.

- **Load** by clicking a name. Search by build name or role. Each row shows the role and activity, so two roles can use the same name. The chosen outfit is compared with your current character. **Undo** brings your previous setup back. Right-click a changed locked slot to review it.
- **Rename or delete** by right-clicking a saved build. You can manage another role's build without loading it. Deleting a save leaves your preview on the sheet.
- **Update** by loading a build, editing gear and choosing **Save build**. Keep the name and confirm **Replace** or enter a new name to save a copy.
- **Start blank** returns to equipped gear and clears the plan's targets, locks and filters. **Sheet role** and **Activity** apply to the current plan. Your actual talents stay unchanged.
- Choose **Items**, **Equipment** or **Builds** again to return to the slot list. You can also click any equipment slot directly.

Builds from before 1.7.0 apply their chosen swaps to your current gear. Load and save again to include the rest of the sheet.

### Search and sort equipment

**Looking for caster gear?** Click **Spell damage**, **Spell crit**, **Spell hit** or **Healing** on **Overview** for any role. Choose **Overview → Spell** for damage by school, spell haste, spell penetration and mana per 5 seconds. You can also search the stat picker for `spell power`, `spell dmg` or `mp5`.

**To narrow the armor type**, choose **Armor → Cloth**, **Leather**, **Mail** or **Plate**. Try **Head → Cloth** with **Spell damage**, then switch to **Hands**. Both filters stay active. The armor choice applies to head, shoulders, chest, wrists, hands, waist, legs and feet. It pauses for other slots, including rings and cloaks. Click the selected type and choose **All armor types** to clear it.

In **Discover**, leave **All slots** selected and choose **Armor** to browse every eligible piece of that type. Combine this with **Find more stats**, a name or a source. Your class and training still apply. Equipment and Discover keep separate filters.

**Unsure which slot to choose?** Open **Discover** and type a few words from the English name in the top left. On a character that can wear leather, try `eye rend` or `12587`. The row shows the slot and source. **Clear filters, keep search** removes other restrictions if the list is empty. A missed name can also offer a shorter search. For example, try `deathbone` to find Deathbone Chestplate on a Paladin.

You can turn pages using the mouse wheel or **Previous** and **Next**. A greyed-out **Undo** means you have no earlier changes in this session. **Start blank**, applying a search idea and trying a preset can each be undone. Undoing a creature preset also restores the previous slot and stat view.

Choose a slot and type into **Search by name or ID**. Try `eye rend`, `Rend` or `12587` in **Head**. Fragments can be in any order. Press Enter to apply immediately. Press Escape or click **×** to clear the search. Changing slots clears the name or ID search and keeps your stat filter. English terms work even before the client loads an item's name. Localized searches also match names available from WoW's cache. The displayed names and icons come from WoW.

The menu next to search shows the current order.

- **Item level** puts higher-level gear first, with rarity breaking ties. A level 58 character can wear Eye of Rend, which has item level 63. The `~` on a raid level flags a reported adjustment that still needs checking.
- Clicking a stat on the sheet activates **Stat gain**. The number beside each item is the whole preview's change from equipped gear with that swap. **pp** means percentage points. Estimates carry `~`. Unknown changes appear after known ones, including losses. Trying a piece keeps the page steady. Click the stat again to clear it.
- **Listed amount** groups printed amounts and raw ratings separately. If Gearbrew can’t verify a conversion, **14 rating** is the amount on the item. The net percentage change remains unknown. **Rarity**, **Name** (English order), **Source** and **Owned first** are also available. A direct lookup such as `/gc 12587` puts its result first.

### Save items to your wishlist

Click the star at the right edge of an item. Gold means saved. Click again to remove it. Your preview, locks and saved outfits stay as they are.

Hover over gear while Gearbrew is open. Under the yellow **Gearbrew** heading, check **On wishlist** in green or **Not on wishlist** in grey. Hold your comparison key (usually Shift) to see each piece’s status on its own tooltip.

- **In target build** means the item is on your current Equipment preview, including a piece you kept. The label disappears when there are no preview changes.
- **Saved build** shows one outfit name and role, plus a count if more outfits use the same item. Saving two copies of a ring in one outfit counts once.

Click **Wishlist** below your portrait in Equipment or above the results in Discover. You see all your picks across every slot, newest first. Click an item to try it on. For rings and trinkets, choose the position. Click **Items** to return to the previous list.

Your wishlist belongs to this character across all roles. Gearbrew tracks the base item ID, so copies with different enchants share a star. You can also star an enchant separately. Build codes leave your wishlist private. If an item becomes unavailable, you can still remove its star.

The line below an item shows one source, such as **Upper Blackrock Spire · Rend** or **Blacksmithing**. Hover for the source and a short comparison. Hold the WoW comparison modifier (usually Shift) as you hover for extra routes, listed stats and full comparison notes. **Source unknown** means the current data lacks an acquisition clue.

### Where you have a copy

A **green dot** on the item icon means Gearbrew found a matching item ID. Hover to see whether it is equipped, in your bags or in the bank. **Owned first** brings matching items forward. A copy can have a different enchant or variant. For an exact comparison, turn on **Discover → Check bags**. **Owned only** requires confirmed physical copies.

Open Gearbrew while visiting your character bank to refresh its records. A tooltip such as **Last seen in bank 1d ago** records a previous visit. A past sighting alone never earns a green dot. Account banks, other characters and mail are outside this check. Use **Discover → Options → Clear bank history** to forget stored sightings.

## Share a build

**To send your build**, set up Equipment or load a saved build. Click **Builds → Export**. To use a different name for the shared copy, edit **Share as** and press Enter. Press **Ctrl+C** to copy the entire selected code, even when the box shows only part of it. **Select code** selects it again. Paste it into a message, for example on Discord. Keep the whole line starting with `GB1:` together.

**To try a build**, use a character of the same class. Open **Builds → Import**, paste with **Ctrl+V** and click **Preview outfit** or press Enter. Gearbrew opens Equipment with all 19 slots from the sender’s sheet, including unchanged gear, shirt, tabard and empty slots. **Equipped** shows your character. **Preview** uses your own starting stats and talents. The role shown is a planning choice. Neither your gear nor talents change.

- Use **Undo** to restore your previous plan. To keep the import, choose **Save build** and enter an unused name. Import never overwrites a saved build.
- The code includes the build name, class, role, activity, items, supported enchants, locks, goals, required effects and search filters. It omits inventory records, personal identifiers, totals and settings. Your **Owned only** preference stays local. Typed item searches are excluded from saved builds and share codes. Use a name you are happy to share.
- A locked slot that would change, a damaged code or unusable gear stops the entire import. Check the message, correct the conflict and retry. The client may need to load unfamiliar items. If an item or its exact variant cannot be verified, Gearbrew leaves your current preview intact.
- Codes with a Discover armor type require Gearbrew 1.14.0 or later. Older codes still work. To share with someone using an earlier version, clear the Discover armor type before exporting. Both players need a compatible catalog. Export supports the catalog’s permanent enchants and simple random properties the game can verify. Unrecognized enchants and more complex item variants block export. Only share the code. Your SavedVariables file contains other personal data.

### Try a preset

Click **Presets** below your character in Equipment. It stays there while Builds is open. You see every specialization for your class. Select one of the two outfits per role to open Equipment with all its items and updated stats. Try **Changes** to inspect the differences. Click any slot to customize it.

Your actual gear, talents, goals and Discover filters stay as they were. A preset selects its role and replaces the gear preview, including weapons and relics. A two-hander clears the off hand. If you normally use a two-hander, locking a preview shield keeps its one-handed partner during **Reset unlocked**. If a lock conflicts, training is missing or the catalog is unavailable, Gearbrew explains the problem and keeps the previous preview intact.

One **Undo** reverses the complete outfit change. To keep an edited copy, click **Save build** and enter a new name. **Discover → Search ideas** opens a sample search. It can change the role, activity and filters while keeping your gear, locks and goals.

### Find situational gear

Open **Discover → Creatures & areas → Vs. Beasts** to browse every known eligible match across slots. Use **Reset filters** first if another search is still active. You can also search the picker for an area, time or family like **Snow**, **Night** or **Trolls**. Hover a result for the conditional bonus and source. Some items, such as Predaceous Band, have separate bonuses for a creature and an area.

On **Equipment**, choose a slot and click a row under **Targets** or **Areas & time**. For example, pick a ring slot and click **Beasts**, then **Forest / grass**. Predaceous Band appears in both searches for different reasons. Switch slots to keep the filter or click the highlighted row again to clear it. **All stats → Creatures & areas** also includes narrower families such as Trolls and Wolves.

In **Discover**, the same rows filter across slots and respect your other filters. Choose **Reset filters** for a fresh search.

### Compare target bonuses

**Targets** compares equipped gear and your preview for eight creature types. A dot marks gear with a matching effect, even if the chosen metric shows zero. **Other** is the baseline without a creature bonus. Use the first menu above the table to change the metric.

**Areas & time** shows the effects on each outfit. Hover over **Effect** or a count to read the conditions and contributing slots. A dash means no known effect and `?` means unavailable data. Clicking a row filters the gear list. To include one area in the target calculations, use the **No area** menu above the table. This applies the area once to each creature and **Other**. Your actual zone and combat target have no effect.

- **Main-hand hit** and **Ranged hit** show extra raw damage on an example hit worth 100 before bonuses. A 36 AP Beast bonus with a 3.3 second weapon adds about 8.49 to a normal swing against Beasts. Other targets gain zero from that bonus. A 1% Undead bonus adds 1 per 100 against Undead.
- **Raw swing estimate** shows an average main-hand hit using the weapon range and your sheet AP. This includes ordinary power changes from a swap. Compare **Other** with the creature you plan to fight.
- **Attack power**, **Spell damage** and **Damage %** show only the extra values under those conditions. Spell damage is an upper bound. The actual amount depends on the spell.

Hover a row to see the contributing slots. Only matching passive power, percentage damage and supported set thresholds enter the arithmetic. A doubled life drain affects that drain alone. The figures exclude armor, crits, ability scaling, forms, flat weapon effects and triggered damage. They are estimates for ordinary weapon hits. Gearbrew does not predict DPS. A **?** can mean disputed power, unknown weapon speed or missing weapon damage. Check the item tooltip and try the **Attack power** view.

The four **Situational** presets change a few compatible pieces in the existing preview. They preserve locks, leave unrelated slots alone and skip unavailable alternatives. Use **Undo** to reverse the changes. Try **Beastslayer**, **Undead Slayer**, **Undead • spell damage** or **Forest scout**, then adjust the outfit and save or export it as usual.

### Read the sheet

**Overview** includes health, your resource, primary attributes, armor and class-relevant stats. Use the menu for melee, ranged, spell, defense, recovery and ratings. **Changes** collects differences and values that became uncertain. Arcane, Fire, Frost, Nature, Shadow and Holy resistances stay visible. Hover for the base resistance and more precise readings.

A **~** marks an estimate. Gearbrew uses readable item stats and available attribute bonuses. Talents, buffs, an unknown enchant or a set bonus can change the outcome. Hover a row for details. Estimates stay separate from verified target totals.

**?** means the value is still unknown. If an item’s stats have not loaded, the message below the sheet names the slot. Gearbrew recalculates when the game reports the data is ready. If the message remains, use **Refresh** outside combat. A missing item's contribution is never counted as zero. For example, changing weapons can leave the new damage range unknown. If a swap is unavailable, hover over the item or click it to see why.

## Find a crit item

1. Type `/gearbrew` or `/gc` outside combat.
2. In **Discover**, choose **Melee crit**, **Spell crit** or **Ranged crit**. If your stat isn’t a shortcut, open **Find more stats**.
3. Read the source under a promising item. For example, a Paladin can look for leather gloves with the Leatherworking clue. Hover to see the listed stats and details. Click to preview. Nothing is equipped.

**Eye of Rend** is a leather helm. A level-60 Paladin can type `/gc 12587` to open Head with that piece first, or choose **Head → Melee crit**. Look for **Upper Blackrock Spire · Rend**. A Mage cannot wear leather. If the client has yet to load the name, allow it to finish or click **Refresh**.

To see raid gear for your character, open **Discover → Reset filters → Sources**, type **Raid** and select **Only • Raid**. A Tier 1 clue with an unconfirmed route means the item belongs to the tier and the exact source still needs checking. A stat can appear in filters while its amount is unknown. Try the item to let the game supply available stats. **?** means the amount still needs confirmation.

Select **Check bags** to include your inventory. **Owned only** uses confirmed copies regardless of acquisition route. When the bank is accessible, a requested inventory check also considers its accessible tabs. A dated bank sighting alone cannot confirm ownership. **Options → Clear bank history** forgets those sightings. Turn on **Enable tooltip hints** in Options to add a numeric comparison to matching game tooltips. It appears only while the addon is open and a fresh, unambiguous comparison is available for that exact link.

Choose a slot, an effect or an acquisition route to narrow the list. **Sources** can exclude one route or show just one. An item with several routes stays visible if any selected route qualifies. The activity selector changes context independently. **Reset filters** restores the unrestricted search.

If you see **Continue**, Gearbrew is checking the remaining candidates for this page. You can let it finish or advance the check with a click. **Next** moves to the next page. You can browse beyond the suggestions. An unknown source or an empty list can reflect missing data.

## Read the equipment preview

A click on a **Discover** result marks it **Trying** and keeps your page and filters. Click **Save build** there, or switch to **Equipment** to see it alongside your other choices. The portrait stays as it is in game. The 19 slots reflect the preview. A **+** marks a changed slot, **L** means locked and **!** means a saved lock needs review. Hover for the item, previous piece, enchant or source. Trying a two-handed weapon can displace an off-hand item. Select that empty position and choose **Restore both hands** to reverse the swap.

Open **Discover → Preview** for the same outfit with target details. The main comparison keeps your equipped value, preview, target and remaining gap together. Select it to edit that stat. Other goals, proposed pieces and tradeoffs appear below. The next page keeps the main stat in view. In **Combinations**, hover either item separately. Clicking either applies the whole suggestion to the preview.

WoW supplies the icons, quality colors, portrait, empty slot textures and fonts. An uncached item may show its icon before the name appears. A question mark can appear if the game has no art available. Item names use darker shades of their quality colors so they stay readable on the parchment.

## Set optional goals

Open **Equipment → Goals** under the portrait. The item list makes room for your goals while the character sheet and stats stay visible.

1. Click a stat on the sheet or choose one at the top right. Drag the slider or enter a final value and click **Set minimum**. For a known equipped value, you can type an increase. For example, entering `+2` at 6% hit sets an 8% target.
2. **Maximize** favors a higher verified result. **Remove goal** stops targeting a stat while keeping its changes visible. Use **Options** to choose a primary goal, require effects, review locks or reset goals.
3. Choose **Find** to filter the current slot for that stat, **Items** to return to the same list, or **Combinations** to see up to five suggestions. Hover each piece for details. Clicking one piece tries the whole suggestion. **Undo** restores your previous choices.

For a battleground experiment, click **Run speed** and enter `+10`. From 100% this sets a 110% target. Add your own melee hit minimum. A ring with no speed may offset hit lost on boots. Right-click a slot to lock it or use **Options → Locked slots**. Gearbrew leaves locked slots alone when suggesting swaps. If no complete match appears, check the remaining gaps, locks and source filters. You can still browse all eligible items by slot.

### Read Run speed

**Equipped** uses your character’s current ground run rate, even when you are standing still. Normal running is 100%. A slow can put you below 100%, and a boost can put you above it. Hover the row for the current conditions. While mounted or travelling by other means, return to normal movement on foot before comparing run bonuses.

**Preview** starts from that reading and applies the difference between outfits. If your speed is 105% with a 4-point boot enchant and you replace it with an 8-point enchant, the preview shows **~109%**. The first 4 points are already part of your equipped value. Entering `+10` in Goals sets a fixed 115% target and leaves an estimated 6 points to go.

**~** means the estimate holds other modifiers fixed. Where stacking is unverified it counts only the strongest listed passive gear bonus in each outfit, including enchants and active set thresholds. Your actual gain can differ. Sprint, mount and zone bonuses on proposed gear never count as permanent running speed. **?** means Gearbrew lacks a usable reading or a safe comparison.

Permanent goals have stricter checks. To check a baseline, refresh while running normally outdoors, unmounted and outside forms, with buffs and debuffs removed. A stationary reading or a prediction alone cannot verify a permanent target. A speed source can appear as **Unverified** in combinations so you can still inspect changes to hit and other stats. A limited search cannot establish that a goal is impossible.

- **Items** lists matches. **Combinations** shows up to five suggestions. A single swap or a pair can supplement your manual choices.
- **Preview** shows equipped and proposed totals. Click a preview piece to remove it. **Undo** reverses a preview or lock change. **Reset gear** restores your equipped items. With locks, **Reset unlocked** keeps protected choices in either view. **Reset goals** removes targets. These actions leave named builds intact.
- **Builds** opens your saved outfits on Equipment. You can use **Save build** from either tab. A plan never changes live equipment.
- **Notes** explains limits and unavailable comparisons. Use **Refresh** if client data has arrived since opening. Paste an item link after `/gearbrew` or use `/gearbrew 7348` to look up an item in its slot.

## Privacy, reset and removal

Your wishlist, named plans, preferences and recent bank sightings are stored locally per character. The addon sends no telemetry. Optional tooltip hints use fresh comparisons only while Gearbrew is active. Collection and comparisons pause in combat or when information is restricted.

Close with Escape, the close button or the same command. If the window is off screen, use `/gearbrew reset` to center it. To remove Gearbrew, exit the game and remove the two addon folders. For a complete settings reset, back up and move the character's `SavedVariables/Gearbrew.lua` and corresponding backup out of the game's WTF directory. This removes saved builds for that character.

Report problems through the [Gearbrew issue tracker](https://github.com/quareth/gearbrew/issues/new/choose). Include the addon version, game build, class, selected role, relevant item IDs, filters, expected result and observed behavior. Omit character names, accounts and personal saved files.

See the [credits](credits.md) for data sources, changes and license notices.

## Changes in 1.14.2

The same CurseForge Release supports Forever 1.60.1 and 1.60.2. On 1.60.2, Gearbrew compares your live character sheet with the 71542 catalog and marks estimated changes with **~**.

## Changes in 1.14.1

- Find 615 more pieces on Forever build 71542. Pit Lord Pauldrons and Armplates of Dominion now show Umbrinoth in Barrow Deeps as a reported source.
- Search for Winged bonuses alongside Dragonkin. Previews now include 13 confirmed stat penalties. Sonya’s Darkened Glaive keeps a question mark for Stamina until the game can confirm the amount.
- Players on build 71427 keep the previous catalog. Saved builds and wishlists need no conversion.

## Changes in 1.14.0

Every role can check spell damage, spell crit, spell hit and healing from Overview. Equipment and Discover now filter by armor type. Spell crit searches include applicable shared crit ratings.

## Changes in 1.13.3

Compatible Forever 1.60.x patches keep the catalog and previews available. Gearbrew uses your client’s item values when it can read them.

## Changes in 1.13.2

The sheet and item list work on build 71542. The update also corrects item values while keeping the previous acquisition clues. Your saved builds and wishlist stay on your character.

## Changes in 1.13.1

Wishlist status now sits directly below the yellow heading. Comparison tooltips identify each piece separately and show which items belong to your preview and saved outfits.

## Changes in 1.13.0

Creature and area rows sit beside your stats. Click a row to browse matching items. Hover over gear for the yellow Gearbrew heading, wishlist status and a short explanation.

**Known limits.** Some triggered effects still lack a creature or area tag. If you cannot find an item, try **Discover → Reset filters** and search by ID. If **Raw swing estimate** shows `?` in Discover, check Equipment for an estimate using your preview stats.

## Changes in 1.12.2

Choose **Melee crit** once in Equipment, then browse helmets, boots and rings. The stat and sort order stay selected even if a slot has no matches.

## Changes in 1.12.1

Find 23 more pieces under the Raid filter, including Umbrinoth's Heart and King's Covenant. A **(reported)** clue marks an encounter that still needs confirmation. Clear the source filter to see gear with **Source unknown**. Search for **Sayaadstep** to try an example.

The catalog now includes 424 raid pieces. Twenty-two existing raid items have higher reported levels. Use **Targets** on Equipment to see how Strataspike adds attack power against Giants or how Webwoven Sash adds spell damage against Beasts.

## Changes in 1.12.0

Builds now shares the Equipment sheet. Browse outfits for every role on this character, load one with a click, or right-click to manage it. Search ideas moved to Discover and keep the preview intact. Both tabs honor locked slots when resetting gear.

## Changes in 1.11.0

Search across slots in Discover, clear conflicting filters in one click and page through results with the mouse wheel. Long item names use smaller lettering when needed. Undo now restores the plan you had before starting blank or trying a search idea.

## Changes in 1.10.0

Adds situational filters, four editable situational presets, and a Target bonuses comparison on Equipment. Both players need this version or later to exchange builds that contain a situational filter.

## Changes in 1.9.0

The minimap now shows the flask alone. Fresh installs and upgrades use the same compact button. Equipment reaches the first page faster, and the catalog uses less memory. Speed previews now include unchanged gear when checking the strongest listed bonus.

## Changes in 1.8.0

Star items to keep a personal wishlist. The line under each name now shows a single acquisition clue. A green dot marks owned items, and the tooltip gives the location and more details.

## Changes in 1.7.0

Plan is now part of Equipment. Use **Goals** under the portrait for targets and combinations. Discover stays on your list when you pick an item. **Save build** stores the complete outfit from any tab. **Load build** opens it on your character sheet and supports Undo.

## Changes in 1.6.1

Introduced the flask with a gold G. The optional scroll was retired in 1.9.0.

## Changes in 1.6.0

Adds name and ID search, item level ordering, selected-stat gain and inventory labels to Equipment. The controls share one parchment row above eleven items. Existing builds and sharing codes remain compatible. Replace both addon folders together.

## Changes in 1.5.0

Adds 1,827 equipment records and source clues for 54 existing pieces. The catalog includes 401 raid items and all 382 IDs in the reviewed Forever Tier 1 reference. Search now includes disputed stat lines without assigning guessed amounts. Large bag searches run in shorter passes. Both addon folders must be updated together.

## Changes in 1.4.0

The entire window uses the same parchment, including item lists, search fields, the footer and sharing dialogs. A red ribbon marks the active tab. Quest lettering, a framed portrait and a wax seal close button carry through the design. Short menus fit their choices and hide unnecessary search and paging controls. Click outside a menu to dismiss it. Item sources use a centered dot to avoid a missing character in some game fonts.

## Changes in 1.3.0

Adds copy-and-paste sharing for complete outfits and plans. Imported builds open directly in Equipment. The sheet, stat rows, side controls and sharing dialog use WoW quest parchment and dark ink. The backdrop and empty slots have a sepia tint. Equipped item art and quality borders keep their native colors.

## Changes in 1.2.1

Equipment keeps its three columns and adds a framed portrait, class-colored text and WoW’s character sheet trim around each slot. Each resistance has a spell icon. A gold line marks the stat filtering the item list, and a light tint makes the Preview column easier to follow.

## Changes in 1.2.0

Adds 56 class-specific outfits with one-click preview and undo. The catalog now covers 2,494 pieces, including class relics and additional trinkets. Several caster weapons have newly corroborated spell bonuses. The Undermine trinkets share one equipment limit.

## Changes in 1.1.3

Added a movable minimap button with per-character position and visibility settings.

## Changes in 1.1.2

Run speed now shows the game’s ground rate at rest. Equipment, Discover and Plan share the same starting value and preview estimate. The comparison accounts for the bonus on the item being replaced, including its enchant.

## Changes in 1.1.1

Fixed a swap that changed the equipment icon but left the entire preview unknown. An unverified enchant or set bonus now allows estimates from readable stats. Gearbrew keeps listening for the original item’s data when you try a replacement, and ignores zero IDs for empty slots.

## Changes in 1.1.0

Gearbrew opens on Equipment. Browse items, try multiple replacements and compare stats and resistances on one screen. Added stat filters on the sheet, per-slot restore, cumulative changes and estimates for selected attribute bonuses. Discover, Plan and Builds share the preview. Existing named builds still work.

## Changes in 1.0.1

Added the equipment view, a fixed primary comparison, equipped values beside shortcuts, highlighted tabs and quieter controls. Item and spell icons use additional native lookups. Each piece of a suggested pair now has its own icon and link. Fixed the message on an empty first search.

## Changes in 1.0.0

The catalog now includes 2,479 pieces, 27 enchant choices, four sets and additional source routes. The new Windrunner search separates permanent sources from temporary bursts. Updates include faction-aware quests, rating checks, automatic page completion, exact saved locks, automatic role selection, and clearer explanations of partial matches. Loading a saved bag choice requests a fresh inventory check. Older locks without an identity require unlocking and relocking the intended piece.

## Changes in 0.1.0-dev

First development package with Discover, Plan, Builds, native item comparisons, local data and optional inventory checks. It covers selected records, with gaps in equipment, effects, professions, set bonuses, source routes and class-specific conversions.
