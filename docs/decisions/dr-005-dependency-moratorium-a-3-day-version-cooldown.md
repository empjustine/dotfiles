---
id: dr-005
type: decision-log
status: active
title: "DR-005 — "Dependency moratorium": a 3-day version cooldown"
parent: index
decided: "2025-12-02"
references: [dr-038]
---

# DR-005 — "Dependency moratorium": a 3-day version cooldown

**Status:** Accepted · **Decided:** 2025-12-02.

- **Context:** Freshly-published package releases are the highest-risk window for
  supply-chain attacks and accidental breakage. We want to lag "latest" by a
  fixed horizon across every toolchain.
- **Decision:** `70_moratorium.sh` (POSIX, shared) sets a uniform **3-day** window
  (aligned with the coding-agent runtime environment as of 2026-07):
  - `MISE_MINIMUM_RELEASE_AGE="3d"`
  - `UV_EXCLUDE_NEWER="3 days"` and `PIP_*` variants (`PIP_UPLOADED_PRIOR_TO` is prepared as a commented-out computed form in `70_moratorium.sh` — not currently active; `UV_EXCLUDE_NEWER` carries the window)
  - `npm_config_min_release_age="3"`
  - `pnpm_config_minimum_release_age="4320"` (minutes = 3 days)
  - `PIP_REQUIRE_VIRTUALENV=true` (refuses installs outside a venv)
- **Consequences:** Uniform, tool-agnostic delay. Cost: you are ~3 days behind
  newest releases by design (faster fix pickup than the prior 7-day window, less
  protection against a same-day malicious release). `NPM_CONFIG_FROZEN_LOCKFILE`
  and the uppercase `NPM_CONFIG_MIN_RELEASE_AGE` / `NPM_CONFIG_MINIMUM_RELEASE_AGE`
  / `PNPM_CONFIG_MINIMUM_RELEASE_AGE` duplicates are kept **commented** (they work
  but are heavy-handed/redundant — npm/pnpm read the lowercase vars
  case-insensitively).

## Amendments

- **2026-11-18, DR-038.** The window is no longer uniform and no
  longer lives in one file. `MISE_MINIMUM_RELEASE_AGE=24h` (lowered from 3 d in
  commit 26060ee, 2026-11-07), while npm/pnpm/uv stay at 3 days; pip's
  `PIP_UPLOADED_PRIOR_TO` was dropped as dead. Release-age vars are now
  `70_moratorium.sh`, refusals `72_hardening.sh`, cosmetics `10_env.sh`.

- **2026-11-26.** Npm/pnpm lowered to **1 day**
  (`npm_config_min_release_age=1`, `pnpm_config_minimum_release_age=1440`); uv
  stays 3 days and mise 24 h. Reason: a consuming repo's gate pins must reach
  the versions its second host already runs, and the 3-day npm window refused a
  release under two days old — 1 day keeps a cooldown and still lets a same-week
  pin bump land.

