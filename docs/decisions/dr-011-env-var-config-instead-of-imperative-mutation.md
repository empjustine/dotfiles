---
id: dr-011
type: decision-log
status: active
title: "DR-011 — Replace imperative tool-config mutation with env-var config"
parent: index
decided: "2026-05-17"
references: [dr-038]
---

# DR-011 — Replace imperative tool-config mutation with env-var config

**Status:** Accepted · **Decided:** 2026-05-17.

- **Context:** Earlier `deploy.sh` wrote tool state directly
  (`mise settings set …`, `npm config --global set …`, appended to `uv.toml`).
- **Decision:** Those settings moved into `70_moratorium.sh` as environment
  variables (`MISE_MINIMUM_RELEASE_AGE`, `NPM_CONFIG_*`, `UV_EXCLUDE_NEWER`,
  `PIP_*`, `PNPM_*`). `deploy.sh` no longer mutates other tools' config files.
- **Consequences:** Much safer — no clobbering of user/tool-owned config, and the
  policy travels with the shell, not with the install host. Good simplification.
- **Status note:** narrow exception: `deploy.sh` now runs the allowlisted
  `atuin config set search.shells all` so Atuin's interactive search does not
  hide bash history from zsh and vice versa. The dotfiles still never rewrite
  tool config directly; Atuin edits its own file with its comment-preserving
  CLI, and no other tool config is mutated at deploy time.

## Amendments

- **2026-11-18, DR-038.** Still env-var-only, but split by intent
  into `70_moratorium.sh` (delay), `72_hardening.sh` (refusal) and `10_env.sh`
  (cosmetics) so no file mixes two policies again.

