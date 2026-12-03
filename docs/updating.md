# Updating docarbiter and installed skills

Skills are loaded when a harness starts a session. Updating files on disk does **not**
change the current conversation; start a new session (or restart the app) after updating.

## Update docarbiter

If the repository is the clone used by the skill:

```bash
cd ~/.local/share/docarbiter
./scripts/update.sh
```

`update.sh` does:

1. `git pull --ff-only`;
2. re-runs `install.sh --skills-only` to refresh the skill link and wrappers.

Pass installer flags if needed:

```bash
./scripts/update.sh --force --skill-mode dir
./scripts/update.sh --force --skill-mode copy --skills-dir ~/.codex/skills
```

`install.sh --skill-mode auto` now refreshes each known directory in its expected shape:
`~/.agents/skills` gets a whole-directory symlink, `~/.codex/skills` gets a real
`SKILL.md` copy, and Claude Code / DSH / ZCode keep a file symlink. A same-source old copy
is backed up and normalized automatically; `update.sh` is therefore idempotent.

If you installed from a different clone, run the same command in that clone:

```bash
cd /path/to/docarbiter
git pull --ff-only
./scripts/install.sh --skills-only --skills-dir ~/.claude/skills
```

## How each harness updates

| Harness | Installed shape | Update | Reload |
|---|---|---|---|
| MiniMax | `~/.agents/skills/docarbiter` → whole-directory symlink | `git pull` in the target repo | new session (no app restart required) |
| ZCode | `~/.zcode/skills/docarbiter/SKILL.md` → file symlink | `git pull` in the target repo | restart app / new session |
| Claude Code | `~/.claude/skills/docarbiter/SKILL.md` → file symlink | `git pull` in the target repo | new session |
| DSH | `~/.dsh/skills/docarbiter/SKILL.md` → file symlink | `git pull` in the target repo | new headless/session |
| Codex | `~/.codex/skills/docarbiter/SKILL.md` → **regular file copy** | `git pull`, then run the installer with `--skill-mode copy` (backs up and refreshes) | new session |

Codex copy refresh:

```bash
./scripts/install.sh --skills-only --skill-mode copy --skills-dir ~/.codex/skills
# or, if you prefer a manual copy:
cp /path/to/docarbiter/skills/docarbiter/SKILL.md ~/.codex/skills/docarbiter/SKILL.md
```

`doctor.sh` compares a regular-file copy byte-for-byte with this checkout and reports it
as `DRIFT` when it is stale. `install.sh` always backs up the old file as
`SKILL.md.bak.<timestamp>` before replacing it.

Find where a link points:

```bash
readlink ~/.agents/skills/docarbiter
readlink ~/.zcode/skills/docarbiter/SKILL.md
readlink ~/.claude/skills/docarbiter/SKILL.md
readlink ~/.dsh/skills/docarbiter/SKILL.md
```

## How to know an update exists

For docarbiter:

```bash
cd ~/.local/share/docarbiter
git fetch origin
git log --oneline HEAD..origin/main
gh release list --repo ChemistryBus/docarbiter
```

Or watch **Releases** / **Commits** on GitHub. The README and `CHANGELOG`-style
release notes state the current version.

For other installed skills, each skill has its own upstream repository. There is no
universal updater: check the skill's `SKILL.md` / upstream URL, then `git pull` (or
reinstall) in that project. Do not update a skill merely because the harness catalog
shows a new version; read its release notes first.

## Upstream probe (fixed mechanism)

`scripts/check_updates.py` compares:

- docarbiter: local HEAD vs `origin/main` vs the latest GitHub release;
- routed Python tools: installed version vs `registry.json` pin vs latest PyPI;
- upstream GitHub releases for the same repositories.

Run it manually:

```bash
python3 -I scripts/check_updates.py --format markdown --exit-code
```

The weekly `probe-upstream` GitHub Actions workflow (Mondays 03:17 UTC) runs the same
probe and opens or updates an issue labelled `upstream-probe` when anything is behind.
It never installs or upgrades anything.

Before changing a pin, treat it as a code change: read the release notes, run
`validate.py`, `route.py --selftest`, `check_pagemarkers.py`, and the real-table /
full-text benchmarks, then update the pin and docs together. A `pinned-behind` result
is a prompt to evaluate, not an instruction to upgrade.

As of 2026-12-03, the evaluation found:

- **Docling 2.156.0 is safe** (no regression on 3 table pages or 5 full-text papers);
- **liteparse 2.21.5 is safe** (slightly better on BERT/ResNet/Cell);
- **MarkItDown 0.1.10 and pdfplumber 0.11.11 are safe** (identical demo/table results);
- **OCRmyPDF 17.14.2 now coexists with MinerU**: the blocker was gradio 6.31's
  `pillow<13`; gradio 6.33 allows `pillow<14`, so Pillow 13 hosts both;
- **MinerU 4.3.x is not evaluated**; 4.1.7 remains the pin.

After pulling a commit that changes `requirements-core.lock`, run
`./scripts/install.sh --profile core` to install the new pins. `update.sh` only
refreshes the skill and wrappers; it never installs Python packages.

On Python installations protected by PEP 668 (Homebrew Python 3.12+ and many
distributions), a direct `pip install` fails. Use the opt-in isolated venv:

```bash
./scripts/install.sh --profile core --venv
export PATH="$HOME/.local/share/docarbiter/.venv/bin:$PATH"   # add to your shell profile
```

`DOCARBITER_VENV` overrides the venv path. The default install location is
unchanged, so existing setups keep working.

## Lock upgrade SOP

1. The weekly probe reports a tool as `pinned-behind`; read its release notes.
2. Install the candidate pin **in an isolated venv only** (never the working
   environment): `python3 -m venv /tmp/candidate && /tmp/candidate/bin/pip install ...`.
3. Run `pip check` in that venv before anything else. A conflict here stops the
   evaluation; do not "fix" it by downgrading an unrelated tool.
4. Run `validate.py`, `check_skill_consistency.py`, `route.py --selftest`,
   `check_pagemarkers.py`, and a benchmark sample (three table pages / five
   papers, or one representative page for a small change).
5. Only then edit `requirements-core.lock` and `registry.json` together, and run
   `python3 -I scripts/check_pins.py` to prove the versions agree.
6. Record the evidence in `docs/decisions.md` and ship it in the next patch
   release. `doctor.sh` reads the lock, so it needs no separate version edit.

See `docs/decisions.md` → "Core tool update evaluation" before changing these pins.

## Skill version discipline

`SKILL.md` is executable policy: changing it changes routing. When it changes:

1. bump the frontmatter `version:` and the README / README.en versions;
2. run `python3 -I scripts/check_skill_consistency.py` (and `--check-git` before push);
3. refresh the Codex copy with `install.sh --skill-mode copy --skills-dir ~/.codex/skills`;
4. start a new session in every harness (Claude/DSH/ZCode/MiniMax); Codex needs the copy
   refresh first.

`check_skill_consistency.py` fails when a `--goal` or routed tool exists in `route.py` but
not in `SKILL.md`, when README versions differ, or when `SKILL.md` changed against
`origin/main` without a version bump.

## After updating

```bash
./scripts/doctor.sh --check-conflicts
```

- Keep exactly one document-extraction router per harness.
- `doctor.sh` now reports each harness's shape (`dir-symlink` / `file-symlink` /
  `real-copy`), whether it is the same source as this checkout, whether its content
  matches, and whether its version is behind. `DIFFERS` or `DRIFT` means that copy needs
  a refresh: run the installer for that directory, or `git pull` in the other clone.
- Restart/new session; old sessions keep the old skill content. MiniMax re-scans on a new
  session and does not need an app restart.
- If a harness still does not see the updated skill, check `--skill-mode`:
  - MiniMax: whole-directory symlink;
  - Codex: regular file or directory symlink, plus a small enough skill catalog;
  - Claude/DSH/ZCode: file symlink is fine.
