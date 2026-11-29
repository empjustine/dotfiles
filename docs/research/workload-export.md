---
id: research-workload-export
type: working-list
status: active
title: "Workload export: what leaves dotfiles for agentcontainer, and where it lands"
parent: index
references: [index, decision-log, system, known-issues, spec-standard]
---

# Workload export: what leaves dotfiles for agentcontainer

The inventory for the split DR-061 decides: every file whose subject is a
workload, a container, or the data served to one, the home it moves to in
`~/agentcontainer`, what breaks when it goes, and the order the two repositories
have to move in. It does not cover the dotfiles subject (user configuration,
`profile.d/`, the allocator) — that stays by the same decision — and it decides
nothing about `~/agentcontainer`'s internal layout beyond the conventions its own
gate enforces. A reader needs DR-061 first and a checkout of both repositories
second. The list empties itself: when the last step is done, this file and its
row in the systems reference are deleted.

## The owner's calls

Four boundary questions were put; the answers are the contract this list
executes, in the owner's words where they were terse:

- **The allocator stays whole** — engine, manifests and harness, including the
  pool's job chain in `config/upkeep/quadronegro.json`. One engine, one manifest
  set; dotfiles' own maintenance must not depend on another checkout.
- **All workload and storage notes move** — not only the four `quadronegro-*`
  notes, but everything whose subject is a workload or the data served to one.
- **The Quadlet units move with the pool** — they are the containers that write
  into it, and container deployment is not user configuration.
- **`deploy.sh` stays and is user scope only** — "as the name of the repository
  implies". It already calls nothing privileged; what it must lose is the hint
  that points at the root deploy.

## What moves

**Thirteen research notes** — `docs/research/`, by subject:

| Note | Lines | Subject |
| --- | --- | --- |
| `quadronegro-at-home-design.md` | 282 | Candidate declarative design for the pool |
| `quadronegro-at-home-audit.md` | 185 | Findings from auditing the pool's upkeep |
| `quadronegro-availability-and-threats.md` | 361 | Member loss and access threat scenarios |
| `quadronegro-gap-register.md` | 1466 | The pool corpus's gaps, 47 entries |
| `multi-uid-data-access.md` | 788 | Multi-uid access to the data mount |
| `workload-provisioning.md` | 393 | Declarative workload provisioning |
| `workload-isolation-and-egress.md` | 555 | Isolation and wide-area egress for three workloads |
| `key-custody.md` | 257 | TPM, remote injector, cold boot |
| `files-and-volumes.md` | 353 | Prior art: files, mounts, volumes |
| `sharing-and-durability.md` | 353 | File-level sharing and per-folder durability |
| `storage-overlay.md` | 275 | The smallest single-node storage system |
| `gpu-and-display-isolation.md` | 379 | Isolated accelerated workloads and their surfaces |
| `microvm-composition.md` | 378 | Trust direction, krun networking, virtio-fs |

**Four decision records** — `docs/decisions/dr-054` (the pool's name), `dr-055`
(idmapped views), `dr-056` (launch time Landlock domains), `dr-057`
(gocryptfs-wire storage core). They stay citable here by number.

**The pool and container artifacts:**

| Path | What it is |
| --- | --- |
| `config/quadronegro/` (7 files) | Declaration, rendered examples, the pool's own README (440 lines) |
| `bin/quadronegro-render.py` (621 lines) | The renderer |
| `deploy-system.sh` (216 lines) | The root half of the deploy |
| `tests/deploy-system/run.sh` | Its harness (60 checks) |
| `config/quadlet/` (9 files) | Four container units, four data volumes, the probe |
| `config/globalping-probe/token.env.example` | The probe's token shape |

## What stays

- **User configuration:** `profile.d/`, `deploy.sh`, `bin/`'s maintenance
  scripts, the shell/editor/git configuration, the Termux scaffolding.
- **The allocator, entire:** `docs/declarative-upkeep.md`, `bin/upkeep*`,
  `bin/upkeep-local/`, `bin/upkeep-remote/`, `config/upkeep/` (all three
  manifests), `tests/upkeep-poc/` and `tests/upkeep-poc/fakes/`.
- **Its prior art:** `docs/research/{overview,guards-and-steps,upkeep-mapping,termux-orchestration,cross-host-systemd}.md`.
- **This repository's own contracts:** `docs/{design,requirements,system,execution-map,known-issues,spec-standard}.md`, the decision log and the gate.

## What breaks, and the fix for each

1. **Gate links.** Ten staying files cite moved material: `README.md` (12
   mentions), `docs/declarative-upkeep.md` (9), `docs/decisions/README.md` (8),
   `docs/system.md` (6), `docs/research/overview.md` (5), `docs/known-issues.md`
   (2), `docs/research/upkeep-mapping.md` (2),
   `docs/research/termux-orchestration.md` (2), `docs/research/cross-host-systemd.md`
   (1). Every Markdown link to a moved file becomes `[doc-link-unresolved]`;
   the fix is a prose cross-repository mention (`~/agentcontainer/docs/...`),
   not a relative link — the gate resolves inside this tree only.
2. **The decision log's table.** Four rows leave `docs/decisions/README.md`
   (DR-054…057) and DR-061's row arrives. Nothing else in the log changes: it
   lists this repository's records.
3. **Inventory rows.** `docs/system.md` carries a row per artifact; the pool,
   renderer, root deploy, Quadlet units and the moved notes lose their rows (or
   gain one line saying the subject lives elsewhere), and the export list's own
   row is deleted when this file goes.
4. **The known-issues pointer.** `docs/known-issues.md`'s second entry sends the
   reader to the gap register; after the move it must send them to the other
   repository, and the register's 47 entries stop being this tree's debt.
5. **`deploy.sh`'s hint.** Lines 104-105 offer
   `sudo ${DOTFILES:-$HOME/dotfiles}/deploy-system.sh`; there is no such file
   here afterwards. The user half keeps its own checks and drops the pointer.
6. **`lint.sh`'s legs.** `tests/deploy-system/run.sh` is run by `lint.sh`; that
   leg goes with the harness.
7. **The gate's type vocabulary.** `docs/spec-check.mjs` accepts this tree's
   types, including `working-list`; `~/agentcontainer`'s accepts five and no
   others. The moved register (a working list) must be re-typed there, and its
   47 `###` entries are not a shape that gate knows.
8. **Two ids leave this tree's graph.** `research-quadronegro-*` and their
   neighbours are referenced from staying docs by id in `references:` — those
   edges must be removed, not merely unlinked, or the gate reports
   `[doc-link-unresolved]`.

## Where things land in agentcontainer

Its contract, read from `docs/spec-graph-standard.md` and `docs/spec-check.mjs`
there (this is the part that decides the shape of the move, not the content):

- **Every file is a node:** `id`, `type` (one of `goal-and-requirements`,
  `architecture-design`, `module-design`, `submodule-design`, `task-spec`),
  `status` (`draft`/`active`/`stale`/`done`/`deprecated`), quoted `title`,
  `parent` for all but the root.
- **Ids are kebab-case or `dNNN`** (exactly three digits, never reused). The
  four records become handles in that repository's sequence, starting at
  **d256** — never backfilled into its holes.
- **Records live in `docs/`** (or `docs/archive/`) whatever their parent; a
  living document lives beside the unit its `parent` names. There is no
  `docs/reference/` subfolder and no `docs/<subject>/` folder.
- **The parent must be a code unit** — `androidfied-bazzite/` is the closest
  existing one (d252 is "profiles as isolation, grants as storage", and it is
  `draft`); a new unit folder with a front door of its own is the alternative,
  and it must be attached under `architecture` and added to that standard's
  fallback roster.
- **Every document opens with four questions** (what it is, what it does not
  cover, who reads it, and for a record what was decided) in five sentences or
  a short list, before the first `##`.
- **The gate is `./node-run.sh docs/spec-check.mjs`**, plus `./lint.sh`.

Two consequences worth stating before the work starts. The **destination folder
is a decision, not a detail**: folding the pool into `androidfied-bazzite/`
reuses a draft unit whose subject already covers grants-as-storage, while a new
`quadronegro/` unit keeps the pool's storage core separate from the profile
work — the corpus argues both. And **the moved register is the largest single
document that crosses** (1466 lines, 47 entries, several already deferred): it
arrives as a `task-spec`, and its entries should read as another repository's
backlog from then on.

## Ordered steps

1. **In dotfiles:** add DR-061 and this list; run the gate; commit.
2. **In `~/agentcontainer`:** decide the destination unit (reuse
   `androidfied-bazzite/` or found a `quadronegro/` front door), then land the
   thirteen notes as nodes, each re-typed and re-parented, opening block
   rewritten to that repository's prose rules, `## Status` sections where a
   lifecycle word cannot carry the nuance.
3. **In `~/agentcontainer`:** land the four records as `d256`–`d259`, one per
   file in `docs/`, and cite the moved notes by id.
4. **In `~/agentcontainer`:** land the pool declaration, renderer, example
   units, root deploy and its harness, and the Quadlet units with their volumes
   — the code keeps its shape in the first pass; only what the gate requires
   changes.
5. **In dotfiles:** delete the moved files, fix the eight breakages above, drop
   `lint.sh`'s deploy leg, and replace `deploy.sh`'s pointer with a sentence
   saying the container and system scope belong to another repository.
6. **In dotfiles:** delete this file and its inventory row when the gate is
   green and both trees build.

## Acceptance

- `node docs/spec-check.mjs` in dotfiles → exit 0, with no reference to a moved
  id or path anywhere in the tree (`grep` for the thirteen note ids and for
  `quadronegro`).
- `bash tests/upkeep-poc/run.sh` in dotfiles → all checks pass, *including* the
  pool's job chain, which stays.
- `./node-run.sh docs/spec-check.mjs` and `./lint.sh` in `~/agentcontainer` →
  exit 0, with the moved documents appearing as nodes in its graph.
- The moved deploy still works from its new home: `tests/deploy-system/run.sh`
  there → all 60 checks pass, run with `PATH=/tmp/misetools/bin:$PATH` (see Y3–Y5
  in the register — the same missing `python3` and unselected
  `shellcheck`/`shfmt` apply to both trees on this host).
