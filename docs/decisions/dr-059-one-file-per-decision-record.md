---
id: dr-059
type: decision-log
status: active
title: "DR-059 — One file per decision record, plus an archive for the retired ones"
parent: index
decided: "2026-11-28"
references: [dr-032, dr-035, dr-041, dr-042, dr-043, dr-058]
---

# DR-059 — One file per decision record, plus an archive for the retired ones

**Status:** Accepted (applied) · **Decided:** 2026-11-28.

`DECISIONS.md` is gone: each record is a node of its own under
`docs/decisions/`, retired records move to `docs/decisions/archive/`, and a
record that was overtaken is rewritten in place with its old text archived as
`-v1`.

- **Context:** the single log grew to 58 records and 1700 lines, and the growth
  was not in the decisions — it was in the *notes*. Thirteen records carried
  "status note (date, DR-###)" bullets; some carried three. The result was a
  document where nothing on a page was necessarily in force, so answering "what
  does this repo do today, and why" meant reading a record, noticing a later
  note, following it, and repeating. DR-058 made the drift visible: two records
  (DR-041, DR-043) described a mechanism that no longer existed, with their own
  descents into the current state living in a third record.
- **Decision:**
  1. **One record, one file.** `docs/decisions/dr-NNN-<slug>.md`, frontmatter
     `id: dr-NNN`, `decided`, `status`, `references`. The number remains
     the identity — every document in the tree cites `DR-NNN`, never a path —
     and the index at `docs/decisions/README.md` is a map, not a content home.
  2. **The lifecycle words are the graph's.** A record is an ordinary node now:
     `active` for in force, `draft` for proposed, `done` for a finished one-off,
     `deprecated` for retired, `stale` for "in force but lagging". The separate
     Accepted/Accidental/Proposed/Resolved/Withdrawn vocabulary retires with the
     file it lived in — the heading it was encoded in does not survive.
  3. **Retire by moving, not by annotating.** A record whose subject no longer
     exists moves to `docs/decisions/archive/` with `status: deprecated` and a
     `references` edge to whatever superseded it (DR-022…DR-031 → DR-038;
     DR-041, DR-043 → DR-058; DR-010, DR-025 → DR-037). It keeps its number, so
     old citations still resolve, and the archive has its own index.
  4. **Rewrite, and keep the old text.** A record that is mostly overtaken is
     rewritten to state what holds today, and its previous body is filed as
     `dr-NNN-<slug>-v1.md` (`id: dr-NNN-v1`, `status: deprecated`,
     `references` the live record). DR-032 is the pattern: the live file now
     decides the sh KUBECONFIG rule, and the PowerShell-era text is the `-v1`
     file. This is the one deliberate break with the old append-only rule, which
     existed to stop a record from quietly becoming something else — keeping the
     old text as a citable node achieves that without keeping it in the way.
- **Consequences:** "what is in force" is now answerable by `grep status: active`
  plus the file's own body, and 12 records left the working set. The gate grew a
  leg: it resolves every `DR-NNN` against the directory (live and archived ids
  both count), requires the `decided` date, rejects a filename that does not
  lead with its id, and reports a `deprecated` record outside the archive or a
  live record inside it. Cost: a record's history is no longer visible in one
  scroll — it takes a click — and the split itself is a large diff against a log
  that was previously cheap to append to.
- **Untested:** the archive rule is only as good as the reading. The gate can see
  `status` and location; it cannot see that DR-009's subject moved from
  `profile.d/50_ip.sh` to `shortcuts/tasks/ip.sh`, which is why that record is
  still live and rewritten rather than archived.
