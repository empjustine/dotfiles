---
id: dr-033
type: decision-log
status: active
title: "DR-033 — Stock per-user extension points intentionally not honored (`~/.bashrc.d`, `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts`)"
parent: index
decided: "2026-08"
references: [dr-014, dr-027]
---

# DR-033 — Stock per-user extension points intentionally not honored (`~/.bashrc.d`, `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts`)

**Status:** Accepted (applied) · **Decided:** 2026-08.

- **Context:** `deploy.sh` copies `src-dotfiles.sh` over the skel
  `~/.bashrc` (and the other three rc targets). The Fedora-family skel
  `.bashrc` (verified against the Bazzite dump) then does two things the
  dotfiles never do: it sources `~/.bashrc.d/*` as a per-user extension
  point, and it prepends `$HOME/.local/bin` + `$HOME/bin` to PATH. Termux
  setups commonly extend the same idea with `~/.bin`; `~/.shortcuts` and
  `~/.shortcuts/tasks` are Termux:Widget's script dirs (foreground
  shortcuts / background tasks — see `..//requirements.md` §2.1 and
  `..//system.md` §3) and are
  likewise never on PATH.
- **Decision:** Both are intentionally dropped, not oversights. The single
  supported extension point is `~/dotfiles/profile.d/` — every `*.sh`,
  `*.bash`, `*.zsh` and `*.ps1` snippet there is sourced by every shell
  behind the DR-027 guard, regardless of distro. Honoring `~/.bashrc.d` in
  addition would create a second, distro-specific extension mechanism that
  only some platforms have; anything that would have lived in `~/.bashrc.d`
  belongs in `profile.d/` instead. Likewise `80_path.sh`'s DR-014 reset
  deliberately keeps `~/.local/bin`, `~/bin`, `~/.bin`, `~/.shortcuts` (and
  installer dirs like `.dotnet/tools`) out of its candidate list — see the
  commented-out entries in `80_path.sh`. Tools that drop binaries into
  `~/.local/bin` are still reachable at their own level: the atuin
  allowlist probes known install locations (mise shims, brew, Termux,
  `/usr/bin`), never the bare `~/.local/bin` dir.
- **Consequences:** On the first deploy, skel snippets that relied on
  `~/.bashrc.d` stop loading (their effects vanish until migrated into
  `profile.d/`), and the skel's PATH entries are gone on DR-014 hosts
  (Silverblue, WSL2, Debian, …). On Termux and cloud shells the reset is
  skipped, so nothing is dropped there. This is a deliberate trade for one
  predictable extension point and one predictable PATH.
