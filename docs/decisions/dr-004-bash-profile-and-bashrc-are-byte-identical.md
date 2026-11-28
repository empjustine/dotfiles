---
id: dr-004
type: decision-log
status: active
title: "DR-004 — `bash_profile` and `bashrc` are byte-identical; `bash_profile` does NOT source `bashrc`"
parent: index
decided: "2025-04-22"
---

# DR-004 — `bash_profile` and `bashrc` are byte-identical; `bash_profile` does NOT source `bashrc`

**Status:** Accepted · **Decided:** 2025-04-22.

- **Context:** Convention says `~/.bash_profile` should `. ~/.bashrc` so login
  shells inherit interactive setup. Here both files just loop `profile.d/`.
- **Decision:** Both entrypoints contain the identical loop, and `bash_profile`
  intentionally does *not* source `bashrc`. Because the loop is the entire
  content, login and non-login bash both get the same environment either way.
- **Consequences:** Simpler mental model (one loop, everywhere) at the cost of
  deviating from the "bash_profile sources bashrc" convention. If a user later
  adds personal lines to `~/.bashrc` they will *not* appear in login shells —
  acceptable here because all real config lives in `profile.d/`.
