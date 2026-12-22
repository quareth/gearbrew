# Publishing Gearbrew on CurseForge

**Publishing starts disabled.** You can put this workflow on GitHub and rehearse a release without a CurseForge account, project, token or version tag. A manual run only produces a GitHub artifact. Stop after the rehearsal to keep everything off CurseForge.

## 1. Rehearse on GitHub without publishing

1. Review the local changes and merge them into `main` on [quareth/gearbrew](https://github.com/quareth/gearbrew). Include the addon, catalog, release notes, package tests, `tools/curseforge.py` and [the workflow](../.github/workflows/curseforge.yml). Keep `dist/` ignored. No release tag is needed here.
2. In [Settings → Actions → General](https://github.com/quareth/gearbrew/settings/actions), allow GitHub Actions and the official `actions/*` actions. The release workflow needs only read access to repository contents.
3. Open [Actions → Gearbrew on CurseForge](https://github.com/quareth/gearbrew/actions/workflows/curseforge.yml). Choose **Run workflow**, select `main`, and run it. The workflow appears once its file is on the default branch.
4. Check that **package** passed and **publish** was skipped. Under **Artifacts**, download the actual install ZIP. The summary shows the channel, Forever build and SHA-256. Artifacts expire after seven days. The two addon folders belong together in `Interface/AddOns`.
5. Test the ZIP on the target client using the [release checklist](#before-uploading). For a local rehearsal run `python3 tools/check.py --package` followed by `python3 tools/curseforge.py`. Those commands do not contact CurseForge.

## 2. Create the CurseForge project when ready

1. Sign in to the [CurseForge author dashboard](https://authors.curseforge.com/) with the account that will own Gearbrew. If you already have a project, use it for every update. Otherwise start a **World of Warcraft** addon project. Creating or submitting a listing may start moderation. Stop before submission if you are still preparing privately.
2. Use **Gearbrew** and the [listing details below](#local-candidate). Upload the [512 × 512 logo](../release/Gearbrew.png), paste the [description](../release/description.md), choose the available categories and set up comments or an issue tracker. Review the author, distribution license and [third-party credits](credits.md). Check that the dashboard offers the correct **Forever** version. Menu labels may change.
3. Copy the numeric **Project ID** from the project page. The slug, WoW project number, interface number and game version ID cannot substitute for it.
4. If CurseForge requires the first ZIP during project approval, submit the tested artifact manually **only when ready to publish**. Use **Beta** for the current candidate, the matching Forever version and the [changelog](../release/changelog.md). If you upload that version manually, start automation with the next version. Never submit the same file twice.
5. In your CurseForge account, create a dedicated [author API token](https://legacy.curseforge.com/account/api-tokens) with access to upload files for this project. The CurseForge developer API key for browsing mods is a different credential. Copy the token directly into the GitHub secret in step 3. Keep it out of chat, Git, screenshots and logs.

## 3. Configure GitHub once

1. Go to [Settings → Environments](https://github.com/quareth/gearbrew/settings/environments). Create an environment named `curseforge`. Under deployment branches and tags, choose selected branches and tags, then add a **tag** rule for `v*`.
2. For a human approval before each upload, enable **Required reviewers** and add a trusted reviewer. A solo maintainer who approves their own runs needs self-review allowed. GitHub plan and repository visibility determine availability. Without a reviewer rule, an enabled, eligible tag can upload immediately. Keep publishing disabled if you require manual approval and cannot set this rule.
3. In that environment, **Add environment secret** named `CF_API_KEY` and paste your CurseForge author token. Only the final submission step receives it. Limit who can create or change `v*` tags with a [tag ruleset](https://github.com/quareth/gearbrew/settings/rules) where available.
4. Open [Settings → Secrets and variables → Actions → Variables](https://github.com/quareth/gearbrew/settings/variables/actions). Add these two **repository variables**. Use lowercase `false` initially.

| Setting | Location | Value |
| --- | --- | --- |
| `CF_API_KEY` | `curseforge` environment secret | Private CurseForge author token |
| `CURSEFORGE_PROJECT_ID` | Repository variable | Numeric Gearbrew project ID |
| `CURSEFORGE_PUBLISH` | Repository variable | `false` until ready, then `true` |

A manual rehearsal never reads the token or validates the account. No GitHub personal access token or extra addon is needed. The workflow uses the project ID directly, so an `X-Curse-Project-ID` line in a TOC is optional.

## 4. Publish a new version only when ready

1. Pick a fresh version. Update both TOCs, the ZIP names in `README.md`, `docs/player.md` and this file, the version in `docs/credits.md`, and the listing and release notes. The first line of `release/changelog.md` selects the channel. Include the notes below the heading. The tag always takes the form `vX.Y.Z`.

   | Example heading | Example tag | CurseForge channel |
   | --- | --- | --- |
   | `# Gearbrew 1.14.1 beta` | `v1.14.1` | Beta |
   | `# Gearbrew 1.15.0 release` | `v1.15.0` | Release |

2. Merge the reviewed version into `main`. Rehearse it and verify the build, channel and project ID. The [publisher](../tools/curseforge.py) uses the [WoW packager’s Forever mapping](https://github.com/BigWigsMods/packager/blob/8b152ed271e91433e57db540a0a333c818b18402/release.sh#L2896-L2916) and requests the exact patch from `tools/forever.json`. A missing or ambiguous match stops submission.
3. **Go live only now.** Set `CURSEFORGE_PUBLISH` to `true`. Creating a matching new tag on a commit in `main` triggers the release. For example, after preparing version 1.15.0, use the commands below from a clean checkout. Replace the example version with the one you tested.

   ```sh
   git switch main
   git pull --ff-only origin main
   git tag -a v1.15.0 -m "Gearbrew 1.15.0"
   git push origin refs/tags/v1.15.0
   ```

4. Open the Actions run. When prompted, use **Review deployments** for `curseforge` after checking the version, commit and channel. GitHub transfers the exact ZIP that passed the tests and verifies its SHA-256 again. A successful submission records the returned CurseForge file ID. Check **Files** in the project dashboard for moderation and availability.
5. After approval, select the Forever installation in the CurseForge app and install Gearbrew from the project. Allow **Beta** files for this addon if you want beta updates. Players can use **Update** or enable automatic updates. Ordinary commits, maintenance runs and GitHub workflow reruns cannot upload files. Future releases use the same project and a fresh tag.

**If something goes wrong**, check the project's Files tab first. The workflow sends a single upload request and never retries a submission after a timeout. Rerunning the workflow can recheck the package only. If no file exists, fix the cause and prepare a fresh version tag, or upload the verified ZIP manually. Never move a published tag. To stop future automated submissions, set `CURSEFORGE_PUBLISH` to `false` and cancel any pending release jobs. Revoke an exposed token on CurseForge and replace the environment secret.

## Local candidate

| Field | Proposed value |
| --- | --- |
| Project | Gearbrew |
| Summary | Try gear on your WoW Forever character, compare stats, find item sources and share builds without changing your equipment. |
| Game | World of Warcraft, Forever 1.60.x, level 60 (reviewed builds 71427 and 71542) |
| File | `dist/Gearbrew-1.14.1.zip` |
| Display name and channel | Gearbrew 1.14.1, Beta |
| Suggested categories | Bags & Inventory, Character Advancement or Equipment Sets, as offered for this game |
| Project image | [Original flask emblem](../release/Gearbrew.png), 512 × 512 PNG |
| Description and file notes | [Project description](../release/description.md) · [1.14.1 changelog](../release/changelog.md) |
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
- **Safety and privacy (A1–A5, P1–P2, P6–P7).** Addon checks cover pause, close, delayed callbacks, import validation and local per-character storage. The archive excludes private exports, build tools and developer fixtures. The checks use read-only permissions. [Maintenance](maintenance.md) can optionally open draft pull requests. Only the separate, explicitly enabled release workflow can submit a tagged ZIP.

## Before uploading

1. Run `python3 tools/check.py --package` from the source root, then `python3 tools/bench.py`. Record the SHA-256 printed by the package command. Build from the reviewed source with matching versions in both TOCs, guide, release notes and listing. Confirm the intended author credit and distribution terms.
2. Complete the [live checks](acceptance.md#outstanding-live-checks) on the target client. At minimum, check clean install and upgrade with a backed-up profile, reload, the icon, an item swap and Undo, Eye of Rend on an eligible character, bank and wishlist persistence, build export/import and combat pause. Confirm actual frame times and compatibility before advertising a stable release.
3. Verify the current [CurseForge support guidance](https://support.curseforge.com/) and [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534). The support pages were inaccessible during the offline review. Confirm the game version, accepted categories, image requirements, license and project availability in the actual dashboard. Select only the verified Forever version. If no corresponding version exists, hold the file. Interface 16001 and WoW project 18 identify the client. The CurseForge dashboard supplies its own version IDs.
4. Check that the issue tracker or project comments are accessible to players. Review the listing preview, dependencies and release channel. Use real client screenshots with personal information removed if adding screenshots. A project ID can be recorded after the owner has created a project. No project ID or upload token is required by the local build.
