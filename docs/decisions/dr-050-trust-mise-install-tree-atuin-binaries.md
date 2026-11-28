---
id: dr-050
type: decision-log
status: active
title: "DR-050 — Trust mise install-tree atuin binaries as well as shims"
parent: index
decided: "2026-11-22"
references: [dr-016]
---

# DR-050 — Trust mise install-tree atuin binaries as well as shims

**Status:** Accepted (applied) · **Decided:** 2026-11-22.

- **Context:** an interactive shell reported "atuin is on `$PATH` but in no
  allowlisted location — history hooks are off". `command -v atuin` resolved
  to `~/.local/share/mise/installs/atuin/latest/atuin-<target>/atuin`: mise's
  hook-env can put a standalone tool's install directory on `$PATH` without
  creating a shim. DR-016's allowlist only named shims, brew, Termux and
  `/usr/bin`, so the loop skipped every candidate and silently disabled the
  history hooks.
- **Decision:** both `70_history.{bash,zsh}` add globbed candidates under the
  XDG/user and system mise install roots, after the shim slots and before
  brew. They pass the same `--version` smoke test; there is still no bare
  `command -v atuin` discovery. The generated hooks keep calling bare `atuin`,
  which on these hosts resolves to the same mise path, so the existing
  init-vs-hook comparison stays quiet.
- **Consequences:** history hooks install for mise-managed standalone atuin
  builds. If several builds exist under one root, the first glob match wins;
  the version-pinned shim slots still take precedence. Nothing outside the
  two trusted mise roots is newly trusted.

## Amendments

- **2026-11-22.** Zsh expands unmatched globs with an error by
  default, so the install-tree patterns in `70_history.zsh` carry the `(N)`
  glob qualifier — a missing tree contributes no candidate instead of
  breaking the shell startup.

