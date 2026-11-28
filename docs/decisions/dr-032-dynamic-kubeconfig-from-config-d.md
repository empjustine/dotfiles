---
id: dr-032
type: decision-log
status: active
title: "DR-032 — KUBECONFIG is built from ~/.kube/config.d, and an empty set never clobbers it"
parent: index
decided: "2026-07"
references: [dr-034, dr-038]
---

# DR-032 — KUBECONFIG is built from ~/.kube/config.d, and an empty set never clobbers it

**Status:** Accepted (applied) · **Decided:** 2026-07, rewritten 2026-11-28.

`profile.d/60_kubeconfig.sh` exports a single KUBECONFIG list assembled from
every file in `$HOME/.kube/config.d`, colon-joined; a missing or empty
directory leaves an inherited value alone.

- **Context:** a machine can hold several kubeconfigs — a cluster, an OCI
  instance principal, a kubeconfig a tool wrote for one context. Editing one
  file per cluster makes contexts a merge job; a directory of files makes them a
  drop-in.
- **Decision:** if the directory exists and holds at least one file, export
  `KUBECONFIG` as the `:`-joined list of its files. Nothing else is
  inspected: every file in the directory is assumed to be a kubeconfig, so a
  stray backup there is the user's problem, not a parsing rule to invent. The
  list gets a trailing separator from the `tr` that builds it, which kubectl
  reads as an empty entry and ignores.
- **The clobber rule (DR-034):** an *empty* set must not overwrite what the
  caller already had. The old code exported the empty string, so `ssh host
  kubectl --context=...` silently lost its config; the export is now gated on
  a non-empty list.
- **Gate:** none — env-only and cheap, so it reaches every shell, interactive
  or not.
- **History:** this record originally decided the PowerShell twin
  (`profile.d/60_containers.ps1`), which built the same list with the Win32
  `;` separator. Native Windows support is gone (DR-038); the sh rule, which
  the twin shared, is what stayed. The superseded text is
  [in the archive](archive/dr-032-dynamic-kubeconfig-from-config-d-v1.md).
