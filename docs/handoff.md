# Handoff — docarbiter maintenance

Last updated: 2026-12-03 (v0.1.6).

## What this project is

`docarbiter` is a Chinese/English document-extraction **routing skill** over a curated
toolset. It does not implement extraction itself. It probes the input, chooses a tool,
and gives a fallback chain. The repository contains original docs, thin shells, wrappers,
fixtures, and install scripts; no upstream code or model weights.

- Repo: https://github.com/ChemistryBus/docarbiter
- Local repo: `$HOME/Documents/Claude/Document Extraction Skills/document-extraction-skills`
- Latest release: `v0.1.6 — Health-Check Accuracy and Reproducible Public Benchmarks`
- First release: `v0.1.0 — First Public Preview`
- Default branch: `main`; CI: `validate` on Ubuntu + macOS.

## User context

- The user is a PhD student who publishes tools he needed during his PhD.
- Highest-frequency harnesses: **Claude Code, ZCode, DSH**. MiniMax is tested; Codex is
  used but its large skill catalog is a known constraint.
- The user cares about not overstating accuracy. Real PDFs without independent answer keys
  are reported as agreement/coverage, never "accuracy".
- Release titles and version labels should be English. README default is Chinese
  (`README.md`); English is `README.en.md`.
- The user previously said not to create a GitHub profile README; ask before creating one.

## Current harness state

| Harness | Current shape | Status |
|---|---|---|
| Claude Code | `~/.claude/skills/docarbiter/SKILL.md` → local repo file symlink | full pass |
| DSH | `~/.dsh/skills/docarbiter/SKILL.md` → local repo file symlink | full pass |
| ZCode | `~/.zcode/skills/docarbiter/SKILL.md` → `~/.local/share/docarbiter/...` | full pass (top-level, zh/en) |
| MiniMax | `~/.agents/skills/docarbiter` → `~/.local/share/docarbiter/skills/docarbiter` (whole-dir symlink) | full pass (top-level, zh/en) |
| Codex | `~/.codex/skills/docarbiter/SKILL.md` regular file (`--skill-mode copy`) | conditional: explicit works; 600+ skills can hide descriptions; minimal set works |

`doctor.sh` now reports each harness's shape, whether it is the same source as this
checkout, whether the content matches, and whether the version is behind. Refresh a
`DIFFERS`/`DRIFT` copy with `install.sh --skill-mode copy --skills-dir ~/.codex/skills`;
another clone needs `git pull`.

Do not delete old `doc-extract` backups. They are outside the skill directories:
`~/.claude/skill-backups/`, `~/.dsh/skill-backups/`, `~/.agents/skill-backups/`.
One document-extraction router per harness.

## Updating

- Clone-based installs: `cd ~/.local/share/docarbiter && ./scripts/update.sh`, then start a
  new session/restart the app.
- Local-repo symlinks (Claude/DSH): `git pull --ff-only` in the local repo, then new session.
- Codex regular file: `git pull`, then copy the new `SKILL.md` into
  `~/.codex/skills/docarbiter/SKILL.md` (or `update.sh --force --skill-mode dir`).
- Full update details: `docs/updating.md`.

## Maintenance rules

1. Check `git status`, `git log -1`, `gh release list`, and `gh run list` before changing.
2. Run before every push:

   ```bash
   python3 -I scripts/validate.py
   python3 -I scripts/check_skill_consistency.py
   python3 -I scripts/check_skill_consistency.py --check-git
   python3 -I scripts/check_pins.py         # lock / registry / docs / doctor agree
   python3 -I scripts/route.py --selftest   # all pass; currently 32 checks
   python3 -I scripts/check_pagemarkers.py  # real MinerU page-marker regression; skips if MinerU is absent
   for f in bootstrap.sh scripts/*.sh scripts/wrappers/*.sh; do bash -n "$f"; done
   ```

   `check_skill_consistency.py` checks that every `--goal` and routed tool in
   `route.py` is documented in `SKILL.md`, that README versions match, and that
   camelot has not returned to the default chain. `--check-git` also fails when
   `SKILL.md` changed against `origin/main` without a version bump.

3. Push to `main` only when the change is ready; watch the Ubuntu + macOS CI matrix.
4. Patch release for install/docs/compatibility fixes (e.g. `v0.1.1`); do not move or
   delete published tags.
5. Public release/tag requires the user's explicit approval.
6. Never upload user documents; keep `benchmarks/private/` gitignored; do not add secrets,
   real user PDFs, or upstream code.
7. If a harness doesn't see the skill, check the install shape before reinstalling:
   MiniMax needs a whole-directory symlink; Codex uses a regular file copy
   (`--skill-mode copy`) and a smaller catalog; Claude/DSH/ZCode file symlinks work.
8. If a tool is missing, read `docs/install-routed-tools.md`, ask permission, then install
   the upstream package/tool. Do not silently clone arbitrary skill repositories.
9. The weekly `probe-upstream` workflow runs `check_updates.py` and opens/updates an issue
   labelled `upstream-probe` when a routed tool is behind. A pin change is a code change:
   read the release notes, re-run the benchmark suite, and update docs with the result.

**Skill version discipline:** when `skills/docarbiter/SKILL.md` changes, bump its
`version:` line and the README/README.en versions in the same commit, then run
`check_skill_consistency.py`. Refresh the Codex copy with
`install.sh --skill-mode copy --skills-dir ~/.codex/skills`; other clones need
`git pull`/`update.sh`. Harnesses load the skill only at the start of a new session.

## Current work (2026-11-11)

Fixed in this round:

- `route.py`: availability and generated commands share one entry point; RapidOCR path
  interpolation; pdfplumber passes the path as argv (no shell-quoting `NameError`);
  fallback tools are selected when the primary is missing; per-page sampling with
  `empty` / `scan` / `garbled` / `usable` / `mixed` / `probe-error`; sparse-text table
  goals; `--page` for page-specific commands.
- `mineru-doc`: respects `MINERU_HOME`; `--tier flash` skips the server; a missing engine
  configuration exits immediately instead of retrying 10 times; only recoverable states
  retry; the first diagnostic is preserved.
- `install.sh`: `~/.agents/skills` is detected first; paths are normalized; same-source
  old copies are backed up and normalized automatically; Codex uses `--skill-mode copy`;
  post-install self-check fails fast with a fix command.
- `doctor.sh`: includes `~/.agents/skills`; reports shape, same-source, content match,
  version drift, and catalog size per harness.
- `scripts/check_pagemarkers.py`: real MinerU regression for page order, blank-page
  preservation, and selected-page numbering (passes on the repository's 4-page fixture).
- `scripts/bench.py`: the misnamed `per_page.csv` is now `per_document.csv`.
- `scripts/bench_real_tables.py`: per-cell CER on three real, hand-checked tables.
  WS/T 578.1 p8 — pdfplumber default / Docling / MinerU all 0.0000 `nopunct` CER;
  GB 28050 p6 — Docling 0.0000, MinerU 0.1237, pdfplumber default 0.3010,
  pdfplumber `text` 0.9916; GB 2760 p13 — pdfplumber default / Docling 0.0000,
  MinerU 0.1071, pdfplumber `text` 0.9293 (4 multi-line cells interleaved).
  WS/T and GB 28050 truth was drafted from Docling and hand-checked, so their
  Docling zero is a ceiling check; GB 2760 truth was written from the rendered
  page. These are three pages only.
- `scripts/bench_fulltext.py`: full-text CER on five real two-column papers with
  independent truth (PMC JATS / ar5iv). BERT — Docling 0.0656, MinerU 0.0773,
  liteparse 0.1398, pdftotext 0.2108 `nopunct`; Cell Perspective — pdftotext
  0.0349, MinerU 0.0953, Docling 0.1099; ResNet — MinerU 0.1214, Docling
  0.1537, liteparse 0.2287, pdftotext 0.4212; Nature Communications — Docling
  0.1209, liteparse 0.1259, MinerU 0.1322, pdftotext 0.1733; PLOS Computational
  Biology — Docling 0.1586, liteparse 0.1950, pdftotext 0.1976, MinerU 0.2552.
  Docling is the most consistent; MinerU is worst on the equation/table-heavy
  PLOS paper. Cell/Nature Communications/PLOS coverage is 1.08–1.30 because their
  output includes extra figure/SI text. Nature 2024 MoTrPAC was downloaded and
  tested but excluded: its Methods/Extended Data exceed the main-body scope, so
  all tools fail alignment. These are five papers only.
- v0.1.6 (2026-12-03): doctor reads versions from `requirements-core.lock`
  (v0.1.5 left hardcoded expectations, so a correct install showed five false
  WARNs; gradio/pillow were unchecked). Catalog counting now reports top and
  recursive and judges on recursive. `check_pins.py` guards the three version
  sources; `install.sh` runs `pip check` and detects PEP 668; `--venv` is
  opt-in. Public arXiv/ar5iv benchmark fetcher added. SKILL.md liteparse
  --help claim corrected.
- v0.1.5 (2026-12-03): Docling 2.156.0, liteparse 2.21.5, MarkItDown 0.1.10,
  OCRmyPDF 17.14.2, pdfplumber 0.11.11. The OCRmyPDF blocker was gradio 6.31's
  `pillow<13`, not MinerU; gradio 6.33 allows `pillow<14`, so Pillow 13 now hosts
  all of them (`pip check` clean, selftest 32/32, page markers PASS, table CER
  identical, Docling full-text CER identical, liteparse slightly better).
  MinerU stays at 4.1.7; 4.3.0 is not evaluated yet.
- Core update evaluation (2026-11-17): Docling 2.150.1 and liteparse 2.19.0 are
  safe (no table/full-text regression); MinerU 4.2.x flash works but the isolated
  server/engine path is not validated; OCRmyPDF 17.14.x is blocked by a Pillow
  conflict with MinerU's gradio. Recommendation: update Docling and liteparse for
  v0.1.4; hold MinerU and OCRmyPDF.
- `mineru-doc` now classifies MinerU 4.2.1's comma-form "No basic, standard, or
  advanced engine available" as a config error and exits 3 instead of retrying.
- English README install prompt; user-facing docs translated to English.

Still open:

- Per-cell CER on the remaining real tables and other editions (WS/T p8,
  GB 28050 p6, and GB 2760 p13 are done).
- Full-text CER on more papers and layouts (BERT, Cell Perspective, ResNet,
  Nature Communications, and PLOS Computational Biology are done; the Cell /
  Nature Communications / PLOS figure-text caveat still needs a cleaner scope,
  and the Nature flagship needs a full-article scope).
- MinerU 4.3.x evaluation (per-page layout fallback in flash, background update
  notice); 4.1.7 remains the validated pin.
- OCRmyPDF 17.14's new RapidOCR engine (`--ocr-engine rapidocr`) is not benchmarked
  against Tesseract `chi_sim` yet.
- True vertical text; all tools are weak.
- `extra` tools (PaddleOCR/Marker/Unstructured/olmOCR) not fully benchmarked.
- Mixed-document detection is implemented, but end-to-end OCR recall on mixed documents
  still needs a real-document benchmark.
- Keep the current claim boundary: structural/spot-check results are not "accuracy",
  and two-page per-cell CER or two-paper full-text CER is not a general accuracy claim.

Deferred from the harness feedback:

- A `harnesses` section in `registry.json` as the single source of truth for skill
  directories, expected shapes, and status. The mapping is currently repeated in
  `install.sh`, `doctor.sh`, and the docs; consolidating it is the next cleanup.
- Updating the `doc-extract` references inside `~/.agents/skills/mineru/SKILL.md` and
  `~/.agents/skills/docling/SKILL.md`. Those are separate skill repositories and were
  intentionally not modified.

## Useful entry points

- `README.md` / `README.en.md`: user-facing overview.
- `docs/updating.md`: update matrix.
- `registry.json` → `harnesses`: the single source of truth for skill directories and install shapes; `install.sh` and `doctor.sh` read it through `scripts/harness_registry.py`.
- `docs/harness-integration.md`: per-harness install/switch/test cards.
- `docs/p4-other-harnesses.md`: harness test history.
- `docs/policy.md`, `docs/benchmarks.md`: routing and benchmark evidence.
- `docs/install-routed-tools.md`: upstream links and install commands.
- `scripts/update.sh`, `bootstrap.sh`: update/install commands.
- `scripts/check_pagemarkers.py`: real MinerU page-structure regression (skips without MinerU).
- `scripts/bench_real_tables.py`: real-table per-cell CER (private PDFs/truth, gitignored; CI only py_compiles it).
- `scripts/bench_fulltext.py`: real two-column full-text CER (PMC JATS / ar5iv truth; private inputs; CI only py_compiles it).
- `scripts/check_updates.py`: upstream probe; the weekly `probe-upstream` workflow opens/updates an issue when a routed tool is behind.
