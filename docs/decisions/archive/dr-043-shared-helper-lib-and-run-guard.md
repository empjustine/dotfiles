---
id: dr-043
type: decision-log
status: deprecated
title: "DR-043 (superseded) — One shared helper lib and a run-guard (`df_due`) for throttled work"
parent: index
decided: "2026-11-18"
references: [dr-015, dr-016, dr-038, dr-041, dr-058]
---

# DR-043 — One shared helper lib and a run-guard (`df_due`) for throttled work

**Status:** Accepted (applied) · **Decided:** 2026-11-18. Superseded by [DR-058](../dr-058-tool-discovery-in-the-entrypoint-on-demand-completions.md); this record is kept as history.

- **Context:** the very first requirement of this review — "only run where
  running matters, but still run every N startups / every X time elapsed" — has
  no home in the current shape: the only throttle in the tree was the WSL2
  per-boot stamp, hand-rolled inline, and DR-041 needs the same decision in two
  shell-specific snippets. Two copies of a stateful guard would be the same
  divergence trap DR-038 catalogued.
- **Decision:** `lib/dotfiles.sh`, a POSIX/dash-clean helper sourced once by
  `src-dotfiles.sh` before the snippet loop (optional: every caller guards on
  the helper existing), exposing three functions: `df_startup` (count this
  interactive shell once per process), `df_due NAME [runs] [secs]`
  (0 = due now, 0 disables a leg) and `df_stamp NAME`. State is
  `$XDG_STATE_HOME/dotfiles/{startups,stamps/<name>}` holding
  `<startup-count> <epoch>`; defaults are `DOTFILES_RUN_EVERY=50` and
  `DOTFILES_RUN_AGE=86400`, overridable per call site. Time comes from
  builtins where they exist (zsh `EPOCHSECONDS` after `zmodload zsh/datetime`,
  bash `printf -v '%(%s)T'`), so the guard forks nothing; only a dash caller
  (the `/etc/profile.d` case, which never calls it) would need `date`.
- **Consequences:** one mechanism instead of one per caller, and the first user
  is the completion cache (DR-041). Cost: one small file write per interactive
  shell (the counter) — the only unconditional world write left in the startup
  path, kept deliberately because "every N" cannot be answered without a
  counter. It is called only by interactive, in-shell consumers, never by the
  non-interactive path. The guard is *not* for work that must self-heal (the
  REPL `mkdir` pre-check stays a `-d` test) and *not* for in-shell state
  (completions, hooks, PATH) — those must run every shell, which is NFR-7.

## Amendments

- **2026-11-18, same day.** The helper set was folded *into*
  `src-dotfiles.sh` instead of living in `lib/dotfiles.sh`. The entrypoint is
  copied verbatim onto four rc targets (DR-015) and `deploy.sh` copies nothing
  else (DR-016), so a separate library made the deployed copy depend on a file
  it does not install. Same functions, same semantics, one fewer resolution
  step; `lib/` no longer exists.

- **2026-11-28, DR-058.** The guard is deleted. Its only consumer
  was the completion cache, which now invalidates on tool mtime; the WSL2
  per-boot stamp (DR-038) was always its own implementation and stays. The
  question DR-038 left open — what else deserves throttling — is answered by
  the tree: nothing, and a future consumer should have to justify a counter
  rather than inherit one.

