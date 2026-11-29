"""Typed preconditions for upkeep jobs (declarative-upkeep POC).

A job may declare an `assert` list. Each entry is a check that must pass before
the job starts; a failing check is loud (the job is failed, its descendants are
skipped, no retry is consumed). This mirrors systemd's Assert= semantics rather
than its Condition= semantics: the proof of concept has no "skip as success"
form yet.

Accepted spellings (both are normalized to a Check):

    {"type": "path_is_mount_point", "path": "/var/mnt/quadronegro"}
    {"path_is_mount_point": "/var/mnt/quadronegro"}

The check set is deliberately small. Add a new kind only when an idempotent
verb cannot express the same guard.
"""

from __future__ import annotations

import os
import shutil
from dataclasses import dataclass
from pathlib import Path
from typing import Callable, Mapping

# kind -> the single argument it carries. This is the whole set: a new
# kind needs one entry here and one branch in evaluate().
FIELDS = {
    "path_exists": "path",
    "path_is_dir": "path",
    "path_is_mount_point": "path",
    "command_exists": "name",
    "block_device_exists": "uuid",
    "credential_present": "id",
    "env_present": "name",
}


@dataclass(frozen=True)
class Check:
    kind: str
    value: str

    def label(self) -> str:
        return f"{self.kind}({self.value})"


def normalize(raw, label: str, expand: Callable[[str], str]) -> list[Check]:
    """Validate and expand a manifest assert list."""
    if raw is None:
        return []
    if isinstance(raw, dict):
        items = [raw]
    elif isinstance(raw, list):
        items = raw
    else:
        raise ValueError(label + ": assert must be an object or list")
    checks: list[Check] = []
    for index, item in enumerate(items, 1):
        if not isinstance(item, dict):
            raise ValueError(f"{label}: assert {index} must be an object")
        if "type" in item:
            kind = item["type"]
            field = FIELDS.get(kind)
            if field is None:
                raise ValueError(f"{label}: assert {index} has unknown type {kind!r}")
            unknown = set(item) - {"type", field}
            if unknown:
                raise ValueError(f"{label}: assert {index} has unknown fields: "
                                 + ", ".join(sorted(unknown)))
            if field not in item:
                raise ValueError(f"{label}: assert {index} is missing {field!r}")
            value = item[field]
        else:
            if len(item) != 1:
                raise ValueError(f"{label}: assert {index} needs exactly one check")
            kind, value = next(iter(item.items()))
            if kind not in FIELDS:
                raise ValueError(f"{label}: assert {index} has unknown type {kind!r}")
        if not isinstance(value, str) or not value:
            raise ValueError(f"{label}: assert {index} needs a non-empty string")
        checks.append(Check(kind=kind, value=expand(value)))
    return checks


def evaluate(checks: list[Check], credentials: Mapping[str, str]) -> list[str]:
    """Return human-readable failures; an empty list means every check passed."""
    problems: list[str] = []
    for check in checks:
        kind, value = check.kind, check.value
        if kind == "path_exists":
            ok = os.path.exists(value)
        elif kind == "path_is_dir":
            ok = os.path.isdir(value)
        elif kind == "path_is_mount_point":
            ok = os.path.ismount(value)
        elif kind == "command_exists":
            ok = shutil.which(value) is not None
        elif kind == "block_device_exists":
            device = value if value.startswith("/") else "/dev/disk/by-uuid/" + value
            ok = Path(device).exists()
        elif kind == "credential_present":
            source = credentials.get(value)
            ok = source is not None and os.path.exists(source)
        elif kind == "env_present":
            ok = value in os.environ
        else:  # normalize() never produces this
            raise ValueError("unknown assert kind " + kind)
        if not ok:
            problems.append(check.label() + " failed")
    return problems
