---
id: dr-001
type: decision-log
status: active
title: "DR-001 — One `profile.d/` drop-in dir, numbered prefixes"
parent: index
decided: "2025-04-22"
---

# DR-001 — One `profile.d/` drop-in dir, numbered prefixes

**Status:** Accepted · **Decided:** 2025-04-22.

- **Context:** Bash and Zsh each have different login/non-login file names
  (`~/.bash_profile`, `~/.bashrc`, `~/.zprofile`, `~/.zshrc`). We want one place
  for the real config that every shell reads in a deterministic order.
- **Decision:** Put all logic in `profile.d/<NN>_name.{sh,bash,zsh}` and have the
  four entrypoints merely loop over that directory. Numeric prefixes enforce
  ordering (10 WSL2 → 20 core → 40 completion → … → 90 navigation).
- **Consequences:** Ordering is explicit and easy to reason about. The four
  entrypoints become trivial. Cost: a non-standard layout vs. editing the shell
  rc files directly.
