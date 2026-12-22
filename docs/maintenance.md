# Forever patch maintenance

Gearbrew checks its sources **once a week, Wednesday at 06:23 UTC**. For patch day, use **Actions → Forever maintenance → Run workflow** on the default branch. A scheduled run may start late. The job runs on GitHub's standard Linux runner. It needs no AI account, personal access token, game installation or always-on computer.

## Activation and cost

The workflow starts only after the project, including `.github/workflows/maintenance.yml`, is on the repository's GitHub default branch with Actions enabled. The repository must contain the complete addon, catalog, tools, data, tests and release documents. A local checkout alone cannot run on a schedule.

| Work | How often | Job time limit |
| --- | --- | ---: |
| Probe, import and validate | One job per scheduled or manual check. No additional matrix jobs. | 5 minutes total |
| Open a draft pull request | Optional, only for a candidate that passed checks | 2 minutes |
| Package checks | Every push to main and non-draft PRs targeting main that affect checked files | 5 minutes per run |
| CurseForge upload | Only after a successful package check on an enabled push | 3 minutes |

Four or five scheduled checks a month mean up to **25 minutes of configured job time** for the standard path, or **35 minutes** with five optional draft jobs. Most checks should finish much sooner. These figures describe job timeouts. They do not cap the account's bill. Manual runs, retries, normal CI, runner startup, billing rounding and storage are separate. Check the repository's GitHub usage and billing settings for the actual allowances. GitHub can disable scheduled runs on inactive public repositories. If updates stop, check the workflow's status in Actions.

- A quiet week checks the seven public provider revisions. If a provider moved, the job checks file identities and root license notices. It ignores unrelated changes. No dependency installation, database download, package, cache or artifact is needed when inputs match.
- Spyglass adds one provider check to the same job. Its three reviewed raid files follow the same hash and license checks. The addon needs no external loot library.
- An existing maintenance PR pauses further rebuilds. An unexpired successful artifact for the same data and local checks skips repeated work. Results expire after 14 days, so identical pending changes may be rechecked later. **Recheck** bypasses the artifact check. Finish or close an existing maintenance PR first.
- Once file content changes, the job imports into temporary storage. If the resulting catalog has no meaningful differences, it keeps a small report and skips Lua validation and packaging. It never saves raw provider caches as artifacts.
- PR checks cancel superseded runs and skip README-only changes. Each push to `main` runs the [CurseForge workflow](curseforge.md) once, including documentation changes. Main builds queue so newer pushes can wait for an earlier submission. Merging a maintenance PR triggers the same workflow.

## Review an update

1. Open the run summary. It shows the target client, changed provider revisions, item and source counts, coverage gaps and presets that use affected pieces. Alphabetical rank changes alone do not count as item changes. A preset listed for review may still be valid. When WoWSims changes, the job verifies the previous pinned database and compares phase-one equipment IDs through level 60. The report lists new IDs without an acquisition clue, including items withheld by eligibility checks. Check their active build, identity, hotfix status, slot and source. An ID in this report alone establishes no drop.
2. Download the run artifact. `report.md` contains proposed changelog figures. Material updates also include `changes.txt`, the tested files under `review/` and a `-candidate.zip` to install locally. The outer artifact is a review bundle. Install only the two folders from the inner candidate ZIP. It retains the existing addon version.
3. Review the [coverage](../data/coverage.json), changes and [credits](credits.md), especially removals, new unknowns, affected sets, equipment restrictions and changed source terms. A matching Git file ID proves which bytes were downloaded. It cannot establish accuracy, rights or live compatibility.
4. To adopt an update manually, copy the reviewed files from `review/` into a clean branch at the tested revision. Run `python3 tools/check.py --package`. The suites exercise all 56 presets, the UI and the extracted install. Verify the [live cases](acceptance.md#outstanding-live-checks), update release counts, notes and version, and follow the [release checklist](curseforge.md).

**Optional draft PRs** require the Actions repository variable `GEARBREW_DRAFT_PRS=true` and the GitHub setting allowing Actions to create pull requests. The default job has read-only repository permissions. Only the optional draft job has write permissions. It uses GitHub's short-lived token, copies ten specific files, pushes a new branch and opens a draft. It never runs the proposed files, pushes to main, merges, creates releases or uploads to CurseForge. The draft uses the validation already performed on the candidate. Mark it ready for review to request ordinary PR checks. If drafts are disabled or the draft job fails, the candidate remains available in the run artifacts.

## When a patch needs engineering review

The weekly job reviews catalog inputs. Players can keep using the installed addon across compatible 1.60.x updates while that review is pending. The [runtime checks](client.md) select a bundled revision and label estimates. A data import still requires matching source builds.

The [71542 review](evidence.md#numeric-review-for-71542) aligns the acquisition and equipment sources. A material change triggers an offline rebuild of the differences that preserve the 71427 catalog. The checksum covers the original items, sets, source clues and ID lookups. The [manual procedure](catalog.md#update-procedure) needs the previous checkout for this step.

The check watches Efficient Games (EG Link), Zenial Gear Data, WoW Forever Simulator, LibForeverRecipes, LibForeverLoot, Spyglass and Forever Gear Database. A new numbered Forever directory in EG Link signals a possible client update. Community data can lag the live game. Check Blizzard's hotfix notes and the installed build independently. Same-build hotfixes can change items even without a new client number.

A new build, a missing watched file, a changed root license notice, invalid metadata, checksum mismatch or failed test stops automatic promotion. The workflow fails visibly so the maintainer can inspect the run. Network failure is not treated as unchanged data. A new client always needs a compatibility review. An old snapshot is never relabeled to make it look current.

- Check the project, interface, client build, item APIs, stat conversions and combat restrictions. Review the [client assumptions](client.md). Change the target in `tools/forever.json`, runtime guards, both TOCs and affected fixtures together only when verified.
- The lock records active provider commits, SHA-256 hashes and Git blob IDs. Historical observations, authored effects and older route evidence stay pinned separately. Follow the [catalog guide](catalog.md) and [reproduction notes](evidence.md) to review them. Do not replace all checksum references indiscriminately.
- For an older snapshot with the same data schema, use `python3 tools/catalog.py --check --compare /path/to/previous/data`. Only the comparison side accepts another build. Mixed snapshots fail. Revisit any removed or changed pieces in presets and saved-plan scenarios.

## Run without spending Actions minutes

From the repository root with Python 3.12 and the development requirements installed, use an empty directory outside the checkout. The first command that contacts GitHub reads metadata only. Run the prepare step only if the probe reports changes with no review hold.

```sh
review_dir=$(mktemp -d)
python3 tools/maintenance.py probe "$review_dir/plan.json"
python3 tools/maintenance.py prepare "$review_dir/plan.json" "$review_dir/result"
```

The local commands do not push changes, create a pull request or publish a package. A proposal stays separate from the current checkout and the existing release ZIP.
