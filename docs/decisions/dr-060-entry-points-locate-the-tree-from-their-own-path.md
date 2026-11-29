---
id: dr-060
type: decision-log
status: active
title: "DR-060 — Entry points locate the tree from their own path; DOTFILES stays for the copied snippets"
parent: index
decided: "2026-11-29"
references: [dr-011, dr-015, dr-033]
---

# DR-060 — Entry points locate the tree from their own path

**Status:** Accepted (applied) · **Decided:** 2026-11-29.

- **Context:** `DOTFILES` is an override with a hard-coded fallback
  (`${DOTFILES:-$HOME/dotfiles}`), and nothing in the tree ever exports it: the
  default is the only value any host uses. Every entry point that already sits
  *inside* the checkout still repeated the spelling — `deploy.sh` seven times,
  `lint.sh` six, `bin/tmux-profiles` once — so a stale export pointed the
  deploy at another checkout, or made the gate report a verdict about a tree
  nobody asked about. The variable is the "just in case" kind: it guards an
  operation (copy, find, lint) that is idempotent and non-destructive, so the
  override bought nothing a plain path does not.
- **Decision:** An entry point that lives in the tree derives it, using the
  idiom `deploy-system.sh` already had:
  `repo=$(CDPATH='' cd "$(dirname "$0")" && pwd)`, and every repo-relative path
  reads `$repo/...`. The `DOTFILES` spelling survives in exactly the two
  snippets that cannot self-locate — `src-dotfiles.sh` (deployed as a copy at
  `~/.bashrc`, so `$0` is the rc file) and `profile.d/80_path.sh` (runs
  inside one of those copies) — where the variable is the only handle the
  snippet has on its own source tree.
- **Consequences:** `DOTFILES=/elsewhere ./lint.sh` no longer lints elsewhere; it
  lints the tree the script is in, which is the only tree its findings could
  defend. `deploy.sh` installs from the checkout it was invoked from, so a
  stratified copy of the repo cannot deploy another one's files. Cost: an entry
  point reached through a symlink resolves the symlink's directory — accepted,
  because `bin/` is reached through the repo's own PATH entry (`80_path.sh`,
  DR-033), never through `~/.local/bin`.
- **Untested:** no harness covers the three scripts; each was syntax-checked and
  shellcheck-clean. The two harnesses that could exercise the deploy path
  (`tests/deploy-system/run.sh`, `tests/upkeep-poc/run.sh`) cannot run on this
  host at all — both need `python3`, which it does not have — so that path was
  read, not executed.
