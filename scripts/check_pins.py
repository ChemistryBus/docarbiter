#!/usr/bin/env python3
"""Check that one version number lives in one place.

Sources compared:
  - requirements-core.lock    the core pin set (single source of truth)
  - registry.json             per-tool install strings
  - docs/install-routed-tools.md  user-facing install table
  - docs/tool-registry.md     the tested-version block

`scripts/doctor.sh` must read the lock instead of keeping its own copy; this
script fails when it sees a hardcoded `check_pkg <pkg> 1 <version>` line for a
core package.

Run:
    python3 -I scripts/check_pins.py
Exit: 0 when every source agrees, 1 otherwise.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LOCK = ROOT / "requirements-core.lock"
REGISTRY = ROOT / "registry.json"
INSTALL_DOC = ROOT / "docs" / "install-routed-tools.md"
TOOL_DOC = ROOT / "docs" / "tool-registry.md"
DOCTOR = ROOT / "scripts" / "doctor.sh"

PIN_LINE = re.compile(r"^([A-Za-z0-9_.-]+)==([0-9][^\s#]*)")
INSTALL_PIN = re.compile(r"pip install\s+([A-Za-z0-9_.-]+)==([0-9][^\s#]*)")
HARDCODED_DOCTOR = re.compile(r"^\s*check_pkg\s+([A-Za-z0-9_.-]+)\s+1\s+([0-9][^\s]*)", re.M)


def norm(name: str) -> str:
    return name.lower().replace("_", "-")


def parse_lock() -> dict[str, str]:
    pins: dict[str, str] = {}
    for raw in LOCK.read_text(encoding="utf-8").splitlines():
        match = PIN_LINE.match(raw.strip())
        if match:
            pins[norm(match.group(1))] = match.group(2)
    return pins


def parse_registry() -> tuple[dict[str, str], set[str]]:
    data = json.loads(REGISTRY.read_text(encoding="utf-8"))
    pins: dict[str, str] = {}
    core_ids: set[str] = set()
    for tool in data.get("tools", []):
        match = INSTALL_PIN.search(tool.get("install") or "")
        if not match:
            continue
        pkg = norm(match.group(1))
        pins[pkg] = match.group(2)
        if tool.get("tier") == "core":
            core_ids.add(pkg)
    return pins, core_ids


def collect_errors() -> list[str]:
    errors: list[str] = []
    lock = parse_lock()
    registry, core_ids = parse_registry()

    if not lock:
        errors.append(f"{LOCK.name}: no pins parsed")

    missing_in_lock = sorted(core_ids - set(lock))
    if missing_in_lock:
        errors.append(
            f"core tools pinned in registry.json but absent from {LOCK.name}: "
            + ", ".join(missing_in_lock)
        )

    for pkg in sorted(core_ids & set(lock)):
        if registry[pkg] != lock[pkg]:
            errors.append(
                f"registry.json {pkg}=={registry[pkg]} != {LOCK.name} {pkg}=={lock[pkg]}"
            )

    for pkg, ver in sorted(lock.items()):
        needle = f"{pkg}=={ver}"
        for doc in (INSTALL_DOC, TOOL_DOC):
            text = doc.read_text(encoding="utf-8")
            if f"pip install " in text and needle not in text and pkg in core_ids:
                errors.append(f"{doc.relative_to(ROOT)}: missing {needle}")

    doctor_text = DOCTOR.read_text(encoding="utf-8")
    if "requirements-core.lock" not in doctor_text:
        errors.append(f"{DOCTOR.relative_to(ROOT)}: does not read {LOCK.name}")
    for match in HARDCODED_DOCTOR.finditer(doctor_text):
        pkg = norm(match.group(1))
        if pkg in lock:
            errors.append(
                f"{DOCTOR.relative_to(ROOT)}: hardcoded {pkg}=={match.group(2)}; "
                f"read {LOCK.name} instead"
            )

    return errors


def main() -> int:
    try:
        errors = collect_errors()
    except (OSError, json.JSONDecodeError) as exc:
        print(f"FAIL: {exc}", file=sys.stderr)
        return 1
    if errors:
        print("FAIL: version pins disagree", file=sys.stderr)
        for error in errors:
            print(f"  - {error}", file=sys.stderr)
        return 1
    lock = parse_lock()
    print(f"OK: {LOCK.name} is the single source for {len(lock)} pins; "
          "registry, docs, and doctor agree")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
