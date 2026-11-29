---
id: research-quadronegro-gaps
type: working-list
status: active
title: "Quadronegro gap register: what the pool corpus is missing, leaves ambiguous, or already decides"
parent: index
references: [index, system, decision-log, declarative-upkeep-poc, research-quadronegro-audit, research-quadronegro-design, research-quadronegro-availability-threats, research-multi-uid-access, research-workload-provisioning, research-workload-isolation-egress, research-key-custody, known-issues]
---

# Quadronegro gap register

The pool corpus arrived as one working session's worth of proposal: three research
notes, DR-054 through DR-057, a declaration and a renderer, a root deploy, a
lifecycle manifest and two harnesses. It is coherent enough to read and
incomplete enough that several decisions cannot be taken without the owner, and
the incompleteness is unevenly distributed — some parts stop at a name, others
decide more precisely than the evidence behind them supports.

This register lists those places so they can be answered one at a time. It
decides nothing: no code, manifest or existing document was changed to write it.
An entry is removed when the underlying gap is settled, and the settlement is
recorded where it belongs (a DR for a decision, the owning note for a fact).

## How to read an entry

Each entry carries four fields:

- **Where** — the files and lines that disagree or stop short.
- **What** — the gap in one sentence, then the evidence for it.
- **Settled by** — the answer that closes it, phrased as the question to answer.
- **Start** — `now` when work can begin without the answer (the answer only
  changes what the work says), or `waits on ...` naming the entry that blocks it.

Statuses: **open**, **partial**, **resolved** — the same three `known-issues.md`
uses, because this is the same kind of list for a narrower subject.

## Provenance

- Read: `config/quadronegro/{pool.json,README.md,*.example}`,
  `bin/quadronegro-render.py`, `deploy-system.sh`, `config/upkeep/{quadronegro.json,jobs.json,declarative-poc.json}`,
  `config/quadlet/*`, `docs/declarative-upkeep.md`, the three
  `docs/research/quadronegro-*.md` notes, the satellite notes they cite,
  DR-054…DR-057, `tests/deploy-system/run.sh`, `tests/upkeep-poc/run.sh`.
- Executed here: `node docs/spec-check.mjs` → exit 0; `bin/quadronegro-render.py
  plan` and `render`; `tests/deploy-system/run.sh` → 60 checks, exit 0;
  `tests/upkeep-poc/run.sh` → 102 checks, exit 0; `shfmt -d` and `shellcheck`
  over the 25 tracked `*.sh`/`*.bash` files → no findings. `zsh -n` was not run
  (no zsh, and it does not install from mise here — see Y5).
- This host's toolchain comes from mise and uv, and none of it is selected by
  default: `python3` is absent (`uv run python` is not what the scripts call),
  `shellcheck`/`shfmt` are installed but have no version set, `cmp` from
  diffutils is absent, and zsh is unavailable. The exact recipe that made the
  runs above possible, and the reason each one failed without it, is Y3–Y5.
  Anything in this register that reads "unverified" was verified after that
  recipe was found; the two harnesses pass.
- Out of scope by the owner's instruction: the satellite notes are cited only
  where they contradict the pool corpus; their own open questions are not
  registered. `~/unraid-at-home/` was not inspected.

## Missing

Something is named and relied on, but no artifact implements it, or the shape
stops one step before an observable end state.

### M1. Nothing decides whether the pool is up at boot or only in an attended window · open

**Where** `deploy-system.sh:209-211`, `config/quadronegro/pool.json:14-17`,
`bin/quadronegro-render.py:347-352`, `docs/research/quadronegro-at-home-audit.md:178-179`.

**What** The corpus holds both shapes at once and never chooses. The deploy
prints `systemctl start quadronegro-pool.target` and
`systemctl enable quadronegro-parked.target` and takes neither action, so out of
the box the host boots into neither state. The renderer's comments assume the
attended reading ("the pool is started while someone is at the machine, not at
boot", so a `ConditionPathExists=!/dev/mapper/…` skip is harmless), while the
parked-target design assumes the boot reading (something must be enabled at boot
for the parked state to mean anything), and the shutdown inhibitor in the README
assumes the mount is normally up. The audit's own open question 4 ("does any
workload need the pool mounted continuously, or can it be a maintenance
window?") is still unanswered, and it is the question every other lifecycle
decision hangs from — including whether the allocator or systemd owns shutdown.

**Settled by** One answer: is the pool (a) mounted from boot, (b) mounted only
while the owner is present, or (c) mounted to a schedule? Then: which target is
enabled, and does `quadronegro-parked.target` ship enabled by the deploy or by a
documented manual step?

**Start** `now` for writing the three shapes down as the choice itself — the
renderer already supports all three, so the answer only says which command the
deploy prints last.

### M2. No artifact creates the key file the durable credential path assumes · open

**Where** `config/quadronegro/README.md:166-170`,
`config/quadronegro/pool.json:18-30`, `bin/quadronegro-render.py:165-172,362-374`,
`config/upkeep/quadronegro.json:40-42`.

**What** Three positions, none of them a working installation. (1) The README
states the durable key copy is root-owned at
`/etc/credstore.encrypted/luks-<uuid>` and is "referenced by the rendered
`LoadCredentialEncrypted=` drop-ins". (2) The renderer only emits
`LoadCredentialEncrypted=` when a member declares a `credential` field, and
`pool.json` declares `"key": "none"` for all three members, so nothing is
rendered today. (3) The lifecycle manifest reads
`${HOME}/.config/credstore.encrypted/luks-<uuid>` — a user-level path in a
different store, described in the README as "the interim/rollback copy". Nothing
in the tree writes, encrypts, rotates or validates any of these files:
`deploy-system.sh` installs units and merges `/etc/crypttab`, `/etc/subuid`,
`/etc/subgid`, and seeds only the probe token.

**Settled by** Where the key material lives (system credentials under
`/etc/credstore.encrypted` or user credentials under
`$XDG_CONFIG_HOME/credstore.encrypted` or both, and if both, which is
authoritative during an unlock), plus which command seeds the authoritative copy
and what the renderer should do when a member's credential is absent but the
policy requires one.

**Start** `now` for the decision text; the seeding step is what waits on it. This
is also `declarative-upkeep.md`'s own open item "whether credentials are user or
system credentials", still open.

### M3. The five live-host questions have no owner, no step and no record · open

**Where** `docs/research/quadronegro-at-home-audit.md:165-179` (five questions),
`docs/research/quadronegro-availability-and-threats.md:316-327` (five more),
`docs/research/quadronegro-at-home-design.md:276-280` (placeholders).

**What** Ten questions for the live host are written as prose in three notes and
never reach an artifact. Two of them are load-bearing for code that exists:
whether `545db2db-…` is a fourth member (A2) and whether the host's Podman is
rootless-with-linger or rootful (A12). Answering them requires one sitting at the
machine with `cryptsetup isLuks`, `findmnt`, `loginctl show-user`, `podman info`
— none of which is scripted anywhere, and none of which is assigned to a
document or a date.

**Settled by** Each question answered in the note that asks it, with the command
that answered it; the ones that turn out to be decidable from the repository
deleted instead of carried.

**Start** `now` — one host session plus paste-back, no design dependency. This is
the cheapest entry in the register and it unblocks A2 and A12.

### M4. `bin/workload-apply` and `config/workloads/*.json` are named, absent, and unreplaced · open

**Where** `docs/research/workload-provisioning.md:117-118,133,340-343,374-377`.

**What** The provisioning note's worked example is an allocator job whose steps
are `./bin/workload-apply apply --phase system config/workloads/promnesia.json`
and the same with `--phase user`. Neither the binary nor `config/workloads/`
exists, and the note leaves the replacement shape open ("a new binary or a
`render` job field in the allocator"). Meanwhile the renderer has grown a
`users` section in `pool.json` that renders sysusers/tmpfiles from the pool
declaration — a third candidate that the note does not mention, because it
arrived after the note.

**Settled by** Which of the three is the provisioning path: a separate
`workload-apply`, a `render` step inside the allocator, or the pool declaration's
`users` list extended beyond payload identities to full workload declarations.
One of them should then be deleted.

**Start** `now` for the choice, since the renderer's `users` shape is already a
working precedent to compare against; the code waits on the choice.

### M5. The uid/subid ledger has two incompatible shapes and no implementation · open

**Where** `docs/research/workload-provisioning.md:54,133,156,342-343`,
`bin/quadronegro-render.py:174-200`, `config/quadronegro/README.md:79-102`.

**What** Two ledgers, both unimplemented. The provisioning note wants
`"subid": "auto"` resolved against "a JSON file with the assigned numbers,
checked for collisions and never decremented"; the README wants the number
written into the declaration by hand, with the allocator refusing an overlap
("Subid ranges are a ledger: allocated once, never reused"). The renderer
implements only the second, and would reject `"subid": "auto"` outright
(`require(subid, "start", …, int)`). Neither shape has a file, a writer or a
free-list query. `545db2db`-style risk: a changed range silently maps ids wrong,
which is why the renderer makes an overlap an error rather than a warning — but
nothing prevents two declarations from taking the same range.

**Settled by** Is the ledger the declaration itself (hand-assigned, reviewed in
git) or a separate state file the renderer reads and updates? If the former, say
so and delete `"auto"`; if the latter, it needs a path, a shape and a collision
rule.

**Start** `now` for the decision; the README's version already works for one
user and only breaks at the second.

### M6. Five assert kinds the notes use do not exist in the assert library · open

**Where** `docs/research/workload-provisioning.md:243-254`,
`bin/upkeep_asserts.py:29-35`.

**What** The provisioning note asserts `user_exists`, `subid_present`,
`unit_active`, `port_bound_on` and `file_contains`, and says in the same
paragraph that they "are new". The library implements seven other kinds —
`path_exists`, `path_is_dir`, `path_is_mount_point`, `command_exists`,
`block_device_exists`, `credential_present`, `env_present` — and no manifest
uses the five named ones. Nothing tracks the gap: an unknown kind is a schema
error, so the note's example manifest cannot run, and the gate cannot see that
the note names kinds the library does not have (Y2).

**Settled by** For each of the five: implement it, or replace it with a
`command_exists` plus a shell step that checks it. `port_bound_on` is the one
that needs a decision rather than a rewrite, because "bound on" can mean `ss`
output, a connect attempt, or a container port mapping.

**Start** `now` — four of the five are mechanical once the choice is made.

### M7. The `.owner` marker has no producer · open

**Where** `docs/research/workload-provisioning.md:194-195,250`.

**What** One assert reads `/var/mnt/quadronegro/workloads/promnesia/.owner` for
the uid `10204`, which presumes something writes that file when a workload's
directory is created. The tmpfiles lines in the same example create the
directory and set owner/mode but write no marker; nothing else mentions `.owner`
in the tree. The marker is the only durable statement of which uid owns a
directory on a filesystem whose own ids mean nothing after a remap.

**Settled by** Is `.owner` real (then: written by tmpfiles, by the provisioning
step, or by the first workload start) or is ownership read from the filesystem
and the assert should be `stat`-based? Writing a uid into a file inside a
directory the workload can write is itself a decision.

**Start** `now` for the decision; it is a one-line producer either way.

### M8. The workload launcher and its Landlock domain are prose only · open

**Where** `docs/decisions/dr-056-workload-launcher-applies-landlock.md`,
`docs/research/workload-isolation-and-egress.md:96-112`.

**What** DR-056 records that the workload launcher applies a Landlock domain, and
the isolation note specifies per-workload uids, slices and netns. No launcher
exists, no `pool.json` user has a `landlock` field, and the pool corpus never
names the thing that starts a workload: the Quadlet units are installed by
nobody (`declarative-upkeep.md` lists "no automatic installation of the user
Quadlet units" as deliberately not done), and the manifest starts services by
`systemctl --user start syncthing.service …`. A decided record therefore
constrains a component that has not been designed.

**Settled by** Whether the launcher is a new binary, a Quadlet wrapper, or the
allocator, and whether the domain is declared per workload or derived. Until
then DR-056 should be marked draft-and-unimplemented rather than active.

**Start** `waits on M4` (same missing component) and on A12 (which manager).

### M9. Nothing measures "sync is complete" before the unmount · open

**Where** `docs/research/quadronegro-at-home-audit.md:178-179` (question 5),
`config/upkeep/quadronegro.json:145-180`, `bin/quadronegro-render.py:376-402`.

**What** Both shutdown paths stop the writers, run `sync`, unmount, and close the
members. `sync` returning is not "Syncthing finished its folder" or "Transmission
finished its torrent"; the audit asks exactly that and the answer never arrives.
The renderer's park script is explicit that it "does not know which writer is
busy" — it stops units and hopes. The three plausible gates (Btrfs writeback,
Syncthing folder completion API, Transmission torrent completion) have different
failure modes, and a parking transition that ignores them can close a mapping
under a half-written file.

**Settled by** What counts as synced for each writer, and whether a hung writer
aborts the park (stays mounted, loud) or is killed (parks anyway, data risk).
This is the same question the shutdown inhibitor answers bluntly, so the two
should be decided together.

**Start** `now` for the policy; any assert that implements it waits on the policy.
This is the entry most likely to be answered wrongly by guessing, because "run
`sync`" reads like it already answers it.

### M10. A failed mount or a failed park has no documented operator path · open

**Where** `bin/quadronegro-render.py:113-121,323-352`,
`config/quadronegro/quadronegro-park.service.example:88-98`,
`config/quadronegro/README.md:154-176`.

**What** The renderer's refusals (no `nofail`, no hyphen, no duplicate UUID) are
the only guard, and they run at render time, not at boot. When a member is
missing at start, the mount fails loud and the pool target fails; when the park
pass leaves something open, its script exits 1 with one line on stderr. Neither
outcome has a documented next step, a notification, or a state to return to —
`quadronegro-parked.target` and `quadronegro-pool.target` are described as the two
states, but a host in neither state (mount failed, mappings half-open) is not
described at all, and that is the state an operator actually meets.

**Settled by** The recovery procedure for each failure, and whether the parked
target is entered unconditionally on a mount failure (`OnFailure=`) or only by
an explicit command.

**Start** `now` — writing the two procedures needs no decision beyond M1.

### M11. No unit or timer runs the allocator, and no scope decides which manager · open

**Where** `bin/upkeep-everything-2.py:800-807`, `config/upkeep/jobs.json:1-9`,
`config/upkeep/quadronegro.json:145-171`, `config/systemd/user/tmux-upkeep.*`,
`docs/declarative-upkeep.md:687-690`.

**What** `upkeep-everything-2.py` takes a manifest and a phase under the *user*
manager (its backends are `systemctl --user` and tmux) — and no timer, unit or
deploy step installs it, so its cadence is wherever the operator types it. The
same note lists "how a user-scoped unit can be ordered after a system mount at
all" as still open, while `config/upkeep/quadronegro.json` already does exactly
that: its `quadronegro-mount` job asserts `path_is_mount_point` on a system mount
and its `stop-writers` job calls `systemctl --user`. The pool's writers are
therefore assumed to be user units while the pool is a system mount, and the
previous session's own summary records the same item as open ("which writer
manager owns the units is the open question").

**Settled by** Which manager owns the writers (and so whether `--user` is right),
what starts the allocator and on what schedule, and whether the pool lifecycle
stays duplicated in the allocator at all (A6).

**Start** `waits on A6` and `A12`.

## Ambiguous

More than one answer is live in the tree; the owner has to pick one.

### A1. `quadronegro` or `quadro-negro` · open

**Where** `docs/decisions/dr-054-pool-named-quadro-negro.md:5` (the title says
`quadro-negro`), the status note in the same file, `config/quadronegro/pool.json:13`,
`bin/quadronegro-render.py:99-104`, `docs/research/quadronegro-at-home-design.md:21`.

**What** DR-054's title records `quadro-negro`; its own 2026-11-25 amendment
says the hyphen was wrong because systemd escapes `-` as `\x2d`, and every
artifact uses `quadronegro`. The renderer now *rejects* a hyphenated mount point,
citing DR-054 — which is the amendment, not the title. A reader arriving at the
record first learns the name that the code refuses.

**Settled by** Retitling or re-scoping DR-054 so the decision reads
`quadronegro` (records are amended, not rewritten — a second status note is
enough), because command discovery currently depends on the reader noticing the
amendment.

**Start** `now`.

### A2. `545db2db-…` is absent from the declaration and open in nine documents · open

**Where** `config/quadronegro/pool.json:7`, `config/quadronegro/README.md:64`,
`config/quadronegro/crypttab.example:44`,
`config/quadronegro/quadronegro-park.service.example:93-95`,
`config/quadronegro/fstab.example`, `docs/declarative-upkeep.md:167,580`,
`docs/research/multi-uid-data-access.md:775`,
`docs/research/quadronegro-at-home-audit.md:167-171`,
`docs/research/quadronegro-at-home-design.md:68`.

**What** One unchecked UUID appears in nine files, each with its own hedge: "an
unverified fourth candidate" (pool.json), "do not add a fourth candidate … until"
(README), "add the fourth candidate once the inventory question is settled"
(park example), "verify with …" (crypttab example), "including whether
`545db2db-…` is a live fourth member" (audit), "a possible fourth member"
(design), and two open-question lists that carry it as an item. No file records
what was checked or what would settle it, so every reader re-inherits the same
uncertainty, and the one-line answer would delete seven of the nine mentions.

**Settled by** One `cryptsetup isLuks` / `btrfs filesystem show` on the host
(M3), then either the member appears in all six or the UUID is deleted from all
six.

**Start** `waits on M3`.

### A3. The profile is `raid1` in one note and `RAID1c2` in another · open

**Where** `docs/research/quadronegro-availability-and-threats.md:31-35`
(settled: "btrfs has no `raid1c2` … `-d raid1c2` is rejected"),
`docs/research/quadronegro-at-home-audit.md:31`,
`docs/research/quadronegro-at-home-design.md:21,92-96,133-136`.

**What** The availability note resolves the question the other two still ask:
`mkfs.btrfs` accepts `raid1`, `raid1c3`, `raid1c4`, not `raid1c2`, and the prose
"RAID1c2" in the tree means "RAID1, two copies". The design note uses `RAID1c2`
four times — including in its one-failure analysis — and the audit records
"RAID1c2" as an owner-supplied fact. A reader cannot tell whether the pool is
`raid1` or whether someone believes a profile exists that does not.

**Settled by** `btrfs filesystem df` on the host, then the three prose occurrences
corrected in the two notes that still say `raid1c2`.

**Start** `now` — the availability note already carries the correction; this is
propagation, not a new decision.

### A4. Mount options: `defaults,noatime` declared, `nodev,nosuid,noexec` recommended · open

**Where** `config/quadronegro/pool.json:13`, `config/quadronegro/fstab.example:76-78`,
`bin/quadronegro-render.py:113-121`.

**What** The declaration the renderer installs says `defaults,noatime`. The
reference fstab recommends adding `nodev,nosuid,noexec` "the pool holds data,
not programs" — and the renderer validates only that `nofail` is absent, so the
hardening options are quietly optional. Since the pool is where per-uid views and
workload data live (multi-uid note), `noexec` is a real decision (a workload that
must run a binary from its data directory would break) and not a default.

**Settled by** Whether any workload executes from the pool; if none does, make
the hardened option set the declared one and add its absence to the renderer's
rejections.

**Start** `now` for the decision; the `pool.json` change is what waits on it.

### A5. Two credential schemes, two owners, one lifecycle · open

**Where** `config/quadronegro/README.md:158-172`,
`config/upkeep/quadronegro.json:40-42`, `bin/quadronegro-render.py:362-374`,
`docs/declarative-upkeep.md:687-690`.

**What** The same key is described as a root-owned system credential
(`/etc/credstore.encrypted/luks-<uuid>`, consumed by
`systemd-cryptsetup` through `LoadCredentialEncrypted=`) and as a user credential
(`${HOME}/.config/credstore.encrypted/luks-<uuid>`, consumed by the allocator's
`${CREDENTIALS_DIRECTORY}`). The README presents the second as "interim/rollback"
and the first as durable, but only the second has a consumer today (the system
one is unreachable without a `credential` field), so the interim copy is the
working one — the reverse of what the README says. `declarative-upkeep.md` still
lists "whether credentials are user or system credentials" as open.

**Settled by** The decision in M2, plus: does the interim copy stay after the
durable one lands (and if so, which one does a hand-run unlock use)?

**Start** `now` for the decision; overlaps M2.

### A6. One lifecycle, two implementations, no stated authority · open

**Where** `config/upkeep/quadronegro.json`, `bin/quadronegro-render.py:376-450`,
`config/quadronegro/*.target.example`, `docs/declarative-upkeep.md:236-240,687-690`.

**What** Unlock → mount → writers → sync → unmount → close exists twice: as the
allocator manifest and as systemd targets plus the park oneshot. The note says
the manifest "is still useful where a systemd mount unit does not exist, as the
shutdown step chain, and as the testable schema", which is three roles and no
owner: the pool does have a systemd mount unit now, so the first clause has
expired, and the second duplicates the park unit. Deciding this decides M11 and
half of A12.

**Settled by** Which of the two is the pool's real lifecycle. If systemd, the
manifest stays a harness fixture only and says so at the top; if the allocator,
the targets stay examples and `deploy-system.sh` should not install the park unit.

**Start** `now` — this is a naming-and-scope decision, not new design.

### A7. Three directory layouts for the pool's payload data · open

**Where** `config/quadlet/syncthing-data.volume:16` and siblings
(`/var/mnt/quadronegro/var/lib/<name>`),
`docs/research/workload-provisioning.md:194-204`
(`/var/mnt/quadronegro/workloads/<name>`),
`docs/research/multi-uid-data-access.md:158,197-198`
(`/var/mnt/quadronegro/views/<name>`).

**What** Three top-level layouts coexist: `var/lib/<name>` (what the four Quadlet
volumes bind), `workloads/<name>` (what the provisioning note's tmpfiles create
and its asserts check), `views/<name>` (what the multi-uid note's idmapped views
mount). `views/` is plausibly the view layer over `workloads/`, but `var/lib/`
is a third place and only the Quadlet files use it.

**Settled by** The layout, written once in the pool README, with the three
consumers pointing at it.

**Start** `now`; then the Quadlet `Device=` lines follow.

### A8. Payload homes: `/var/home/<name>` or `/var/lib/workloads/<name>` · open

**Where** `bin/quadronegro-render.py:184-190`,
`config/quadronegro/README.md:82-89`,
`docs/research/workload-isolation-and-egress.md:96`.

**What** The renderer refuses any home that is not `/var/home/<name>` or
`/home/<name>`, and the README gives the reason (the pool is never a home, so a
parked disk cannot take logind down). The isolation note's `sysusers.d` line
gives the workload user the home `/var/lib/workloads/u0_syncthing`, which the
renderer would reject. Both cannot be the rule; the renderer's reason is the
stronger one, but the isolation note is what a workload implementer reads.

**Settled by** The home path for payload users, recorded in one place, with the
isolation note's example corrected.

**Start** `now`.

### A9. `"subid": "auto"` or a hand-written range · open

**Where** `docs/research/workload-provisioning.md:133,156,342-343`,
`bin/quadronegro-render.py:196-208`, `config/quadronegro/README.md:92-102`.

**What** The provisioning note's declaration uses `"subid": "auto"` and delegates
allocation to a ledger; the renderer requires `{"start": int, "count": int}` and
rejects a string with a type error the author will read as a bug. The README
describes the second and calls it a ledger without saying where the numbers live.

**Settled by** The M5 decision.

**Start** `waits on M5`.

### A10. `extdisk` capacity is 2 while every pool job takes 1 · open

**Where** `config/upkeep/jobs.json:1-9` (`"extdisk": 2`),
`config/upkeep/quadronegro.json` (every pool job declares `"extdisk": 1`).

**What** The resource token exists to serialise access to the pool: two jobs
holding the pool at once is exactly what the lifecycle is meant to prevent. With
a capacity of 2 and one token per job, two pool jobs can run concurrently — and
`jobs.json:566` already has one job taking `2`. Either the pool jobs should take
the full capacity, or the free pool pieces should be declared as separate
resources.

**Settled by** Whether the pool is exclusive (jobs take 2, or the capacity drops
to 1) or whether the token means something finer. Also worth stating: what
happens when a job that holds the pool waits on one that needs it.

**Start** `now`, and it is the kind of gap a harness can pin (two pool jobs
scheduled → assert only one is running).

### A11. Stop budgets are invented per unit · open

**Where** `config/quadlet/hister.container:16,33` ("a placeholder until one live
stop is measured", `StopTimeout=30`), `syncthing.container:19` (30),
`transmission.container:17` (60), `globalping-probe.container:35` (60),
`docs/research/quadronegro-at-home-design.md`.

**What** Four units, three numbers, one of them labelled a placeholder, and no
measurement behind any of them. The design note treats the stop chain as the
thing that decides whether a member loss is survivable, so a stop budget that
expires early (or late) changes the failure mode. The previous session's summary
records "the hister health endpoint and stop budget are unknown" as open, and the
placeholder comment agrees.

**Settled by** One measured stop per writer on the live host, or an explicit
"unmeasured, tuned by feel, revisit" note per unit. Then the comment goes.

**Start** `waits on M3` for measurement; `now` for the wording.

### A12. Rootful or rootless — never answered, and the units assume both · open

**Where** `docs/research/quadronegro-at-home-audit.md:172-174` (open question 2),
`config/quadlet/hister.container:1-40` vs `config/quadlet/ts6.container`,
`deploy-system.sh:40-60,197-200`, `docs/research/quadronegro-at-home-design.md:139,243`.

**What** The audit asks whether the installed Podman is rootless-with-linger or
rootful, and no later note answers it. The Quadlets are shaped by the answer:
three carry `[Install]`/`WantedBy=` (installable units), `ts6` has no `[Install]`
and `Pull=never` (quadlet-rendered, deliberately not enabled), and
`globalping-probe` is installed as a *system* Quadlet by `deploy-system.sh`
because it needs a privileged port. The design note adds `Before=user@UID.service`
to the mount unit for the rootless path. So the corpus supports: system Quadlets,
user Quadlets, and linger, with no line saying which the pool's writers use.

**Settled by** The host answer (M3), then one sentence per unit saying which
manager installs it. This also settles M11's `systemctl --user`.

**Start** `waits on M3`.

### A13. `declarative-poc.json`: fixture or proposal? And why two fixtures? · open

**Where** `docs/system.md:56`, `docs/declarative-upkeep.md:230-240,600-610`,
`config/upkeep/declarative-poc.json`, `tests/upkeep-poc/manifest.json`.

**What** The inventory row now calls `declarative-poc.json` "the test fixture for
the allocator"; the note it describes calls the same file "proof-of-concept
replacements for the build, local containers and verb-only Oracle scripts" —
i.e. proposed real jobs. The harness, meanwhile, does not use it: it has its own
`tests/upkeep-poc/manifest.json` plus `lifecycle.json`. Three manifests, two
described roles, one harness that ignores the one the docs name.

**Settled by** Whether `declarative-poc.json` is a fixture (then move it under
`tests/` and point the harness at it) or a proposal (then restore the note's
wording and delete the duplication).

**Start** `now`.

### A14. The park service hardcodes the mount unit's name · open

**Where** `bin/quadronegro-render.py:433` (`After=var-mnt-quadronegro.mount`),
`bin/quadronegro-render.py:99-104` (the `mount_unit()` helper), `pool.json:12`.

**What** The mount point is declared and the unit name is derived everywhere
except one literal in the park service's `After=`. Today the two agree; a
mountpoint change (or the fourth member moving the pool to another name) leaves
the park unit ordered against a unit that no longer exists, and nothing rejects
or notices it — `mount_unit()` is not called there.

**Settled by** Whether the mount point is a fixed decision (then say so and keep
the literal with a comment) or a variable (then derive the name and let the
renderer's own tests cover a renamed mount point).

**Start** `now` — it is a one-line change plus a test, whichever way it goes.

### A15. The `u0_` prefix and the uid range have no definition · open

**Where** `config/quadronegro/README.md:82-89` (`u0_a200` / uid 10200),
`docs/research/workload-isolation-and-egress.md:96` (`u0_syncthing` / 10201),
`docs/research/workload-provisioning.md:205` (`promnesia` / 10204),
`bin/quadronegro-render.py:181-184` (uid range 1000-59999, `USER_RE`).

**What** Three payload users, two conventions: `u0_a200` (with `u0_syncthing`
beside it) and a bare `promnesia`. The `u0_` prefix presumably means
"android-like user 0", borrowed from Android's `u0_a…` naming that the multi-uid
note uses as its model, but nothing says so, and nothing says whether the prefix
is load-bearing (one per pool generation? per host user?) or decorative. The
uids draw from 10200/10201/10204, so there is also a block convention with no
stated rule; `USER_RE` and the 1000-59999 range are the only definition of what a
payload name may be.

**Settled by** The naming rule for payload users and the uid block they draw
from, written next to the ledger decision (M5).

**Start** `now`.

## Over-defined

The corpus decides more precisely than the evidence supports, or records a
decision in code where the process expects a record.

### O1. `pool.json` is a strict schema over four unverified facts · open

**Where** `config/quadronegro/pool.json`, `bin/quadronegro-render.py:50-56,113-208,410-450`.

**What** Every field is required, unknown fields are errors, and four of the
values cannot be confirmed on this host (the three member UUIDs and the
filesystem UUID — M3/A2). The declaration also carries a `_comment` array inside
the contract, which the renderer allows but which means the one file that must be
exactly correct is also the file carrying prose. A wrong UUID now produces a
failed unit rather than a review comment, and the honest state ("unverified") has
nowhere to be written inside the file.

**Settled by** Either a verification step (`quadronegro-render verify` hitting
`cryptsetup isLuks`/`blkid`, or the deploy refusing to install unverified
members) or an explicit "these are typed by hand, once, and the deploy is the
check". The `_comment` belongs in the README either way.

**Start** `now`.

### O2. Three timeouts encode one policy, and the numbers contradict the rationale · open

**Where** `config/quadronegro/pool.json:14-30`,
`bin/quadronegro-render.py:339-352,362-368`.

**What** Three numbers, no derivation. `filesystem.timeout_sec: 120` becomes both
`TimeoutSec=` (the mount command) and `JobTimeoutSec=180` (the unit's job); each
member's `timeout_start_sec: 90` becomes a `TimeoutStartSec=` on its
`systemd-cryptsetup@` drop-in. Nothing in the declaration says how those relate:
the members unlock in parallel (the crypttab generator gives each device unit the
`BindsTo=` on its cryptsetup unit), so the mount's 180 s job covers a 120 s mount
plus however much of the parallel unlock is left — which means the comfortable
case and the failing case differ by whether the unlock and the mount queue or
overlap, and that is decided by systemd, not by the file. The 90 s member timeout
is also in tension with the same file's rationale that "the pool is started
while someone is at the machine, not at boot" (M1): attended means the timeouts
can be short and loud, boot means 90 s per member is a boot delay nobody chose.

**Settled by** Which reading is real (M1), then recomputing the three numbers from
it and writing the relationship beside them — including whether a member timeout
close to or above the job timeout should be a renderer error.

**Start** `waits on M1`.

### O3. The interim inhibitor is specified in detail before it is observed · open

**Where** `config/quadronegro/README.md:174-200`,
`bin/quadronegro-render.py:258-296` (the `quadronegro-inhibit` unit).

**What** The README states the observable behaviour of `systemd-inhibit
--what=shutdown:sleep --mode=block` as fact ("a graphical 'Power Off',
`loginctl poweroff` or the physical power key is then **refused**, naming
`quadronegro` and the reason in the session's dialog"). The renderer's comment
beside the same unit is more careful and lists three ways past it — a second
`systemctl poweroff --force`, a 5 s power-button hold, and `systemd-shutdown`'s
force-unmount once the transaction has started — so the stronger claim lives in
the document and the hedge in the code, where a reader of the README does not
meet it. The unit is also marked interim for a reason the README gives as future
work ("under the target shape each writer takes its own lock in its own
`ExecStart`"), which means the durable shape depends on the declarative user
manager that does not exist yet (M8).

**Settled by** One live test of the inhibitor (what the dialog says, what
`loginctl poweroff` does, whether the second `--force` gets through), then the
README quoting the renderer's three holes instead of asserting the refusal
absolutely.

**Start** `now` for the test — it needs no decision, only a spare five minutes at
the machine — and `waits on A12` for the writers' own locks that would replace it.

### O4. Per-unit Quadlet policy is pinned with no shared rule · open

**Where** `config/quadlet/{hister,syncthing,transmission,ts6,globalping-probe}.container`.

**What** Five units decide health checks, `StopTimeout`, `Pull=`, `PublishPort=`,
`[Install]` presence and bind-vs-volume independently, each with a comment
explaining that one unit's choice. `Pull=never` on `ts6` versus the default on the
others is the clearest case: it is a per-unit judgement about image tags that
reads as policy. Since none of these units is installed by anything (M8), the
policy is being fixed before the mechanism that would apply it exists.

**Settled by** One paragraph of shared Quadlet policy (pull policy, stop budget,
health check, install) plus per-unit exceptions, or an explicit "each unit is a
separate draft" note.

**Start** `waits on A12` (which manager) but the shared-policy paragraph can be
written `now`.

### O5. Several renderer rejections are policy recorded only as Python · open

**Where** `bin/quadronegro-render.py:99-104` (hyphen),
`113-121` (`nofail`), `136-141` (duplicate UUID), `142-144` (fs UUID as member),
`184-190` (home allowlist), `196-215` (subid overlap, ≥65536), `215-220` (uid range).

**What** Each `raise` is a decision about the pool: the mount point must be
hyphen-free, `nofail` is forbidden, a home may not live on the pool, subid ranges
must be ≥ 65536 and non-overlapping, uids live in 1000-59999. Most of these are
argued in a comment beside the code and nowhere else; two are attributed to
DR-054. The tree's own rule is that decisions live in `docs/decisions/` — so the
enforcement is discoverable, the decision is not.

**Settled by** Either one record ("the renderer's refusals are the pool's
invariants") citing the code, or folding each into the DR it belongs to.

**Start** `now`.

### O6. The allocator schema is pinned while its own open list says parts are unsettled · open

**Where** `docs/declarative-upkeep.md:594-610,687-690`,
`bin/upkeep-everything-2.py:800-807`, `config/upkeep/jobs.json`,
`tests/upkeep-poc/run.sh`.

**What** A `draft` note fixes the phase vocabulary, the `credentials` shape, FIFO
ticket ordering, resource tokens as integers, `defaults.timeout/retries`, and
`allow_failure` as step numbers — and the same note lists `allow_failure`,
the remote transport and the credential scope as still open. One harness already
pins the pinned parts (`tests/upkeep-poc/run.sh`, 354 lines), so changing them
later costs a test rewrite. That is the right trade for a shape being exercised,
and the wrong one for the two items the note itself calls unsettled.

**Settled by** Deciding `allow_failure` and the credential scope (A5) now, so the
schema stops moving under the harness; leaving the rest as-is.

**Start** `waits on A5`; the `allow_failure` half is `now`.

### O7. DR-057 pins storage mechanics ahead of the storage design · open

**Where** `docs/decisions/dr-057-*.md` (gocryptfs wire format, straight copies,
degraded domains, S3 facade).

**What** A draft record decides four mechanisms of a storage layer whose own
research notes are still comparing options (the layer split, per-block AEAD,
FEC-over-ciphertext, the sharing model). The pool corpus does not depend on
DR-057, so this is cheap to fix now and expensive later: if the design moves, the
record has to be superseded rather than amended.

**Settled by** Confirming the four are settled, or downgrading the record to a
position paper until the design note it depends on leaves draft.

**Start** `now`.

## Contradictions between notes

Two places assert different things about the same fact. These are the entries
where no amount of reading settles which is right.

### X1. "Both come from the same declaration" — they do not · open

**Where** `docs/declarative-upkeep.md:236-240`,
`config/upkeep/quadronegro.json:40-42`, `config/quadronegro/pool.json:18-30`.

**What** The note says `quadronegro.json` "exercises the same lifecycle through
the allocator, and the two agree on the member list because both come from the
same declaration". There is no shared declaration: the renderer reads
`pool.json`, and the manifest carries the three UUIDs again, inline, in its
`credentials` map and its `block_device_exists` asserts. Adding the fourth member
to one leaves the other stale — and the stale one is the shutdown path, whose
close pass names members explicitly (by design, to avoid a `luks-*` glob).

**Settled by** Either the manifest reads `pool.json` (a `--pool` argument or a
`include` field, which the strict allocator schema does not have yet) or the note
stops claiming a shared source and says "two lists, kept in step by review, and
here is the check". A harness that compares the two would be better than either.

**Start** `now` — the comparison is mechanical and the claim is false as written.

### X2. The README describes drop-ins the renderer does not render · open

**Where** `config/quadronegro/README.md:166-170`,
`bin/quadronegro-render.py:362-374`, `config/quadronegro/pool.json:18-30`.

**What** See M2/A5. Stated as a contradiction: the README says the
`LoadCredentialEncrypted=` drop-ins are rendered and reference the root-owned
store; the renderer emits them only for a member with a `credential` field; no
member has one. The README's sentence is unconditionally false for the committed
declaration.

**Settled by** M2. Minimum change: the README says "when a member declares a
`credential`".

**Start** `now`.

### X3. `raid1` versus `RAID1c2` · open

See A3. Recorded here because it is two notes disagreeing about a fact, not a
choice.

### X4. USB members are in the pool and recommended out of it · open

**Where** `docs/research/quadronegro-availability-and-threats.md:222` ("USB out of
the pool … recommended"), `config/quadronegro/pool.json:18-30` (three members,
USB among them per the audit),
`config/quadronegro/quadronegro-park.service.example:93-95` ("a LUKS backup disk
mounted only for the backup window").

**What** The availability note's recommendation is to take the USB transports out
of the write path and keep them as `btrfs send` targets. The declaration keeps
them as RAID members, and the park example treats a fourth LUKS disk as a backup
disk — so the tree simultaneously holds "USB is a member" and "USB is a backup
target", which is a different RAID profile, a different failure model and a
different unlock sequence.

**Settled by** Which role the USB disks play, decided before the member list is
finalised (it changes `pool.json`, the close pass and the availability note's
verdicts).

**Start** `waits on M3` for the inventory; `now` for the decision.

### X5. "No stop budget" versus four `StopTimeout=` values · open

See A11. The design note's framing (the stop chain decides survivability) and the
units' invented budgets are one contradiction; the hister placeholder comment is
the corpus admitting it.

### X6. `extdisk` capacity 2 versus exclusive pool jobs · open

See A10.

### X7. `"subid": "auto"` versus a required `{start, count}` · open

See M5/A9. The renderer's type error is the contradiction surfaced as a crash.

### X8. Payload home on `/var/home` versus `/var/lib/workloads` · open

See A8.

### X9. `declarative-poc.json` is a fixture and a proposal · open

See A13.

## Found while importing

Not part of the pool corpus. Y1–Y3 became visible at the import; Y4 and Y5 only
when the toolchain was finally reachable and `lint.sh` was read against it.

### Y1. Three `§` characters in `docs/system.md` were replaced by backticks · open

**Where** `docs/system.md:84` — the inventory row for the gate, which should
read ``links/anchors/§ cites`` and now reads ``links/anchors/` cites``; `:145`
— the execution-map section-8 cite, where the `§` became a backtick before the
`8` and the link it followed kept its brackets; `:179` — the execution-map
section-5.1 cite, same damage.

**What** Section cites lost their `§` and became stray backticks. `:145` and
`:179` also now have an unbalanced backtick, which changes how the following
prose renders. `docs/spec-check.mjs` passes: it validates link targets, not the
`§` convention, so this class of damage is invisible to the gate.

**Settled by** Restoring the three characters, and — separately — deciding
whether the gate should check the convention (`§` followed by a digit, no
unbalanced inline backticks). The second is the part worth a decision.

**Start** `now`; deliberately not fixed in this change, per the instruction that
the import carry the work as found.

### Y2. The gate cannot see doc-named asserts that the library lacks · open

**Where** `docs/spec-check.mjs`, `docs/research/workload-provisioning.md:243-254`,
`bin/upkeep_asserts.py:29-35`.

**What** M6 exists because nothing checks that a documented `assert` kind is
implemented. The same blindness applies to `resources` keys and `phase` values
named in prose. The allocator validates a manifest at run time, so a wrong kind
fails there — but only for manifests that are run, and the provisioning note's
example is not a manifest in the tree.

**Settled by** Whether the gate grows a leg that walks fenced JSON blocks in the
docs and validates them against the allocator's schema (`--check-only`), which
would catch M6, X7 and any future drift of the same shape.

**Start** `now` — and it is the highest-leverage item in this register, because it
converts several manual findings into a check.

### Y3. Nothing states the toolchain, so a missing `python3` or `cmp` reads as a failing tree · open

**Where** `tests/deploy-system/run.sh`, `tests/upkeep-poc/run.sh`, `deploy-system.sh:69-71`
and `:150`, `lint.sh:19-20`.

**What** Both harnesses and all five python tools assume a bare `python3`, and
`deploy-system.sh` additionally assumes `cmp` from diffutils — and no file in the
tree says so. On this image, which has neither, the failure modes are worse than
a missing tool:

- No `python3`: `tests/upkeep-poc/run.sh` reports message-text mismatches
  (`phase must be one of`, `credentials are local`, `unknown type`, `unknown
  expansion`) because the assertions compare stderr from a command that never
  ran; `tests/deploy-system/run.sh` reports 48 failures. A missing interpreter
  and a real regression are indistinguishable.
- `python3` present, `cmp` absent: `install_file` (`deploy-system.sh:69-71`) runs
  `cmp -s` in a condition, so exit 127 is read as "the file differs" — every
  re-deploy reports all 15 artifacts installed, sets `changed=1`, reloads
  systemd and rewrites the shared blocks. Four harness checks fail
  (`nothing is reported installed`, `no daemon-reload when nothing changed`,
  `crypttab drifted on a no-op run`, `the mount unit was not restored`) and the
  rest pass, which reads exactly like a partially broken deploy.

With the toolchain present both harnesses are green: 60 checks in
`tests/deploy-system/run.sh`, 102 in `tests/upkeep-poc/run.sh`, exit 0 — so the
coverage is real and this entry is only about the precondition. The recipe that
got there, since mise is installed but selects none of it: `mise x
shellcheck@0.11.0`/`shfmt@3.14.1` (or their install paths under
`~/.local/share/mise/installs/`), and a `python3` from uv's interpreter under
`~/.local/share/uv/python/`. `uv run python` is not enough, because the scripts
call `python3` directly.

**Settled by** A precondition block in both harnesses (`command -v python3 cmp`
→ one line, a distinct exit code, no per-check noise) and either a fallback for
`cmp` in `deploy-system.sh` or a stated dependency — the second matters beyond
testing, because a host without diffutils would silently re-install and
re-load every unit on every run, which is the opposite of the idempotence the
script's comment claims.

**Start** `now`. Both harnesses having been run, the corpus's claims about them
are no longer unverified; the missing precondition is what stays open.

### Y4. `lint.sh` calls `mise exec <tool> --` without a pinned version, and this image selects neither · open

**Where** `lint.sh:19-20`.

**What** Both tool legs are `mise exec shfmt -- shfmt ...` and `mise exec
shellcheck -- shellcheck ...`. `mise exec` with no version resolves the
*selected* version; shellcheck 0.11.0 and shfmt 3.14.1 are installed here but
absent from `~/.config/mise/config.toml`, so both legs fail with `No version is
set for shim: shfmt` and the gate exits non-zero before it has checked anything.
Nothing in the repository declares the tools it needs (`mise exec
shellcheck@0.11.0` works, bare `shellcheck` on PATH does not, and there is no
`.mise.toml`), so the requirement lives only in `lint.sh`'s command lines and in
prose in `docs/system.md` and `docs/execution-map.md`.

**Settled by** A repository `.mise.toml` (or `mise.toml`) pinning
`shfmt`, `shellcheck` and `node`, so `lint.sh`'s `mise exec` form resolves
without per-host configuration — the same fix `docs/execution-map.md:20`
already documents as "3.14.1 + shellcheck" without a mechanism.

**Start** `now`.

### Y5. `zsh -n` cannot run here and degrades to a line in `report.txt` · open

**Where** `lint.sh:22-30`.

**What** `lint.sh` guards the `zsh -n` leg with `command -v zsh` and, when it is
missing, appends "zsh -n skipped (zsh not found)" to `report.txt` and continues —
the right behaviour, and why the gate can pass while three `profile.d/*.zsh`
files are unchecked. In this image zsh is absent and does not install from mise
(`mise x zsh@latest` → "couldn't exec process"), so the leg is a permanent skip
here rather than a transient one.

**Settled by** Nothing in the corpus; it is an environment gap, recorded because
the gate's green means "no zsh findings *where zsh exists*". Either the image
carries zsh, or the skip is promoted to a warning line the gate surfaces.

**Start** `now` (one-line change), or never, if the skip line is considered
enough.

## What can start now

Two tables and one paragraph. The split is by what the answer *changes*: entries
below need no answer before work begins, entries after them change what the work
produces, and the last line lists the few that need part of the corpus built
first.

**Nothing has to be answered first** (the answer changes only what the work says):

| Entry | Work |
| --- | --- |
| Y1 | Restore the three `§` characters, and decide whether the gate should check the convention |
| Y3 | State the toolchain: `command -v python3 cmp` preflight in both harnesses, and a `cmp` fallback or declared dependency in `deploy-system.sh` |
| Y4 | A repository `mise.toml` pinning shfmt/shellcheck/node so `lint.sh`'s `mise exec` resolves on any host |
| X1 | Stop claiming a shared declaration; add a comparison between the two member lists |
| A1 | Amend DR-054 so the name reads `quadronegro` at the top, not only in the note |
| A3 | Propagate `raid1` to the two notes that still say `RAID1c2` |
| A14 | Derive the park unit's mount-unit name, or declare the literal intentional |
| A13 | Say which role `declarative-poc.json` has, and whether the harness should use it |
| O5 | Turn the renderer's refusals into a record, or fold them into DR-054 |
| Y2 | Gate leg that validates fenced JSON in the docs against the allocator's schema |
| M3 | One host session answering the ten questions (unblocks A2, A12, X4, A11) |
| O3 | One live test of the shutdown inhibitor (confirms or narrows the README's claim) |

**Needs one shape decision, then it can start** (each decision is a paragraph and
a record, and several of them are the same decision):

| Entry | Work | After |
| --- | --- | --- |
| M1 | Which pool state boots | — |
| A6 | Which lifecycle is authoritative (systemd targets or allocator) | M1 |
| A12 | Which manager owns the writers | M3 |
| M2/A5 | Which credential store is authoritative, and who seeds it | — |
| M5 | Ledger shape, or no ledger | A6 |
| A4 | Hardened mount options or not | — |
| A7/A8 | Pool layout and payload homes | — |
| M11 | What runs the allocator, and against which manager | A6, A12 |
| A9/A15 | Payload naming and uid block | M5 |

**Needs code before it can be written**: O1 and O2 (recomputed timeouts — O1's
verification step does not exist, and O2's numbers depend on M1), M6 and M7
(assert kinds and the `.owner` marker, once the decision behind them lands), M8
(the launcher, also A12), and O4/O6 (schema hardening, which needs the mechanism
that would apply it). M4, M9 and M10 are decisions and prose, so they sit in the
tables above — M4 and M9 as shape decisions, M10 as repair.

The load-bearing order is **M1 (attended or boot) → M3 (host facts) → A6/A12
(which implementation and which manager) → everything that renders or orders a
unit**. Everything else in this register can be answered without those, which is
why the first table is longer than it looks: the corpus is mostly blocked on
two questions and one afternoon at the machine, not on design.
