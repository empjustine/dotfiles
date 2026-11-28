---
id: goal
type: goal-and-requirements
status: active
title: "Dotfiles — business requirements (BRD)"
parent: index
references: [system, design, known-issues]
---
# Dotfiles — Business Requirements (BRD)

This document states *what* the dotfiles must achieve for their owner and
*where* they must (and deliberately must not) work. *How* the system works is
covered in [system.md](system.md) (SRD); *why it is built the way it is* is
covered in [design.md](design.md) (TDD) and [decisions/](decisions/README.md)
(decision log). Known documentation inconsistencies are tracked in
[known-issues.md](known-issues.md).

## 1. Purpose

Provide one consistent, predictable shell environment for a single owner
across every machine and shell they log into — desktops, WSL2, Termux on
Android, cloud shells — with:

- one place to author configuration,
- one deployment step,
- explicit, accepted limitations per platform instead of silent breakage.

## 2. Supported environments (scope)

The matrix below is the authoritative answer to "where does this run, and
what does it deliberately not do there" (DR references point into
`docs/decisions/`). Every row runs the same `src-dotfiles.sh` → `profile.d/*`
loop behind the `DOTFILES_SOURCED` idempotency guard (DR-027); the
columns show what differs. Native Windows shells (Git Bash / MSYS2 /
Cygwin, PowerShell) are **out of scope** — pruned in DR-038.

| environment | shells | entrypoints | PATH policy | tools wired up |
|---|---|---|---|---|
| Termux (Android) | bash, zsh* | `$PREFIX/etc/profile` → `~/.bashrc`, `~/.bash_profile` | never reset — `$PREFIX/bin` owns it | atuin (Termux slot), kubectl, KUBECONFIG, ip.json |
| Fedora Silverblue | bash, zsh* | `~/.bash_profile`, `~/.bashrc`, `~/.zprofile`, `~/.zshrc` | DR-014 wholesale reset | mise, uv/uvx, kubectl, atuin, KUBECONFIG |
| WSL2 Fedora Linux 44 | bash, zsh* | same four | DR-014 reset, `/usr/lib/wsl/lib` re-appended | everything above + WSL2 plumbing (fstrim, mounts, keyring) |
| Cloud shells (Google Cloud, Oracle OCI) | bash (zsh optional on Google) | standard chain + cloud's own bashrc sourced | no reset — cloud shell owns it | none — cloud tooling left as-is |

\* `deploy.sh` installs the zsh entrypoints only when `zsh` is present; on
platforms without zsh (fresh Silverblue, cloud images) nothing is written to
`~/.zprofile`/`~/.zshrc`. `70_moratorium.sh` (npm/pip/uv/pnpm/mise release
moratorium env vars) applies in every POSIX environment.

### 2.1 Termux (Android) — accepted limitations

- PATH is never reset — the Android `$PREFIX` layout owns it.
- atuin's Termux build sits in a near-last allowlist slot, below any
  mise/brew install.
- `ip.json` is written by the Termux:Widget background task
  `shortcuts/tasks/ip.sh` (deployed to `~/.shortcuts/tasks/ip.sh`), not by
  any `profile.d/` snippet (DR-038); it needs `termux-setup-storage` and an
  existing `~/storage/shared/Documents/markor`.
- `90_navigation.zsh` keybindings need `TERM=xterm-256color`; other TERM
  values get zsh defaults.
- `10_wsl2.sh` is fully inert (no `$WSL_DISTRO_NAME`).

### 2.2 Fedora Silverblue — accepted limitations

- the DR-014 reset drops manual `$PATH` customizations — by design,
  including the skel's `~/.local/bin` and `~/bin` (plus `~/.bin` and
  `~/.shortcuts`); add PATH dirs from `profile.d/`, not rc files (DR-033).
- the skel `.bashrc`'s `~/.bashrc.d/*` loop is replaced by the `profile.d/`
  loop — migrate anything you had there (DR-033).
- flatpak-installed CLIs are not on the reset PATH; use `flatpak run` or add
  the export dirs yourself (`~/.local/share/flatpak/exports/bin`,
  `/var/lib/flatpak/exports/bin`).
- zsh is not preinstalled: the zsh entrypoints are skipped until
  `rpm-ostree install zsh` (plus a reboot).
- the root is immutable — deployment writes only to `$HOME`.

### 2.3 WSL2 (Fedora Linux 44) — accepted limitations

- the privileged steps are interactive-only (ssh host commands, scp and CI
  skip them) and need sudo/root.
- every privileged step (tmpfs ownership, fstrim, mount propagation,
  cross-distro bind) happens **once per boot**, by design: one per-boot stamp
  (boot_id + uid) gates the whole block, so an interactive login does not pay
  for repeated `sudo`/`findmnt` forks (DR-038).
- the DR-014 reset drops the Windows PATH passthrough (`appendWindowsPath`
  in `/etc/wsl.conf`); Windows commands must be invoked by full `/mnt/c/…`
  path or by re-adding the dirs (interop itself is unaffected).
- WSL1 is not supported — the bind-mount/shared-mount logic is WSL2-only.

### 2.4 Cloud shells (Google Cloud, Oracle OCI) — accepted limitations

"Supported, but deliberately thin": the dotfiles respect the provider's
default tooling path and default sourcing and add nothing on top.

- no PATH manipulation of any kind — cloud tooling keeps its provider-set
  locations.
- atuin/kubectl hooks and completions only fire if the binary happens to sit
  in an allowlisted location (mise shims, brew, `/usr/bin`) — the cloud's
  own placements are intentionally not probed.
- `10_wsl2.sh` is inert; `60_kubeconfig.sh` still applies if
  `~/.kube/config.d` exists (rare); `70_moratorium.sh` applies as anywhere.
- both shells are ephemeral VMs: anything outside `$HOME` is lost when the
  session ends; re-run `deploy.sh` after the provider resets the image.
- Google Cloud Shell offers zsh as an alternative shell; only the deploy
  gate changes with that choice (the zsh entrypoints are installed when zsh
  is detected) — the snippet set does not.

## 3. Functional requirements

- **REQ-1 Single extension point.** All shell configuration lives in
  `profile.d/` numbered snippets; users never edit generated rc files
  (DR-001, DR-033).
- **REQ-2 Tool wiring.** atuin history hooks, tab completion (kubectl,
  mise, uv/uvx, brew, bash-completion framework) and dynamic
  KUBECONFIG are set up automatically where the tools exist in trusted
  locations.
- **REQ-3 REPL/history hygiene.** REPL history for duckdb/node/sqlite is
  redirected to `$XDG_STATE_HOME`, migrating legacy `~/.<tool>_history`
  files on first use.
- **REQ-4 WSL2 maintenance.** On WSL2: periodic `fstrim /`, shared root
  mount propagation, cross-distro bind mount, gnome-keyring Secret Service
  bootstrap, `XDG_RUNTIME_DIR` normalization (DR-007).
- **REQ-5 LAN IP export (Termux).** Write `ip --json addr` to the Markor
  Documents folder for an external app to read. Sole producer: the
  Termux:Widget background task `shortcuts/tasks/ip.sh`; the shell-startup
  snippet that used to write it was removed in DR-038, so no shell start
  touches the synced folder any more (DR-009).
- **REQ-6 Supply-chain moratorium.** mise, npm, pnpm and uv lag "latest" by a
  release-age window (mise 24 h; npm/pnpm/uv 3 days); npm lifecycle scripts are
  disabled globally; pip installs are confined to venvs. Delays
  (`70_moratorium.sh`), refusals (`72_hardening.sh`) and cosmetic switches
  (`10_env.sh`) are one file each (DR-005, DR-006, DR-011, DR-038).
- **REQ-7 Termux:Widget scaffolding.** Deploy creates the Termux:Widget
  script directories and copies the two background-task scripts
  (`shortcuts/tasks/sshd.sh`, `shortcuts/tasks/ip.sh`) into
  `~/.shortcuts/tasks/` (DR-036).
- **REQ-8 Throttled maintenance.** Work that mutates world state but is not
  needed on every shell runs at most once per unit that makes sense for it:
  the privileged WSL2 steps run once per boot, keyed by
  `/proc/sys/kernel/random/boot_id` (DR-038). There is no general "every N
  startups" guard — DR-043's counter had the completion cache as its only
  consumer, and that cache is now invalidated by tool mtime (DR-058). In-shell
  state (hooks, completions, PATH, env vars) runs on every shell, per NFR-7
  (DR-041).
- **REQ-9 Persistent tmux profiles.** Two versioned servers — `fgtmux`
  (interactive) and `bgtmux` (maintenance) — are owned by systemd user
  units, started under lingering at boot and pruned daily by
  `bin/tmux-profiles`; neither aliases nor shell-startup hooks start them
  (DR-046). The units restart a dead server, and `bin/fgtmux` / `bin/bgtmux`
  warn before attaching or running a tmux command on the profile when
  lingering is disabled (DR-047). Attaching refreshes the session
  environment from the client (DR-048).
- **REQ-10 Constrained maintenance.** Upkeep runs as a declared DAG of
  leaf jobs with weighted per-resource token limits, timeouts and retries;
  the network and disk phases of a single tool are separate nodes where the
  tool supports it (DR-049). Jobs are structured `argv` arrays with explicit
  full SSH hosts, fanned out from `hosts: [...]` entries, and a failed job
  requeues behind the other jobs waiting on its resources (DR-051). Where a
  user bus exists, jobs run as transient user units with journal logs and
  optional follower panes. The four systemd/tmux combinations are covered:
  tmux-only keeps held marker panes, and a host with neither runs the jobs
  serially in the current terminal (DR-052, DR-053). Per-job `after`,
  `resources`, `timeout` and `retries` may be omitted in favor of the
  manifest's top-level `defaults` (DR-053).

## 4. Non-functional requirements / constraints

- **NFR-1 Idempotent startup.** The whole chain is safe to re-enter:
  double reads, re-sourcing and Termux's recursive profile chain must be
  no-ops (DR-027).
- **NFR-2 No arbitrary binaries trusted.** External tools (atuin, kubectl,
  mise, uv, …) are resolved only from an explicit, ordered allowlist of
  install locations — never an arbitrary `$PATH` lookup (DR-016, DR-026).
- **NFR-3 POSIX cleanliness.** `*.sh` snippets must run under `dash`
  (Debian `/etc/profile` semantics): no `[[`, no `<(…)`, no `local`, no
  `source` (DR-002).
- **NFR-4 Interpreter isolation.** Bash-only logic must never run under zsh
  and vice-versa, with a stderr warning if it is attempted (DR-018);
  interactive-only steps must not run in non-interactive sessions (ssh,
  scp, CI) (DR-017).
- **NFR-5 No foreign-config mutation.** Deploy must not write to other
  tools' configuration (npm, mise, uv config) — policy travels via env vars
  (DR-011).
- **NFR-6 No state leakage.** Snippet-internal scratch variables are unset
  before returning; only intentional exports persist in the session
  (DR-019).
- **NFR-7 Startup budget.** Interactive startup stays cheap: no unbounded
  per-shell spawning, no repeated privileged work. Only in-shell state
  (completions, hooks, PATH, env vars) may run on every shell; work that
  mutates world state is pre-checked or stamp-gated by the snippet that owns
  it — the WSL2 per-boot block is the only one left (DR-038, DR-058). Budget
  held as of 2026-11-18: an interactive bash start is ~51 ms (was ~110 ms) and
  an interactive zsh start ~83 ms (was ~196 ms). The completion leg no longer
  runs at start at all: −2.5 ms of shell start, plus a one-off ~25 ms on the
  first `uv` TAB after a login (2026-11-28, DR-058). Completions must still
  work on the first TAB (DR-041).

## 5. Non-goals

- Honoring the stock per-user extension points (`~/.bashrc.d`,
  `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts`) as config or PATH
  sources — `profile.d/` is the single extension point (DR-033).
- PATH management inside cloud shells or Termux — the provider owns it.
- WSL1; native Windows shells (Git Bash / MSYS2 / Cygwin, PowerShell) —
  pruned with their `.exe`/scoop/PS code paths (DR-038).
- Generalizing hardcoded personal identifiers (an OCI user OCID, a Steam
  Deck volume UUID) — accepted as brittle-but-explicit (DR-008).

## 6. Accepted risks

- **DR-008 (PII, identifiers).** A Steam Deck volume UUID is tracked in
  `80_path.sh`. The OCI user OCID that DR-008 also named left with the
  `60_containers.sh` block it lived in, which is now `60_kubeconfig.sh` and
  holds no identifiers (DR-008 status note). The UUID is an identifier, not a
  credential; disclosure risk is accepted for a stable, explicit config path.
- **DR-009 (LAN IP export).** Writing every visited host's LAN IPs into a
  shared Android Documents folder is accepted: on-device apps can already
  read the device's IPs via OS APIs, and the data is LAN-local, not
  credentials.
- **DR-005 (release lag).** A 3-day moratorium window trades same-day
  malicious-release protection for a smaller breakage/freshness cost
  (down from an earlier 7-day window).
