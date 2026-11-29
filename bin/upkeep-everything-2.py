#!/usr/bin/env python3
"""upkeep-everything-2 — structured DAG runner for maintenance jobs (DR-049, DR-051).

The graph, weighted capacities and argv live in config/upkeep/jobs.json. Entries
with hosts:[...] are expanded into one concrete job per full SSH host before
the graph is validated. Jobs with a host are executed over ssh; jobs with a
script pipe a local POSIX script to sh -s on that host. Failures release their
tokens, get a new FIFO ticket plus a retry delay, and are considered again only
after jobs already queued on their resources (DR-051).

A scheduler that is idle (jobs pending, nothing running, nothing can start) is a
gate or a bug, never silence: it prints why each pending job is retained, repeats
every UPKEEP_IDLE_INTERVAL seconds (default 60), and gives up with exit code 2
after UPKEEP_IDLE_LIMIT seconds (default 180).
"""

import argparse
import itertools
import json
import os
import re
import shlex
import shutil
import signal
import subprocess
import sys
import time
from collections import defaultdict, deque
from dataclasses import dataclass
from pathlib import Path

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from upkeep_asserts import Check, evaluate, normalize as normalize_asserts  # noqa: E402
from upkeep_cmd import build_command, unit_name  # noqa: E402
from upkeep_systemd_exec import systemd_ready  # noqa: E402

DOTFILES = Path(os.environ.get("DOTFILES", str(Path.home() / "dotfiles")))
RUNTIME = os.environ.get("XDG_RUNTIME_DIR")
STATE = (
    Path(RUNTIME) / "bgterm"
    if RUNTIME
    else Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local/state"))) / "bgterm"
)
RUNNER = DOTFILES / "bin/upkeep-run-one"
STEPS = DOTFILES / "bin/upkeep_steps.py"
EXECUTOR = DOTFILES / "bin/upkeep_systemd_exec.py"
FOLLOWER = DOTFILES / "bin/upkeep_journal_follow.py"
SOCKET = "bgtmux"
SESSION = "jobs"
NAME = re.compile(r"[A-Za-z_][A-Za-z0-9_]*\Z")
CREDENTIAL_ID = re.compile(r"[A-Za-z0-9_.-]+\Z")
ALLOWED = {
    "name", "hosts", "host", "resources", "after",
    "argv", "allow_failure", "script", "timeout", "retries",
    "assert", "credentials", "phase",
}
# Fields that used to exist. Naming the replacement is worth more than the
# generic unknown-field error, and this file is still a proof of concept whose
# manifests are hand-edited.
MIGRATIONS = {
    "command": "'argv', a list of argv lists",
    "steps": "'argv', a list of argv lists, plus 'allow_failure' with step numbers",
}
PHASES = {"boot", "maintenance", "shutdown"}
DEFERRED = {"CREDENTIALS_DIRECTORY"}


def seconds(variable: str, default: float) -> float:
    """Read a duration from the environment, tolerating junk."""
    try:
        return max(0.0, float(os.environ.get(variable, default)))
    except (TypeError, ValueError):
        return default


# How often, and for how long, an idle scheduler explains itself.
IDLE_INTERVAL = seconds("UPKEEP_IDLE_INTERVAL", 60.0)
IDLE_LIMIT = seconds("UPKEEP_IDLE_LIMIT", 180.0)


@dataclass
class Job:
    name: str
    resources: dict[str, int]
    after: list[str]
    host: str | None
    script: str | None
    argv: list[list[str]]
    allow_failure: list[int]
    asserts: list[Check]
    credentials: dict[str, str]
    phase: str | None
    timeout: int
    retries: int
    depth: int = 0

    @property
    def serial(self) -> bool:
        """True when the job needs the step runner rather than one bare exec."""
        return len(self.argv) > 1 or bool(self.allow_failure)


def expand(value: str, variables: dict[str, str]) -> str:
    """Substitute ${NAME}; $$ is a literal dollar; any other $ is an error."""
    out: list[str] = []
    i = 0
    while i < len(value):
        char = value[i]
        if char != "$":
            out.append(char)  # '~' is deliberately just a character
            i += 1
            continue
        if value.startswith("$$", i):
            out.append("$")
            i += 2
            continue
        if value.startswith("$" + "{", i):
            end = value.find("}", i + 2)
            if end < 0:
                raise ValueError("unpaired $: no closing brace in " + repr(value))
            name = value[i + 2:end]
            if not NAME.fullmatch(name):
                raise ValueError("malformed expansion $" + "{" + name + "} in " + repr(value))
            if name not in variables:
                if name in DEFERRED:
                    out.append(value[i:end + 1])
                    i = end + 1
                    continue
                raise ValueError("unknown expansion $" + "{" + name + "} in " + repr(value))
            replacement = variables[name]
            if "\x00" in replacement:
                raise ValueError("NUL in expansion $" + "{" + name + "}")
            out.append(replacement)
            i = end + 1
            continue
        raise ValueError("unpaired $ at offset " + str(i) + " in " + repr(value))
    return "".join(out)


def env_variables() -> dict[str, str]:
    variables = {"DOTFILES": str(DOTFILES), "HOME": str(Path.home())}
    for name in ("XDG_RUNTIME_DIR", "XDG_STATE_HOME"):
        if name in os.environ:
            variables[name] = os.environ[name]
    return variables


def normalize_resources(raw, variables: dict[str, str], label: str) -> dict[str, int]:
    if isinstance(raw, dict):
        items = [(expand(str(key), variables), value) for key, value in raw.items()]
    elif isinstance(raw, list):
        items = [(expand(str(item), variables), 1) for item in raw]
    else:
        raise ValueError(label + ": resources must be an object or list")
    weights: dict[str, int] = {}
    for name, value in items:
        if not name:
            raise ValueError(label + ": empty resource name")
        if name.startswith("host:"):
            raise ValueError(label + ": declare 'host', not " + name)
        try:
            weight = int(value)
        except (TypeError, ValueError):
            raise ValueError(label + ": bad weight for " + name) from None
        if weight < 1:
            raise ValueError(label + ": weight for " + name + " must be positive")
        weights[name] = weights.get(name, 0) + weight
    return weights


def normalize_credentials(raw, variables: dict[str, str], label: str) -> dict[str, str]:
    if raw is None:
        return {}
    if not isinstance(raw, dict):
        raise ValueError(label + ": credentials must be an object")
    credentials: dict[str, str] = {}
    for key, value in raw.items():
        credential_id = expand(str(key), variables)
        if not CREDENTIAL_ID.fullmatch(credential_id) or credential_id in (".", ".."):
            raise ValueError(label + ": bad credential id " + repr(credential_id))
        if not isinstance(value, str) or not value:
            raise ValueError(label + ": credential " + credential_id + " needs a source path")
        source = expand(value, variables)
        credentials[credential_id] = source
    return credentials


def normalize_argv(raw, variables: dict[str, str], label: str) -> list[list[str]]:
    """Every job body is a list of argv lists; one inner list is one exec."""
    if not isinstance(raw, list) or not raw:
        raise ValueError(label + ": argv must be a non-empty list of argv lists")
    commands: list[list[str]] = []
    for index, command in enumerate(raw, 1):
        if not isinstance(command, list) or not command:
            raise ValueError(label + f": argv {index} must be a non-empty list")
        argv: list[str] = []
        for part in command:
            if not isinstance(part, str):
                raise ValueError(label + f": argv {index} entries must be strings")
            token = expand(part, variables)
            if not token:
                raise ValueError(label + f": argv {index} has an empty entry")
            argv.append(token)
        commands.append(argv)
    return commands


def normalize_allow_failure(raw, count: int, label: str) -> list[int]:
    """1-based step numbers that may fail without failing the job."""
    if raw is None:
        return []
    if not isinstance(raw, list):
        raise ValueError(label + ": allow_failure must be a list of step numbers")
    tolerated: list[int] = []
    for value in raw:
        if isinstance(value, bool) or not isinstance(value, int):
            raise ValueError(label + ": allow_failure entries must be integers")
        if not 1 <= value <= count:
            raise ValueError(label + f": allow_failure names step {value}, "
                                    f"but there are {count}")
        if value in tolerated:
            raise ValueError(label + f": allow_failure names step {value} twice")
        tolerated.append(value)
    return sorted(tolerated)


def fanout(raw, env: dict[str, str]) -> list[dict]:
    if not isinstance(raw, dict):
        raise ValueError("job entries must be objects")
    for legacy, replacement in MIGRATIONS.items():
        if legacy in raw:
            raise ValueError(f"legacy '{legacy}' field; use {replacement}")
    unknown = set(raw) - ALLOWED
    if unknown:
        raise ValueError("unknown job fields: " + ", ".join(sorted(unknown)))
    hosts = raw.get("hosts")
    if hosts is None:
        return [dict(raw)]
    if "host" in raw:
        raise ValueError(str(raw.get("name")) + ": both host and hosts")
    if isinstance(hosts, str):
        hosts = [hosts]
    if not isinstance(hosts, list) or not hosts:
        raise ValueError(str(raw.get("name")) + ": hosts must be a non-empty list")
    result = []
    for item in hosts:
        host = expand(str(item), env)
        if not host or host.startswith("-") or any(char.isspace() for char in host):
            raise ValueError("invalid ssh host: " + repr(host))
        concrete = dict(raw)
        concrete.pop("hosts")
        concrete["host"] = host
        result.append(concrete)
    return result


def load(manifest: Path) -> tuple[list[Job], dict[str, int]]:
    doc = json.loads(manifest.read_text())
    env = env_variables()
    defaults_raw = doc.get("defaults", {})
    unknown_defaults = set(defaults_raw) - {"timeout", "retries"}
    if unknown_defaults:
        raise ValueError("unknown defaults: " + ", ".join(sorted(unknown_defaults)))
    defaults = {
        "timeout": int(defaults_raw.get("timeout", 3600)),
        "retries": int(defaults_raw.get("retries", 0)),
    }
    if defaults["timeout"] < 1 or defaults["retries"] < 0:
        raise ValueError("timeout must be positive and retries non-negative")
    capacities: dict[str, int] = {}
    for name, value in doc["resources"].items():
        if name.startswith("host:"):
            raise ValueError("host tokens are derived, not declared: " + name)
        capacity = int(value)
        if capacity < 1:
            raise ValueError("bad capacity for " + name)
        capacities[name] = capacity

    jobs: list[Job] = []
    for raw in doc["jobs"]:
        for item in fanout(raw, env):
            variables = dict(env)
            if "host" in item:
                variables["host"] = item["host"]
            name = expand(str(item["name"]), variables)
            if not name:
                raise ValueError("empty job name")
            after = [expand(str(dep), variables) for dep in item.get("after", [])]
            host = expand(str(item["host"]), variables) if "host" in item else None
            script = expand(str(item["script"]), variables) if "script" in item else None
            argv = normalize_argv(item["argv"], variables, name) if "argv" in item else []
            allow_failure = normalize_allow_failure(item.get("allow_failure"), len(argv), name)
            if script and argv:
                raise ValueError(name + ": script cannot be combined with argv")
            asserts = normalize_asserts(item.get("assert"), name, lambda value: expand(value, variables))
            credentials = normalize_credentials(item.get("credentials"), variables, name)
            if credentials and host:
                raise ValueError(name + ": credentials are local to a unit and cannot be used with host")
            phase = item.get("phase")
            if phase is not None and phase not in PHASES:
                raise ValueError(name + ": phase must be one of " + ", ".join(sorted(PHASES)))
            resources = normalize_resources(item.get("resources", {}), variables, name)
            if host:
                token = "host:" + host
                capacities.setdefault(token, 1)
                if capacities[token] != 1:
                    raise ValueError(name + ": host token capacity must be 1")
                resources[token] = 1
            if script and not Path(script).is_file():
                raise ValueError(name + ": missing script " + script)
            if not (argv or script):
                raise ValueError(name + ": no argv or script")
            jobs.append(Job(
                name=name,
                resources=resources,
                after=after,
                host=host,
                script=script,
                argv=argv,
                allow_failure=allow_failure,
                asserts=asserts,
                credentials=credentials,
                phase=phase,
                timeout=int(item.get("timeout", defaults["timeout"])),
                retries=int(item.get("retries", defaults["retries"])),
            ))

    by = {job.name: job for job in jobs}
    if len(by) != len(jobs):
        raise ValueError("duplicate job name")
    for job in jobs:
        for resource in job.resources:
            if resource not in capacities:
                raise ValueError(job.name + ": unknown resource " + resource)
        for dependency in job.after:
            if dependency not in by:
                raise ValueError(job.name + ": unknown dependency " + dependency)

    children = defaultdict(list)
    remaining = {job.name: len(job.after) for job in jobs}
    for job in jobs:
        for dependency in job.after:
            children[dependency].append(job.name)
    queue = deque(sorted(name for name, count in remaining.items() if count == 0))
    order = []
    while queue:
        name = queue.popleft()
        order.append(name)
        for child in children[name]:
            remaining[child] -= 1
            if remaining[child] == 0:
                queue.append(child)
    if len(order) != len(jobs):
        raise ValueError("dependency cycle in the job graph")
    for name in order:
        job = by[name]
        job.depth = max((by[dep].depth + 1 for dep in job.after), default=0)
    return [by[name] for name in order], capacities


def closure(names: list[str], by: dict[str, Job]) -> set[str]:
    chosen: set[str] = set()

    def add(name: str) -> None:
        if name in chosen:
            return
        if name not in by:
            raise ValueError("unknown job " + name)
        for dependency in by[name].after:
            add(dependency)
        chosen.add(name)

    for name in names:
        add(name)
    return chosen


def tmux_ready() -> bool:
    if shutil.which("tmux") is None:
        return False
    try:
        result = subprocess.run(
            ["tmux", "-L", SOCKET, "has-session", "-t", SESSION],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=5,
        )
    except (OSError, subprocess.TimeoutExpired):
        return False
    return result.returncode == 0


def steps_json(job: Job) -> str:
    """The step runner's payload: one {argv, allow_failure} per exec."""
    payload = [
        {"argv": argv, "allow_failure": index in job.allow_failure}
        for index, argv in enumerate(job.argv, 1)
    ]
    return json.dumps(payload, separators=(",", ":"))


def job_command(job: Job) -> list[str]:
    """The single argv an executor runs for this job."""
    if job.serial:
        command = [str(STEPS)]
        if job.host:
            command += ["--host", job.host]
        command += ["--steps", steps_json(job)]
        return command
    if job.argv:
        return build_command(job.host, None, job.argv[0])
    return build_command(job.host, job.script, [])


def plan(jobs: list[Job], capacities: dict[str, int]) -> None:
    print("resources: " + ", ".join(f"{k}={v}" for k, v in sorted(capacities.items())))
    for job in jobs:
        resources = ", ".join(f"{name}x{weight}" for name, weight in sorted(job.resources.items()))
        print(f"{job.name:30} [{resources:20}] host: {job.host or '-'} phase: {job.phase or '-'}")
        print(f"{'':30} after: {', '.join(job.after) or '-'}")
        if job.asserts:
            print(f"{'':30} assert: " + "; ".join(check.label() for check in job.asserts))
        if job.credentials:
            print(f"{'':30} credentials: " + ", ".join(sorted(job.credentials)))
        if job.script:
            print(f"{'':30} script: {job.script}")
        elif job.serial:
            total = len(job.argv)
            for index, argv in enumerate(job.argv, 1):
                allowed = " (may fail)" if index in job.allow_failure else ""
                print(f"{'':30} argv {index}/{total}: {shlex.join(argv)}{allowed}")
        else:
            print(f"{'':30} {shlex.join(job.argv[0])}")


def run(jobs: list[Job], capacities: dict[str, int], by: dict[str, Job],
        selected: set[str], args) -> int:
    run_id = f"{int(time.time())}-{os.getpid()}"
    base = STATE / f"run-{run_id}"
    base.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    env["UPKEEP_HOLD"] = str(args.hold)
    tmux_ok = not args.local and tmux_ready()
    use_systemd = not args.local and systemd_ready()
    use_console = args.local or not (use_systemd or tmux_ok)
    use_tmux = tmux_ok and not use_systemd and not use_console
    pane_ready = tmux_ok and use_systemd
    if use_console:
        if args.local:
            print("--local: running jobs serially in this terminal", file=sys.stderr)
        else:
            print("no systemd user bus or tmux profile — running jobs serially in this terminal",
                  file=sys.stderr)
    elif use_systemd and not pane_ready:
        print("tmux profile unavailable — journal logs only", file=sys.stderr)

    children = defaultdict(list)
    for job in jobs:
        for dependency in job.after:
            children[dependency].append(job.name)

    tickets = {name: ticket for ticket, name in enumerate(sorted(selected))}
    next_ticket = itertools.count(len(tickets))
    available = dict(capacities)
    done: set[str] = set()
    failed: list[str] = []
    skipped: set[str] = set()
    attempts: dict[str, int] = defaultdict(int)
    retry_at: dict[str, float] = {}
    running: dict[str, dict] = {}
    result = 0
    idle_since: float | None = None
    last_report = 0.0

    def enqueue(name: str) -> None:
        tickets[name] = next(next_ticket)
        retry_at.pop(name, None)

    def dequeue(name: str) -> None:
        tickets.pop(name, None)
        retry_at.pop(name, None)

    def release(name: str) -> None:
        for resource, weight in by[name].resources.items():
            available[resource] += weight

    def skip_descendants(name: str) -> None:
        for child in children[name]:
            if child in tickets:
                dequeue(child)
                skipped.add(child)
            skip_descendants(child)

    def preflight(name: str) -> bool:
        job = by[name]
        problems = evaluate(job.asserts, job.credentials)
        if problems:
            print(f"ASSERT {name}: " + "; ".join(problems), file=sys.stderr, flush=True)
            return False
        if job.credentials:
            if not use_systemd:
                print(f"ASSERT {name}: credentials require the systemd backend",
                      file=sys.stderr, flush=True)
                return False
            for credential_id, source in sorted(job.credentials.items()):
                if not Path(source).exists():
                    print(f"ASSERT {name}: credential {credential_id} source missing",
                          file=sys.stderr, flush=True)
                    return False
        return True

    def start(name: str) -> bool:
        job = by[name]
        for resource, weight in job.resources.items():
            available[resource] -= weight
        attempts[name] += 1
        info: dict = {"started": time.monotonic()}
        if use_console:
            try:
                command = job_command(job)
            except (OSError, ValueError) as error:
                print(f"FAIL {name}: {error}", file=sys.stderr)
                release(name)
                return False
            try:
                info["proc"] = subprocess.Popen(
                    command, env=env, start_new_session=True,
                )
            except OSError as error:
                print(f"FAIL {name}: {error}", file=sys.stderr)
                release(name)
                return False
            running[name] = info
            print(f"START {name} [{', '.join(job.resources)}]", flush=True)
            return True
        if use_systemd:
            unit = unit_name(run_id, name, attempts[name])
            try:
                command = job_command(job)
            except (OSError, ValueError) as error:
                print(f"FAIL {name}: {error}", file=sys.stderr)
                release(name)
                return False
            executor_args = [str(EXECUTOR), "--timeout", str(job.timeout)]
            for credential_id, source in sorted(job.credentials.items()):
                executor_args += ["--credential", credential_id, source]
            executor_args += [unit, "--", *command]
            try:
                info["proc"] = subprocess.Popen(
                    executor_args, env=env, stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL, start_new_session=True,
                )
            except OSError as error:
                print(f"FAIL {name}: {error}", file=sys.stderr)
                release(name)
                return False
            info["unit"] = unit
            if pane_ready:
                follower = shlex.join([str(FOLLOWER), unit])
                pane = [
                    "tmux", "-L", SOCKET, "new-window", "-d", "-a",
                    "-t", f"{SESSION}:{{end}}", "-n", unit[:30], follower,
                ]
                try:
                    response = subprocess.run(pane, env=env, stdout=subprocess.PIPE,
                                              stderr=subprocess.STDOUT, timeout=10)
                    if response.returncode != 0:
                        message = response.stdout.decode(errors="replace").strip()
                        print(f"WARN {name}: journal pane: {message}", file=sys.stderr)
                except (OSError, subprocess.TimeoutExpired) as error:
                    print(f"WARN {name}: journal pane: {error}", file=sys.stderr)
            running[name] = info
            print(f"START {name} [{', '.join(job.resources)}] unit={unit}", flush=True)
            return True

        runner_args = [str(RUNNER)]
        if job.host:
            runner_args += ["--host", job.host]
        if job.serial:
            runner_args += ["--steps", steps_json(job)]
        elif job.script:
            runner_args += ["--script", job.script]
        runner_args += [str(base), name, "--", *(job.argv[0] if job.argv else [])]
        if use_tmux:
            inner = shlex.join(runner_args)
            command = [
                "tmux", "-L", SOCKET, "new-window", "-d", "-P", "-F", "#{window_id}",
                "-a", "-t", f"{SESSION}:{{end}}", "-n", f"{name}-{attempts[name]}"[:30], inner,
            ]
            try:
                response = subprocess.run(command, env=env, stdout=subprocess.PIPE,
                                          stderr=subprocess.STDOUT, timeout=10)
            except (OSError, subprocess.TimeoutExpired) as error:
                print(f"FAIL {name}: tmux: {error}", file=sys.stderr)
                release(name)
                return False
            if response.returncode != 0:
                message = response.stdout.decode(errors="replace").strip()
                print(f"FAIL {name}: tmux: {message}", file=sys.stderr)
                release(name)
                return False
            info["window"] = response.stdout.decode(errors="replace").strip().splitlines()[0]
        else:
            try:
                info["proc"] = subprocess.Popen(
                    runner_args, env=env, stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL, start_new_session=True,
                )
            except OSError as error:
                print(f"FAIL {name}: {error}", file=sys.stderr)
                release(name)
                return False
        running[name] = info
        print(f"START {name} [{', '.join(job.resources)}]", flush=True)
        return True

    def finish(name: str, rc: int) -> None:
        release(name)
        elapsed = time.monotonic() - running.pop(name)["started"]
        job = by[name]
        if rc == 0:
            done.add(name)
            dequeue(name)
            print(f"OK   {name} ({elapsed:.1f}s)", flush=True)
        elif attempts[name] <= job.retries:
            enqueue(name)  # a new ticket puts it behind jobs already waiting
            retry_at[name] = time.monotonic() + args.retry_delay
            print(f"RETRY {name} (exit {rc}, attempt {attempts[name]})", flush=True)
        else:
            failed.append(name)
            dequeue(name)
            print(f"FAIL {name} (exit {rc}, {elapsed:.1f}s)", flush=True)
            skip_descendants(name)

    def eligible(name: str, moment: float) -> bool:
        job = by[name]
        if name in retry_at and retry_at[name] > moment:
            return False
        if not all(dependency in done for dependency in job.after):
            return False
        return all(available[resource] >= weight for resource, weight in job.resources.items())

    def poll() -> None:
        for name in list(running):
            job = by[name]
            info = running[name]
            marker = base / f"{name}.done"
            rc = None
            if marker.exists():
                try:
                    rc = int(marker.read_text().strip())
                except ValueError:
                    rc = 1
                marker.unlink()
            elif "proc" in info and info["proc"].poll() is not None:
                rc = info["proc"].returncode
            elif not use_systemd and time.monotonic() - info["started"] > job.timeout:
                if use_tmux:
                    try:
                        subprocess.run(
                            ["tmux", "-L", SOCKET, "kill-window", "-t", info["window"]],
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10,
                        )
                    except (OSError, subprocess.TimeoutExpired):
                        pass
                else:
                    try:
                        os.killpg(info["proc"].pid, signal.SIGTERM)
                        time.sleep(0.2)
                        os.killpg(info["proc"].pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                marker.write_text("124\n")
                rc = 124
                print(f"TIMEOUT {name} after {job.timeout}s", file=sys.stderr, flush=True)
            if rc is not None:
                finish(name, rc)

    def retention(name: str, moment: float) -> list[str]:
        """The reasons a pending job cannot start at this moment."""
        job = by[name]
        reasons = []
        missing = [dependency for dependency in job.after if dependency not in done]
        if missing:
            states = []
            for dependency in missing:
                if dependency in failed:
                    state = "failed"
                elif dependency in skipped:
                    state = "skipped"
                elif dependency in running:
                    state = "running"
                elif dependency in tickets:
                    state = "queued"
                else:
                    state = "outside this run"
                states.append(dependency + " (" + state + ")")
            reasons.append("after: " + ", ".join(states))
        shortages = []
        for resource, weight in job.resources.items():
            if available[resource] < weight:
                shortages.append(
                    resource + " " + str(available[resource]) + "/" + str(capacities[resource])
                    + " free, needs " + str(weight)
                )
        if shortages:
            reasons.append("resources: " + ", ".join(shortages))
        if retry_at.get(name, 0.0) > moment:
            reasons.append("retry in " + str(round(retry_at[name] - moment)) + "s")
        return reasons or ["no blocking reason found (scheduler bug)"]

    def report_idle(idle_for: float) -> None:
        pending = sorted(tickets, key=lambda name: tickets[name])
        print(
            "IDLE " + str(round(idle_for)) + "s: " + str(len(pending))
            + " job(s) pending, nothing running, nothing eligible; available="
            + str(dict(sorted(available.items()))),
            file=sys.stderr, flush=True,
        )
        moment = time.monotonic()
        for name in pending:
            print("IDLE   " + name + ": " + "; ".join(retention(name, moment)),
                  file=sys.stderr, flush=True)
        if failed:
            print("IDLE   failed: " + ", ".join(sorted(failed)), file=sys.stderr, flush=True)

    try:
        while tickets or running:
            progressed = False
            now = time.monotonic()
            ordered = sorted(tickets, key=lambda name: (tickets[name], name))
            for name in ordered:
                if use_console and running:
                    break  # console mode is strictly one job at a time
                if not eligible(name, now):
                    continue
                dequeue(name)
                progressed = True
                if not preflight(name):
                    failed.append(name)
                    skip_descendants(name)
                    continue
                if not start(name):
                    failed.append(name)
                    skip_descendants(name)
            poll()
            if not tickets and not running:
                break
            if not progressed and not running:
                current = time.monotonic()
                if any(eligible(name, current) for name in tickets):
                    continue  # poll() just freed a token or dependency
                future = [deadline for deadline in retry_at.values() if deadline > current]
                if future:
                    time.sleep(max(0.01, min(future) - time.monotonic()))
                    continue
                if idle_since is None:
                    idle_since = current
                    last_report = 0.0
                idle_for = current - idle_since
                if last_report == 0.0 or current - last_report >= IDLE_INTERVAL:
                    report_idle(idle_for)
                    last_report = current
                if IDLE_LIMIT > 0 and idle_for >= IDLE_LIMIT:
                    print(
                        "scheduler stuck: nothing eligible and nothing running for "
                        + str(round(idle_for)) + "s; see the IDLE lines above",
                        file=sys.stderr, flush=True,
                    )
                    result = 2
                    break
                wait = IDLE_LIMIT - idle_for if IDLE_LIMIT > 0 else 1.0
                time.sleep(max(0.05, min(1.0, wait)))
                continue
            idle_since = None
            last_report = 0.0
            if tickets or running:
                time.sleep(0.25)
    finally:
        for marker in base.glob("*.done"):
            marker.unlink()

    if use_console:
        where = "this terminal"
    elif use_systemd:
        where = "journal (journalctl --user -u upkeep-...)"
    else:
        where = str(base)
    print(f"summary: {len(done)} ok, {len(failed)} failed, "
          f"{len(skipped)} skipped; logs in {where}")
    if result == 0 and failed:
        print("failed: " + ", ".join(sorted(failed)), file=sys.stderr)
        return 1
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("command", choices=("plan", "run"))
    parser.add_argument("jobs", nargs="*", help="limit run/plan to these jobs and their ancestors")
    parser.add_argument("--manifest", type=Path, default=DOTFILES / "config/upkeep/jobs.json")
    parser.add_argument("--phase", action="append", choices=sorted(PHASES),
                        help="limit to jobs with this phase (repeatable)")
    parser.add_argument("--local", action="store_true", help="force serial console mode, without systemd or tmux")
    parser.add_argument("--hold", type=int, default=30, help="pane hold after a job finishes")
    parser.add_argument("--retry-delay", type=int, default=10, help="floor before a failed job is reconsidered")
    args = parser.parse_args()

    try:
        jobs, capacities = load(args.manifest)
        by = {job.name: job for job in jobs}
        selected = closure(args.jobs, by) if args.jobs else {job.name for job in jobs}
        if args.phase:
            phases = set(args.phase)
            matching = closure(sorted(job.name for job in jobs if job.phase in phases), by)
            selected = selected & matching if args.jobs else matching
    except (OSError, ValueError, KeyError, json.JSONDecodeError) as error:
        print("manifest: " + str(error), file=sys.stderr)
        return 2

    if args.command == "plan":
        plan([job for job in jobs if job.name in selected], capacities)
        return 0
    return run(jobs, capacities, by, selected, args)


if __name__ == "__main__":
    sys.exit(main())
