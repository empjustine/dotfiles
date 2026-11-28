---
id: dr-009
type: decision-log
status: active
title: "DR-009 — LAN IP JSON in a shared Android Documents folder"
parent: index
decided: "2026-01-31"
references: [dr-036, dr-038]
---

# DR-009 — LAN IP JSON in a shared Android Documents folder

**Status:** Accepted (risk accepted) · **Decided:** 2026-01-31, producer changed 2026-11-18.

On Termux, `ip --json addr` is written to
`~/storage/shared/Documents/markor/ip.json` so an external app (Markor) can
read the device's addresses.

- **Producer:** only the user-initiated Termux:Widget task
  `shortcuts/tasks/ip.sh` writes the file. The shell-startup version
  (`profile.d/50_ip.sh`) is gone (DR-038, DR-036): a widget spawns
  non-interactive shells, so a startup snippet either skipped the write or paid
  it on every `ssh host cmd`. Nothing on shell start touches shared storage.
- **Consequences:** that folder is typically **synced/shared** (and world- or
  app-readable), so every interface/IP of every host you log into is copied into
  a shared location, and the copy is stale between taps.
- **Risk acceptance (2026-07):** on Android any app holding the network/
  `INTERNET` permission can already read the device's own IPs directly through
  the OS networking APIs — a stale copy in a shared Documents folder adds no
  capability an on-device app does not already have, and the data is local-only
  (LAN addresses, not credentials or remote identifiers). The disclosure surface
  is therefore effectively unchanged, so writing to the synced folder is
  **accepted**. If it ever matters, `$XDG_STATE_HOME` keeps the data off any
  synced or shareable location.
