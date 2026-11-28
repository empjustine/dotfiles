---
id: dr-006
type: decision-log
status: active
title: "DR-006 — `NPM_CONFIG_IGNORE_SCRIPTS=true`"
parent: index
decided: "2025-12-02"
references: [dr-038]
---

# DR-006 — `NPM_CONFIG_IGNORE_SCRIPTS=true`

**Status:** Accepted · **Decided:** 2025-12-02.

- **Context:** `npm install` runs arbitrary `preinstall`/`postinstall` scripts —
  a common supply-chain attack vector.
- **Decision:** Disable lifecycle scripts globally via env var in
  `70_moratorium.sh`.
- **Consequences:** Strong supply-chain hardening. Cost: packages that *require*
  install scripts (e.g. some native builds) need an explicit opt-in.

## Amendments

- **2026-11-18, DR-038.** Moved to `profile.d/72_hardening.sh`
  together with `PIP_REQUIRE_VIRTUALENV` — the refusals are one file, the
  release-age windows another.

