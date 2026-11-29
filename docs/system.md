---
id: system
type: architecture-design
status: active
title: "Dotfiles — systems reference (SRD)"
parent: index
references: [goal, design, execution-map, decision-log]
---
# Dotfiles — Systems Reference (SRD)

This document describes *how the system works*: components, startup chains,
runtime behavior per environment, and side effects. *What it must achieve and
where* is in [requirements.md](requirements.md) (BRD); *why it is built this
way* is in [design.md](design.md) (TDD) and [decisions/](decisions/README.md).
Known documentation inconsistencies are tracked in
[known-issues.md](known-issues.md).

## 1. System overview

```
$PROFILE / ~/.bash_profile / ~/.bashrc / ~/.zprofile / ~/.zshrc
        │  (each is a copy of src-dotfiles.sh)
        ▼
src-dotfiles.sh ── DOTFILES_SOURCED re-entrancy guard (DR-027)
        │  defines the tool-discovery helpers (DR-058)
        ▼  loop over ${DOTFILES:-$HOME/dotfiles}/profile.d/* in glob order
           *.sh   POSIX, every shell (zsh: wrapped in `emulate -L ksh`)
           *.bash bash-only    (guarded on $BASH_VERSION)
           *.zsh  zsh-only     (guarded on $ZSH_VERSION)
```

## 2. Component inventory

| file | role |
|---|---|
| `src-dotfiles.sh` | unified POSIX entrypoint: re-entrancy guard, the two tool-discovery helpers (`_dotfiles_mise`, `_dotfiles_tool` — the one allowlist probe the completion snippets and the TAB-time stub share, DR-058), and the `profile.d/` loop. Copied verbatim to the rc targets by `deploy.sh`, so it stays self-contained |
| `profile.d/10_env.sh` | environment switches that are neither policy nor PATH: `ANDROID_HOME`, `NPM_CONFIG_FUND`, `PIP_DISABLE_PIP_VERSION_CHECK`, `PYTHONDONTWRITEBYTECODE`, `RUFF_CACHE_DIR`, `UV_INIT_BARE` (DR-038 split) |
| `profile.d/10_wsl2.sh` | WSL2 plumbing: `XDG_RUNTIME_DIR` normalization, then (interactive, one per-boot stamp) tmpfs ownership, `fstrim /`, shared-root propagation, cross-distro bind mount, gnome-keyring (DR-007, DR-038) |
| `profile.d/20_core.bash` | sources the distro/cloud/system bashrc (`/etc/bashrc`, `/etc/bash.bashrc`, Termux profile, Google/Oracle cloud bashrc) (DR-020) |
| `profile.d/40_completion.{bash,zsh}` | tab completion: bash-completion framework / `compinit`, brew shellenv, mise activate, uv/uvx/kubectl generated on demand — tool resolution comes from the entrypoint's helpers, not from a per-file cascade (DR-021, DR-026, DR-058) |
| `profile.d/60_kubeconfig.sh` | dynamic `KUBECONFIG` from `~/.kube/config.d` (DR-032) |
| `profile.d/70_history.{bash,zsh}` | atuin history hooks: allowlisted discovery (shims and install trees), `--version` smoke test, `atuin init <shell>` (DR-016, DR-026, DR-050) |
| `profile.d/70_history.sh` | REPL history relocation into `$XDG_STATE_HOME` + legacy-file fold (DR-003, DR-038) |
| `profile.d/70_moratorium.sh` | dependency moratorium only: release-age windows (`MISE_MINIMUM_RELEASE_AGE`, `UV_EXCLUDE_NEWER`, `npm_config_min_release_age`, `pnpm_config_minimum_release_age`) (DR-005, DR-011) |
| `profile.d/72_hardening.sh` | install-time refusals: `NPM_CONFIG_IGNORE_SCRIPTS`, `PIP_REQUIRE_VIRTUALENV` (DR-006, DR-011) |
| `profile.d/80_path.sh` | PATH policy: wholesale reset (DR-014) except on cloud shells/Termux (DR-033), plus the repo's versioned `bin/` (DR-046) |
| `profile.d/90_navigation.zsh` | xterm-256color keybindings (word-jump, Home/End/Delete) |
| `bin/tmux-profiles` | the only interface to the two tmux profiles: `start`, `stop`, `status`, `fg`, `bg`, `upkeep`, `service`, `warn-linger`; unit and timer `ExecStart` (DR-046, DR-047) |
| `bin/fgtmux`, `bin/bgtmux` | attach/command wrappers: warn when `Linger=no`, then delegate to `tmux-profiles fg`/`bg`; no args or attach flags attach to the profile session, a tmux command runs on its socket (DR-047) |
| `config/systemd/user/tmux-fg.service` | `Type=simple` unit supervising `fgtmux` / `main`, restarted on failure (DR-046, DR-047) |
| `config/systemd/user/tmux-bg.service` | same for `bgtmux` / `jobs`; the `keepalive` window holds the session open (DR-046, DR-047) |
| `config/systemd/user/tmux-upkeep.service`, `tmux-upkeep.timer` | daily `tmux-profiles upkeep`: stale job windows and old logs (DR-046) |
| `config/tmux/tmux.conf` | server options for both profiles: `update-environment` list refreshed from the attaching client (DR-048) |
| `config/upkeep/jobs.json` | the maintenance DAG: `argv` jobs, optional dependencies/resources, full SSH hosts, and top-level `defaults` for timeout/retries (DR-049, DR-051, DR-053) |
| `config/upkeep/declarative-poc.json` | the test fixture for the allocator: `-poc` copies of the build, local containers and verb-only Oracle jobs, typed `assert` and phases (draft) |
| `config/upkeep/quadronegro.json` | proof-of-concept quadronegro lifecycle: unlock members, mount once, stop writers, unmount, close members, with `credentials` and `assert` (draft; naming DR-054) |
| `bin/quadronegro-render.py` | renders the system-scope pool artifacts from `config/quadronegro/pool.json`: the mount unit with one `BindsTo=` per member's mapper device (so a hand-run `cryptsetup open` satisfies it), an unlock unit that skips when the mapper is already open, an interim logind shutdown inhibitor bound to the mount, both state targets, a `TimeoutStartSec` drop-in per cryptsetup unit and the close-pass script; `plan` (targets, `new`/`changed`/`unchanged`, no root) and `render --out DIR` (the tree `deploy-system.sh` installs, `--prefix DIR` to stage it). Rejects unknown fields, a hyphenated mount point, `nofail`, a duplicated UUID or the filesystem UUID as a member, and overlapping or too-small subid ranges (draft) |
| `bin/upkeep-everything-2.py` | allocator: expands `${host}` fan-out, validates the graph, evaluates typed asserts, then schedules ready jobs by FIFO ticket and resource tokens across the four systemd/tmux backends; also validates `argv` as a list of argv lists, `allow_failure` step numbers, `credentials` and `phase` (DR-051, DR-052, DR-053) |
| `bin/upkeep_cmd.py` | shared command builder and transient unit-name helper for both executors (DR-052) |
| `bin/upkeep_asserts.py` | typed precondition checks for `assert`: path, mount point, command, block device, credential and environment (draft) |
| `bin/upkeep_steps.py` | serial step runner: one process, `step N/M` logs, stop on first failure, optional `allow_failure`, one-SSH remote body, deferred `${CREDENTIALS_DIRECTORY}` (draft) |
| `bin/upkeep_systemd_exec.py` | transient user-unit executor: `RuntimeMaxSec`, `LoadCredentialEncrypted=`, session env passthrough, propagated exit status (DR-052) |
| `bin/upkeep_journal_follow.py` | follows one unit's user journal and exits when that unit goes inactive (DR-052) |
| `bin/upkeep-run-one` | marker-based fallback runner: local or implicit-ssh `argv` or `--steps`, log, `.done` status and pane hold (DR-051, DR-052) |
| `bin/upkeep-remote/*.sh` | composite Oracle steps piped to `sh -s` on the remote host; replaces `bin/oracle-step` (DR-051) |
| `bin/upkeep-local/*.sh` | composite local steps extracted from shell command strings, e.g. the guarded podman build (DR-051); kept as rollback for `podman-build-poc` |
| `config/quadronegro/pool.json`, `config/quadronegro/README.md` | the pool declaration (mount point, filesystem UUID, LUKS members, payload users) and the instructions for deriving every value in it; `bin/quadronegro-render.py` validates it strictly and `deploy-system.sh` installs what it renders, so the crypttab/fstab examples below are no longer the source (draft) |
| `config/quadronegro/crypttab.example`, `fstab.example` | reference copies, not installed: systemd-owned unlock/mount: one cryptsetup member per LUKS UUID with the `none` token key field (or the credential drop-in), and one Btrfs mount with repeated `x-systemd.requires=` (draft; naming DR-054) |
| `config/quadronegro/quadronegro-pool.target.example`, `quadronegro-parked.target.example`, `quadronegro-park.service.example` | uninstalled examples of the two mutually exclusive pool states and the close oneshot the `IgnoreOnIsolate=true` cryptsetup units make mandatory (draft; naming DR-054) |
| `config/quadlet/*.volume`, `*.container` | uninstalled Quadlet replacements for the syncthing/transmission scripts plus the hister-nogon run line: bind-backed volumes, `Type=bind`, health and stop policy, published port where the run line published one (draft) |
| `tests/deploy-system/run.sh` | the system deploy on a staged prefix with fake `systemctl`/`podman`/`systemd-sysusers`/`systemd-tmpfiles`: the root guard, fresh install, unchanged re-run, drift correction, foreign-line survival in `/etc/crypttab`, the renderer's rejections and the payload-user path; wired into `lint.sh` |
| `tests/upkeep-poc/run.sh` | host-neutral proof-of-concept harness with fake tools: steps, asserts, credentials, phases, shutdown ordering and backward compatibility |
| `docs/declarative-upkeep.md` | the proof-of-concept schema, manifests, ergonomics and open decisions (draft) |
| `docs/research/multi-uid-data-access.md` | per-uid read-only/read-write views of the shared mount: ACLs, root-owned idmapped views, bind mounts, rootless Podman, NFS/SFTP, and why `systemd-homed` is not the tool (draft; DR-055) |
| `docs/research/quadronegro-availability-and-threats.md` | member loss and the default stop chain, the strict/degraded policy options, and the physical-access ladder for the pool (draft) |
| `docs/research/workload-isolation-and-egress.md` | per-workload uid, slice and netns isolation for syncthing/transmission/hister, the host's stackable LSM stack (Landlock, BPF-LSM, Yama, lockdown) against the escape-to-root boundary with how to read each layer's state and denials, and UPnP/NAT under container and VM networking (draft; DR-056) |
| `docs/research/workload-provisioning.md` | one workload declaration rendered into sysusers/tmpfiles/slice/Quadlet/assertions, with a `promnesia` example; and the rolling-build image model with family locks as the rollback escape hatch (draft) |
| `docs/research/gpu-and-display-isolation.md` | GPU/driver boundary, render-node rules, compute-vs-display contention, graphical session shapes and the display-multiplexing question (draft) |
| `docs/research/quadronegro-gap-register.md` | what the pool corpus is missing, leaves ambiguous, over-defines or contradicts: M1-M11, A1-A15, O1-O7, X1-X9, Y1-Y5, each with its evidence and the answer that would close it, plus the five entries (M5, A7-A9, A15) deferred to a POSIX compatibility layer the storage core does not have; a working list that empties itself, not a design |
| `docs/research/workload-export.md` | the inventory DR-061 executes: the thirteen notes, four records and eleven artifacts that leave for `~/agentcontainer`, what breaks in this tree and the fix for each, the destination conventions that repository's gate enforces, and the ordered steps — a working list that empties itself into its own deletion |
| `shortcuts/tasks/sshd.sh` | Termux:Widget background task — restart sshd and toast its status (was embedded in `termux-shortcuts.html`); copied verbatim to `~/.shortcuts/tasks/sshd.sh` by `deploy.sh` (DR-036) |
| `shortcuts/tasks/ip.sh` | Termux:Widget background task — **sole producer of `ip.json`** for Markor, plus a toast of the primary IPv4 (DR-009, DR-036, DR-038); copied to `~/.shortcuts/tasks/ip.sh` by `deploy.sh` |
| `deploy.sh` | the **user** half of the deploy, no sudo: copies `src-dotfiles.sh` onto the rc targets (zsh targets only when zsh exists); sets `search.shells = "all"` via an allowlisted `atuin` (DR-016); Termux:Widget dir scaffolding + `shortcuts/tasks/*.sh` background tasks (DR-036); the tmux units when the user bus is up |
| `deploy-system.sh` | the **root** half: renders the pool from `config/quadronegro/pool.json` and re-installs every file the repository owns under `/etc` on every run (the mount unit, the two state targets, the close pass, the cryptsetup drop-ins and the rootful `globalping-probe` system Quadlet), merges the managed blocks into `/etc/crypttab`, `/etc/subuid` and `/etc/subgid`, seeds the probe token once, reloads and enables the probe. It installs; it does not choose the pool's state: enabling the parked target and starting the pool target are printed, not taken. Idempotent as re-install, not as leave-alone, because `/etc` is one copy per ostree deployment (DR-051) |
| `lint.sh` | `shfmt` + `shellcheck` over `*.sh`/`*.bash`, `zsh -n` over `*.zsh`, then the docs gate and the upkeep POC harness; truncates `report.txt` per run, exits non-zero on findings |
| `docs/spec-check.mjs` | the documentation gate: frontmatter graph, DR citations, links/anchors/` cites, inventory vs tree (DR-042, [spec-standard.md](spec-standard.md)) |
| `embed.mjs` / `unembed.mjs` | embed files into a self-contained HTML page / extract them back |
| `termux-file-editor`, `termux-url-opener` | Termux hook scripts |

## 3. Startup chains per environment

Known login chains:

- Linux/bash: `~/.bash_profile` (login), `~/.bashrc` (non-login)
- Linux/zsh: `/etc/zshenv` → `~/.zshenv` → `~/.zprofile` → `~/.zshrc` →
  `~/.zlogin` → `~/.zlogout`
- Termux: `$PREFIX/etc/profile` → `~/.bashrc` (interactive bash, not
  posix/sh); login bash additionally reads `~/.bash_profile` — the
  `DOTFILES_SOURCED` guard makes the second entry a no-op and stops
  `20_core.bash`'s profile re-source from recursing into `~/.bashrc`
  (DR-027)

Per-environment behavior:

- **Termux (Android):** `$PREFIX/etc/profile` sources `~/.bashrc` for
  interactive shells, and a login bash also reads `~/.bash_profile` — the
  guard makes the double-read a no-op. `deploy.sh` also creates
  `~/.termux/boot`, `~/.termux/widget/dynamic_shortcuts`,
  `~/.shortcuts/tasks` and `~/bin` (chmod 700) — the dirs are scaffolding
  (empty except the two background-task scripts `deploy.sh` copies into
  `~/.shortcuts/tasks/` from `shortcuts/tasks/`; DR-036). `~/.shortcuts/`
  stores Termux:Widget foreground scripts, `~/.shortcuts/tasks` background
  tasks; `dynamic_shortcuts` is scaffolded empty — drop scripts there and
  press the app's `CREATE SHORTCUTS` button. See the
  [termux-widget README](https://github.com/termux/termux-widget).
- **Fedora Silverblue:** standard login chain; `20_core.bash` sources
  `/etc/bashrc`. All POSIX/bash/zsh snippets are active.
- **WSL2 Fedora Linux 44 (first-class, DR-038):** standard chain plus
  `10_wsl2.sh` (active). Non-interactive sessions (`ssh host cmd`, `scp`,
  CI) stop after the `XDG_RUNTIME_DIR` trailing-slash normalization; an
  interactive login runs the privileged block **once per boot** (stamp
  `$XDG_RUNTIME_DIR/.dotfiles-wsl-<boot_id>-<uid>`): tmpfs ownership,
  `fstrim /`, `mount --make-shared /`, bind mount of `/` at
  `/mnt/wsl/$WSL_DISTRO_NAME`, then gnome-keyring startup (only while
  `GNOME_KEYRING_CONTROL` is unset). `80_path.sh` appends
  `/usr/lib/wsl/lib` when present.
- **Cloud shells (Google Cloud, Oracle OCI):** the standard login chain, but
  `20_core.bash` sources the cloud's own bashrc first
  (`/google/devshell/bashrc.google` resp. `/etc/bashrc.cloudshell`) and
  `80_path.sh` skips the DR-014 reset when those markers exist, so the
  provider's PATH is left exactly as the session was given it.
- **Native Windows shells (Git Bash / MSYS2 / Cygwin, PowerShell):**
  out of scope. The PowerShell entrypoint/snippets and every `.exe`/scoop/
  `%LOCALAPPDATA%`/Win32-separator code path were removed (DR-038); WSL2 —
  a Linux guest — is the supported way to use the dotfiles on a Windows
  host.

## 4. The `profile.d/` contract

- **Ordering:** glob order, enforced by numeric prefixes
  `10_ … 20_ … 40_ … 50_ … 60_ … 70_ … 80_ … 90_` (DR-001).
- **Extensions:** `.sh` POSIX (sourced by every shell, dash-clean, DR-002);
  `.bash` bash-only; `.zsh` zsh-only — and these must not be merged into
  `.sh`, because a `.sh` snippet runs under `emulate -L ksh` in zsh and
  shell-generated code breaks there (DR-040). A naming convention that would
  hoist shell/interactivity gating into the entrypoint is *proposed*, not
  applied (DR-039, [execution-map.md](execution-map.md) `8).
- **Isolation:** shell-exclusive files are filtered by the entrypoint *and*
  carry their own `$BASH_VERSION`/`$ZSH_VERSION` guard plus a stderr
  wrong-shell warning (DR-018).
- **Interactivity:** interactive-only work is gated on `case "$-" in *i*)`
  (DR-017) — now the only interactivity test in the tree (the old `$PS1`
  gate in `10_wsl2.sh` is gone, DR-038).
- **Hygiene:** snippets unset their scratch variables; the entrypoint unsets
  its helper function and loop variable (DR-019).

## 5. Tool wiring reference

- **atuin** (`70_history.{bash,zsh}`): resolved from an ordered
  allowlist — mise shims (XDG/user/system), mise install-tree binaries,
  brew, Termux, `/usr/bin` —
  validated with `--version`, with a one-shot `mise use -g atuin`
  auto-provision for versionless mise shims (DR-016, DR-026). atuin ≥ 18.18.x bundles its own
  bash-preexec (V0.7.0) and auto-loads it at init time when no other
  preexec backend (ble.sh, external bash-preexec) is present — the
  dotfiles source nothing, so the bundled copy is the only backend
  (DR-025, DR-037). Invoked as `atuin init <shell> --disable-up-arrow`.
- **Completions** (`40_completion.bash`, `40_completion.zsh`): tool
  resolution is `_dotfiles_mise` / `_dotfiles_tool` from the entrypoint, in
  both shells (DR-058); bash-completion framework / `compinit` + brew shellenv
  (the framework file is probed with `-r` — distros install it
  non-executable); `mise activate <shell>` (eager: it is a hook).
  uv/uvx/kubectl completions are **generated on demand into the runtime
  directory** (DR-041, DR-058), so a shell start generates nothing: bash
  registers a self-replacing `complete -F _df_lazy_comp` stub and generates
  the blob on the TAB that needs it, while zsh writes `#compdef` files into
  `$XDG_RUNTIME_DIR/dotfiles/completions/` (first in `$fpath`) and lets
  `compinit` autoload them on the first TAB — compinit scans `$fpath` at
  startup, so zsh writes only what is missing or older than its tool.
  `DOTFILES_COMPLETION_DIR` pins a persistent directory instead. See
  [execution-map.md](execution-map.md) `5.1 (DR-021, DR-026, DR-034).
- **KUBECONFIG** (`60_kubeconfig.sh`): if `~/.kube/config.d` exists *and
  contains files*, `KUBECONFIG` is the list of its files joined with `:`;
  an empty or missing directory leaves an inherited KUBECONFIG untouched
  (DR-032, DR-034, DR-038).
- **REPL history** (`70_history.sh`): `DUCKDB_HISTORY`, `NODE_REPL_HISTORY`
  (+ `NODE_REPL_HISTORY_SIZE=10000`), `SQLITE_HISTORY` point into
  `$XDG_STATE_HOME`; legacy `~/.duckdb_history`, `~/.node_repl_history`,
  `~/.sqlite_history` are appended onto the new location and removed.
  (`PYTHON_HISTORY` is prepared but commented out — needs Python ≥ 3.13.)
- **PATH** (`80_path.sh`): non-cloud, non-Termux hosts get a wholesale
  reset to mise shims + system dirs, then optional appends (Steam Deck bin,
  linuxbrew, `/usr/lib/wsl/lib`); cloud shells and Termux are never touched
  (DR-014, DR-033).

## 6. Data & side effects

| artifact | producer | consumer |
|---|---|---|
| `~/storage/shared/Documents/markor/ip.json` | `shortcuts/tasks/ip.sh` (Termux:Widget background task — no shell startup writes it) | external Android app (Markor) |
| `$XDG_RUNTIME_DIR/.dotfiles-wsl-<boot_id>-$(id -u)` | `10_wsl2.sh` | once-per-boot gate for the whole privileged WSL2 block (tmpfs, gone on reboot) |
| `$XDG_RUNTIME_DIR/dotfiles/completions/{uv,uvx,kubectl}.bash` | `40_completion.bash`, on the first TAB | lazily sourced by `_df_lazy_comp`; regenerated when the tool binary is newer (DR-041, DR-058) |
| `$XDG_RUNTIME_DIR/dotfiles/completions/_{uv,uvx,kubectl}` | `40_completion.zsh`, when missing or stale | `compinit` autoloads them on first completion (DR-041, DR-058) |
| `/mnt/wsl/$WSL_DISTRO_NAME` | `10_wsl2.sh` | other WSL2 distros (direct FS access) |
| `$XDG_STATE_HOME/{duckdb,node_repl,sqlite}_history` | `70_history.sh` | the respective REPLs |
| `~/.termux/boot`, `~/.termux/widget/dynamic_shortcuts`, `~/bin` | `deploy.sh` (Termux, empty dirs) | Termux:Widget / Termux:Boot |
| `~/.shortcuts/tasks/sshd.sh` | `deploy.sh` (copies `shortcuts/tasks/sshd.sh`) | Termux:Widget background task (sshd restart) |
| `~/.shortcuts/tasks/ip.sh` | `deploy.sh` (copies `shortcuts/tasks/ip.sh`) | Termux:Widget background task (ip.json refresh + toast) |
| `report.txt` | `lint.sh` | per-run shfmt/shellcheck/`zsh -n`/docs-gate log; truncated at each run |
| `/tmp/tmux-$UID/{fgtmux,bgtmux}` | tmux servers owned by the two units (DR-046) | `tmux-profiles fg/bg`, maintenance launchers |
| `~/.config/systemd/user/tmux-*.service`, `tmux-upkeep.timer` | `deploy.sh` copies from `config/systemd/user/` on systemd hosts (DR-046) | the user manager; `systemctl --user` |
| `/etc/systemd/system/quadronegro-inhibit.service` | rendered from `config/quadronegro/pool.json` and installed by `deploy-system.sh`; pulled by `quadronegro-pool.target` (`Wants=`), bound to the mount (`BindsTo=`), no `[Install]`. Holds a `systemd-inhibit --what=shutdown:sleep --mode=block` so a graphical power-off is refused while the pool is mounted; interim, because under the target shape each writer takes its own lock in its own `ExecStart` |
| `/etc/containers/systemd/globalping-probe.container` | `deploy-system.sh`, from `config/quadlet/globalping-probe.container`, re-installed on every run; a hand-made container of the same name stops the start, not the install | the system manager; the rootful probe is an enabled service, not a job (DR-051) |
| `/etc/globalping-probe/token.env` | `deploy-system.sh`, seeded once from `config/globalping-probe/token.env.example` (root 0600, in a 0700 directory); never overwritten | `EnvironmentFile=-` of the probe unit; a pasted adoption token survives every deploy |
| `$XDG_RUNTIME_DIR/bgterm/run-*` | fallback-only allocator run: per-job logs and transient `.done` status files; falls back under `$XDG_STATE_HOME/bgterm` without a user runtime dir (DR-051, DR-052) | `upkeep-everything-2.py` deletes `.done` in a `finally` block; `tmux-profiles upkeep` prunes dead panes, old logs and markers (DR-046, DR-051) |

## 7. Deployment & maintenance

- **Deploy:** `deploy.sh` copies `src-dotfiles.sh` onto
  `~/.bash_profile`/`~/.bashrc` (and `~/.zprofile`/`~/.zshrc` when zsh
  exists). After deploy the rc files *are* the entrypoint (copied, not
  symlinked — each stays self-contained). On Termux it additionally copies
  `shortcuts/tasks/{sshd,ip}.sh` into `~/.shortcuts/tasks/` (DR-036). On
  systemd hosts with tmux and a user bus it also copies
  `config/systemd/user/tmux-*` (DR-046). When an allowlisted `atuin` exists it
  also runs `atuin config set search.shells all` so history from bash and zsh
  stays visible in one interactive-search view (DR-016). The one supported
  shell extension point is `~/dotfiles/profile.d/`; `bin/` is consumed from
  the checkout.
- **Lint:** `lint.sh` runs `shfmt --write --indent 0 --binary-next-line
  --case-indent` and `shellcheck --check-sourced --external-sources
  --severity=style --enable=all --exclude=SC2292,SC2250` over
  `*.sh`/`*.bash` files, `zsh -n` over `*.zsh` (shellcheck cannot parse zsh,
  SC1071), and finally the documentation gate (`node docs/spec-check.mjs`,
  DR-042; contract in [spec-standard.md](spec-standard.md)).
  SC2292 (prefer `[[ ]]`) and SC2250 (prefer braced var refs) are excluded:
  style-only and incompatible with the POSIX-clean `*.sh` requirement.
  `report.txt` is truncated per run and the script exits non-zero when any
  tool reports findings (DR-034).
- **Embedding:** `node embed.mjs <files…>` produces a self-contained HTML
  page (plaintext as escaped `<pre>`, images as data URIs, other binaries
  as folded base64 with `-----BEGIN/END BASE64-----` armor);
  `node unembed.mjs <page.html> [outdir]` extracts them back.

## 8. Credits

*This section is intentionally empty — the last bundled third-party
component (rcaloras' bash-preexec, MIT) was removed with the atuin ≥
18.18 floor (DR-037); see the git history and DR-010/DR-025 for its
time in the tree.*
