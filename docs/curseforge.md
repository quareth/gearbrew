# Publishing Gearbrew on CurseForge

Every push to `main` goes through [Gearbrew on CurseForge](https://github.com/quareth/gearbrew/actions/workflows/curseforge.yml). GitHub tests the source, builds both addon folders, extracts the ZIP and tests the installation. **Uploads start disabled.** Choose one mode with the repository variable `CURSEFORGE_PUBLISH`.

| Value | What gets submitted |
| --- | --- |
| Unset or `false` | Nothing. The ZIP remains available in Actions for seven days. |
| `main` | One tested ZIP per successful ordinary push or merge to `main`, including documentation changes. |
| `true` | Only new version tags matching the release notes on a commit in `main`. This preserves the earlier tag workflow. |

Pull requests, feature branches, forced pushes, deletions, manual runs and reruns cannot publish. The weekly maintenance job only prepares candidates. Merging one into `main` follows the selected mode.

## Set up automatic updates

1. Open the [CurseForge author dashboard](https://authors.curseforge.com/). Use your existing Gearbrew project or create a World of Warcraft addon with the [listing details](#local-candidate). Copy its numeric **Project ID**. If project approval requires an initial file, use a tested ZIP and the correct Forever patch. Keep automatic uploads disabled until the project accepts files.
2. Create a dedicated [CurseForge author API token](https://authors.curseforge.com/#/settings/api-tokens) with file upload access. Keep it out of chat, Git, screenshots and logs.
3. In [GitHub → Settings → Environments](https://github.com/quareth/gearbrew/settings/environments), create `curseforge`. Under **Deployment branches and tags**, select **Selected branches and tags** and add a **Branch** rule for `main`. Leave required reviewers off for hands-free updates. Add an **environment secret** named `CF_API_KEY` with the author token. Restrict changes to `main` and the publishing workflow to trusted maintainers.
4. In [GitHub → Actions → Variables](https://github.com/quareth/gearbrew/settings/variables/actions), add the **repository variable** `CURSEFORGE_PROJECT_ID` with the numeric ID. Leave `CURSEFORGE_PUBLISH` unset or set it to `false` during setup.
5. Review a recent [workflow run](https://github.com/quareth/gearbrew/actions/workflows/curseforge.yml) for `main`. Check that **package** passed and **publish** was skipped. The summary includes the filename, target client and SHA-256. Test the ZIP from **Artifacts** using the [release checklist](#before-uploading). **Run workflow** is always an offline rehearsal of the base version, even after activation.
6. When ready, set the repository variable `CURSEFORGE_PUBLISH` to `main`. The **next push** starts automatic delivery. Changing the setting alone does not submit an older build. Watch **publish** for the returned file ID and check **Files** on CurseForge for moderation. An accepted upload can take time to appear in the app.

## How updates work

- **Versioning.** The two source TOCs and [changelog](../release/changelog.md) share a base version. For `main`, GitHub appends its workflow run number to the ZIP name, both packaged TOCs and the CurseForge display name. For example, run 42 on 1.14.2 produces **Gearbrew 1.14.2.42**. No tag, version commit or manual bump is needed per push. The source and manual builds keep their base version.
- **Channel.** The first line of the changelog selects `beta` or `release`. Keep the current notes accurate. Automatic file notes include a link to the pushed commit. The current **Release** is eligible for the default Release channel on compatible Forever installations after approval. Players can then use **Update** or enable automatic updates.
- **Compatibility.** The [publisher](../tools/curseforge.py) uses the [Forever mapping](https://github.com/BigWigsMods/packager/blob/8b152ed271e91433e57db540a0a333c818b18402/release.sh#L2896-L2916) to look up every patch declared by [Gearbrew](../Gearbrew/Gearbrew.toc) and [Gearbrew_Catalog](../Gearbrew_Catalog/Gearbrew_Catalog.toc). Both manifests must agree. Their current interfaces, 16001 and 16002, produce one ZIP for Forever 1.60.1 and 1.60.2. A missing, duplicated or ambiguous ID stops submission. The [source lock](../tools/forever.json) identifies the item data build. To add a compatible patch, check the client APIs and add a bootstrap fixture and its interface number in both TOCs. Future versions require review before distribution.
- **Cost and integrity.** The [workflow](../.github/workflows/curseforge.yml) uses one package job per push. Rapid pushes queue on the same branch. Only the upload job receives the secret. It downloads the tested ZIP, checks the SHA-256 and submits it once. GitHub needs read access to repository contents and the official `actions/*` actions.

**To pause**, set `CURSEFORGE_PUBLISH` to `false` and cancel pending runs. If an upload times out, check the project’s **Files** first. There are no automatic retries. If no file exists, fix the problem and push a new commit. Revoke exposed author tokens and replace the environment secret.

## Optional tag releases

For manual release timing, switch the environment deployment rule to **Tag** `v*`, protect tag creation and set `CURSEFORGE_PUBLISH` to `true`. For a new base release, update both TOCs, the changelog heading, the README, player guide, credits and listing. For example, a heading of `# Gearbrew 1.15.0 release` requires a new `v1.15.0` tag on a reviewed commit in `main`. A tag uses the base version without the run number. Do not reuse a published version.

## Local candidate

| Field | Proposed value |
| --- | --- |
| Project | Gearbrew |
| Summary | Try gear on your WoW Forever character, compare stats, find item sources and share builds without changing your equipment. |
| Game | World of Warcraft, Forever 1.60.x, level 60 (reviewed builds 71427 and 71542) |
| File | `dist/Gearbrew-1.14.2.zip` |
| Display name and channel | Gearbrew 1.14.2, Release |
| Suggested categories | Bags & Inventory, Character Advancement or Equipment Sets, as offered for this game |
| Project image | [Original flask emblem](../release/Gearbrew.png), 512 × 512 PNG |
| Description and file notes | [Project description](../release/description.md) · [1.14.2 changelog](../release/changelog.md) |
| External dependencies | None. Gearbrew_Catalog is included in the same file and loads on demand. |
| License selection | [MIT License](../LICENSE) for Gearbrew’s original code. Keep the [artwork, data and third-party notices](credits.md) with the download. |

The artwork, description and notes are for the project dashboard. The install ZIP goes in the file field. Never upload the repository archive, an upstream cache or a folder containing older ZIPs. The local build creates files only on your computer.

## Review findings and checks

- **1.12.1 raid coverage (I1–I2, D1–D8, V19, V21, V29–V32).** Review the [raid catalog checks](acceptance.md#raid-catalog-in-1121) and verify reported drop locations and disputed levels in the game.
- **1.12.0 build management (U3–U6, I5–I6, V05, V15–V19, V28, V37).** Builds opens alongside the Equipment sheet. The library separates same-name builds by role without migrating saved data. The [offline checks](acceptance.md#equipment-and-builds-in-1120) cover loading, search, sharing, Undo and lock protection.

- **1.11.0 usability (G1, U1–U6, I1–I6, V01, V13–V19, V27–V32).** Discover can find a piece without knowing its slot. The empty list offers a shorter search or a way to remove conflicting filters. Wheel paging respects dialogs. Undo restores the prior plan after a blank start and restores the sheet after trying a creature preset. The [review results](acceptance.md#search-and-release-review-in-1110) include the memory cost of the search index and the measured timing changes.

- **Install and cleanup (L1, L6, P5–P7).** The ZIP includes both addon folders, their manifests and Lua files, two original textures, the player guide, credits and MIT license. The packager compares every archived byte, extracts into an empty directory and reruns the Lua suites before replacing the local ZIP. Replace both old directories to remove obsolete files.
- **Performance (P1–P4, V23–V32).** A level-sorted slot used to scan beyond the visible page. The generated order now supports a cutoff after ties and one extra real match. The UI and controller share each visible item's metadata for one draw. Background passes skip rendering discarded results. [Offline measurements](acceptance.md) cover the catalog and example workloads.
- **Correctness (I1–I10, R1–R8, V01, V13–V19, V29–V35, V39).** Full comparisons remain available for visible results. Differential tests cover all slots for two armor classes. A movement regression covers an unchanged listed bonus competing with a replacement. Permanent goals still require verified values.
- **Data and rights (D1–D8, L4, P7).** All five pinned imports were reproduced offline. The [credits](credits.md) retain the Efficient Games attribution, link to CC BY 4.0, describe changes, and include upstream MIT notices. The [evidence](evidence.md) identifies known gaps and upstream comparisons. The shipped textures come from the project's own SVGs. Client art is referenced at runtime. Confirm rights for the intended distribution, especially third-party facts and any new media. The review documents provenance. It does not establish legal clearance.
- **Safety and privacy (A1–A5, P1–P2, P6–P7).** Addon checks cover pause, close, delayed callbacks, import validation and local per-character storage. The archive excludes private exports, build tools and developer fixtures. The checks use read-only permissions. [Maintenance](maintenance.md) can optionally open draft pull requests. Only the explicitly enabled publishing job can submit a tested ZIP.

## Before uploading

1. Run `python3 tools/check.py --package` from the source root, then `python3 tools/bench.py`. Record the SHA-256 printed by the package command. Build from the reviewed source with matching versions in both TOCs, guide, release notes and listing. Confirm the intended author credit and distribution terms.
2. Complete the [live checks](acceptance.md#outstanding-live-checks) on the target client. At minimum, check clean install and upgrade with a backed-up profile, reload, the icon, an item swap and Undo, Eye of Rend on an eligible character, bank and wishlist persistence, build export/import and combat pause. Confirm actual frame times and compatibility before advertising a stable release.
3. Verify the current [CurseForge support guidance](https://support.curseforge.com/) and [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534). The support pages were inaccessible during the offline review. Confirm the game version, accepted categories, image requirements, license and project availability in the actual dashboard. Check every target version against Forever project 18. If a target is missing, hold the file. The CurseForge dashboard supplies its own version IDs.
4. Check that the issue tracker or project comments are accessible to players. Review the listing preview, dependencies and release channel. Use real client screenshots with personal information removed if adding screenshots. A project ID can be recorded after the owner has created a project. No project ID or upload token is required by the local build.
