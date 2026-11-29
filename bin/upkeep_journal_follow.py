#!/usr/bin/env python3
"""Follow one transient user unit's journal only while the unit is alive (DR-052).

Usage: upkeep-journal-follow.py [--settle SECONDS] UNIT

The follower replays the unit's existing entries, follows new ones, and exits
shortly after the unit goes inactive. It never owns the unit: the executor does.
"""

import argparse
import shutil
import subprocess
import sys
import time


# The unit is transient: this loop only decides when to stop following, so
# a coarse tick is enough and keeps the follower off the CPU.
POLL_SECONDS = 2.0


def is_active(unit: str) -> bool:
    try:
        result = subprocess.run(
            ["systemctl", "--user", "is-active", "--quiet", unit],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    return result.returncode == 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--settle", type=float, default=1.0)
    parser.add_argument("unit")
    args = parser.parse_args()

    if shutil.which("journalctl") is None or shutil.which("systemctl") is None:
        print("journalctl/systemctl unavailable", file=sys.stderr)
        return 2

    follower = subprocess.Popen([
        "journalctl", "--user", "-u", args.unit, "--follow", "--no-tail",
        "--no-pager", "-o", "short-iso",
    ])
    try:
        while follower.poll() is None and is_active(args.unit):
            time.sleep(POLL_SECONDS)
        if follower.poll() is None:
            time.sleep(max(0.0, args.settle))
    except KeyboardInterrupt:
        pass
    finally:
        if follower.poll() is None:
            follower.terminate()
            try:
                follower.wait(timeout=2)
            except subprocess.TimeoutExpired:
                follower.kill()
                follower.wait()
    return 0


if __name__ == "__main__":
    sys.exit(main())
