---
id: dr-039
type: decision-log
status: draft
title: "DR-039 — Hoist per-snippet shell/interactivity gates into `src-dotfiles.sh` via a filename convention"
parent: index
decided: "2026-11-18"
references: [dr-001, dr-018, dr-038]
---

# DR-039 — Hoist per-snippet shell/interactivity gates into `src-dotfiles.sh` via a filename convention

**Status:** Proposed · **Decided:** 2026-11-18.

- **Context:** after DR-038 the gating boilerplate is 6 `case "$-" in *i*)`
  blocks and 6 shell-exclusivity blocks (3 file pairs) spread over 9 snippets,
  each of which therefore starts with plumbing instead of content. The
  entrypoint already filters by extension, so it is the natural single
  gatekeeper.
- **Proposal:** name-encode the gate — `NN_name.int.sh` / `.int.bash` /
  `.int.zsh` — and let `src-dotfiles.sh` decide, from `$-` and
  `$BASH_VERSION`/`$ZSH_VERSION`, whether to source a file at all. Keep one
  `df_wrong_shell` helper for the manual-sourcing case. Alternatives assessed
  and dismissed: directory split (`profile.d/always/` + `profile.d/interactive/`
  breaks the single numeric ordering that is DR-001's whole scheme); header
  manifest (a `read`/`case` per file per shell *and* still per-file
  boilerplate). Full analysis and trade-offs:
  [docs/execution-map.md](../execution-map.md) §8.
- **Consequences if applied:** ~25 lines of boilerplate gone, one place to
  change gate semantics, and the interactive set becomes greppable
  (`ls profile.d/*.int.*`). Cost: DR-018's second defence layer disappears
  (a manually sourced file runs ungated) and NFR-4 must be amended; `lint.sh`
  needs no change (`*.int.sh` still ends in `.sh`). **Not applied:** the gates
  cost nothing measurable at runtime, so the only argument is authoring
  hygiene, and the risk lands exactly on the defence-in-depth edge.
