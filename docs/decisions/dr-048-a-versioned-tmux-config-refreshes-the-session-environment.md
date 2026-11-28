---
id: dr-048
type: decision-log
status: active
title: "DR-048 — A versioned tmux config refreshes the session environment on attach"
parent: index
decided: "2026-11-22"
references: [dr-047]
---

# DR-048 — A versioned tmux config refreshes the session environment on attach

**Status:** Accepted (applied) · **Decided:** 2026-11-22.

- **Context:** both servers are created by systemd before a graphical or SSH
  client exists, so their global environment lacks `DISPLAY`,
  `WAYLAND_DISPLAY`, `XAUTHORITY`, `DBUS_SESSION_BUS_ADDRESS` and
  `SSH_AUTH_SOCK`. The attach commands forwarded argv (DR-047) but did
  nothing about that environment; tmux only copies variables listed in
  `update-environment` from the attaching client into the session
  environment.
- **Decision:** `config/tmux/tmux.conf` sets that list, and every server
  creation in `tmux-profiles` passes it with `tmux -f`. Being a server config,
  it is read once when the server starts — including after a DR-047 restart —
  with no per-attach call and no race against a just-started unit.
- **Consequences:** attaching refreshes the session environment; windows and
  panes created after the attach inherit it. Processes in panes that already
  exist keep their original environment — tmux does not rewrite a running
  process's env, so a boot-time pane still needs a fresh shell or an explicit
  `tmux set-environment` plus restart to see a newly available display.
  The dedicated sockets mean this config replaces, rather than merges with,
  any personal `~/.tmux.conf` for these two profiles.
