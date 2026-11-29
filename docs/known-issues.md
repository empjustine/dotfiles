---
id: known-issues
type: working-list
status: active
title: "Dotfiles — known documentation issues"
parent: index
references: [goal, system, design, execution-map, decision-log, research-quadronegro-gaps]
---
# Dotfiles — Known Documentation Issues

This file tracks known inconsistencies, gaps and drift in the documentation
set (README, BRD, SRD, TDD and the decision log). It is a working list, not a
requirements or design document: an entry is removed when the underlying
discrepancy is fixed, and the fix should be recorded in the relevant DR.

Entries reference sections by name rather than line numbers so they survive
edits. Status values: **open**, **partial** (partly fixed), **resolved**.

## Current list

*(empty — the 2026-09-17 batch of findings was fixed and recorded in
DR-034/DR-035; see the git history for the removed entries.)*

## Narrower lists

Not every documentation gap belongs here. When one subject has enough gaps to
need a corpus read, they get their own working list, and that list carries the
same three statuses and the same removal rule as this one:

- **The quadronegro pool** —
  [quadronegro-gap-register.md › Quadronegro gap
  register](research/quadronegro-gap-register.md#quadronegro-gap-register)
  holds what the pool corpus (three notes, four DRs, the artifacts) is missing,
  ambiguous about, over-defines, or states in two ways at once.
  [Its "How to read an entry"
  section](research/quadronegro-gap-register.md#how-to-read-an-entry) carries the
  status rules, which are this file's. It is the reason this file stays empty:
  the pool's gaps are not documentation drift in this set, they are a subject
  this set does not cover yet.

A gap found here that turns out to be a subject in its own right belongs in the
narrower list, with a one-line pointer left here only while the subject is new.
