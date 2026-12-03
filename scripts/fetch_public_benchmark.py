#!/usr/bin/env python3
"""Download a small public full-text benchmark corpus.

The PDFs and truth sources are fetched at run time from arXiv and ar5iv; this
repository does not redistribute them. That keeps the benchmark reproducible
for outside users without bundling third-party documents.

Usage:
    python3 -I scripts/fetch_public_benchmark.py
    python3 -I scripts/fetch_public_benchmark.py --papers resnet-cvpr2016

Then:
    python3 -I scripts/bench_fulltext.py --dir benchmarks/public/two-column

Files land as <stem>.pdf (the input) and <stem>.truth.html (ar5iv truth), the
same layout `bench_fulltext.py` already understands.
"""
from __future__ import annotations

import argparse
import sys
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEST = ROOT / "benchmarks" / "public" / "two-column"

# arXiv id -> file stem. Both are two-column papers already covered by the
# private benchmark, so an outside run is comparable with docs/benchmarks.md.
PAPERS = {
    "resnet-cvpr2016": "1512.03385",
    "bert-naacl2019": "1810.04805",
}
ARXIV_PDF = "https://arxiv.org/pdf/{id}"
AR5IV_HTML = "https://ar5iv.labs.arxiv.org/html/{id}"
UA = "docarbiter-public-benchmark/1.0"


def fetch(url: str, dest: Path, timeout: int) -> None:
    request = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        data = response.read()
    if not data:
        raise RuntimeError(f"empty response: {url}")
    dest.write_bytes(data)


def fetch_one(stem: str, arxiv_id: str, timeout: int, force: bool) -> bool:
    pdf = DEST / f"{stem}.pdf"
    truth = DEST / f"{stem}.truth.html"
    changed = False
    for dest, url in ((pdf, ARXIV_PDF.format(id=arxiv_id)),
                      (truth, AR5IV_HTML.format(id=arxiv_id))):
        if dest.exists() and not force:
            print(f"[fetch] exists: {dest.relative_to(ROOT)}")
            continue
        print(f"[fetch] {url} -> {dest.relative_to(ROOT)}")
        fetch(url, dest, timeout)
        changed = True
    return changed


def main() -> int:
    ap = argparse.ArgumentParser(description="Fetch the public full-text benchmark corpus.")
    ap.add_argument("--papers", default=",".join(PAPERS),
                    help=f"comma-separated stems; available: {', '.join(PAPERS)}")
    ap.add_argument("--timeout", type=int, default=120)
    ap.add_argument("--force", action="store_true", help="re-download existing files")
    args = ap.parse_args()

    wanted = [p.strip() for p in args.papers.split(",") if p.strip()]
    unknown = [p for p in wanted if p not in PAPERS]
    if unknown:
        print(f"unknown paper(s): {', '.join(unknown)}; available: {', '.join(PAPERS)}",
              file=sys.stderr)
        return 2

    DEST.mkdir(parents=True, exist_ok=True)
    failures = 0
    for stem in wanted:
        try:
            fetch_one(stem, PAPERS[stem], args.timeout, args.force)
        except (urllib.error.URLError, RuntimeError, OSError) as exc:
            failures += 1
            print(f"[fetch] FAILED {stem}: {exc}", file=sys.stderr)

    print(f"[fetch] done: {len(wanted) - failures}/{len(wanted)} papers in "
          f"{DEST.relative_to(ROOT)}")
    print("[fetch] next: python3 -I scripts/bench_fulltext.py "
          "--dir benchmarks/public/two-column")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
