---
id: dr-027
type: decision-log
status: active
title: "DR-027 — Termux startup chain: idempotency guard in src-dotfiles.sh"
parent: index
decided: "2026-07"
---

# DR-027 — Termux startup chain: idempotency guard in src-dotfiles.sh

**Status:** Accepted (applied) · **Decided:** 2026-07.

- **Context:** On Termux, `bash --login` reads `$PREFIX/etc/profile`, which
  sources `~/.bashrc` when the shell is interactive and not in posix/sh mode.
  The dotfiles flow then re-enters the chain twice: `20_core.bash` sources that
  same profile (to get Termux env in non-login shells), and the profile sources
  `~/.bashrc` again → unbounded recursion; separately, bash (login) also reads
  `~/.bash_profile` after `/etc/profile` → every snippet would run twice.
- **Decision:** Add an idempotency guard at the top of `src-dotfiles.sh` —
  `DOTFILES_SOURCED=1` after an early `return` on re-entry (POSIX; works when
  sourced by bash/dash/zsh, `|| exit 0` covers accidental direct execution).
  The variable is deliberately not unset so it survives across the rc files
  sourced in one shell process. Keep deploying `~/.bash_profile` on Termux: it
  is the only entrypoint for non-interactive login shells (ssh 'cmd'), and the
  guard makes the login double-read a no-op. `20_core.bash` keeps sourcing
  `$PREFIX/etc/profile` — with the guard, the profile's own re-entry into
  `~/.bashrc` stops at the first hop.
- **Consequences:** No behavior change elsewhere — login shells read exactly
  one of `.bash_profile`/`.bashrc` on normal platforms, so the guard never
  fires there. A manual `source ~/.bashrc` in an already-loaded shell is now a
  no-op until `unset DOTFILES_SOURCED`. Recursion is broken at the first
  re-entry hop, so snippet side effects (PATH, eval'd `atuin init`, …) happen
  exactly once per shell.
