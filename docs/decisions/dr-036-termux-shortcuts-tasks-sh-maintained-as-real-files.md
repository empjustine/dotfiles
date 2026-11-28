---
id: dr-036
type: decision-log
status: active
title: "DR-036 — Termux `shortcuts/tasks/*.sh` maintained as real files, deployed via `cp`"
parent: index
decided: "2026-09-19"
references: [dr-016]
---

# DR-036 — Termux `shortcuts/tasks/*.sh` maintained as real files, deployed via `cp`

**Status:** Accepted (applied) · **Decided:** 2026-09-19.

- **Context:** The two Termux:Widget background tasks (sshd restart, ip.json
  refresh) shipped as un-lintable heredoc copies inside `deploy.sh` — the
  bodies were invisible to `lint.sh`, drift-prone, and duplicated the logic of
  `profile.d/50_ip.sh`. The doc chain still claimed the Termux scaffolding was
  "empty dirs, nothing is populated", and the DR-016 invariant said
  `deploy.sh` only ever copies `src-dotfiles.sh`.
- **Decision:** Maintain the tasks as real, lintable script files under
  `shortcuts/tasks/` (`sshd.sh`, `ip.sh`) and have `deploy.sh` copy them
  verbatim into `~/.shortcuts/tasks/` (chmod 700) on Termux only. `ip.sh`
  bundles `profile.d/50_ip.sh`'s Markor JSON write (minus the interactive-only
  guard — widget tasks are non-interactive) plus an IPv4 toast (jq preferred,
  awk fallback). The tasks source `src-dotfiles.sh` like any Termux entrypoint
  so PATH/PREFIX are available. `lint.sh`'s existing `*.sh` glob already
  covers the new directory, so the tasks are linted with the rest of the repo
  (SC1090 on the dynamic source suppressed with `source=/dev/null`, SC2312 on
  the toast handled with `|| true`).
- **Consequences:** The heredoc copies (and the `termux-shortcuts.html`
  embedding) are gone — one source of truth, real diffs, linted. The stale
  "nothing is populated" doc claims and the DR-016 invariant wording were
  updated accordingly. `deploy.sh` remains idempotent (cp over identical
  content is a no-op); non-Termux hosts still skip the branch entirely.
