---
id: dr-034
type: decision-log
status: active
title: "DR-034 — Consistency fix batch: history leak, completion gating, lint, PS hygiene"
parent: index
decided: "2026-09-17"
references: [dr-017, dr-019, dr-026, dr-032]
---

# DR-034 — Consistency fix batch: history leak, completion gating, lint, PS hygiene

**Status:** Accepted (applied) · **Decided:** 2026-09-17.

- **Context:** An audit found (a) `merge_history` echoed legacy history files
  to the terminal at login (`tee` mirrors stdin to stdout), (b) the
  bash-completion framework was probed with `-x` although it is *sourced* —
  distro packages install `/etc/profile.d/bash_completion.sh` 0644, so it
  never loaded on Silverblue/Bazzite, (c) `90_navigation.zsh` printed the
  wrong-shell warning under zsh whenever TERM was not xterm-256color, (d)
  `lint.sh` globbed `*sh`, so shellcheck errored (SC1071) on every `.zsh`
  file and lint could never pass, (e) `60_containers.{sh,ps1}` clobbered an
  inherited `KUBECONFIG` with an empty string when `~/.kube/config.d` existed
  but was empty, and (f) `50_ip.sh` ran on every non-interactive shell
  (`ssh host cmd`), writing to shared storage.
- **Decision:**
  1. `merge_history` uses `tee -a -- "$target" >/dev/null`.
  2. Framework probe is `-r` (the adjacent linuxbrew check already was).
  3. The shell-exclusivity `else` in `90_navigation.zsh` is separated from
     the TERM check; a non-xterm TERM under zsh is a silent no-op.
  4. `lint.sh` checks only `*.sh`/`*.bash` with shfmt/shellcheck, runs
     `zsh -n` over `*.zsh`, truncates `report.txt` per run, uses portable
     `date +%F`, and propagates tool failures as its exit status. Default
     `*) : ;;` cases were added where shellcheck wanted them (SC2249).
  5. `KUBECONFIG` is only set when the config.d listing is non-empty.
  6. `50_ip.sh` is interactive-only (`case "$-" in *i*)`).
  7. PowerShell scratch variables are removed after use
     (`src-dotfiles.ps1`, `40_completion.ps1`, `70_history.ps1`,
     `60_containers.ps1`) — extending DR-019's hygiene to the PowerShell
     flow.
  8. `40_completion.bash` and `40_completion.zsh` moved to the canonical
     `case "$-" in *i*)` guard (completing DR-017), and the mise-shim trust
     gate now also accepts a mise binary found by `_dotfiles_mise`, which
     gained the standalone POSIX locations (`~/.local/bin/mise`,
     `$XDG_DATA_HOME/mise/bin/mise`) — fixing the DR-026 first-login gap.
- **Consequences:** First-login completion discovery works for
  script-installed mise; no history dump, no false warnings, no empty
  KUBECONFIG clobber; lint is deterministic and able to pass (exit 0).
  Costs: `50_ip.sh` no longer refreshes `ip.json` from non-interactive
  shells (acceptable — the consumer reads it from interactive sessions);
  the KUBECONFIG no-trailing-separator/sorted-sh side now matches DR-032's
  documented PowerShell behavior more closely, except the sh side keeps its
  unsorted `find` order.
