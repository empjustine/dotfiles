---
id: dr-014
type: decision-log
status: active
title: "DR-014 — `80_path.sh` replaces `PATH` wholesale on non-cloud hosts"
parent: index
decided: "2025-04-23"
references: [dr-033, dr-038]
---

# DR-014 — `80_path.sh` replaces `PATH` wholesale on non-cloud hosts

**Status:** Accepted · **Decided:** 2025-04-23.

- **Context:** Cloud shells (Google/AWS Cloudshell, Termux) pre-build a correct
  `PATH` we must not disturb ("don't mangle cursed $PATH").
- **Decision:** When *not* in a known cloud/termux environment, `PATH` is reset
  to a fixed, explicit list (`mise/shims` first, then `/usr/local/...`,
  `/usr/...`) plus a handful of optional dirs.
- **Consequences:** Predictable, minimal `PATH` on desktops/servers — but it
  **drops** entries added elsewhere (e.g. `/snap/bin`, `/usr/games`, distro
  additions, GUI session PATH). The stock per-user dirs (`~/.local/bin`,
  `~/bin`, `~/.bin`, `~/.shortcuts`) are deliberately never re-added — see
  DR-033. Usually fine for a dev CLI user; worth noting that it is a hard
  reset, not a merge.

## Amendments

- **2026-11-18, DR-038.** `ANDROID_HOME` moved out of this file
  into `10_env.sh`; `80_path.sh` now owns PATH and nothing else.

