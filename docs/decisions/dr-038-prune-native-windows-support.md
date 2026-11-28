---
id: dr-038
type: decision-log
status: active
title: "DR-038 — Prune native-Windows support; one caching/trottling story; gating + startup-cost batch"
parent: index
decided: "2026-11-18"
references: [dr-009, dr-017, dr-022, dr-026, dr-034, dr-036, dr-040, dr-043]
---

# DR-038 — Prune native-Windows support; one caching/trottling story; gating + startup-cost batch

**Status:** Accepted (applied) · **Decided:** 2026-11-18.

- **Context:** An audit of the whole startup system found (a) *asymmetry* —
  four near-copies of the allowlist cascade that had silently **diverged**
  (the zsh cascade had lost every Windows candidate and the DR-026
  mise-shim trust gate), plus a PowerShell flow that wired only kubectl
  where bash/zsh wired five things; (b) *cost* — an interactive bash login
  measured **106–114 ms** against a 3 ms bare-shell baseline, of which
  ~22 ms was privileged WSL2 work repeated on every interactive shell and
  ~85 ms was three tool-generated completion blobs; (c) *scope drift* — a
  supported-environment matrix with Git Bash/MSYS2/Cygwin and two
  PowerShell generations, none of it exercised by the owner, all of it
  duplicated per shell.
- **Decision:**
  1. **Native Windows shells are out of scope.** Deleted
     `src-dotfiles.ps1`, `profile.d/{40_completion,60_containers,
     70_history}.ps1`, every `.exe` candidate, every `%LOCALAPPDATA%` /
     `scoop` candidate, the Win32 PATH branch in `80_path.sh` (and with it
     the only `uname` call), and the Win32 `;` KUBECONFIG separator.
     DR-022/023/024/028/029/030/031/032 are withdrawn. **WSL2 is
     unaffected** — it is a Linux guest and still first-class.
  2. **The mise-shim trust gate (DR-026) now exists in both completion
     snippets.** `40_completion.bash` and `40_completion.zsh` carry a
     byte-identical cascade + gate; `kubectl` is wired with
     `eval "$(…)"` in both (no process substitution, one less bashism).
  3. **One interactivity test.** `10_wsl2.sh` moved from `$PS1` to the
     canonical `case "$-"` guard (completing DR-017); the gate now covers
     the keyring bootstrap too, and everything privileged sits inside it.
  4. **One per-boot stamp for the whole WSL2 privileged block** —
     `.dotfiles-wsl-<boot_id>-<uid>` in `XDG_RUNTIME_DIR` (or `/tmp`;
     `boot_id` keeps a `/tmp` fallback from surviving a reboot). It
     subsumes the old fstrim-only stamp (one artifact instead of two) and
     removes ~22 ms of `sudo`/`findmnt` forks per interactive shell:
     measured 2×`sudo` ≈ 9 ms each, 2×`findmnt` ≈ 2 ms each.
  5. **`70_history.sh` no longer forks `mkdir` every shell** — two
     in-shell `-d` tests instead (≈1.5 ms saved, and still self-healing;
     no throttle stamp, which would have stopped repairing a deleted dir).
  6. **`50_ip.sh` is deleted.** `ip.json` is written only by the
     Termux:Widget background task `shortcuts/tasks/ip.sh` (DR-036), so no
     shell startup writes to synced storage any more (DR-009 unchanged as a
     risk statement; DR-034's interactive guard for that snippet is moot).
- **Consequences:** line count and shell-specific surface both shrink
  (five snippets and one entrypoint deleted; the two cascade copies are now
  provably identical — but they are deliberately **not** merged, see DR-040). Startup is measurably cheaper on WSL2 and slightly
  cheaper elsewhere. Cost: native Windows users lose support entirely —
  WSL2 is the supported path there; and the WSL2 privileged self-repair
  window widens from "every interactive shell" to "once per boot", which is
  the right granularity for mounts/tmpfs ownership that cannot drift
  between boots. The remaining (b)/(c) findings from the audit — cascades
  duplicated between bash and zsh, `70_moratorium.sh` muxing policy areas,
  platform detection repeated in three files, kubectl split between
  `40_completion.*` and `60_containers.sh` — are deliberately deferred, not
  forgotten.

## Amendments

- **2026-11-18, follow-up.** The clarity half of that list is now
  applied — `70_moratorium.sh` split into delay / refusal / cosmetics
  (`70_moratorium.sh`, `72_hardening.sh`, `10_env.sh`), `ANDROID_HOME` moved
  out of `80_path.sh`, and `60_containers.sh` renamed to `60_kubeconfig.sh`.
  Still deferred: the discovery cascade duplicated between bash and zsh (now
  cheap to share, DR-043), and platform detection in `20_core.bash` vs
  `80_path.sh`. Hoisting the per-file shell/interactivity gates into
  `src-dotfiles.sh` via a filename convention is *researched only*; see
  [docs/execution-map.md](../execution-map.md).

