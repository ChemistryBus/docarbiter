# Public benchmark corpus (downloaded, not redistributed)

The private corpus under `benchmarks/private/` cannot be shared: it contains
user documents and standards. This folder is the reproducible public counterpart.

Nothing here is committed. `scripts/fetch_public_benchmark.py` downloads the
PDFs from arXiv and the independent truth source (ar5iv HTML) at run time, so
outside users can reproduce the two-column numbers without this repository
distributing third-party documents.

```bash
python3 -I scripts/fetch_public_benchmark.py
python3 -I scripts/bench_fulltext.py --dir benchmarks/public/two-column
```

Papers:

| Stem | Source | Notes |
|---|---|---|
| `resnet-cvpr2016` | arXiv:1512.03385 | ResNet, CVPR 2016; two-column |
| `bert-naacl2019` | arXiv:1810.04805 | BERT, NAACL 2019; two-column |

The truth is the ar5iv HTML rendering, not tool output, so the CER is against an
independent source. These are the same two papers used in the private
benchmark, so results are directly comparable with `docs/benchmarks.md`.

Downloaded files stay out of git via `.gitignore` (`benchmarks/public/two-column/`).
Respect arXiv's terms of use when re-running; do not redistribute the PDFs from
this repository.
