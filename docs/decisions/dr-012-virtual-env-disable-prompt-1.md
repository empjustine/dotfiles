---
id: dr-012
type: decision-log
status: active
title: "DR-012 — `VIRTUAL_ENV_DISABLE_PROMPT=1`"
parent: index
decided: "2025-12-02"
---

# DR-012 — `VIRTUAL_ENV_DISABLE_PROMPT=1`

**Status:** Accepted, not applied · **Decided:** 2025-12-02.

- **Context:** Python venvs prepend `(venv)` to the prompt automatically.
- **Decision:** Disable that so the prompt stays under our control.
- **Consequences:** Cosmetic; fine if you render the venv yourself.

## Amendments

- **2026-09.** The variable is currently **commented out** in
  `70_moratorium.sh`, so venv prompts are shown by the tool. Re-enable there
  if the prompt should own it.

