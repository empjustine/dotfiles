---
id: dr-013
type: decision-log
status: deprecated
title: "DR-013 (superseded) — Duplicate `profile.d/70_moratorium (1).sh`"
parent: index
decided: "2025-06-06"
---

# DR-013 — Duplicate `profile.d/70_moratorium (1).sh`

**Status:** Resolved (deleted) · **Decided:** 2025-06-06. The material this record describes was deleted.

- **Context:** A Windows-style "copy (1)" duplicate of `70_moratorium.sh` was
  present untracked in the tree.
- **Consequences:** The entrypoint glob (`profile.d/*`) **also sourced this
  file**, setting the moratorium env vars twice (idempotent, but clutter, and the
  space-in-filename is ugly/fragile for tooling).
- **Resolution (2026-07):** Deleted. The real `70_moratorium.sh` remains the only
  source.
