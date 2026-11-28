---
id: dr-021
type: decision-log
status: active
title: "DR-021 — Programmable completion setup in `40_completion.{bash,zsh}`"
parent: index
decided: "2026-07"
references: [dr-002, dr-016, dr-017, dr-018]
---

# DR-021 — Programmable completion setup in `40_completion.{bash,zsh}`

**Status:** Accepted · **Decided:** 2026-07.

- **Context:** Interactive shells want tab-completion for the CLI tools in use
  (kubectl, mise, uv/uvx, brew). Each tool ships its own completion
  script, but since the dotfiles own the rc flow these must be wired up
  explicitly. (atuin's advanced command-history management is the related
  facility but lives in `70_history.{bash,zsh}` — see DR-016.)
- **Decision:** `40_completion.bash`/`40_completion.zsh` (guarded on
  `BASH_VERSION`/`ZSH_VERSION`, interactive-only, DR-017/DR-018) discover each
  tool via an allowlist cascade and wire up its completion:
  - **Cascade order** (mirrors DR-016's atuin allowlist — no arbitrary `$PATH`):
    per tool, `mise` user shim -> system `mise` shim (`MISE_SYSTEM_DATA_DIR` /
    `/usr/local/share/mise`) -> `brew` -> system (`/usr/bin`); `mise` itself
    uses the shorter `brew` -> system cascade.
  - `brew shellenv` (bash/zsh) puts brew's completions on `PATH`.
  - the bash-completion framework (`/etc/profile.d/bash_completion.sh` and
    linuxbrew's `bash_completion.sh`, else sourcing linuxbrew's
    `bash_completion.d/*`).
  - `mise activate bash/zsh`, `uv`/`uvx` shell-completion (bash/zsh) via
    the discovered binaries.
  - kubectl completion via `source <(kubectl completion bash/zsh)` (process
    substitution — the reason this file is shell-specific, DR-002).
- **Consequences:** Tab-completion works for those tools in interactive bash and
  zsh. The `source <(…)` step is a bashism/zshism, so this stays in `.bash`/`.zsh`
  rather than `.sh`; it is interactive-gated and defended by DR-018. atuin
  history (search/stats/sync) is configured separately under DR-016.
