# v0.1.6 — Health-Check Accuracy and Reproducible Public Benchmarks

Released 2026-12-03.

This release fixes checks that were reporting the wrong thing after v0.1.5, adds a guard so
the version list cannot drift again, and makes a two-paper full-text benchmark reproducible
from public sources. Routing, tool selection, and the core pins are unchanged.

## Changed

- **`doctor.sh` reads versions from `requirements-core.lock`.** v0.1.5 updated the lock but left a hardcoded list in doctor, so a correct install reported five false WARNs and `gradio` / `pillow` were never checked. A mismatch now prints the lock version and a copyable fix command.
- **Catalog budget uses the recursive count.** doctor reports `top` and `recursive` separately and judges on `recursive` (`CATALOG_BUDGET=200`), listing the largest nested contributors. On this machine `~/.agents/skills` is 101 top-level but 608 recursive.
- **`scripts/check_pins.py`** compares the lock, `registry.json`, both install docs, and doctor, and rejects a new hardcoded core version in doctor. It runs in CI.
- **`install.sh` runs `pip check`** after the core pins, prints the conflict, and suggests an install order. A PEP 668 `externally-managed-environment` failure is recognised and points at the new opt-in `--venv`.
- **`--venv` is opt-in.** The default install location is unchanged; on PEP 668 systems use `./scripts/install.sh --profile core --venv`.
- **SKILL.md no longer claims `liteparse-doc` rejects `--help`.** The wrapper has an `-h/--help` branch; `check_skill_consistency.py` now fails when a SKILL.md claim contradicts a wrapper help branch.
- **Public benchmark corpus.** `scripts/fetch_public_benchmark.py` downloads BERT (arXiv:1810.04805) and ResNet (arXiv:1512.03385) with ar5iv truth at run time; the files are gitignored and never redistributed.
- **Migration note** for the stale `doc-extract` descriptions in the external `mineru` / `docling` skills.

## Verified

- `doctor.sh` on a correct install: every `py:*` line OK, including `gradio` 6.33.0 and `pillow` 13.0.0.
- `doctor.sh` with an old venv on PATH: each stale package shows `WARN <installed> (lock <expected>); pip install '<pkg>==<expected>'`.
- `check_pins.py`: exit 0 when sources agree; exit 1 after changing one registry pin.
- `check_skill_consistency.py`: exit 1 when the old `--help` claim is restored; exit 0 after the fix.
- `install.sh --profile core --no-skills --venv` into an existing venv: install, `pip check` clean, MinerU config applied, PATH guidance printed.
- Public corpus: BERT CER docling 0.0650 / mineru 0.0722 / liteparse 0.1302 / pdftotext 0.1672; ResNet mineru 0.0844 / docling 0.1183 / liteparse 0.1863 / pdftotext 0.3974 (`nopunct`).
- `validate.py`, `check_skill_consistency.py --check-git`, `route.py --selftest` 32/32, shell syntax, Python compile.

## Known limitations

- The public corpus is two papers; it is a reproduction recipe, not a ranking.
- OCRmyPDF 17.14.2 English scan was still not re-run (carried from v0.1.5).
- MinerU 4.3.x remains unevaluated; 4.1.7 stays pinned.
- The external `doc-extract` descriptions are documented, not fixed: those files belong to other skill repositories.

See [`docs/benchmarks.md`](benchmarks.md), [`docs/decisions.md`](decisions.md), and [`docs/updating.md`](updating.md).
