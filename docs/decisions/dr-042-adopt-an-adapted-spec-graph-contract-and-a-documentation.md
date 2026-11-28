---
id: dr-042
type: decision-log
status: active
title: "DR-042 — Adopt an adapted spec-graph contract and a documentation gate"
parent: index
decided: "2026-11-18"
references: [dr-027, dr-028, dr-032, dr-033, dr-035, dr-037, dr-038]
---

# DR-042 — Adopt an adapted spec-graph contract and a documentation gate

**Status:** Accepted (applied) · **Decided:** 2026-11-18.

- **Context:** the doc set (BRD / SRD / TDD / execution map / known-issues /
  decision log) is a set of hand-maintained views over one system, and every
  prune leaves the same debris: an inventory row for a deleted file, a citation
  to a record that moved, a path named in a requirement that no longer exists.
  DR-038's prune produced exactly that, and it was found by reading, not by a
  check. The owner's `agentcontainer` repository solves the same problem with a
  spec-graph standard plus a mechanical gate; this record is the assessment of
  whether to bring it here, and the answer: yes, reduced.
- **Decision:**
  1. **Adopt the mechanism, not the whole standard.** Every Markdown file here
     is a node with frontmatter (`id`, `type`, `status`, `title`, `parent`,
     `references`); five types (`index`, `goal-and-requirements`,
     `architecture-design`, `decision-log`, `working-list`) and the five
     lifecycle words. Contract in [docs/spec-standard.md](../spec-standard.md).
  2. **One gate, no new dependencies** — [docs/spec-check.mjs](../spec-check.mjs),
     node-only, exit 0/1/2, findings as `path[:line]: [code] sentence`, run as
     the last leg of `./lint.sh` (and fatal if node is missing, so the leg
     cannot silently disappear).
  3. **Repo-specific checks carry the value:** the component inventory vs the
     files that exist, every `DR-NNN` citation vs the decision records, the
     records' own numbering/`decided` dates/archive placement, relative links
     and `#anchor`s, `§N` section citations, and "every document opens with what
     it is".
  4. **Dropped deliberately:** module/submodule nesting (this tree has no
     module folders), the vendored-spec and `.agents/` exemptions, `covers`,
     task specs, and the vendored writing guides. The archive rules came later,
     when the log was split into one file per record (DR-059).
- **Drift the first run found, all fixed here:** DR-027 was filed after DR-028
  and DR-032 after DR-033 (the log is append-only; both blocks moved), DR-033
  and DR-037 cited sections by prose name instead of path (now
  `..//requirements.md` §2.1, `..//system.md` §3/§7, `..//design.md` §5),
  `..//system.md` had lost the `70_history.sh` inventory row, and
  `..//requirements.md` still named a file that DR-038 deleted.
- **Consequences:** doc drift now fails `./lint.sh` instead of surviving
  review, and the README became what DR-035 always claimed it was — an index
  with links, not a second copy of the install instructions. Cost: one more
  frontmatter block per document, node required for the lint leg, and a class of
  edits that previously passed silently now fail (by design). What the gate
  cannot judge — whether a `status` is honest, whether a claim is still true —
  stays reading work; `docs/known-issues.md` is where a reader records it.
