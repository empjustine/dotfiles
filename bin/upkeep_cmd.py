"""Shared command construction for the upkeep executors (DR-051, DR-052).

Both the marker-based runner and the transient systemd executor use this module
so a job means the same thing in every backend. A script is embedded as a
POSIX shell body; no manifest string is ever parsed by a shell.
"""

import hashlib
import re
import shlex
from pathlib import Path

_BAD_UNIT = re.compile(r"[^A-Za-z0-9:_.@-]+")


def unit_name(run_id: str, job: str, attempt: int) -> str:
    """A unique, systemd-safe transient unit name."""
    raw = f"upkeep-{run_id}-{job}-{attempt}"
    safe = _BAD_UNIT.sub("-", raw).strip("-")
    if len(safe) <= 80:
        return safe
    digest = hashlib.sha1(raw.encode()).hexdigest()[:8]
    return safe[:71].rstrip("-") + "-" + digest


def build_command(host: str | None, script: str | None, argv: list[str]) -> list[str]:
    """Return the local argv that actually executes a structured job."""
    if host:
        if script:
            body = Path(script).read_text()
            remote = "sh -c " + shlex.quote(body) + " -- " + shlex.join(argv)
            return ["ssh", "-o", "BatchMode=yes", "--", host, remote]
        if not argv:
            raise ValueError("remote job has no argv")
        return ["ssh", "-o", "BatchMode=yes", "--", host, shlex.join(argv)]
    if script:
        return ["sh", "-c", Path(script).read_text(), "--", *argv]
    if not argv:
        raise ValueError("local job has no argv")
    return list(argv)
