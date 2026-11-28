---
id: decision-log-archive
type: index
status: active
title: "Decision archive — records whose subject no longer exists"
references: [decision-log, spec-standard]
---

# Decision archive

Retired decisions. A record lands here when **nothing it decided is in force any
more**: a surface was pruned, a mechanism was replaced, or the artifact was
deleted. Records keep their numbers, so an old `DR-022` citation still resolves;
they are marked `status: deprecated` and their frontmatter names the record that
superseded them, if one did.

`-v1` files are different: they are the *superseded text* of a record that is
still live. When a record is mostly overtaken, the live file is rewritten to say
what holds today and the old body is kept here under the same number, so a
reader can still see what was believed and why it changed.

Nothing here is a statement of current behaviour. The gate only asks that the
frontmatter is intact and that the ids still resolve.

## Retired records

| Record | DR | Status | Decided | Decision |
| --- | --- | --- | --- | --- |
| [dr-010-vendoring-bash-preexec-sh-third-party-mit.md](dr-010-vendoring-bash-preexec-sh-third-party-mit.md) | DR-010 | deprecated | 2025-04-22 | Vendoring `bash-preexec.sh` (third-party, MIT) |
| [dr-013-duplicate-profile-d-70-moratorium-1-sh.md](dr-013-duplicate-profile-d-70-moratorium-1-sh.md) | DR-013 | deprecated | 2025-06-06 | Duplicate `profile.d/70_moratorium (1).sh` |
| [dr-022-git-bash-msys2-win32-coverage-exe-shims-windows-owned-path.md](dr-022-git-bash-msys2-win32-coverage-exe-shims-windows-owned-path.md) | DR-022 | deprecated | 2026-07 | Git Bash / MSYS2 (Win32) coverage: `.exe` shims, Windows-owned PATH |
| [dr-023-win32-artifact-resolution-mise-s-windows-data-dir.md](dr-023-win32-artifact-resolution-mise-s-windows-data-dir.md) | DR-023 | deprecated | 2026-07 | Win32 artifact resolution: mise's Windows data dir (`%LOCALAPPDATA%\mise`) |
| [dr-024-xdg-vars-stay-at-unix-y-defaults-on-win32-no-remap.md](dr-024-xdg-vars-stay-at-unix-y-defaults-on-win32-no-remap.md) | DR-024 | deprecated | 2026-07 | XDG_* vars stay at Unix-y defaults on Win32 (no remap) |
| [dr-025-bash-preexec-superseded-by-atuin-s-bundled-copy-18-18-x.md](dr-025-bash-preexec-superseded-by-atuin-s-bundled-copy-18-18-x.md) | DR-025 | deprecated | 2026-07 | bash-preexec: superseded by atuin's bundled copy (≥ 18.18.x) |
| [dr-028-win32-exe-spelling-embedded-in-windows-only-candidates.md](dr-028-win32-exe-spelling-embedded-in-windows-only-candidates.md) | DR-028 | deprecated | 2026-07 | Win32 `.exe` spelling embedded in Windows-only candidates |
| [dr-029-win32-path-gains-mise-s-windows-dirs-bin-shims.md](dr-029-win32-path-gains-mise-s-windows-dirs-bin-shims.md) | DR-029 | deprecated | 2026-07 | Win32 PATH gains mise's Windows dirs (bin + shims) |
| [dr-030-powershell-entrypoint.md](dr-030-powershell-entrypoint.md) | DR-030 | deprecated | 2026-07 | PowerShell entrypoint: src-dotfiles.ps1 + profile.d/*.ps1 |
| [dr-031-powershell-kubectl-completion-profile-d-40-completion-ps1.md](dr-031-powershell-kubectl-completion-profile-d-40-completion-ps1.md) | DR-031 | deprecated | 2026-07 | PowerShell kubectl completion: profile.d/40_completion.ps1 |
| [dr-041-lazy-completions.md](dr-041-lazy-completions.md) | DR-041 | deprecated | 2026-11-18 | Lazy completions: `$fpath` autoload for zsh, a self-replacing stub for bash, one throttled refresh |
| [dr-043-shared-helper-lib-and-run-guard.md](dr-043-shared-helper-lib-and-run-guard.md) | DR-043 | deprecated | 2026-11-18 | One shared helper lib and a run-guard (`df_due`) for throttled work |

## Superseded text (`-v1`)

| File | Record | What it superseded |
| --- | --- | --- |
| [dr-032-dynamic-kubeconfig-from-config-d-v1.md](dr-032-dynamic-kubeconfig-from-config-d-v1.md) | DR-032 | the PowerShell-era text, before the record was rewritten to the sh rule (DR-038) |
