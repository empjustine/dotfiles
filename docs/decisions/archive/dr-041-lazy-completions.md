---
id: dr-041
type: decision-log
status: deprecated
title: "DR-041 (superseded) — Lazy completions: `$fpath` autoload for zsh, a self-replacing stub for bash, one throttled refresh"
parent: index
decided: "2026-11-18"
references: [dr-038, dr-043, dr-058]
---

# DR-041 — Lazy completions: `$fpath` autoload for zsh, a self-replacing stub for bash, one throttled refresh

**Status:** Accepted (applied) · **Decided:** 2026-11-18. Superseded by [DR-058](../dr-058-tool-discovery-in-the-entrypoint-on-demand-completions.md); this record is kept as history.

- **Context:** after DR-038 the startup budget is dominated by generated
completion blobs. Measured 2026-11-18: bash chain 106–114 ms (bare 3 ms),
zsh chain **196 ms** (bare 8 ms); on zsh `eval "$(uv
generate-shell-completion zsh)"` alone is 103 ms, of which ~85 ms is the
eval — the spawn is the smaller half.
- **Proposal:** zsh — write the generated `#compdef` files once into
  `$XDG_DATA_HOME/zsh/site-functions/` and let `compinit` autoload them on
  first completion (measured: 25 ms, identical to bare `compinit`, with
  `_comps[uv]=_uv` verified). Refresh that directory behind the run-guard the
  task asked for at the start of this work — at most once per T *or* every N
  startups, invalidated by binary mtime/version. bash — no lazy autoload
  exists, so keep `eval` and optionally source a cached blob file (removes the
  spawn, keeps the parse).
- **Consequences if applied:** ~150 ms off an interactive zsh startup and
  ~35–40 ms off bash, with completions still available on first TAB (later
  instead of eagerly). Cost: a cache directory and an invalidation rule to
  get right, and completion changes made by a tool upgrade become visible on
  the next refresh rather than immediately.
- **Applied (2026-11-18, same day):** `40_completion.{bash,zsh}` no longer eval
  a blob at startup. zsh writes `#compdef` files into
  `$XDG_DATA_HOME/zsh/site-functions/` (`_uv`, `_uvx`, `_kubectl`) before
  `compinit` runs, which autoloads them on first completion; bash writes blobs
  into `$XDG_CACHE_HOME/dotfiles/completions/` and registers
  `complete -F _df_lazy_comp <tool>`, a stub that sources the blob (which
  replaces its own registration with the real completer) and dispatches to it.
  The refresh is gated by `df_due` (DR-043: every 50 startups or 86400 s,
  overridable) and additionally forced when a tool binary is newer than its
  blob. `mise activate`, `brew shellenv` and `atuin init` stay eager — hooks
  and PATH, not completions. Measured after: interactive bash 106-114 ms →
  **51 ms** warm (108 ms on the one-in-50 refresh), interactive zsh 196 ms →
  **83 ms** warm (148 ms when refreshing); the zsh autoload state was verified
  (`functions[_uv]` is the unloaded `autoload -XU` stub, `_comps[uv]=_uv`), and
  the bash stub was verified to flip `complete -p uv` from `-F _df_lazy_comp`
  to the blob's own `-F _uv` on the first call.

## Amendments

- **2026-11-28, DR-058.** The run-guard half is gone, and so are
  the two cache paths above. bash now generates its blob on the first TAB
  instead of on a refresh, and both shells write into
  `$XDG_RUNTIME_DIR/dotfiles/completions/` (tmpfs, invalidated by tool mtime
  rather than by a clock). The lazy mechanisms themselves — `$fpath` +
  `compinit` for zsh, the self-replacing bash stub — are unchanged.

