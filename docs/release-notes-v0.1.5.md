# v0.1.5 — Pillow 13 Unification and Blocker Clearance

Released 2026-12-03.

This release moves the whole core profile onto one Pillow 13 environment and clears the
two blockers that had held MinerU and OCRmyPDF since v0.1.2. It does **not** change routing
goals, tool selection logic, or the MinerU pin.

## Changed

- **Docling 2.156.0** replaces 2.150.1. `pip check` is clean and `route.py --selftest` is 32/32. The 3 real-table pages still give `nopunct` CER 0.0000; the 5 full-text papers give identical CERs.
- **liteparse 2.21.5** replaces 2.19.0. Full-text `nopunct` CER improves on BERT (0.1398 → 0.1338) and ResNet (0.2287 → 0.2169), Cell becomes alignment-valid (0.0898, previously invalid), Nature Communications is unchanged, and PLOS rises slightly (0.1950 → 0.1984).
- **MarkItDown 0.1.10** replaces 0.1.9; bilingual demo CERs are unchanged.
- **OCRmyPDF 17.14.2** replaces 17.12.1. Chinese scan CER on `zh-scan.pdf` is 0.0708, down from 0.1012 on 17.12.1.
- **pdfplumber 0.11.11** replaces 0.11.10; real-table results are identical.
- **Pillow 13 environment.** `requirements-core.lock` now pins `gradio==6.33.0` and `pillow==13.0.0` explicitly. gradio 6.31 capped `pillow<13`, which blocked OCRmyPDF 17.14 (needs `pillow>=13`) and pdfplumber 0.11.11 (needs `Pillow>=13.0.0`). gradio 6.33 allows `pillow<14`, and MinerU only requires `gradio<7,>=6.21`, so one environment now holds everything.
- **Probe blocker text.** The stale OCRmyPDF blocker is removed and the MinerU entry now refers to `4.3.x`.
- **New gotchas.** `MINERU_HOME` inside a long path fails with `AF_UNIX path too long`; a direct `mineru parse` reports "no engine" while a managed server is still preloading, unless `--wait` is passed.

## Held

| Tool | Pinned | Why |
|---|---|---|
| MinerU | 4.1.7 | 4.3.0 is not evaluated. Its flash path now falls back to a layout model per page, and it adds a background update notice. |

## Verified

- `python3 -I scripts/validate.py`
- `python3 -I scripts/route.py --selftest` (32/32)
- `python3 -I scripts/check_pagemarkers.py` (isolated `MINERU_HOME`)
- `pip check` clean in the isolated venv (178 packages, Pillow 13.0.0, gradio 6.33.0, torch 2.15.0)
- Real-table benchmark: 3 pages, identical per-cell CER
- Full-text benchmark: 5 papers, Docling identical, liteparse as noted above
- Bilingual demo: identical CERs
- OCRmyPDF `zh-scan` recheck at 17.14.2: 0.0708

## Known limitations

- The table and full-text evidence still covers the same 3 table pages and 5 papers; it is not a general accuracy claim.
- The OCRmyPDF English scan was not re-run at 17.14.2.
- MinerU 4.3.x remains open.
- The private corpus and benchmark PDFs are not redistributed.

See [`docs/benchmarks.md`](benchmarks.md), [`docs/decisions.md`](decisions.md), and [`docs/updating.md`](updating.md).
