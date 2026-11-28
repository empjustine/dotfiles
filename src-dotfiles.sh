#!/bin/sh
# Unified dotfiles entrypoint: guard, shared tool discovery, then the profile.d/
# loop. The snippet contract is in docs/system.md §4, the expected execution
# shapes and their costs are in docs/execution-map.md, and the documentation
# contract itself is in docs/spec-standard.md.
#
# Snippet extensions: *.sh — POSIX, sourced by every shell (under zsh this
# is wrapped in `emulate -L ksh` so options stay local to the helper while
# the snippet's exports still escape); *.bash — bash-only; *.zsh — zsh-only.
# Shell-generated code (completions, zsh widgets) must never move into *.sh:
# `emulate -L ksh` changes the semantics it runs under (DR-040).
#
# The interpreter may be dash (e.g. /etc/profile.d deployment), so this file
# and the *.sh snippets must stay POSIX-clean (no [[, <(...), no `local`).
#
# This file is copied verbatim onto every rc target by deploy.sh and must stay
# self-contained: the helpers below live here, not in a separate library
# (DR-043), so the copy is the whole implementation.

# Re-entrancy guard (DR-027). Termux's $PREFIX/etc/profile sources ~/.bashrc
# itself, and 20_core.bash sources that same profile for non-login shells —
# without this check the chain recurses (bashrc → 20_core → /etc/profile →
# bashrc → …); bash login also reads ~/.bash_profile after /etc/profile, so
# snippets would otherwise run twice.
# DOTFILES_SOURCED is deliberately NOT unset or exported: it must survive
# across all rc files sourced within one shell process, while child shells
# (nested bash, ssh, tmux panes) are new processes and must install their
# own hooks.
# shellcheck disable=SC2317  # `exit 0` only fires when executed, not sourced
if [ -n "$DOTFILES_SOURCED" ]; then
	return 0 2>/dev/null || exit 0
fi

# Set BEFORE the loop: the loop re-enters this file (20_core sources
# /etc/profile, which sources ~/.bashrc again on Termux login shells), so
# the guard must already be up when that inner source arrives.
DOTFILES_SOURCED=1

# --- shared tool discovery (DR-016, DR-026, DR-058) --------------------------
# Both completion snippets need the same answer to "where is this tool, and is
# it allowlisted?" — in two different shells, and again at TAB time. The answer
# lives here, once (DR-058). An arbitrary $PATH lookup is never trusted (DR-016),
# so a snippet that probes for these helpers with `command -v` is only
# re-verifying what this file already guarantees.
#
#   _dotfiles_mise            print the allowlisted mise binary, or fail
#   _dotfiles_tool NAME       print the allowlisted NAME binary, or fail
#
# Neither keeps state: every caller reads the result through command
# substitution, and the loop variables are unset on the way out. The two
# functions themselves stay defined, unlike every snippet scratch variable:
# _df_lazy_comp calls _dotfiles_tool on the TAB that needs it, long after
# startup, and the shim gate below is what makes that call answerable.
#
# Each root is named once, in the XDG-aware spelling that is also the default
# when the variable is unset: "$HOME/.local/share" and
# "${XDG_DATA_HOME:-$HOME/.local/share}" are the same directory, and mise
# honours the variable itself, so there is no older location to fall back to.
_dotfiles_mise() {
	for _df_mise_cand in \
		"$HOME/.local/bin/mise" \
		"${XDG_DATA_HOME:-$HOME/.local/share}/mise/bin/mise" \
		/home/linuxbrew/.linuxbrew/bin/mise \
		/usr/bin/mise; do
		if [ -x "$_df_mise_cand" ]; then
			printf '%s' "$_df_mise_cand"
			unset _df_mise_cand
			return 0
		fi
	done
	unset _df_mise_cand
	return 1
}

_dotfiles_tool() {
	for _df_tool_cand in \
		"${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims/$1" \
		"${MISE_SYSTEM_DATA_DIR:-/usr/local/share/mise}/shims/$1" \
		/home/linuxbrew/.linuxbrew/bin/$1 \
		/usr/bin/$1; do
		[ -x "$_df_tool_cand" ] || continue
		# A mise shim only works while the mise binary itself is resolvable. If
		# it is not, selecting the shim would run a broken binary and shadow the
		# later candidates (DR-026, DR-034). The probe is the allowlist above, so
		# this costs a fork only on a host where mise is not on $PATH yet.
		case "$_df_tool_cand" in
			*/mise/shims/*) { command -v mise >/dev/null 2>&1 || _dotfiles_mise >/dev/null; } || continue ;;
			*) : ;;
		esac
		printf '%s' "$_df_tool_cand"
		unset _df_tool_cand
		return 0
	done
	unset _df_tool_cand
	return 1
}

_src_one() {
	rc="$1"
	[ -r "$rc" ] || return 0
	case "$rc" in
		*.sh)
			if [ -n "$ZSH_VERSION" ]; then
				emulate -L ksh
			fi
			# shellcheck source=/dev/null
			. "$rc"
			;;
		*.bash)
			# shellcheck disable=SC1090
			[ -n "$BASH_VERSION" ] && . "$rc"
			;;
		*.zsh)
			# shellcheck disable=SC1090
			[ -n "$ZSH_VERSION" ] && . "$rc"
			;;
		# Unknown extensions are skipped silently, by design.
		*) : ;;
	esac
}

for rc in "${DOTFILES:-$HOME/dotfiles}/profile.d/"*; do
	_src_one "$rc"
done

unset -f _src_one
unset rc
