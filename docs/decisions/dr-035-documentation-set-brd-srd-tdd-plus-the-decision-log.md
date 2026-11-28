---
id: dr-035
type: decision-log
status: active
title: "DR-035 — Documentation set: BRD / SRD / TDD plus the decision log"
parent: index
decided: "2026-09-17"
---

# DR-035 — Documentation set: BRD / SRD / TDD plus the decision log

**Status:** Accepted (applied) · **Decided:** 2026-09-17.

- **Context:** `README.md` had grown into a monolith mixing three document
  types: requirements material (scope, supported environments, accepted
  limitations and risks), systems-reference material (startup chains,
  component inventory, runtime behavior) and design material (mechanisms,
  install/lint procedures). The DR log carried the rationale but nothing
  stated the documentation architecture itself.
- **Decision:** the documentation is split by audience into three types in
  `docs/`, plus the decision log:
  - `..//requirements.md` (BRD) — *what* the dotfiles must achieve and
    where: scope matrix, accepted limitations per environment, functional
    and non-functional requirements, non-goals, accepted risks;
  - `..//system.md` (SRD) — *how* the system works: components, startup
    chains per environment, the `profile.d/` contract, tool wiring, data
    and side effects, deploy/lint/embed procedures;
  - `..//design.md` (TDD) — *why* it is built this way: mechanisms,
    constraints, invariants, gotchas, grouped by DR-###;
  - `DECISIONS.md` — the dated decision log (ADR-lite); the single source
    for every DR-### reference.
  `README.md` is an index into these, not a content home. Documentation
  drift is tracked in `docs/known-issues.md`.
- **Boundary looseness (deliberate):** the types are kept as guidance, not
  straitjackets. The BRD may cite DR numbers, env vars and file names, and
  the SRD may cover repo tooling (`lint.sh`, `embed.mjs`/`unembed.mjs`) —
  with a single owner-developer as the only stakeholder, a purist BRD would
  be empty formalism and the whole repo *is* the system. If the audience
  ever broadens, tighten the boundaries then.
- **Consequences:** three content files can drift from each other and from
  the code; mitigated by `docs/known-issues.md` (working list of
  discrepancies, entries removed once fixed and recorded in a DR). The
  decision log remains the single authoritative record; the three types are
  views over it, not alternative sources of truth.
