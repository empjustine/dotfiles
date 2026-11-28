---
id: dr-032-v1
type: decision-log
status: deprecated
title: "DR-032 (v1, superseded) — Dynamic KUBECONFIG in PowerShell: profile.d/60_containers.ps1"
parent: index
decided: "2026-07"
references: [dr-032]
---

# DR-032 (v1, superseded) — Dynamic KUBECONFIG in PowerShell: profile.d/60_containers.ps1

**Status:** superseded · **Decided:** 2026-07. The text below is what the record said before it was rewritten; the current statement is [DR-032](../dr-032-dynamic-kubeconfig-from-config-d.md).

- **Context:** `60_containers.sh` builds KUBECONFIG from
  `$HOME/.kube/config.d` and already handles the Win32 list separator (`;`
  for native kubectl.exe, `:` elsewhere). Native PowerShell had no equivalent.
- **Decision:** Add `profile.d/60_containers.ps1` with the same rule: if
  `$HOME\.kube\config.d` exists (container check), `$env:KUBECONFIG` is the
  list of its files joined by `;` on Windows_NT, `:` otherwise; never unset or
  clobbered when the directory is missing. Two deliberate deltas from the sh
  version, documented in the file: the list is `Sort-Object Name`-sorted
  (deterministic, unlike `find`'s directory-entry order) and has no trailing
  separator (kubectl treats empty entries as "no file" either way — the sh
  version's trailing separator is harmless but noisy). `$HOME` (the automatic
  variable) is used instead of `$env:USERPROFILE` so the snippet is
  cross-platform like its sh counterpart.
- **Consequences:** Git Bash and native PowerShell produce the same KUBECONFIG
  set from the same config.d; order is now deterministic on both flows
  (sh side remains as-is). No other behavior change.
