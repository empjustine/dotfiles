---
id: dr-046
type: decision-log
status: active
title: "DR-046 — Two tmux profiles owned by user units, driven by one repo-owned command"
parent: index
decided: "2026-11-22"
references: [dr-016, dr-036, dr-047]
---

# DR-046 — Two tmux profiles owned by user units, driven by one repo-owned command

**Status:** Accepted (applied) · **Decided:** 2026-11-22.

- **Context:** `KillUserProcesses=true` puts terminal-launched tmux in the
  session scope logind kills at logout. `systemd-run --scope --user` gets a
  process out of that scope, but only lingering keeps `user@.service` alive
  after the last logout. Starting the servers from `profile.d/` would put
  world-state work in every shell of the execution map's shapes 1–5 and give
  no boot-time trigger after a logout; aliases would bury the same mechanism
  in each interactive shell.
- **Decision:** keep two servers — `fgtmux`/`main` for interactive work and
  `bgtmux`/`jobs` for maintenance windows — as `Type=oneshot` +
  `RemainAfterExit=yes` user services, so the daemonised server and every pane
  it forks stay in the unit's cgroup. `config/systemd/user/tmux-fg.service`,
  `tmux-bg.service`, `tmux-upkeep.service` and `tmux-upkeep.timer` are
  versioned here and copied by `deploy.sh` only when tmux and a user bus
  exist; `loginctl enable-linger` stays a prerequisite outside the repo.
  `bin/tmux-profiles` is the only interface (`start`, `stop`, `status`, `fg`,
  `bg`, `upkeep`), falling back to direct tmux where there is no systemd;
  `80_path.sh` puts the repo's `bin/` on PATH so it is a command, not an
  alias. Upkeep kills maintenance windows older than a day except
  `keepalive`, and deletes bgterm logs older than a week.
- **Consequences:** both servers exist before login after boot and survive
  logout; stopping a unit kills its whole tree. Shell startup pays one
  versioned PATH entry and no world-state write. `deploy.sh` gains a third
  copy class, amending DR-016's invariant the way DR-036 did for Termux
  tasks. The upkeep unit hard-codes `%h/dotfiles/bin/...`, so a relocated
  checkout needs that unit edited; non-systemd hosts run the same command by
  hand.

## Amendments

- **2026-11-22, DR-047.** The units supervise a foreground
  loop instead of exiting after spawn, so a dead server is restarted; the
  attach commands are now `bin/fgtmux` and `bin/bgtmux`, which warn when
  lingering is off.

