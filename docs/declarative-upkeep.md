---
id: declarative-upkeep-poc
type: architecture-design
status: draft
title: "Declarative upkeep proof of concept"
parent: index
references: [research-overview, research-guards, research-upkeep-mapping, research-quadronegro-audit, research-quadronegro-design, research-quadronegro-availability-threats, research-workload-isolation-egress, research-multi-uid-access, research-cross-host-systemd, research-termux-orchestration, decision-log, system, execution-map]
---

# Declarative upkeep proof of concept

This document describes the **proof of concept** built from the research notes
in [research/overview.md](research/overview.md). It adds `argv: string[][]`, `assert`,
`credentials` and `phase` to the upkeep manifest and adds declarative
replacements for the quadronegro lifecycle and for the composite scripts in
`bin/upkeep-*`. Nothing here is installed, enabled or selected by default, and
the old scripts stay on disk as rollback material. Four of them were edited
rather than replaced, because they carried defects that a declarative wrapper
cannot fix: `-ssh-upkeep.sh` truncated its output before it could finish,
`-upkeep-act-logs.sh` and the two container starters used the udisks mount
namespace, and none of the four had a mount guard. Those edits are marked in
*Guards the scripts keep themselves*, and the files that are not upkeep at all
moved to `bin/-archive/`.

The status is `draft`: no decision record chooses these shapes yet. The
purpose is to test the ergonomics of the schema against real manifests and to
prove the execution semantics locally before a migration touches the live host.

## What is new

| field | form | meaning |
| --- | --- | --- |
| `argv` | `string[][]` | the commands of one job, run serially; stop at the first failure |
| `allow_failure` | `[int]` (1-based step numbers) | steps that may fail without failing the job |
| `assert` | object or list of typed checks | preconditions that fail the job loudly; descendants are skipped and no retry is consumed |
| `credentials` | `{id: source-path}` | encrypted credentials loaded by the systemd backend; IDs, never values, reach the manifest and `plan` |
| `phase` | `boot`, `maintenance` or `shutdown` | a selection label; `--phase` filters a run, it is not a second scheduler |

`argv` is always a list of argv lists: one inner list is one exec, so a job
with one command writes a single-element list. The older flat `argv` and the
separate `steps` field are gone — two shapes for one idea made every reader
(writer, planner, tests) branch on the shape, and `script` already covers the
case where the body is a file. Both legacy spellings fail with a migration
message instead of a generic unknown-field error.

A job may have exactly one of `argv` or `script`; `script` still embeds POSIX
shell as before.

`config/upkeep/jobs.json` now uses that shape and carries the declarative
replacements (see *build and Oracle replacements*).

The new schema is implemented in `bin/upkeep-everything-2.py`; the typed
checks live in `bin/upkeep_asserts.py` and the step runner in
`bin/upkeep_steps.py`. The marker fallback (`bin/upkeep-run-one`) forwards
`--steps`, so the tmux-only backend keeps the same job semantics.

### Step semantics

- A step is one inner argv list; the steps of a job run serially in one
  executor: one transient unit, one tmux pane, one marker runner or one console
  process. Tokens are held for the whole job; a failure does not release them
  in the middle of the list.
- One job-level `timeout` and one `retries`; a retry starts the list again
  from the first step. There is no mid-list retry.
- The job's exit status is the failing step's status.
- `allow_failure` lists 1-based step numbers allowed to fail. The preferred
  form is still an idempotent verb (`podman rmi --ignore`,
  `podman manifest create --amend`, `systemctl start`), not a tolerated
  failure; the list exists for teardown whose "already gone" case has no verb,
  such as `umount` on an already-unmounted pool.
- Logs prefix `step N/M`; `plan` prints the numbered list before anything
  runs.
- Remote steps still use **one SSH connection per job**. The runner builds a
  quoted POSIX body from the validated argv arrays and pipes it through
  `ssh ... sh -c`; a manifest string is never parsed by a shell. This keeps
  the DR-051 one-connection property while allowing serial steps.

### Assert semantics

`assert` is systemd's `Assert=`, not its `Condition=`: a failed check is a
failed job, not a quiet skip. The kinds are deliberately small:

| kind | argument |
| --- | --- |
| `path_exists` | path |
| `path_is_dir` | path |
| `path_is_mount_point` | path |
| `command_exists` | executable name |
| `block_device_exists` | `/dev/disk/by-uuid/` name, or an absolute path |
| `credential_present` | credential ID declared by the same job |
| `env_present` | environment variable name |

Both spellings normalize to the same check:

    {"type": "path_is_mount_point", "path": "/var/mnt/quadronegro"}
    {"path_is_mount_point": "/var/mnt/quadronegro"}

Checks are evaluated when the job is about to start, before resource tokens are
acquired. That is intentionally earlier than systemd's "at job start" rule: a
failed precondition cannot leak a token. A failed assert prints
`ASSERT <job>: <check> failed`, marks the job failed, skips descendants and
does not retry.

There is no condition-skip form yet. The research argues that most remaining
guards are non-idempotent verbs that idempotent flags remove; if a real skip is
needed later, it should follow mise's `skip_if` rule: skip is success, a broken
probe is a failure.

### Credentials

A job declares IDs and source paths only:

    "credentials": {
      "luks-3ddf2a7e-ca8a-42a7-be96-27cbdf1ca49b": "${HOME}/.config/credstore.encrypted/luks-3ddf2a7e-ca8a-42a7-be96-27cbdf1ca49b"
    }

The allocator fails the job **before starting it** when:

- the backend is not systemd (console, tmux-only, marker runner), so a
  credential-needing job never runs with a key on the command line or in the
  environment;
- a declared source path is missing;
- a `credential_present` assert fails.

With the systemd backend, the allocator passes
`--credential ID SOURCE` to `bin/upkeep_systemd_exec.py`, which adds
`--property=LoadCredentialEncrypted=ID:SOURCE`. Steps refer to the file as
`${CREDENTIALS_DIRECTORY}/ID`; the allocator preserves that one deferred
token and the step runner expands it from the unit environment. This is the
only deferred expansion; it is not a general shell or `$VAR` language.

Create user credentials with `systemd-creds encrypt --user`; system units use
`systemd-creds encrypt` and `/etc/credstore.encrypted/`. The POC uses user
credentials because the allocator itself runs in the user manager: its
preflight must be able to see the source path. A system-manager variant would
move that check into the unit (or drop it and let `LoadCredentialEncrypted=`
fail). A live deployment must replace the interactive `infisical login
status` flow with a read-only machine identity and a refresh job; that
provisioning is **not** part of this proof of concept. The acknowledged
privileged-local-access boundary does not change.

## The quadronegro manifest

The component name is a decision, not a style: DR-054 reserves `unraid` for the
`X-at-home` meme and names the pool `quadronegro` — one word, because systemd
escapes `-` as `\x2d` in path-derived unit names. Everything below follows that
spelling, including `/var/mnt/quadronegro`.

`config/upkeep/quadronegro.json` models the storage as **one Btrfs filesystem with
three encrypted member devices**, not as four independent volumes. It follows
the correction in [the audit](research/quadronegro-at-home-audit.md): unlock every
member, mount the filesystem once, stop writers before touching the mount,
unmount first, then close each mapping.

| job | phase | what it replaces |
| --- | --- | --- |
| `quadronegro-unlock-members` | boot | the member-unlock loop in `10-unlock.sh` / `20-unlock-cryptsetup.sh`, with explicit `cryptsetup luksOpen` and no udisks daemon |
| `quadronegro-mount` | boot | the `findmnt` / `udisksctl mount` fallback; one `mount UUID=<fs>` plus a `findmnt` check |
| `quadronegro-start-writers` | boot | the container start in `-start-syncthing.sh` / `-start-transmission.sh`; Quadlet owns the units |
| `quadronegro-stop-writers` | shutdown | the broad `podman pod/container stop --all` sweep; only the declared units, then `sync` |
| `quadronegro-unmount` | shutdown | the repeated `udisksctl unmount` sweeps; `sync`, then one explicit `umount` |
| `quadronegro-lock-members` | shutdown | the repeated `udisksctl lock` sweeps; one `cryptsetup luksClose` per member, then `sync` |

The "fourth" UUID (`a95e1c63-...`) is the filesystem/mount UUID, not a member.
The `open-by-uuid/` symlink in git history and the older `open.sh` mount that UUID,
while `luks2-by-uuid/` lists the LUKS members. The tree also carries a
`545db2db-...` member that the current scripts do not unlock; the live
inventory must decide whether it is a live member or stale history, with
`cryptsetup isLuks`. The manifest therefore mounts with
`mount UUID=a95e1c63-...` — one mount for the one Btrfs filesystem — and
asserts that the filesystem device exists before it starts.

The mount point is the stable `/var/mnt/quadronegro`; the current scripts and the
udisks fallback use `/run/media/<user>/<uuid>`. Installing the fstab example
changes only the mount path, not the filesystem contents, so the Quadlet bind
sources under `/var/mnt/quadronegro` reach the same data as the old
`/run/media/<user>/<uuid>` paths.

`~/unraid-at-home/DECLARATIVE.md` carries the same mapping for that
repository, records the `open-by-uuid`/`luks2-by-uuid` evidence and leaves
every script in place as rollback material.

### Why `/var/mnt/quadronegro` and not `/run/media/quadronegro`

On Fedora atomic (Silverblue, Bazzite) the root is a read-only composefs
image: `/usr` is read-only, `/etc` and `/var` are writable and persistent,
and `/run` is a tmpfs. A system mount unit can create its mount point on
either path (systemd calls `mkdir_p_label` before mounting), so
`/run/media/quadronegro` is not broken. It is still the wrong home for persistent
shared data: every `/run` directory is recreated at boot, so ownership, mode,
SELinux label and export roots are boot-local; `/run/media` is the udisks
namespace; and `/var` is a real subvolume that survives updates. `/etc/fstab`
and `/etc/crypttab` are honored on atomic hosts, so the mount can be declared
without a `/usr` change; only packages such as `cryptsetup`, `nfs-utils` or
`acl` need `rpm-ostree install` (or a container).

The per-workload access model that follows from this (per-uid read-only and
read-write views, rootless Podman, NFS/SFTP and the `systemd-homed`
question) is analysed in [multi-uid data access](research/multi-uid-data-access.md).

The manifest is an allocator-owned alternative, not a replacement for
systemd's own lifecycle. For unattended boot, the system manager should own the
unlock and mount.

That half is **generated, not checked in**. `config/quadronegro/pool.json` is the
declaration (mount point, filesystem UUID, LUKS members, payload users);
`bin/quadronegro-render.py` validates it and renders the units; `deploy-system.sh`
installs the rendered tree. The `.example` files below are reference copies kept
for their reasoning — a hand-edited unit that disagrees with the disk is exactly
the failure mode the renderer replaces. `config/quadronegro/README.md` holds the
derivation recipes (how to read a member UUID, the filesystem UUID, the unit
name) and the two-step apply:

- `config/quadronegro/crypttab.example` — one `systemd-cryptsetup@` member per
  LUKS UUID with key field `none`, i.e. a LUKS2 token (TPM2) does the unlock
  and no key file sits on disk. The credential variant needs a
  `LoadCredentialEncrypted=` + `ExecStart=` drop-in, because
  `systemd-cryptsetup` does not decrypt `systemd-creds` ciphertext; the example
  carries that drop-in and the reason it is not simply a key-file path;
- `config/quadronegro/fstab.example` — one Btrfs mount with repeated
  `x-systemd.requires=` for every member, so a missing member prevents the
  mount instead of producing a degraded filesystem silently. The rendered unit
  goes one step further and names each member's **mapper device**
  (`BindsTo=dev-mapper-luks\x2d<uuid>.device`) rather than the
  `systemd-cryptsetup@` unit, because the pool is normally unlocked by hand and a
  device unit exists for any opener;
- `config/quadronegro/quadronegro-pool.target.example`, `quadronegro-parked.target.example`
  and `quadronegro-park.service.example` — the two mutually exclusive states and the
  close pass: the pool target `Requires=` the members and the mount, so a
  missing member makes the *mounted state* unreachable rather than degraded,
  while the parked target owns boot. The oneshot exists because the generated
  `systemd-cryptsetup@` units are `IgnoreOnIsolate=true`, so no amount of
  target composition closes the mappings by itself.

The rendered artifacts are installed; the `.example` copies are not. The manifest
is still useful where a systemd mount unit does not exist, as the shutdown step
chain, and as the testable schema: `quadronegro.json` exercises the same lifecycle
through the allocator, and the two agree on the member list because both come
from the same declaration.

What a missing or hung member does to that shape — the default stop chain and
its three holes, the strict/degraded policy options with their verdicts, and
the physical-access ladder — is registered in
[availability and threat scenarios](research/quadronegro-availability-and-threats.md);
the per-workload uid, slice and network split is in
[workload isolation and egress](research/workload-isolation-and-egress.md).

## Quadlet replacements

| file | replaces |
| --- | --- |
| `config/quadlet/syncthing-data.volume`, `syncthing.container` | `bin/-start-syncthing.sh` |
| `config/quadlet/transmission-data.volume`, `transmission.container` | `bin/-start-transmission.sh` |
| `config/quadlet/hister-data.volume`, `hister.container` | the `podman run … ghcr.io/asciimoo/nogon:latest` line (named volume becomes a bind-backed `.volume`) |
| `config/quadlet/ts6-data.volume`, `ts6.container` | `bin/-ts6.sh`; **disabled on purpose** |
| `config/quadlet/globalping-probe.container` | the `sudo podman container start globalping-probe` line in the warp scripts; **rootful, installed by `deploy-system.sh`** |

The volumes use `Type=bind` and `Device=` (not `Options=bind`), so Podman
validates the device and Quadlet can add `RequiresMountsFor=`. The containers
keep the old image, `Network=host`, `RunInit`, health command, stop timeout
and `:Z,U`/`:z,U` mount options. The reclaim policy is retain: no unit deletes
the bind source, and a changed device or option needs an explicit
remove/recreate, never startup reconciliation.

`config/upkeep/declarative-poc.json` starts the Quadlet units in
`syncthing-poc` and `transmission-poc`. The old scripts' "stop and remove,
then recreate the volume" guards are gone: Quadlet's generated unit uses
`podman run --replace --rm`, and `podman volume create --ignore` is idempotent.

### The missing gate: `RequiresMountsFor=` is an edge, not a check

`RequiresMountsFor=/var/mnt/quadronegro` only orders against a **mount unit
that exists**. That is true once `config/quadronegro/fstab.example` (or the
pool target) is installed, and false in every other case: an udisks mount is
not a systemd unit, and a unit that names a nonexistent mount unit simply gets
no edge. The edge alone was the missing gate.

Every pool-backed unit now carries both the edge and a decision about absence:

    [Unit]
    RequiresMountsFor=/var/mnt/quadronegro
    ConditionPathIsMountPoint=/var/mnt/quadronegro

on the `.container` **and** on its `.volume`. Both are needed: a condition on the
container does not stop the volume unit from being enqueued, and `Type=bind`
with a missing device creates a plain volume — the bind is lost silently and the
container then writes into the root filesystem.

The two mechanisms fail differently, and the split is deliberate:

| mechanism | on absence | used for |
| --- | --- | --- |
| `ConditionPathIsMountPoint=` | skip, status success, quiet | the Quadlet units, which are not a report |
| `path_is_mount_point` assert | fail the job loudly, skip descendants, no retry | allocator jobs, which must be visible |

The allocator has no condition form, and an unplugged disk must not look like a
healthy run. That is why `/var/mnt/quadronegro` is an assert in
`config/upkeep/jobs.json` on `syncthing`, `transmission`, `act-logs` and
`ssh-upkeep`, and a condition in four unit files.

The scripts repeat the check themselves (`mountpoint -q "$pool"`, before the
first destructive step) because they are also rollback material that a person
runs by hand. All four carry the mount place as a constant,
`pool=/var/mnt/quadronegro`. A knob for a fact the operator owns is a way to run
the wrong manifest against the wrong disk, so a host that mounts the pool
elsewhere edits the line — and the assert, and the Quadlet condition — instead
of setting a variable.

### A disabled unit: ts6

`config/quadlet/ts6.container` is the demonstration of "declared, generated,
not started":

- **no `[Install]` section** — nothing pulls it in at boot or login, though
  `systemctl --user daemon-reload` still generates `teamspeak-server.service`;
- **`Pull=never`** — a manual `systemctl --user start` cannot perform an
  implicit pull, so the image has to arrive through an explicit `podman pull`.
  Pull and start stay separate, visible actions.

Re-enabling means adding `[Install] WantedBy=default.target` and reloading.
`ts6-data.volume` is a normal pool-backed bind volume, so a start without the
pool skips both units instead of writing to the root filesystem.

### The rootful exception: globalping-probe

The probe needs rootful Podman, which is why DR-051 left the warp scripts
manual: a user-scoped job cannot ask for a sudo password, and the allocator
deliberately has no privilege escalation.
`config/quadlet/globalping-probe.container` moves the probe to the system
manager instead, and `deploy-system.sh` installs it — this is the one example
that is deployed rather than described:

- copied to `/etc/containers/systemd/` (the system Quadlet directory, not the
  user one), then `daemon-reload` and `systemctl enable --now`; the unit is
  `WantedBy=multi-user.target` and `Restart=always`, an enabled service and not
  a job;
- installed as root, and **re-installed on every run**: the repository is the
  source of truth for the file, `/etc` is not storage, and `/etc` is one copy
  per ostree deployment, so a rollback can restore an older one. A re-deploy is
  quiet when the file already matches and says `installed` when it did not. The
  only reasons to withhold anything are a missing `podman` and a hand-made
  `globalping-probe` container owning the name: the unit is still installed,
  the *start* is skipped, and the message says what to remove;
- the adoption token lives in `/etc/globalping-probe/token.env`, root-owned
  `0600` inside a `0700` directory, read with `EnvironmentFile=-` so an
  anonymous probe needs no token. `deploy-system.sh` seeds it from
  `config/globalping-probe/token.env.example` once and never overwrites it, so a
  pasted token survives every deploy and no secret is ever in git.

The older spelling, `/etc/globalping-probe.env`, is gone: a bare `/etc/<name>.env`
mixes one service's secret into the system-wide `/etc` namespace with no
directory of its own to carry its mode.

With the unit installed, the `sudo podman container start globalping-probe` line
leaves the warp scripts and the probe needs no DAG job at all;
`oracle-<host>-containers-poc` no longer contains the step. The legacy
`bin/-warp-*.sh` scripts keep their own `sudo` start until the unit is installed
on a host; neither deploy script touches them, because they are the rollback
path.

The deploy itself is split in two because the halves differ in privilege and in
idempotency: `deploy.sh` is the **user** half and never calls sudo, while
`deploy-system.sh` runs as root, owns everything under `/etc`, and treats a
re-run as a re-install. A user-scoped script that needs root is how the probe
ended up manual in the first place.

## Ordering: dependency trees, not wait barriers

`bin/-upkeep-everything.sh` expressed order as three `wait` barriers: start
everything (rpm, brew, podman, syncthing, flatpak, ssh), wait; run the Oracle
and Termux chains plus `act-logs`, wait; run `-warp-down.sh`, which disconnected
WARP and then restarted transmission and syncthing. That is "run it all and
hope", with the ordering only as strong as the slowest job in the previous wave.

The manifest replaces the barriers with edges that state the reason:

| edge | why it exists |
| --- | --- |
| `warp-off` after the twelve tree tails | the tunnel drops only after every tree that could use the network has finished |
| `transmission`, `syncthing` after `warp-off` | the wave-three restart: the two long-running writers start outside the tunnel |
| `syncthing` after `podman-build` | it runs the image the build produces |
| every `hosts` job after `ssh-upkeep` | the SSH config that names the phones is a prerequisite of talking to them |
| `extdisk` token plus the mount assert on the four pool jobs | a token is capacity; the assert is the gate |

No barrier remains. A resource token limits concurrency; it does not mean "wait
for the previous phase". The graph is the ordering, so a job starts as soon as
its own reasons are satisfied, not when an unrelated wave drains.

The cost is that a failed `warp-off` skips the two writers — which is what the
shell's `set -e` would have done — and `warp-off` carries `retries: 1` because
`warp-cli disconnect` is idempotent. `bin/-warp-down.sh` still restarts both
containers by hand; after the Quadlet install its only job is the tunnel, and
the restarts are the declarative jobs.

## When nothing can start: idle is loud

The allocator's old failure mode was silence: nothing at all while a job waited,
then one `scheduler stuck` line and exit 2. A missing mount, a weight larger
than the pool or a dependency cycle looked like a hung terminal.

An idle scheduler now reports on a timer:

    IDLE 0s: 2 job(s) pending, nothing running, nothing eligible; available={'disk': 1}
    IDLE   act-logs: resources: extdisk 0/2 free, needs 1
    IDLE   syncthing: after: warp-off (queued)

- the first report is immediate, because reaching that branch already means no
  job can start;
- it repeats every `UPKEEP_IDLE_INTERVAL` seconds (default 60);
- each pending job is listed with the reason it is retained: the dependency and
  that dependency's state, the resource that is short and by how much, or the
  remaining retry delay;
- after `UPKEEP_IDLE_LIMIT` seconds (default 180) the run prints a verdict and
  exits 2 instead of spinning.

Retry backoff is not idleness: the loop sleeps until the next retry deadline
rather than reporting, so a failing-and-retrying job is never announced as
stuck, and a run that makes progress says nothing at all.

The harness covers the whole path in about two seconds by setting
`UPKEEP_IDLE_INTERVAL=1` and `UPKEEP_IDLE_LIMIT=2` with a manifest whose job
needs more of a resource than exists.

## The build and Oracle replacements

The composite scripts that were pure verb sequences are **promoted**: the
replacements now live in `config/upkeep/jobs.json` under the original job names,
so the proposed daily run is the declarative one and the scripts stay as the
rollback baseline.

| job | replaces | shape |
| --- | --- | --- |
| `podman-build` | `bin/upkeep-local/podman-build.sh` | three steps: `rmi --ignore`, `manifest create --amend`, `image build` |
| `syncthing`, `transmission` | `bin/-start-syncthing.sh`, `bin/-start-transmission.sh` | one `systemctl --user start` each, behind the pool assert |
| `oracle-<host>-services` | `bin/upkeep-remote/oracle-services.sh` | three `systemctl` steps |
| `oracle-<host>-reapply` | the second `oracle-services.sh` call | the same three steps after `dnf` |
| `oracle-<host>-containers` | `bin/upkeep-remote/oracle-containers.sh` | two start/linger steps (the probe start left with `deploy.sh`) |

The two genuine composites stay scripts on purpose:
`oracle-<host>-swap` is a state comparison, and `oracle-<host>-network` is a
`printf | tee` pipeline. The mapping document already concluded that neither
should be absorbed by a declarative file format.

`config/upkeep/declarative-poc.json` keeps the `-poc` copies as the harness
fixture: the POC suite plans and runs them with faked tools, so a live run and a
test run do not touch each other. When the two disagree, the manifest wins.

## Guards the scripts keep themselves

Four of the nine script jobs stay scripts, and the allocator cannot fix the
defects they carried: it can retry a job, but it cannot un-truncate a file, and
it can only gate a script from outside. They were therefore edited in place,
keeping the same path and argv so the rollback story is unchanged.

| script | what changed | why the DAG cannot do it |
| --- | --- | --- |
| `-ssh-upkeep.sh` | renders each phone into a dot-prefixed temporary file next to its target and renames only after every phone rendered; a mountpoint guard; `set -u`; a missing `ip.json` fails with the last good config intact | a retry would re-run a truncating open; the old script had already emptied the file for phone one when phone two failed |
| `-upkeep-act-logs.sh` | target is under the pool (`var/home/$(id -un)/Documents/IINACT/`); mount guard, plus source and target directory checks | the path was a hardcoded udisks UUID; only the script knows it |
| `-start-syncthing.sh`, `-start-transmission.sh` | mount guard above the health short-circuit and above the first `podman rm`; bind source under `/var/mnt/quadronegro`; no rootful fallback | an assert gates the job from outside; the guard must hold when a person runs the script by hand |

Two of their old properties are deliberately gone rather than reproduced:

- **the double start**: syncthing started in wave one and again inside
  `-warp-down.sh`. That was the execution-environment mistake, not a feature;
  `warp-off` restarts nothing and a Quadlet start is idempotent;
- **the second chance**: `-start-syncthing.sh` retried its own start after a
  failure. With the unit installed, a failed start is a failed unit, visible in
  `systemctl --user status` instead of being retried where nobody watches.

The mount place is a constant in all four (`pool=/var/mnt/quadronegro`). There
is deliberately no environment override: the harness rewrites that line in a
copy of the script, so nothing on a host can be pointed at a second pool by
accident.

## Trying it

Read-only inspection:

    python3 bin/upkeep-everything-2.py plan --manifest config/upkeep/declarative-poc.json
    python3 bin/upkeep-everything-2.py plan --manifest config/upkeep/quadronegro.json
    python3 bin/upkeep-everything-2.py plan --phase shutdown --manifest config/upkeep/quadronegro.json

Execution uses the same allocator and backends:

    python3 bin/upkeep-everything-2.py run podman-build-poc --local --manifest config/upkeep/declarative-poc.json
    python3 bin/upkeep-everything-2.py run quadronegro-mount --local --manifest config/upkeep/quadronegro.json

The quadronegro jobs require live block devices, a mounted `/var/mnt/quadronegro`,
passwordless `sudo -n`, and (for the systemd backend) user credentials. With
`--local` they fail closed at the first missing assert or credential; that is
the intended dry-run substitute. There is no execution path that accepts
credentials without systemd.

The proof-of-concept harness is host-neutral and uses fake tools:

    tests/upkeep-poc/run.sh

`./lint.sh` now runs it after the documentation gate, so a shape that drifts
fails the repository gate instead of only a hand-run check. It covers: numbered
plan output, phase selection, serial step order, stop-on-first-failure,
descendant skip, `allow_failure`, loud asserts, fail-closed credentials, the
deferred credentials path, the one-SSH remote step transport, the shutdown
ordering, the idle report and its exit-2 verdict, the atomic `-ssh-upkeep.sh`
behaviour with a fake `mountpoint`, a full `run --local` of the live
`config/upkeep/jobs.json` against faked tools, backward compatibility with that
manifest, the promoted jobs (no remaining script hop for the build, the two
start units, or the Oracle services and containers), and the rejection cases: an
unknown job field, the legacy `steps` field, a flat `argv`, an empty `argv` or
empty inner argv, `allow_failure` out of range or on a script, a script plus
`argv`, an invalid phase, credentials on a remote job, an unknown assert kind,
an unknown expansion, an unknown default, and a job with no action. It does not cover live `cryptsetup`, real `systemd-run` credential
loading, Quadlet unit generation, or an Infisical machine identity.

## Viability assessment

The reference is gated now: `./lint.sh` runs the POC harness after the
documentation gate, and the harness rejects shape drift. It is host-neutral,
which is also its limit: it proves semantics, not the host. No claim below is a
live-host claim; the current working container has no `systemd`, `podman`,
`cryptsetup` or `infisical`.

| candidate | new shape | evidence | verdict |
| --- | --- | --- | --- |
| `bin/upkeep-local/podman-build.sh` | `podman-build` steps | serial order and stop-on-failure tested; plan shows 3 steps | promoted into `jobs.json`; the script stays as rollback |
| `bin/-start-syncthing.sh` | `config/quadlet/syncthing.*`, and the `syncthing` job now starts the unit | Quadlet source at `19c75a78`: `Type=bind` validates the device and adds a mount edge | promoted; needs one live Quadlet run |
| `bin/-start-transmission.sh` | `config/quadlet/transmission.*`, same job shape | same | promoted; needs one live Quadlet run |
| `bin/upkeep-remote/oracle-services.sh` | `oracle-*-services` steps | remote steps run in one SSH connection | promoted; still needs one live SSH run |
| `bin/upkeep-remote/oracle-containers.sh` | `oracle-*-containers` steps | same | promoted; still needs one live SSH run |
| `bin/upkeep-remote/oracle-network.sh` | stays a script | `printf \| sudo tee` pipeline | keep |
| `bin/upkeep-remote/oracle-swap.sh` | stays a script | genuine state comparison | keep |
| `bin/-upkeep-act-logs.sh` | stays a script | move + zstd + `xdg-user-dir` | keep |
| `bin/-ssh-upkeep.sh` | stays a script, now atomic and pool-gated | unmounted refuses; both phones render; a rerun is byte-identical; a missing `ip.json` keeps the old config and leaves no temp file | keep |
| `bin/-ts6.sh` | `config/quadlet/ts6.*`, disabled | no `[Install]`, `Pull=never`, pool-backed bind volume | declared, not installed; needs one live `daemon-reload` to prove generation |
| `globalping-probe` (rootful) | `config/quadlet/globalping-probe.container` | system scope, `WantedBy=multi-user.target`, token in a `0600` root file; the POC step was deleted; `deploy-system.sh` re-installs the unit and only withholds the start when a hand-made container owns the name | deployed by `deploy-system.sh`; removes the sudo gate DR-051 recorded |
| `bin/-archive/-upkeep-ipv6.sh` | parked | bashisms under a `#!/bin/sh` shebang; needs a key the backend does not pass | archived |
| `bin/-archive/-upkeep-workspace.sh` | parked | superseded by `~/agentcontainer/datalakehouse/`; a `find -o` precedence bug | archived |
| `bin/-archive/-bc-yt-dlp.sh`, `-nat-pmp.py`, `-nat-pmp2.py` | parked | not maintenance work | archived |
| `bin/-upkeep-everything.sh` | `upkeep-everything-2.py` | the existing allocator | already replaced |
| quadronegro unlock and mount | `config/upkeep/quadronegro.json` boot jobs | plans cleanly; asserts and credential rules tested | host-blocked |
| quadronegro shutdown | `stop-writers` -> `unmount` -> `lock-members` | lifecycle test proves the order | host-blocked; systemd should own final authority |
| quadronegro secrets | `credentials` + `LoadCredentialEncrypted` | fail-closed and deferred path tested | host-blocked; no machine identity yet |

Two host filters bound the claim. The Termux note
[termux-orchestration](research/termux-orchestration.md) re-runs the hypotheses
on a non-systemd Android host: the DAG, serial steps, typed file/environment
asserts, declared token weights, run lock and one-SSH-per-job transport survive;
the systemd executor, `tmpfiles.d`, Podman/Quadlet volumes and the shutdown-order
chain do not. [The cross-host note](research/cross-host-systemd.md) confirms the
other boundary: there is no upstream distributed systemd control plane. Fleet
was the closest cluster-level systemd and is gone; Kubernetes and Nomad are the
replacements. The allocator therefore stays a single-owner DAG, and a future
cluster is a separate control plane, not a manifest field.

What remains not viable, and why:

- the allocator is not a shutdown authority. It can express the chain, but a
  user-manager oneshot is not pulled into shutdown without a system unit, and
  the mount is a system-level unit. Nothing here can refuse a shutdown either:
  no unit may veto the transaction, so the refusal has to come from logind — see
  the interim inhibitor below;
- the external disk is a system mount while the Quadlet units are user units
  in the POC, so the ordering edge crosses managers. Moving the containers and
  volumes to system Quadlet is *not* a drop-in: in a `.container` unit `User=` is
  `podman run --user`, so Podman still runs as root with root's image store,
  root's network namespace and root's view of the bind mount — the container
  process is unprivileged, the manager is not, and it is no longer the user's
  rootless Podman. A system unit that really runs the user's rootless Podman
  needs `[Service] User=` plus that user's lingering runtime directory, which is
  the same dependency problem in a different costume. Note that host `deck`
  already lingers, for the tmux units of REQ-9 rather than for anything on the
  pool: the coding agent's uid is not a payload identity and must not become
  one. **Resolved in favour of the user manager** (shape A, below): the payload
  keeps its own declarative `systemd --user`, because that is where Quadlet,
  the user store, `:U` ownership and `pasta` already are, and the alternative is
  a hand-built runtime directory, a hand-built store and hand-written container
  command lines. The cost is the seam: a per-payload system oneshot that calls
  `systemctl --user --machine=<name>@.host`, ordered before the mount's
  shutdown, and `RequiresMountsFor=` on `user@<uid>.service`. That seam is
  accepted as the price of not re-implementing a user manager;
- the fourth LUKS candidate (`545db2db-...`) and the Infisical machine
  identity are inventory/secret questions, not schema questions;
- `allow_failure` is on probation: idempotent verbs may remove the remaining
  need for it;
- there is no condition-skip form and no generic volume schema; Quadlet owns
  volumes, and the mapping argues those are the right omissions.

Nothing was deleted. The scripts that stay are the rollback material and the
comparison baseline for every row above; the five files that are not upkeep
jobs at all moved to `bin/-archive/`, which keeps the `-` prefix the linter
already excludes, with a README that explains each one.

## What is deliberately not done

- No run-level lock. Two allocator invocations still do not coordinate, and a
  daily run could overlap the shutdown chain (DR-049 notes the same gap).
- No condition-skip form (`skip_if` / `Condition=`); only loud asserts.
- No generic post-step verification kind. The mount job uses `findmnt` as its
  second step; `umount` and `luksClose` fail on their own, and a dedicated
  "now it is gone" check is a follow-up.
- No automatic installation of the **user** Quadlet units: `deploy.sh` does not
  install `config/quadlet/*.container`, and the `crypttab/fstab` examples are
  reference copies. The **system** half is installed: `deploy-system.sh` renders
  `config/quadronegro/pool.json` and installs the pool units, the close pass, the
  cryptsetup drop-ins and the managed blocks, and it installs the rootful
  `globalping-probe` unit with its seeded token file, because that probe cannot be
  a user unit at all. Both are installed but neither is enabled or started.
- No credential provisioning, no TPM/clevis, and no change to the documented
  threat model.
- No volume schema in the allocator: Quadlet owns volumes, as the mapping note
  recommends.
- `config/upkeep/jobs.json` did change: the `argv` shape, the promoted
  declarative replacements, edges instead of wait barriers, pool asserts and one
  `extdisk` weight. It is still the same DAG with the same names, and nothing
  runs it yet, so the rollback is a git checkout rather than a flag.
- No unit installed, enabled or started on this host, and no image pulled. No
  `daemon-reload` was run here either, so even the generated unit names are
  unverified; the `deploy.sh` install path was exercised against faked `sudo`,
  `podman` and `systemctl` in its three branches (fresh, unit exists,
  hand-made container).
- No change to `profile.d/80_path.sh`: it still appends
  `/run/media/deck/<uuid>/var/home/deck/projects/bin`, which DR-008 accepts as
  a hardcoded device identifier. Moving that entry to
  `/var/mnt/quadronegro` is a live config change and belongs in an amendment to
  that record, not in this proof of concept.

## Decisions this draft freezes

### The shapes this draft settles

- **Shape A: one declarative user manager per payload.** Each payload gets a host
  uid, a `/var/home/<name>` home and its own `systemd --user`, so Quadlet renders
  its containers, the store is the user's, `:U` chowns to the payload and the
  network namespace is `pasta`/`slirp4netns`. The seam is a system oneshot per
  payload (`systemctl --user --machine=<name>@.host`) plus `RequiresMountsFor=` on
  `user@<uid>.service`. Rejected: system units with `[Service] User=` (shape B).
  They are one manager and one ordering edge, but they re-implement the runtime
  directory, the store and the container command line — the "custom shenanigans"
  that declarative rendering exists to remove.
- **The shutdown lock is interim.** A root `quadronegro-inhibit.service` holds a
  `systemd-inhibit --what=shutdown:sleep --mode=block` for as long as the pool is
  mounted (`BindsTo=` the mount, no `[Install]`). It is deliberately blunt: it
  names no writer, and while it is up the graphical power-off *and* the physical
  power button are refused. Under A it moves to where it belongs, one per writer,
  taken by the writer's own `ExecStart` — `systemd-inhibit` is an exec wrapper, so
  the lock's lifetime is the container's and no unit exists for it at all.
- **The close pass is the controlled path's veto.** `quadronegro-parked.target`
  `Requires=` the park service, so a member that will not close fails the
  transition and leaves the operator in the pool state with the mappings intact,
  instead of "parking" over a busy mapper. No unit can veto a shutdown
  transaction, so a refusal is only possible *before* one is enqueued.

### Four questions the proof of concept has already answered

They are written down here because the records that will own them do not exist
yet.

- **One argv shape.** `argv` is `string[][]`, always; `steps` and the flat
  `argv` are rejected by name, and `allow_failure` is a list of 1-based step
  numbers. A schema whose reader has to branch on the shape of its own field is
  a schema that will be misread; `script` stays because "the body is a file that
  is inlined and shipped over SSH" is a different thing, not a second shape of
  the same thing.
- **Loud asserts, no `skip_if`.** The allocator has no condition form: a
  precondition that fails is a failed job with a named reason, its descendants
  are skipped, no retry is consumed. Quiet skipping exists only in the units,
  where `ConditionPathIsMountPoint=` and "not now" is the correct answer.
- **Monitoring is operator-side.** The allocator writes to stdout and to the
  journal; it has no notifier, no mail, no timer. Something outside it reads the
  exit status, and the design assumption is that a person does. The only thing
  the code guarantees is that it never fails quietly: name the retaining
  resource, repeat on an interval, exit 2 at the limit.
- **No knobs for facts.** The pool place is a constant in the four guarded
  scripts and an assert in the manifest; a host that mounts the pool elsewhere
  edits the line. `UPKEEP_POOL` never shipped. Overrides are a harness concern,
  and the harness rewrites a file instead of exporting a variable.
- **Shutdown outranks starts.** A run yields when the shutdown chain is active —
  but only for *starting* work. Stops, unmounts, lock closes and the ordering
  that makes them safe are wanted during shutdown; refusing those would be worse
  than the overlap the rule prevents.

## Open decisions for a future record

Still open: whether `allow_failure` survives or idempotent verbs remove the
need; whether remote steps keep the one-SSH transport; whether credentials are
user or system credentials; whether the quadronegro lifecycle moves to system
units with the allocator keeping only maintenance jobs; and how a user-scoped
unit can be ordered after a system mount at all (see *Ordering: dependency
trees, not wait barriers* — `RequiresMountsFor=` names a unit in the same
manager, so a user unit can never see `var-mnt-quadronegro.mount`).

The records to write, in the order the work needs them: the manifest schema,
assert-versus-condition, the idle contract, the pool place, the rootful probe,
`warp-off` as a join, the scripts that stay scripts, and shutdown precedence.
The proof of concept exists to make those choices testable, not to pre-empt
them; the five bullets above are the part it did settle.
