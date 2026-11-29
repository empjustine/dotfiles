#!/bin/sh
# lint.sh — the repository gate: shfmt + shellcheck over *.sh/*.bash,
# `zsh -n` over *.zsh, the documentation gate (docs/spec-check.mjs), then
# the system deploy harness (tests/deploy-system/run.sh) and the
# declarative-upkeep POC harness (tests/upkeep-poc/run.sh).
# Everything lands in report.txt, truncated per run (DR-034, DR-042).

set -x

# The gate checks the tree it lives in, derived rather than read from the
# environment: a stale exported DOTFILES would lint another checkout and return
# a verdict about that one.
repo=$(CDPATH='' cd "$(dirname "$0")" && pwd)

# One run per report: truncated each run so report.txt stays readable.
date +%F >report.txt

status=0

# Both tools only parse sh/bash/dash — *.zsh is excluded here and
# syntax-checked with `zsh -n` below instead (SC1071 would fail every run).
# The `bin/-*` name prefix marks retired material: superseded rollback copies and
# upkeep scripts being ported to the declarative runner (DR-051, DR-052). Those
# files are not shipped and not tracked, so findings on them say nothing about
# the tree this gate defends — and shfmt --write would keep reformatting dead
# code into looking maintained.
find "${repo}" \( -name '*.sh' -o -name '*.bash' \) -type f -not -path '*/bin/-*' -exec mise exec shfmt -- shfmt --write --indent 0 --binary-next-line --case-indent -- '{}' '+' >>report.txt 2>&1 || status=1
find "${repo}" \( -name '*.sh' -o -name '*.bash' \) -type f -not -path '*/bin/-*' -exec mise exec shellcheck -- shellcheck --check-sourced --external-sources --severity=style --enable=all --exclude=SC2292,SC2250 '{}' '+' >>report.txt 2>&1 || status=1

if command -v zsh >/dev/null 2>&1; then
	for zsh_snippet in "${repo}"/profile.d/*.zsh; do
		zsh -n "$zsh_snippet" >>report.txt 2>&1 || status=1
	done
	unset zsh_snippet
else
	printf '%s\n' "spec-check: zsh -n skipped (zsh not found)" >>report.txt
fi

# Documentation gate (DR-042, docs/spec-standard.md): frontmatter graph, DR
# citations, links/anchors, § cites, inventory vs tree. Mandatory — a missing
# node makes the leg fail rather than silently vanish.
if command -v node >/dev/null 2>&1; then
	node "${repo}/docs/spec-check.mjs" "${repo}" >>report.txt 2>&1 || status=1
else
	printf '%s\n' "spec-check: skipped — node not found (the docs gate is mandatory)" >>report.txt
	status=1
fi

# System deploy gate (deploy-system.sh, config/quadronegro/README.md): the same
# script the host runs, staged on a prefix with fake systemctl/podman/sysusers/
# tmpfiles, so the rendered units, the block merges and the idempotent re-install
# rule are checked here rather than on the host that owns the disks.
if command -v python3 >/dev/null 2>&1; then
	sh "${DOTFILES:-$HOME/dotfiles}/tests/deploy-system/run.sh" >>report.txt 2>&1 || status=1
else
	printf '%s\n' "deploy-system: skipped - python3 not found (the renderer gate is mandatory)" >>report.txt
	status=1
fi

# Declarative-upkeep shape gate (docs/declarative-upkeep.md): the POC harness
# is host-neutral. It checks the extended manifest shapes, the serial-step and
# assert semantics, and the rejection cases, so a shape that drifts fails the
# same gate as the shell and documentation contracts.
if command -v python3 >/dev/null 2>&1; then
	sh "${repo}/tests/upkeep-poc/run.sh" >>report.txt 2>&1 || status=1
else
	printf '%s\n' "upkeep-poc: skipped — python3 not found (the manifest gate is mandatory)" >>report.txt
	status=1
fi

date +%F >>report.txt

# SC2292 (style): Prefer [[ ]] over [ ] for tests in Bash/Ksh/Busybox.
# SC2250 (style): Prefer putting braces around variable references even when not strictly required.
# Both are incompatible with the POSIX-clean *.sh requirement, hence excluded.

exit "$status"
