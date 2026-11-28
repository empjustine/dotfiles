---
id: dr-058
type: decision-log
status: active
title: "DR-058 — Tool discovery moves into the entrypoint; completions generate on demand into a tmpfs"
parent: index
decided: "2026-11-28"
references: [dr-026, dr-034, dr-038, dr-041, dr-043, dr-044]
---

# DR-058 — Tool discovery moves into the entrypoint; completions generate on demand into a tmpfs

**Status:** Accepted (applied) · **Decided:** 2026-11-28.

- **Context:** DR-043's run-guard was built for throttled *world* work, and by
  2026-11-28 its only consumer was the completion cache. It cost 80 lines of
  POSIX in the entrypoint, a state directory (`startups`, `stamps/*`), a
  counter write on every interactive shell and a `df_due` call in both
  completion snippets — to skip about 2.4 ms of work nothing else wanted.
  Separately, both completion snippets carried the same 44-line allowlist
  cascade (`mise`/`uv`/`uvx`/`kubectl`/`atuin`): two copies of one
  discovery rule, and the artifacts they wrote lived under `$XDG_CACHE_HOME`
  and `$XDG_DATA_HOME` — persistent, so a stale or half-written blob outlived
  the conditions that produced it.
- **Decision:**
  1. **Delete the run-guard.** `df_startup`/`df_due`/`df_stamp` and
     `$XDG_STATE_HOME/dotfiles/{startups,stamps}` are gone. The one stamp that
     survives is the WSL2 per-boot one (DR-038), which a boot id already
     answers. If a future consumer needs "every N startups", it can bring its
     own twenty lines and its own justification.
  2. **One discovery authority.** `src-dotfiles.sh` defines `_dotfiles_mise`
     and `_dotfiles_tool NAME`: the allowlist probe, in POSIX, once. Snippets
     call them instead of re-probing, and `_dotfiles_tool` stays defined
     because the TAB-time stub calls it long after startup. A mise-shim
     candidate is still gated on mise being resolvable (DR-026, DR-034); the
     gate now asks `_dotfiles_mise` rather than caching a resolved path in a
     variable a third file has to know about (DR-044's stale-path failure).
  3. **Generate on demand, into tmpfs.** bash registers
     `complete -F _df_lazy_comp` for the three tools and generates the blob on
     the TAB that needs it. zsh writes `#compdef` files into the same
     directory, because `compinit` scans `$fpath` at startup and cannot be
     taught to wait. The directory is `$XDG_RUNTIME_DIR/dotfiles/completions`
     (`$XDG_STATE_HOME` when the runtime dir is unset), overridable with
     `DOTFILES_COMPLETION_DIR`. An artifact is invalidated by the tool binary
     (`-nt`), never by a clock, and a `$$`-suffixed temp name is renamed into
     place, so a half-written blob is never read.
- **Consequences:** measured in this tree, `bash -ic` sourcing the entrypoint,
  best of 20: shell start **29.0 ms → 26.5 ms**; the first TAB on `uv` pays
  **+24.6 ms** (483 KB blob) and the next one reuses it; three builtins register
  the stubs and nothing is generated at start. The entrypoint gained the
  helpers and lost the guard (149 → 124 lines), and both completion snippets
  lost the cascade (175 → 107 bash, 144 → 78 zsh). Cost: the first
  `uv`/`uvx`/`kubectl` TAB after a login pays the generation (~25 / ~20 /
  ~15 ms), and zsh pays it at startup for a missing or stale file.
  `bin/tmux-profiles` was rewritten in the same pass — one `load_profile`,
  one `ensure_session`, one cached `has_systemd` answer: `status` 2.2 ms →
  1.1 ms on a host with no tmux server, no behaviour change.
- **Untested:** zsh was not installed in the verification environment, so
  `./lint.sh` skipped its `zsh -n` leg; the zsh snippet was proxy-parsed with
  `bash -n` and its `compinit` contract is unchanged from DR-041, but the
  runtime-dir write path under zsh was not exercised.
