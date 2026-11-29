---
id: dr-061
type: decision-log
status: active
title: "DR-061 — dotfiles is user configuration and this host's maintenance; workloads, containers and the pool go to agentcontainer"
parent: index
decided: "2026-11-29"
references: [dr-059, dr-060, dr-046]
---

# DR-061 — dotfiles is user configuration and this host's maintenance

**Status:** Accepted; the move it decides is listed, not yet executed.
**Decided:** 2026-11-29.

- **Context:** The tree stopped being a dotfiles repository and nobody said so.
  A pool declaration, a renderer, a root deploy, nine Quadlet units, a
  storage/identity/isolation/prior-art library of seventeen notes and four
  decision records all arrived in one working session, and every one of them is
  about something other than the operator's dotfiles. The repository's own name
  is the boundary it was judged against: dotfiles ships configuration that lands
  in `$HOME`, plus the machinery that maintains the host it lands on.
  `~/agentcontainer` already exists for the other subjects — it holds
  `androidfied-bazzite/` (workload profiles as isolation, grants as storage),
  `datalakehouse/`, `sbex/`, `vault/` and `coding-agent/`, and it carries a
  spec-graph with a mechanical gate. The pool corpus was not written there
  because it was written here first, not because it belongs here.
- **Decision:** Two subjects stay, and everything else leaves.
  - **User configuration stays:** everything deployed into `$HOME`, the
    `profile.d/` tree, the shell/editor/git configuration, `deploy.sh` — which
    is already user scope only, calling nothing privileged — and the
    documentation that describes this repository's own machinery.
  - **Host maintenance stays, entire:** the declarative-upkeep allocator, its
    typed asserts, its step runner, its manifests and its harness, *including*
    the pool's job chain (`config/upkeep/quadronegro.json` and the pool jobs in
    `config/upkeep/jobs.json`). The owner's call: the allocator is one engine
    with one manifest set, and splitting the declarations out would make this
    repository's own maintenance depend on another checkout.
  - **Workload subjects leave for `~/agentcontainer`:** the Quadlet units and
    their data volumes (`config/quadlet/`, with the pool, per the owner: they
    are the containers that write into it), the root deploy
    (`deploy-system.sh`) and its harness, the pool declaration, renderer and
    example units (`config/quadronegro/`, `bin/quadronegro-render.py`), the
    four pool decision records (DR-054 through DR-057), and the thirteen
    research notes whose subject is a workload, a container, or the data served
    to one.
- **Consequences:** Three that a reader should know before editing here.
  - **This repository loses its container deploy.** `deploy.sh` stops telling
    the operator to run `sudo ./deploy-system.sh` from this tree; the root half
    is a different repository's entry point. The same operator runs two
    checkouts to build a machine, which is the cost the owner accepted over one
    repository claiming subjects it does not own.
  - **Citations become cross-repository.** A note that stays must cite a moved
    document by repository and path in prose — the documentation gate resolves
    links inside this tree only, so a Markdown link to a moved file becomes a
    `[doc-link-unresolved]` finding. Ten files cite moved material today:
    `README.md` (12 mentions), `docs/declarative-upkeep.md` (9),
    `docs/decisions/README.md` (8), `docs/system.md` (6),
    `docs/research/overview.md` (5), `docs/known-issues.md` (2),
    `docs/research/upkeep-mapping.md` (2),
    `docs/research/termux-orchestration.md` (2), and
    `docs/research/cross-host-systemd.md` (1).
  - **Records are cited by number, so DR-054 through DR-057 remain citable
    here after they move** — but this record deliberately names them in prose
    rather than in `references`, which would dangle the moment they leave.
- **Untested:** the move itself. The inventory that carries it — every file,
  its destination, what breaks and the ordered steps — is
  `research-workload-export`, and it empties itself when the move lands. Until
  then this repository contains both subjects and the inventory is the record
  of which is which.
