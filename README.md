<img src="release/Gearbrew.png" width="72" height="72" align="right" alt="Gearbrew flask">

# Gearbrew

Try on gear you don’t own, compare stats and find where items drop in **World of Warcraft: Forever**. Your real gear stays equipped.

**[Download ZIP](https://github.com/quareth/gearbrew/archive/refs/heads/main.zip)** · [Install](#install) · [Player guide](docs/player.md) · [Changelog](release/changelog.md) · [Report an issue](https://github.com/quareth/gearbrew/issues/new/choose)

![A Paladin previews Eye of Rend in Equipment. Melee crit rises from 13.8% to 15.3% and hit from 7% to 7.5%.](docs/screenshots/equipment.webp)

**Equipment** · [Spell gear](docs/screenshots/caster.webp) · [Discover](docs/screenshots/discover.webp) · [Builds](docs/screenshots/builds.webp)

*Offline previews use a sample Paladin and stand-in artwork. In game, WoW supplies the item icons, portraits and fonts.*

## Install

**1.14.2** supports all nine classes at level 60 on WoW Forever 1.60.1 and 1.60.2. No other addons are required.

Install the [CurseForge Release](https://www.curseforge.com/wow/addons/gearbrew/files/all) for Forever, or install manually.

1. Exit WoW. [Download the ZIP](https://github.com/quareth/gearbrew/archive/refs/heads/main.zip), extract it and open `gearbrew-main`. If you already have `Gearbrew-1.14.2.zip`, extract it directly.
2. Copy just **Gearbrew** and **Gearbrew_Catalog** into your Forever installation’s `Interface/AddOns/` folder. Replace both folders when updating.
3. Enable both addons at character selection. Outside combat, click the minimap flask or type `/gc`.

## Try your first swap

1. Open **Equipment**, select **Head** and click **Melee crit**. Helmets are sorted by how much crit you’d gain. Switch slots to keep the same filter.
2. Click a helmet. Compare **Equipped** with **Preview**. On the Paladin above, Eye of Rend adds 1.5 percentage points of melee crit and 0.5 points of hit.
3. Choose **Undo** or **Save build**. Open **Builds** to reload the outfit or [share it](docs/player.md#share-a-build) with another player of your class.

**Looking for caster gear?** Choose **Head → Armor → Cloth**, then click **Spell damage** on the sheet. Try **Spell crit**, **Spell hit** or **Healing** the same way. Switch slots to keep both filters.

**Just looking for a drop?** Open **Discover → Find more stats → Melee crit** to see matching gear across every slot. On a Paladin, search `eye rend` to see **Upper Blackrock Spire · Rend** under Eye of Rend. Click the star to add it to your [wishlist](docs/player.md#save-items-to-your-wishlist).

**Planning a run?** Click **Beasts** or **Snow** to [find situational gear](docs/player.md#find-situational-gear). Try a [class preset](docs/player.md#try-a-preset) as a starting point and swap individual pieces.

## Coverage

The [71542 catalog](data/coverage.json) covers 5,049 pieces of gear, including 460 raid items. Some drops and effects are still missing. Item data has been reviewed for builds 71427 and 71542. On other compatible builds, Gearbrew checks selected pieces against the client. A `~` marks an estimate and a `?` means a value is unknown.

[Report missing gear](https://github.com/quareth/gearbrew/issues/new?template=item_data.md) · [Contribute](CONTRIBUTING.md) · [Test coverage](docs/acceptance.md) · [Credits](docs/credits.md)

Gearbrew’s original code uses the [MIT License](LICENSE). Artwork and third-party material have separate terms. Gearbrew filters and combines data from [Efficient Games](https://efficient.games), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
