---
id: dr-018
type: decision-log
status: active
title: "DR-018 — Defense-in-depth for shell-exclusive snippets"
parent: index
decided: "2026-07"
---

# DR-018 — Defense-in-depth for shell-exclusive snippets

**Status:** Accepted (applied) · **Decided:** 2026-07.

- **Context:** `profile.d/` mixes POSIX `.sh` snippets (sourced by every shell)
  with shell-exclusive `.bash` and `.zsh` snippets. A `.bash` file must never
  run under zsh (and vice-versa): its body uses bashisms/zshisms (`source <(…)`,
  `compinit`, `bindkey`, `atuin init bash/zsh`, …) that error or misbehave in the
  wrong interpreter.
- **Decision:** Enforce shell exclusivity in **two layers**, plus a warning:
  1. **Entrypoint extension filter** — `src-dotfiles.sh` only sources `.bash`
     files when `BASH_VERSION` is set and `.zsh` files when `ZSH_VERSION` is set,
     so a shell-exclusive file is never even *read* by the wrong shell.
  2. **Per-file shell guard** — every `.bash` file wraps its body in
     `if [ -n "$BASH_VERSION" ]; then …`, and every `.zsh` file in
     `if [ -n "$ZSH_VERSION" ]; then …`, as a second, independent check.
  3. **Wrong-shell warning** — each shell-exclusive file adds an `else` branch
     that does `printf '%s\n' "dotfiles: <shell>-only snippet sourced under a
     non-<shell> shell; skipping" >&2`, surfacing accidental wrong-shell
     sourcing on stderr instead of failing silently.
- **Consequences:** Three independent safeguards; the body executes only when
  both the entrypoint and the file's own guard agree the shell is correct, and
  any violation is reported on stderr. `.sh` files are intentionally exempt
  (they are POSIX and must run everywhere). The per-file guard and warning
  remain correct even if `src-dotfiles.sh`'s filtering changes or the file is
  sourced manually — true defense-in-depth.
