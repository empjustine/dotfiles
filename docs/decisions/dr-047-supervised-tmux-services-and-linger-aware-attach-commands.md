---
id: dr-047
type: decision-log
status: active
title: "DR-047 — Supervised tmux services and linger-aware attach commands"
parent: index
decided: "2026-11-22"
references: [dr-046]
---

# DR-047 — Supervised tmux services and linger-aware attach commands

**Status:** Accepted (applied) · **Decided:** 2026-11-22.

- **Context:** DR-046's `Type=oneshot` + `RemainAfterExit` units keep the
  server's cgroup but cannot supervise it: the tracked process is the short
  launcher, which exits cleanly, so `Restart=` never fires when the tmux
  server dies. Attaching also hid a prerequisite: with lingering off the
  user manager is stopped at the last logout and both servers go with it,
  even though the attach itself succeeds.
- **Decision:** each profile unit is now `Type=simple` with
  `Restart=on-failure` and `RestartSec=5s`, running
  `tmux-profiles service fg|bg`. That command creates the session if needed
  and keeps a foreground loop alive while it exists; when the server or the
  session dies, the loop exits non-zero and systemd recreates it. Detection
  lags by one five-second poll. `bin/fgtmux` and `bin/bgtmux` replace aliases:
  they warn on stderr when `loginctl show-user -p Linger` says `no`, then
  delegate to `tmux-profiles fg`/`bg`. Hosts without `loginctl` (Termux) stay
  silent.
- **Consequences:** an interrupted or crashed server comes back on its own;
  `systemctl --user stop` still wins because systemd does not restart a
  service it is stopping. The warning is informational — nothing enables
  lingering from a shell, and the units remain inert without it after the
  last logout.

## Amendments

- **2026-11-22, corrected 2026-11-23.** The wrappers and the
  `fg`/`bg` paths distinguish attach options from tmux commands. With no argv
  or a leading attach flag such as `-c`, `-d` or `-r`, they start the profile
  and attach to its session; with a command word they run it on the profile's
  socket (`bgtmux source-file ~/.config/tmux/tmux.conf` is `tmux -L bgtmux
  source-file ...`), without an implicit `attach`.

