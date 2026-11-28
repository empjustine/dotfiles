---
id: dr-010
type: decision-log
status: deprecated
title: "DR-010 (superseded) — Vendoring `bash-preexec.sh` (third-party, MIT)"
parent: index
decided: "2025-04-22"
references: [dr-037]
---

# DR-010 — Vendoring `bash-preexec.sh` (third-party, MIT)

**Status:** Resolved (deleted — see DR-025, DR-037) · **Decided:** 2025-04-22. Superseded by [DR-037](../dr-037-drop-vendored-bash-preexec-sh-atuin-18-18-floor.md); this record is kept as history.

- **Context:** Need zsh-like `preexec`/`precmd` hooks in bash for atuin.
- **Decision:** The upstream `bash-preexec` (rcaloras, MIT) is vendored
  wholesale and sourced by `70_history.bash` (interactive bash only).
- **Consequences:** Works, but it is 374 lines of foreign code committed to the
  repo. **Recommend:** track it as a git submodule or fetch on demand so updates
  are trivial and the diff stays clean.
