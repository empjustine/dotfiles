---
id: quadronegro-pool
type: architecture-design
status: draft
title: "quadronegro: the pool declaration, its renderer and the derived units"
parent: index
references: [index, declarative-upkeep-poc, system, research-workload-provisioning, research-multi-uid-access, research-quadronegro-design]
---

# quadronegro: the pool declaration, its renderer, and the two examples

This directory holds **one declaration** and the **annotated reference copies**
of what used to be hand-written units. The installed units are generated, not
checked in:

| file | role |
| --- | --- |
| `pool.json` | the host facts: mount point, filesystem UUID, LUKS members, payload users |
| `../bin/quadronegro-render.py` | validates the declaration and renders the system artifacts |
| `../deploy-system.sh` | installs the rendered tree under `/etc` and `/usr/local/libexec` |
| `*.example` | reference copies with the reasoning; they are **not** installed and are no longer the source |

The `*.example` files stay because their comments are the rationale (why
`noauto`, why `BindsTo=`, why the parked target exists). When reasoning changes,
change it here and in the renderer; when a UUID or a range changes, change
`pool.json` only.

## The rule: facts are derived, never typed

Everything in `pool.json` is a fact about the machine. A UUID typed from memory
is a unit that fails to start, not a silent fallback — which is why the
declaration is validated strictly and why `plan` refuses a declaration it cannot
render.

### The LUKS members

~~~sh
# Which block devices are LUKS members, and which of them belong to this pool:
lsblk -o NAME,TYPE,FSTYPE,UUID,SIZE
sudo cryptsetup isLuks /dev/disk/by-uuid/<uuid> && echo "is LUKS"

# The members of a mounted btrfs filesystem, by their mapper names:
sudo btrfs filesystem show /var/mnt/quadronegro
#   Label: none  uuid: a95e1c63-2126-4d6c-b682-7dfbc2d1b631
#   	Total devices 3 FS bytes used ...
#   	devid    1 size ... used ... path /dev/mapper/luks-3ddf2a7e-...
~~~

Each `/dev/mapper/luks-<uuid>` is one `members[].uuid`. The `luks-` prefix and
the member name are derived (`luks-<uuid>`), not declared: two names for one
mapping is one name too many.

### The filesystem UUID

~~~sh
sudo btrfs filesystem show /var/mnt/quadronegro | head -1   # the uuid: field
findmnt -no UUID --target /var/mnt/quadronegro              # the same, while mounted
~~~

This is the **filesystem** UUID, not a member UUID. `What=/dev/disk/by-uuid/<fs>`
is what the mount unit uses, because a btrfs multi-device filesystem mounts from
any complete set of members and the member units are ordered separately.

Do not add a fourth candidate (the tracked `545db2db-...`) until
`cryptsetup isLuks` says it is a member of *this* filesystem: a plausible UUID
in this file is a boot-time unlock attempt against an unrelated disk.

### The mount point and its unit name

~~~sh
systemd-escape -p --suffix=mount /var/mnt/quadronegro
# var-mnt-quadronegro.mount
~~~

The renderer computes the same name and refuses a mount point containing a
hyphen: systemd escapes `-` as `\x2d` in path-derived names, so a hyphenated
pool would put a backslash in every filename and every `after` edge (DR-054).

### Payload users

`users` is empty today: every workload still runs as uid 1000. An entry is one
host identity, its scratch home, its groups, and a subid range:

~~~json
{
  "name": "u0_a200",
  "uid": 10200,
  "home": "/var/home/u0_a200",
  "groups": ["media-ro"],
  "subid": {"start": 524288, "count": 65536},
  "linger": true
}
~~~

The renderer refuses an overlapping range, a uid below 1000, a count under 65536
(rootless Podman needs at least a full 65536), and a home that is not
`/var/home/<name>` or `/home/<name>`. The last one is the load-bearing check:
the pool is never a home, because a parked disk would take logind,
`systemd --user`, Podman and ssh down together. A payload reaches the pool
through a bind mount inside its own home (`~/quadronegro`), which is a later
step; `pool.json` only declares the identity.

Subid ranges are a ledger: allocated once, never reused. A changed range maps
wrong ids silently, which is why overlap is an error rather than a warning.

## The workflow

~~~sh
# 1. edit pool.json (UUIDs, members, users)
# 2. see exactly what would change, as the user who will run the deploy:
bin/quadronegro-render.py plan
#    new       0644 /etc/systemd/system/var-mnt-quadronegro.mount
#    changed   0644 /etc/crypttab
#    unchanged 0644 /etc/subuid
# 3. install:
sudo ./deploy-system.sh
~~~

`plan` is the same code path as the deploy's first step: rendering is
unprivileged and writes nothing outside `--out`, so a deploy can be read before
it is run. `--prefix DIR` stages the whole tree under `DIR` (targets included),
which is how the test harness runs the real script without root.

The deploy **installs**: it does not choose the pool's state.

~~~sh
systemctl start quadronegro-pool.target      # unlock (or adopt), mount, writers reach the pool
systemctl enable quadronegro-parked.target   # boot into the parked state
~~~

Both are operator decisions and both are printed by the deploy rather than
taken.

`quadronegro-pool.target` is never enabled: the two targets conflict, and the
safe state is the one worth enabling.

## Who opens the mapping

Either you, or systemd. Unlocking by hand before starting the pool is the normal
path, because the pool is opened while someone is at the machine, not at boot:

~~~sh
sudo cryptsetup open /dev/disk/by-uuid/<member-uuid> luks-<member-uuid>
systemctl start quadronegro-pool.target
~~~

The renderer makes that work rather than tolerating it. The mount's
`Requires=`/`After=`/`BindsTo=` name the **mapper device unit**
(`dev-mapper-luks\x2d<uuid>.device`, hyphens escaped like the mount name itself),
not the `systemd-cryptsetup@` unit that may have created it: a device unit appears
for whoever opened the mapping. Each unlock unit carries
`ConditionPathExists=!/dev/mapper/luks-<uuid>`, so on an already-open member it
stands down instead of failing on a busy device - and the mount does not notice,
because it was never waiting on that unit.

The `BindsTo=` follows the same rule in reverse: a member that disappears - a
cable, or `cryptsetup close` typed by hand - stops the mount before btrfs sees a
half-device.

## Two homes, one name

The coding agent runs as a user called `deck` inside a container. That is **not**
the host account of the same name, and its home is disposable.

- `${HOME}` in `config/upkeep/quadronegro.json` is the **host** account's home -
  the one that runs `cryptsetup` and the upkeep manifest. It lives on `/var/home`.
- The durable copy of the key material is root-owned:
  `/etc/credstore.encrypted/luks-<uuid>`, referenced by the rendered
  `LoadCredentialEncrypted=` drop-ins. The manifest's user-level credstore is the
  interim/rollback copy, deliberately a second copy rather than the same file.
- The container's `$HOME` is scratch. Anything written there - including a
  credstore - is rebuilt, so it must never be the only copy of a key, and the
  pool is never chowned to that uid.

## Shutdown is refused while the pool is mounted

No unit may veto a shutdown transaction, so the refusal comes from logind:
`quadronegro-inhibit.service` holds
`systemd-inhibit --what=shutdown:sleep --mode=block` for as long as the mount is
up, and a graphical "Power Off", `loginctl poweroff` or the physical power key
is then **refused**, naming `quadronegro` and the reason in the session's dialog.

That is deliberate and blunt: it does not know which writer is busy, and it also
swallows the power button while the pool is mounted. Power off in this order
instead:

~~~sh
systemctl start quadronegro-parked.target   # close pass; fails loudly if a member will not close
~~~

The parked target `Requires=` the close pass, so a failure there leaves you in the
pool state with the mappings intact rather than "parked" over a busy mapper. If
the close pass fails while a container is still writing, stop the writers first
(`systemctl --user stop syncthing.service transmission.service` for the POC
Quadlet units).

Escape hatches, in order of preference: park; `systemctl stop
quadronegro-pool.target` (which drops the inhibitor, at the cost of the clean
close); `systemctl poweroff --force` twice; a five-second power-key hold.

**This lock is interim.** It is one holder for the whole mounted state because
today the writers are Quadlet units in the deck user manager, and Quadlet owns
their `ExecStart`. The target shape gives each payload its own declarative user
manager, and then each writer takes its own lock in its own `ExecStart` —
`systemd-inhibit` is an exec wrapper, so the lock's lifetime is exactly the
container's, it names the writer in the dialog, the power button works whenever
nothing is running, and no inhibitor unit exists at all.

## What gets installed, and why it is a renderer

| artifact | why it cannot be hand-written |
| --- | --- |
| `var-mnt-quadronegro.mount` | one `Requires=`/`After=`/`BindsTo=` line **per member's mapper device**, and the filesystem UUID |
| `quadronegro-pool.target`, `quadronegro-parked.target` | the member unit names again, plus the mutual `Conflicts=` |
| `systemd-cryptsetup@luks-<uuid>.service.d/quadronegro.conf` | one `TimeoutStartSec=` per member: the generated unit sets `TimeoutSec=infinity`, so a stalled disk otherwise holds the job forever |
| `/usr/local/libexec/quadronegro-park` | the member list, twice (close, then verify) |
| `quadronegro-inhibit.service` | a `systemd-inhibit` block lock, interim: under the target shape it moves into each writer's own `ExecStart` |
| `/etc/crypttab` | one `noauto` line per member, **merged** into a file the host also owns |
| `/etc/sysusers.d/quadronegro-users.conf`, `/etc/subuid`, `/etc/subgid`, `/etc/tmpfiles.d/quadronegro-linger.conf` | the identities and their ledger entries; the subid lines are the one place with no upstream executor |

`/etc/crypttab`, `/etc/subuid` and `/etc/subgid` are shared files, so the
renderer emits a **block** with `BEGIN`/`END` markers and the deploy replaces
just that block: foreign lines survive, a second run changes nothing, and the
existing file's mode is kept (`/etc/crypttab` is root-only on some hosts).
`sysusers.d` and `tmpfiles.d` get files of their own, replaced whole.

Three things follow from `/etc` being one copy per ostree deployment and not
storage: the tree is re-installed on every run (`cmp -s` decides
`unchanged`/`installed`), a rollback restores an older `/etc` and therefore
needs the deploy run again, and nothing here writes to `/var/lib`.

## Verifying on a real host

~~~sh
systemctl cat var-mnt-quadronegro.mount          # the rendered unit, as systemd sees it
systemd-analyze verify /etc/systemd/system/var-mnt-quadronegro.mount
systemctl start quadronegro-pool.target
findmnt -no SOURCE,FSTYPE /var/mnt/quadronegro   # /dev/mapper/luks-... btrfs
cryptsetup status luks-3ddf2a7e-ca8a-42a7-be96-27cbdf1ca49b
systemctl stop quadronegro-pool.target && systemctl start quadronegro-parked.target
ls /dev/mapper/luks-*                            # nothing of ours survives the close
systemd-inhibit --list                           # one entry while the pool is mounted
journalctl -b -u 'systemd-cryptsetup@luks-*'     # a failed unlock says which member
~~~

The failure modes are meant to be loud: a missing member fails the pool target
(not a degraded mount), a failed member stops the mount (`BindsTo=`, which
`Requires=` alone does not), and a mapping that survives the close pass fails
`quadronegro-park.service` instead of being cleaned up quietly.

## Tests

~~~sh
sh tests/deploy-system/run.sh
~~~

The harness runs the real `deploy-system.sh` against a staged prefix with fake
`systemctl`/`podman`/`systemd-sysusers`/`systemd-tmpfiles`: fresh install,
unchanged re-run, drift correction, foreign-line survival in `/etc/crypttab`,
the renderer's rejections, and the payload-user path. It is wired into
`lint.sh`, so a shape that drifts fails the same gate as the shell and the docs.
