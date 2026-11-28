---
id: dr-037
type: decision-log
status: active
title: "DR-037 — Drop vendored `bash-preexec.sh` (atuin ≥ 18.18 floor)"
parent: index
decided: "2026-09-19"
references: [dr-010, dr-025]
---

# DR-037 — Drop vendored `bash-preexec.sh` (atuin ≥ 18.18 floor)

**Status:** Accepted (applied) · **Decided:** 2026-09-19.

- **Context:** The repo vendored rcaloras' `bash-preexec.sh` (V0.6.0, MIT) at
  the root as the preexec backend for `70_history.bash`, with DR-025 keeping it
  as a fallback for atuin < 18.18.x. Termux — the oldest environment in scope —
  ships atuin 18.19.0; everywhere else atuin is ≥ 18.18.x by construction. Two
  problems surfaced:
  1. The vendored V0.6.0 is functionally an old snapshot; atuin ≥ 18.18 bundles
     its own V0.7.0 bash-preexec (compiled in, `BASH.preexec`) and auto-loads
     it **only when no other preexec backend is present**. Sourcing the vendored
     copy first set `bash_preexec_imported`, so atuin skipped its newer,
     history-reliable builtin — leaving Termux on the old, fragile path.
  2. The file was third-party foreign code (DR-010) now redundant everywhere in
     scope.
- **Decision:** Delete `bash-preexec.sh` and the sourcing block in
  `70_history.bash`. With no external backend loaded, atuin ≥ 18.18 auto-loads
  its bundled V0.7.0 at `atuin init` time — the only, correct backend. DR-010
  flips to "Resolved (deleted)", DR-025 to "Resolved (deleted — see DR-037)".
- **Consequences:** One fewer vendored dependency; history capture on Termux
  (and everywhere) now uses atuin's bundled, history-reliable bash-preexec
  V0.7.0 instead of a stale external copy. The 18.18 floor is now a hard
  requirement for the atuin path (already true in every supported environment);
  anyone on an older atuin gets `atuin init bash`'s legacy fallback (or should
  upgrade). Docs (`..//system.md` §7 atuin wiring, `..//design.md` §5
  tool-discovery, README credits, REQ-2/REQ-7 scope) were updated to remove
  the vendored-file mentions.
