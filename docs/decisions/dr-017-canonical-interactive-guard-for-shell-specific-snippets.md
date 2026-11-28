---
id: dr-017
type: decision-log
status: active
title: "DR-017 — Canonical interactive guard (`$-`) for shell-specific snippets"
parent: index
decided: "2026-07"
references: [dr-034]
---

# DR-017 — Canonical interactive guard (`$-`) for shell-specific snippets

**Status:** Accepted (applied) · **Decided:** 2026-07.

- **Context:** Shell-specific snippets (atuin in `70_history.{bash,zsh}`, keybinds
  in `90_navigation.zsh`) must only run in interactive shells. The atuin snippets
  already used the canonical `case "$-" in *i*)` test; `90_navigation.zsh`
  instead gated on `[ -n "$PS1" ]` (a weaker proxy).
- **Decision:** Rewrite `90_navigation.zsh` to use the same pattern as the atuin
  snippets — `if [ -n "$ZSH_VERSION" ]; then case "$-" in *i*)`, keeping its
  existing `TERM = xterm-256color` restriction (the keybinds are only meaningful
  on that terminal type).
- **Consequences:** All shell-specific snippets now use one uniform, robust
  interactivity test (`$-` contains `i`), so none fire in non-interactive sessions
  (`ssh host command`, `scp`, CI). The `TERM` filter on the navigation binds is
  retained.

## Amendments

- **2026-09.** Applied to `40_completion.{bash,zsh}` as well
  (they still gated on `$PS1`); `90_navigation.zsh` also got its shell
  exclusivity `else` split from the TERM check — under zsh with a non-xterm
  TERM it must not print the wrong-shell warning (DR-034).

