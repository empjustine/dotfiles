---
id: spec-standard
type: architecture-design
status: active
title: "Dotfiles — documentation contract and gate"
parent: index
references: [index, goal, system, design, execution-map, decision-log, known-issues]
---

# The documentation contract

Every Markdown file in this tree is a node: it carries a frontmatter block that
names it (`id`), says what role it plays (`type`), where it sits (`parent`) and
what state it is in (`status`). `docs/spec-check.mjs` walks that graph and fails
the lint run when a node breaks the contract, cites a record that does not
exist, links to a file that is gone, or leaves the component inventory out of
step with the tree.

This is the *mechanism* half of DR-035's documentation split (BRD / SRD / TDD /
log), and it deliberately does **not** try to decide whether a document's prose
is still true. Adapted from the spec-graph standard in the owner's
`agentcontainer` repository (DR-042) — kept to the parts this tree can actually
sustain: no module folders, no vendored specs, no task specs.

## The contract

| field | required | rule |
| --- | --- | --- |
| `id` | yes | unique, lowercase kebab-case. Cited by other documents' `references`; an id is an identity, not a filename. |
| `type` | yes | one of the five below, nothing else |
| `status` | yes | one of the five lifecycle words; absence is drift, not a default |
| `title` | yes | one sentence, quoted if it contains a colon-space |
| `parent` | all but the index | `index` — this tree has no modules, so the index is the only legal parent |
| `references` / `depends-on` | optional | lists of **ids**, never paths; every value must resolve to a node |

A value containing `: ` must be quoted, or every YAML reader truncates it there
and the node silently leaves the graph. The gate reports that as
`value-unquoted`.

## Types

| type | what it is | in this tree |
| --- | --- | --- |
| `index` | the graph root: a map, not a content home | `README.md` |
| `goal-and-requirements` | what the environment must do, and where | `docs/requirements.md` |
| `architecture-design` | how it works, why it is built this way, what is expected to run | `docs/system.md`, `docs/design.md`, `docs/execution-map.md`, this file |
| `decision-log` | one dated record of one decision; retired ones in its archive | `docs/decisions/` |
| `working-list` | a list that is expected to empty itself | `docs/known-issues.md` |

## Lifecycle

| status | meaning |
| --- | --- |
| `draft` | proposed or being written; nothing has to obey it yet |
| `active` | in force — the code is expected to match it |
| `stale` | in force but known to lag the tree |
| `done` | the work it describes is finished |
| `deprecated` | superseded or retired, kept as history |

One word only. The qualifier goes in the body — for a record, its opening
sentence plus a link to whatever superseded it; for a living doc, prose.

## The decision records' own contract

A decision is a node like any other, and lives in `docs/decisions/`:

- **Shape.** One record per file, `docs/decisions/dr-NNN-<slug>.md`, carrying
  `id: dr-NNN`, `type: decision-log`, `decided: YYYY-MM-DD` (older records
  `YYYY-MM`) and the ordinary `status`/`title`/`parent`. The body states
  the decision: a reader should not need a second record to learn what is in
  force.
- **Numbering.** Three digits, unique, never backfilled. A number is an
  identity, not an order — every document cites `DR-NNN`, and the filename
  repeats the number so the directory sorts.
- **Status.** The graph's own words, nothing extra: `active` in force,
  `draft` proposed, `done` a finished one-off, `stale` in force but lagging
  the tree, `deprecated` retired. The qualifier — "(applied)", "(risk
  accepted)", "(merge rejected)" — belongs in the opening sentence of the body,
  where it can be read without a parser.
- **Retiring.** A record whose subject no longer exists moves to
  `docs/decisions/archive/` with `status: deprecated`, keeps its number, and
  names its successor in `references`. Old citations keep resolving; the
  archive has [its own index](decisions/archive/README.md).
- **Rewriting.** A record that is mostly overtaken is rewritten to say what holds
  today, and its previous body is filed as `dr-NNN-<slug>-v1.md`
  (`id: dr-NNN-v1`, `status: deprecated`, `references` the live record).
  This is the one case where a record's text changes (DR-059): the old wording
  survives as a node, so a citation of the *old* behaviour still has somewhere to
  point, and the live file does not have to carry its own archaeology.
- **Citations.** Every `DR-NNN` in any document in this tree must be a record —
  live and archived numbers both count. The records are the single source for the
  numbers; the other documents are views.

## Rules the gate adds on top of the vocabulary

- **The inventory matches the tree.** Every file under `profile.d/` and
  `shortcuts/tasks/`, plus the top-level scripts, has a row in
  [system.md](system.md) §2 — and no row names a file that no longer exists.
  This is the check that would have caught the 2026-11-18 prune debris.
- **A living document does not name a removed file.** `README.md`,
  `docs/system.md` and `docs/requirements.md` are held to that; `docs/design.md`
  and `docs/execution-map.md` are rationale documents and may discuss what was
  pruned, and the log may always name history.
- **Citations resolve.** `§N` (or `§N.M`) resolves in this document or in the
  one named on the same line / a few lines above, as a link or a backticked
  path; relative links and `#anchor` fragments resolve too.
- **Every document opens with what it is** — a paragraph between the H1 and the
  first `##`, so a reader arriving from a broken link is not dropped into a
  section about something else.

## The comment contract for shell files

The Markdown has a shape; so do the files it describes. Every file under
`profile.d/` and `lib/` opens — right after the shebang — with a header that
says, in this order:

1. **what it is** (`# 40_completion.zsh — tab completion for interactive zsh`),
2. **when it may run** (`# Gate: zsh only, interactive only.` — for the
   entrypoint-sourced snippets; `lib/` says `Gate: none — helpers only.`),
3. **what it touches** (forks, files, exports, and the throttle if it has one),
4. **which records decided it** — at least one `DR-###`.

`docs/spec-check.mjs` enforces the two mechanical parts (`Gate:` and a `DR-###`
within the first 16 lines) as `snippet-header`; the prose is reading work. The
point is not ceremony: the execution map's per-snippet table and the gate's
inventory are generated from the same facts, and a file that cannot state its
gate is a file whose gate nobody knows.

## What the gate checks, and what it does not

`node docs/spec-check.mjs [root]` exits 0 clean, 1 findings, 2 unreadable tree,
and prints `path[:line]: [code] sentence` per finding. Codes:

`frontmatter-missing`, `frontmatter-unterminated`, `value-unquoted`,
`id-missing`, `id-spelling`, `id-duplicate`, `type-missing`, `type-unknown`,
`status-missing`, `status-unknown`, `title-missing`, `parent-missing`,
`parent-not-index`, `edge-unresolved`, `root-missing`, `opening-block-missing`,
`doc-link-unresolved`, `doc-anchor-unresolved`, `section-cite-unresolved`,
`log-missing`, `dr-numbering`, `dr-filename`, `dr-decided-missing`,
`dr-archive`, `dr-unresolved`, `inventory-missing`, `inventory-stale`,
`doc-path-stale`, `snippet-header`.

What it deliberately does **not** decide: whether the chosen `type` is the right
scope judgement, whether a `status` is honest, whether a record's prose still
matches the code, whether an id deserves its name, and whether a claim in the
body is true. Those are reading work, and a gate that guessed them would be
wrong loudly.

## Running it

`./lint.sh` runs it as the last leg, after shfmt/shellcheck and `zsh -n`, and
aggregates its exit status with the others into `report.txt`. Node is required
for that leg (the repo already needs it for `embed.mjs`/`unembed.mjs`); if node
is missing the leg is reported as skipped and the run fails, so a missing gate
cannot pass silently.

```sh
node docs/spec-check.mjs            # whole tree
node docs/spec-check.mjs some/dir   # a subtree, e.g. before a big move
```

## Adding or changing a document

1. Pick the `type` by role, then the `status` it actually has.
2. Write the frontmatter: `id`, `type`, `status`, `title`, `parent: index`,
   and `references` as ids.
3. Do **not** add a row to README's table for every new file — the table lists
   the document set, and discovery is the frontmatter.
4. If it changes a contract or an invariant, update the owning document in the
   same change, and add a record if a choice was made.
5. Run `./lint.sh`.

## Credits

The frontmatter contract, the five types, the five statuses and the finding-code
convention are adapted from the spec-graph standard in the owner's
`agentcontainer` repository (see its `docs/spec-graph-standard.md` and
`docs/spec-check.mjs`, whose decisions are split the same way). What was dropped:
module/submodule nesting, the vendored spec exemption, `covers`, and task specs —
this tree has no module folders and no ThinkRail tooling (DR-042). The archive
rules came back with the split into one file per record (DR-059).
