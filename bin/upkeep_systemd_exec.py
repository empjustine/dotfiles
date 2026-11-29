#!/usr/bin/env python3
"""Run one prepared argv as a transient systemd user unit (DR-052).

Usage: upkeep-systemd-exec.py [--timeout SECONDS] [--credential ID SOURCE ...] UNIT [-- ARGV...]

This is a leaf executor: it knows nothing about upkeep jobs, only how to start
one unit, cap its runtime, pass through session variables and propagate the
service exit status. The scheduler composes it with the shared command builder
and the journal follower pane.
"""

import argparse
import os
import shutil
import subprocess
import sys

PASSTHROUGH = (
    "SSH_AUTH_SOCK", "DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY",
    "DBUS_SESSION_BUS_ADDRESS",
)


def systemd_ready() -> bool:
    if shutil.which("systemd-run") is None or shutil.which("systemctl") is None:
        return False
    try:
        result = subprocess.run(
            ["systemctl", "--user", "is-active", "default.target"],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    return result.returncode == 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--timeout", type=int, default=3600)
    parser.add_argument("--check", action="store_true", help="exit 0 when a user bus is available")
    parser.add_argument(
        "--credential", action="append", nargs=2, metavar=("ID", "SOURCE"),
        default=[], help="encrypted credential to load into the unit",
    )
    parser.add_argument("unit", nargs="?")
    parser.add_argument("argv", nargs=argparse.REMAINDER)
    args = parser.parse_args()

    if args.check:
        ready = systemd_ready()
        print("yes" if ready else "no")
        return 0 if ready else 1
    if not args.unit:
        parser.error("UNIT is required unless --check is used")
    if not args.argv:
        parser.error("no command argv")
    if not systemd_ready():
        print("systemd user bus unavailable", file=sys.stderr)
        return 2

    command = [
        "systemd-run", "--user", "--quiet", "--collect", "--wait",
        "--unit=" + args.unit,
        "--property=RuntimeMaxSec=" + str(args.timeout),
    ]
    for credential_id, source in args.credential:
        if not credential_id or any(char in credential_id for char in ":/\n"):
            parser.error("bad credential id: " + repr(credential_id))
        command.append("--property=LoadCredentialEncrypted=" + credential_id + ":" + source)
    for name in PASSTHROUGH:
        if name in os.environ:
            command.append("--setenv=" + name + "=" + os.environ[name])
    command += ["--", *args.argv]
    return subprocess.call(command)


if __name__ == "__main__":
    sys.exit(main())
