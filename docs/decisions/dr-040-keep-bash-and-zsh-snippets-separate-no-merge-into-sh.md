---
id: dr-040
type: decision-log
status: active
title: "DR-040 — Keep bash and zsh snippets separate — no merge into `.sh`"
parent: index
decided: "2026-11-18"
references: [dr-003, dr-038, dr-044]
---

# DR-040 — Keep bash and zsh snippets separate — no merge into `.sh`

**Status:** Accepted (merge rejected) · **Decided:** 2026-11-18.

- **Context:** DR-038 made `40_completion.{bash,zsh}` and
  `70_history.{bash,zsh}` byte-identical apart from the framework block and the
  shell word in the generated blob, which made a merge into a single `.sh`
  snippet look mechanical (and it was proposed as such).
- **Decision:** do not merge. `.sh` = POSIX-only logic; `.bash`/`.zsh` =
  shell-generated wiring (`compinit`/`bindkey`, `eval "$(<tool> init|activate
  <shell>)"`). Any future merge must first pass the probe in
  [docs/execution-map.md](../execution-map.md) §9.
- **Evidence (measured 2026-11-18, zsh 5.9):** a `.sh` snippet is sourced under
  `emulate -L ksh` in zsh (DR-003). Evaluating `uv generate-shell-completion
  zsh` inside that scope emits `bad output format specification` once per
  completion function — the blob guards itself with
  `(( $+functions[_uv_commands] ))`, and `KSH_ARRAYS` turns `$+functions[x]`
  into `${+functions}` plus a literal `[x]` (`(( 1[x] ))`). The completion still
  registers via `compdef`, so the breakage is silent until tab completion is
  used. The same class of failure applies to `atuin init zsh` and
  `mise activate zsh`.
- **Second reason:** the two history paths are not equivalent. Bash has no
  native `preexec`, so atuin's bash integration installs `PROMPT_COMMAND`/
  preexec machinery, while zsh has native `precmd`/`preexec`. The bash path is
  the one whose failure history is documented in
  [docs/execution-map.md](../execution-map.md) §10 (now diagnosed in DR-044 as
  a hook-time resolution problem, not init ordering) — a merged body would
  conflate two different hook mechanisms.
- **Consequences:** the duplicate *cascades* remain duplicated. The shareable
  part is the pure discovery cascade (a POSIX function), which depends on the
  deferred helper-lib decision (b/c) and does not require a merge.
