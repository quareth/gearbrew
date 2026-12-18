# Contributing to Gearbrew

An item ID and a clear description of what you saw in Forever can be enough to fix a missing drop.

## Report a problem

Check the [player guide](docs/player.md) and [existing issues](https://github.com/quareth/gearbrew/issues) first.

- [Missing or incorrect item](https://github.com/quareth/gearbrew/issues/new?template=item_data.md) — Clear filters in Discover and search by ID. Include the tooltip, your class, the Forever build and where you saw the item.
- [Addon bug](https://github.com/quareth/gearbrew/issues/new?template=bug_report.md) — Include the shortest steps that reproduce it, the expected result and what appeared instead.

Crop screenshots to the relevant panel. Remove names, chat and account details. Keep SavedVariables and the WTF folder private. Follow [security reporting](SECURITY.md) for sensitive issues.

## Test a change

From the repository root with Python 3.12, run

```sh
python3 -m venv .venv
.venv/bin/python -m pip install --only-binary=:all: -r requirements-dev.txt
.venv/bin/python tools/check.py --package
```

On Windows use `py -3.12` to create the environment and `.venv\Scripts\python.exe` for the other commands. Lupa supplies Lua 5.1. The checks validate the manifests and catalog, run the tests, build a ZIP in `dist/` and rerun the Lua suites against the extracted addon. No game client or publishing credentials are needed.

## Open a pull request

Keep the change focused. Explain what players will notice, include a regression test where practical and say which checks you ran. Separate [offline results from live observations](docs/acceptance.md). For UI changes, a cropped before-and-after pair helps. Label mockups and offline previews.

- **Addon code** — Follow the [runtime rules](docs/runtime.md) and [client API notes](docs/client.md). Keep comparisons optional, pause restricted work and leave equipped gear untouched. Run `.venv/bin/python tools/bench.py` for performance changes.
- **Item data** — [Trace the item](docs/catalog.md#trace-a-missing-item), update the source inputs and regenerate the catalog. Keep generated Lua reproducible. Include the source revision, build and redistribution terms in the [evidence](docs/evidence.md).
- **Licensing** — Submit original code under [MIT](LICENSE). Keep [data and artwork credits](docs/credits.md) intact. Reference game assets through the client.

[Product brief](Gearbrew-v1.md) · [Class coverage](docs/roster.md) · [Patch maintenance](docs/maintenance.md) · [CurseForge releases](docs/curseforge.md)
