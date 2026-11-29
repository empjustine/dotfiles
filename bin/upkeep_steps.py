#!/usr/bin/env python3
"""upkeep_steps.py — run a serial argv list as one upkeep job (declarative POC).

Usage: upkeep_steps.py [--host HOST] --steps JSON

JSON is a non-empty list of steps. A step is either an argv list or an object
{"argv": [...], "allow_failure": false}. Steps run serially and stop at the
first failure, like repeated ExecStart= in a systemd Type=oneshot unit. One job
gets one process, one timeout (owned by the allocator/unit), and one log stream.

With --host the whole list runs in one SSH connection; the generated remote
body is built from already-validated argv arrays with shlex quoting, never from
a manifest string. The only deferred expansion is ${CREDENTIALS_DIRECTORY},
which systemd sets for a unit that declared LoadCredentialEncrypted=.
"""

from __future__ import annotations

import argparse
import json
import os
import shlex
import signal
import subprocess
import sys

DEFERRED = "CREDENTIALS_DIRECTORY"


def fail(message: str) -> None:
    print("upkeep-steps: " + message, file=sys.stderr)
    raise SystemExit(2)


def parse_steps(raw: str) -> list[tuple[list[str], bool]]:
    try:
        data = json.loads(raw)
    except json.JSONDecodeError as error:
        fail("bad --steps JSON: " + str(error))
    if not isinstance(data, list) or not data:
        fail("--steps must be a non-empty list")
    steps: list[tuple[list[str], bool]] = []
    for index, item in enumerate(data, 1):
        allow = False
        if isinstance(item, dict):
            unknown = set(item) - {"argv", "allow_failure"}
            if unknown:
                fail(f"step {index}: unknown fields: " + ", ".join(sorted(unknown)))
            argv = item.get("argv")
            if not isinstance(item.get("allow_failure", False), bool):
                fail(f"step {index}: allow_failure must be a boolean")
            allow = bool(item.get("allow_failure", False))
        else:
            argv = item
        if not isinstance(argv, list) or not argv:
            fail(f"step {index}: argv must be a non-empty list")
        if not all(isinstance(part, str) and part for part in argv):
            fail(f"step {index}: argv tokens must be non-empty strings")
        steps.append((list(argv), allow))
    return steps


def deferred_expand(argv: list[str]) -> list[str]:
    """Expand the one systemd-provided path variable; never a general shell."""
    token = "${" + DEFERRED + "}"
    if not any(token in part for part in argv):
        return argv
    directory = os.environ.get(DEFERRED)
    if not directory:
        fail("step refers to " + token + " but it is unset")
    return [part.replace(token, directory) for part in argv]


def remote_body(steps: list[tuple[list[str], bool]]) -> str:
    total = len(steps)
    lines = ["set -e"]
    for index, (argv, allow) in enumerate(steps, 1):
        label = f"step {index}/{total}: " + shlex.join(argv)
        lines.append("printf '%s\\n' " + shlex.quote(label) + " >&2")
        command = shlex.join(argv)
        if allow:
            lines.append(
                "if " + command + "; then :; else "
                "printf '%s\\n' " + shlex.quote(label + " failed (allowed)") + " >&2; fi"
            )
        else:
            lines.append(command)
    return "\n".join(lines) + "\n"


class Runner:
    def __init__(self) -> None:
        self.child: subprocess.Popen | None = None

    def forward(self, signum: int, _frame) -> None:
        if self.child is not None and self.child.poll() is None:
            try:
                os.killpg(self.child.pid, signum)
            except ProcessLookupError:
                pass
        raise SystemExit(128 + signum)

    def run(self, argv: list[str]) -> int:
        self.child = subprocess.Popen(
            argv, stdin=subprocess.DEVNULL, start_new_session=True,
        )
        return self.child.wait()


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--host", help="run the whole list in one SSH connection")
    parser.add_argument("--steps", required=True, help="JSON step list")
    args = parser.parse_args()

    steps = parse_steps(args.steps)
    steps = [(deferred_expand(argv), allow) for argv, allow in steps]
    total = len(steps)

    if args.host:
        body = remote_body(steps)
        command = [
            "ssh", "-o", "BatchMode=yes", "--", args.host,
            "sh -c " + shlex.quote(body),
        ]
        runner = Runner()
        signal.signal(signal.SIGTERM, runner.forward)
        signal.signal(signal.SIGINT, runner.forward)
        return runner.run(command)

    runner = Runner()
    signal.signal(signal.SIGTERM, runner.forward)
    signal.signal(signal.SIGINT, runner.forward)
    for index, (argv, allow) in enumerate(steps, 1):
        print(f"step {index}/{total}: " + shlex.join(argv), file=sys.stderr, flush=True)
        rc = runner.run(argv)
        if rc == 0:
            continue
        if allow:
            print(f"step {index}/{total} failed (allowed, exit {rc})",
                  file=sys.stderr, flush=True)
            continue
        return rc if rc >= 0 else 128 - rc
    return 0


if __name__ == "__main__":
    sys.exit(main())
