---
id: decision-log
type: index
status: active
title: "Decision records — one file per decision"
references: [index, spec-standard, system, design, execution-map]
---

# Decision records

One file per decision: what was decided, why, and what it cost. A record is
named by its number and a slug (`dr-058-tool-discovery-in-the-entrypoint-on-demand-completions.md`),
carries its decision in frontmatter (`decided`, `status`, `references`) and
states the choice in the body. The number is the identity: docs cite
`DR-058`, never a path, and the gate resolves every citation against this
directory.

The tree is in three parts: the live records below, [the archive](archive/README.md)
holding decisions whose subject no longer exists, and — inside the archive —
`-v1` files keeping the superseded text of records that were rewritten
rather than retired.

This replaced the single `DECISIONS.md` log (DR-059). The old file had become
one long interleaving of live decisions and their status notes, which made
"what is in force today" a reading exercise; a record now says one thing and
its history is a file away.

## Live records

| Record | DR | Status | Decided | Decision |
| --- | --- | --- | --- | --- |
| [dr-001-one-profile-d-drop-in-dir-numbered-prefixes.md](dr-001-one-profile-d-drop-in-dir-numbered-prefixes.md) | DR-001 | active | 2025-04-22 | One `profile.d/` drop-in dir, numbered prefixes |
| [dr-002-three-extensions-sh-bash-zsh.md](dr-002-three-extensions-sh-bash-zsh.md) | DR-002 | active | 2025-04-22 | Three extensions: `.sh` / `.bash` / `.zsh` |
| [dr-003-zsh-sources-posix-sh-via-emulate-l-ksh-not-emulate-sh.md](dr-003-zsh-sources-posix-sh-via-emulate-l-ksh-not-emulate-sh.md) | DR-003 | active | 2025-12-06 | Zsh sources POSIX `.sh` via `emulate -L ksh` (not `emulate sh`) |
| [dr-004-bash-profile-and-bashrc-are-byte-identical.md](dr-004-bash-profile-and-bashrc-are-byte-identical.md) | DR-004 | active | 2025-04-22 | `bash_profile` and `bashrc` are byte-identical; `bash_profile` does NOT source `bashrc` |
| [dr-005-dependency-moratorium-a-3-day-version-cooldown.md](dr-005-dependency-moratorium-a-3-day-version-cooldown.md) | DR-005 | active | 2025-12-02 | "Dependency moratorium": a 3-day version cooldown |
| [dr-006-npm-config-ignore-scripts-true.md](dr-006-npm-config-ignore-scripts-true.md) | DR-006 | active | 2025-12-02 | `NPM_CONFIG_IGNORE_SCRIPTS=true` |
| [dr-007-wsl2-login-hardening-fstrim-shared-root-cross-distro-bind.md](dr-007-wsl2-login-hardening-fstrim-shared-root-cross-distro-bind.md) | DR-007 | active | 2025-07-08 | WSL2 login hardening: fstrim, shared root, cross-distro bind, keyring |
| [dr-008-hardcoded-oci-ocid-and-steam-deck-uuid.md](dr-008-hardcoded-oci-ocid-and-steam-deck-uuid.md) | DR-008 | active | 2025-12-18 | Hardcoded OCI user OCID and Steam Deck volume UUID in tracked files |
| [dr-009-ip-json-in-shared-android-documents.md](dr-009-ip-json-in-shared-android-documents.md) | DR-009 | active | 2026-01-31 | LAN IP JSON in a shared Android Documents folder |
| [dr-011-env-var-config-instead-of-imperative-mutation.md](dr-011-env-var-config-instead-of-imperative-mutation.md) | DR-011 | active | 2026-05-17 | Replace imperative tool-config mutation with env-var config |
| [dr-012-virtual-env-disable-prompt-1.md](dr-012-virtual-env-disable-prompt-1.md) | DR-012 | active | 2025-12-02 | `VIRTUAL_ENV_DISABLE_PROMPT=1` |
| [dr-014-80-path-sh-replaces-path-wholesale-on-non-cloud-hosts.md](dr-014-80-path-sh-replaces-path-wholesale-on-non-cloud-hosts.md) | DR-014 | active | 2025-04-23 | `80_path.sh` replaces `PATH` wholesale on non-cloud hosts |
| [dr-015-single-unified-entrypoint-src-dotfiles-sh.md](dr-015-single-unified-entrypoint-src-dotfiles-sh.md) | DR-015 | active | 2026-07 | Single unified entrypoint `src-dotfiles.sh` |
| [dr-016-atuin-install-location-allowlist.md](dr-016-atuin-install-location-allowlist.md) | DR-016 | active | 2026-07 | Allowlist atuin install locations in `70_history.{bash,zsh}` |
| [dr-017-canonical-interactive-guard-for-shell-specific-snippets.md](dr-017-canonical-interactive-guard-for-shell-specific-snippets.md) | DR-017 | active | 2026-07 | Canonical interactive guard (`$-`) for shell-specific snippets |
| [dr-018-defense-in-depth-for-shell-exclusive-snippets.md](dr-018-defense-in-depth-for-shell-exclusive-snippets.md) | DR-018 | active | 2026-07 | Defense-in-depth for shell-exclusive snippets |
| [dr-019-unset-internal-temporary-variables.md](dr-019-unset-internal-temporary-variables.md) | DR-019 | active | 2026-07 | Unset internal/temporary variables to avoid leaking into the shell |
| [dr-020-source-distro-bashrc-in-20-core-bash.md](dr-020-source-distro-bashrc-in-20-core-bash.md) | DR-020 | active | 2026-07 | Source distro/system bashrc in `20_core.bash` |
| [dr-021-programmable-completion-setup.md](dr-021-programmable-completion-setup.md) | DR-021 | active | 2026-07 | Programmable completion setup in `40_completion.{bash,zsh}` |
| [dr-026-mise-shim-probes-are-gated-on-command-v-mise.md](dr-026-mise-shim-probes-are-gated-on-command-v-mise.md) | DR-026 | active | 2026-07 | Mise-shim probes are gated on `command -v mise` |
| [dr-027-termux-startup-chain-idempotency-guard-in-src-dotfiles-sh.md](dr-027-termux-startup-chain-idempotency-guard-in-src-dotfiles-sh.md) | DR-027 | active | 2026-07 | Termux startup chain: idempotency guard in src-dotfiles.sh |
| [dr-032-dynamic-kubeconfig-from-config-d.md](dr-032-dynamic-kubeconfig-from-config-d.md) | DR-032 | active | 2026-07 | KUBECONFIG is built from ~/.kube/config.d, and an empty set never clobbers it |
| [dr-033-stock-extension-points-not-honored.md](dr-033-stock-extension-points-not-honored.md) | DR-033 | active | 2026-08 | Stock per-user extension points intentionally not honored (`~/.bashrc.d`, `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts`) |
| [dr-034-consistency-fix-batch.md](dr-034-consistency-fix-batch.md) | DR-034 | active | 2026-09-17 | Consistency fix batch: history leak, completion gating, lint, PS hygiene |
| [dr-035-documentation-set-brd-srd-tdd-plus-the-decision-log.md](dr-035-documentation-set-brd-srd-tdd-plus-the-decision-log.md) | DR-035 | active | 2026-09-17 | Documentation set: BRD / SRD / TDD plus the decision log |
| [dr-036-termux-shortcuts-tasks-sh-maintained-as-real-files.md](dr-036-termux-shortcuts-tasks-sh-maintained-as-real-files.md) | DR-036 | active | 2026-09-19 | Termux `shortcuts/tasks/*.sh` maintained as real files, deployed via `cp` |
| [dr-037-drop-vendored-bash-preexec-sh-atuin-18-18-floor.md](dr-037-drop-vendored-bash-preexec-sh-atuin-18-18-floor.md) | DR-037 | active | 2026-09-19 | Drop vendored `bash-preexec.sh` (atuin ≥ 18.18 floor) |
| [dr-038-prune-native-windows-support.md](dr-038-prune-native-windows-support.md) | DR-038 | active | 2026-11-18 | Prune native-Windows support; one caching/trottling story; gating + startup-cost batch |
| [dr-039-hoist-snippet-gates-into-the-entrypoint.md](dr-039-hoist-snippet-gates-into-the-entrypoint.md) | DR-039 | draft | 2026-11-18 | Hoist per-snippet shell/interactivity gates into `src-dotfiles.sh` via a filename convention |
| [dr-040-keep-bash-and-zsh-snippets-separate-no-merge-into-sh.md](dr-040-keep-bash-and-zsh-snippets-separate-no-merge-into-sh.md) | DR-040 | active | 2026-11-18 | Keep bash and zsh snippets separate — no merge into `.sh` |
| [dr-042-adopt-an-adapted-spec-graph-contract-and-a-documentation.md](dr-042-adopt-an-adapted-spec-graph-contract-and-a-documentation.md) | DR-042 | active | 2026-11-18 | Adopt an adapted spec-graph contract and a documentation gate |
| [dr-044-atuin-history-loss-under-bash.md](dr-044-atuin-history-loss-under-bash.md) | DR-044 | active | 2026-11-18 | atuin history loss under bash: diagnosed, and made visible |
| [dr-045-mise-activate-cost-is-its-inline-hook-env.md](dr-045-mise-activate-cost-is-its-inline-hook-env.md) | DR-045 | active | 2026-11-18 | `mise activate` profiled: the cost is its inline `hook-env`, not parsing |
| [dr-046-two-tmux-profiles-one-command.md](dr-046-two-tmux-profiles-one-command.md) | DR-046 | active | 2026-11-22 | Two tmux profiles owned by user units, driven by one repo-owned command |
| [dr-047-supervised-tmux-services-and-linger-aware-attach-commands.md](dr-047-supervised-tmux-services-and-linger-aware-attach-commands.md) | DR-047 | active | 2026-11-22 | Supervised tmux services and linger-aware attach commands |
| [dr-048-a-versioned-tmux-config-refreshes-the-session-environment.md](dr-048-a-versioned-tmux-config-refreshes-the-session-environment.md) | DR-048 | active | 2026-11-22 | A versioned tmux config refreshes the session environment on attach |
| [dr-049-resource-constrained-dag-in-upkeep.md](dr-049-resource-constrained-dag-in-upkeep.md) | DR-049 | active | 2026-11-22 | A resource-constrained DAG replaces `wait` barriers in upkeep |
| [dr-050-trust-mise-install-tree-atuin-binaries.md](dr-050-trust-mise-install-tree-atuin-binaries.md) | DR-050 | active | 2026-11-22 | Trust mise install-tree atuin binaries as well as shims |
| [dr-051-structured-upkeep-jobs-and-fifo-retries.md](dr-051-structured-upkeep-jobs-and-fifo-retries.md) | DR-051 | active | 2026-11-23 | The upkeep allocator gets structured jobs, explicit hosts and FIFO retries |
| [dr-052-transient-units-and-journal-followers.md](dr-052-transient-units-and-journal-followers.md) | DR-052 | active | 2026-11-23 | Transient user units and journal followers become composable modules |
| [dr-053-all-four-systemd-tmux-backend-states-are-first-class.md](dr-053-all-four-systemd-tmux-backend-states-are-first-class.md) | DR-053 | active | 2026-11-23 | All four systemd/tmux backend states are first-class |
| [dr-054-pool-named-quadro-negro.md](dr-054-pool-named-quadro-negro.md) | DR-054 | active | 2026-11-25 | The pool is named `quadro-negro`; `unraid` only in the `X-at-home` meme |
| [dr-055-idmapped-views-are-root-owned-and-map-subids-onto-the.md](dr-055-idmapped-views-are-root-owned-and-map-subids-onto-the.md) | DR-055 | draft | 2026-11-26 | Idmapped views are root-owned and map subids onto the usable ranges |
| [dr-056-every-workload-launcher-applies-a-landlock-domain-and.md](dr-056-every-workload-launcher-applies-a-landlock-domain-and.md) | DR-056 | draft | 2026-11-26 | Every workload launcher applies a Landlock domain and fails closed |
| [dr-057-storage-core-gocryptfs-copies-degraded-domains.md](dr-057-storage-core-gocryptfs-copies-degraded-domains.md) | DR-057 | draft | 2026-11-28 | Storage core: gocryptfs wire format, straight copies, degraded domains, S3 facade |
| [dr-058-tool-discovery-in-the-entrypoint-on-demand-completions.md](dr-058-tool-discovery-in-the-entrypoint-on-demand-completions.md) | DR-058 | active | 2026-11-28 | Tool discovery moves into the entrypoint; completions generate on demand into a tmpfs |
| [dr-059-one-file-per-decision-record.md](dr-059-one-file-per-decision-record.md) | DR-059 | active | 2026-11-28 | One file per decision record, plus an archive for the retired ones |
| [dr-060-entry-points-locate-the-tree-from-their-own-path.md](dr-060-entry-points-locate-the-tree-from-their-own-path.md) | DR-060 | active | 2026-11-29 | Entry points locate the tree from their own path; `DOTFILES` stays for the copied snippets |
| [dr-061-dotfiles-is-user-configuration-and-host-maintenance.md](dr-061-dotfiles-is-user-configuration-and-host-maintenance.md) | DR-061 | active | 2026-11-29 | dotfiles is user configuration and this host's maintenance; workloads, containers and the pool go to `~/agentcontainer` |
