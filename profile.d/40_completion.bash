#!/bin/bash
# 40_completion.bash — tab completion for interactive bash (DR-017, DR-018, DR-058).
#
# What it does: brew shellenv, the bash-completion framework, `mise activate`,
# and lazy completions for uv/uvx/kubectl. Nothing is generated at shell start:
# three `complete` builtins point at _df_lazy_comp, which resolves the tool
# through the entrypoint's allowlist, generates its blob on the TAB that needs
# it, and dispatches to it (DR-041, DR-058). The blobs live under the runtime
# directory (tmpfs): no disk writes, and nothing outlives a logout to go stale.
#
# Gate: bash only, interactive only. Side effects: PATH (brew), the completion
# directory, and in-shell completer registrations.

[ -n "$BASH_VERSION" ] || {
	printf '%s\n' "dotfiles: bash-only snippet sourced under a non-bash shell; skipping" >&2
	return 0
}

[ -x /home/linuxbrew/.linuxbrew/bin/brew ] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv bash || true)"

case "$-" in
	*i*) ;;
	*) return 0 ;;
esac

# The allowlist helpers live in the entrypoint (DR-058). A shell whose rc file
# was deployed before that (a stale copy of src-dotfiles.sh, while profile.d/ is
# read from the repository) has none: say it once instead of one "command not
# found" per tool, and leave the shell without generated completions.
if ! command -v _dotfiles_mise >/dev/null 2>&1 || ! command -v _dotfiles_tool >/dev/null 2>&1; then
	printf '%s\n' "dotfiles: this shell's entrypoint predates profile.d/40_completion.bash — re-run deploy.sh" >&2
	return 0
fi

# The framework file is sourced, not executed: distro packages install it
# non-executable (0644), so probe -r. Eager on purpose — it *is* the framework.
if [ -r /etc/profile.d/bash_completion.sh ]; then
	# shellcheck source=/dev/null
	. /etc/profile.d/bash_completion.sh
fi

if [ -r /home/linuxbrew/.linuxbrew/etc/profile.d/bash_completion.sh ]; then
	# shellcheck source=/dev/null
	. /home/linuxbrew/.linuxbrew/etc/profile.d/bash_completion.sh
else
	for bash_completion in /home/linuxbrew/.linuxbrew/etc/bash_completion.d/*; do
		if [ -r "$bash_completion" ]; then
			# shellcheck source=/dev/null
			. "$bash_completion"
		fi
	done
	unset bash_completion
fi

# `mise activate` is the one eager generator (DR-041 kept it: it is a hook, not
# a completion). Profiled 2026-11-18 (DR-045): ~27 ms net in bash, of which
# ~5 ms is the spawn, ~5 ms the 201-line blob and ~16 ms an inline
# `mise hook-env` — the same call the prompt makes before every command. With
# DOTFILES_MISE_SHIMS=1 the blob is a single PATH export (~7 ms) and the
# per-prompt hook disappears, at the cost of per-directory tool switching.
_df_mise_bin="$(_dotfiles_mise)"
if [ -n "$_df_mise_bin" ]; then
	if [ "${DOTFILES_MISE_SHIMS:-0}" = 1 ]; then
		eval "$("$_df_mise_bin" activate bash --shims || true)"
	else
		eval "$("$_df_mise_bin" activate bash || true)"
	fi
fi

# --- lazy completions, generated on demand (DR-041, DR-058) ------------------
# Registration is unconditional and costs three builtins: the tool is known by
# name, and _dotfiles_tool applies the allowlist at TAB time. That buys three
# things — no discovery fork at shell start, no run-guard and no stamp file, and
# a tool installed mid-session completing on the next TAB.
#
# The blob is (re)generated only when it is missing or older than the tool
# binary, into the runtime directory (tmpfs) or the state directory when
# XDG_RUNTIME_DIR is unset: a completion cache is a disposable artifact, so it
# is written where a logout discards it. DOTFILES_COMPLETION_DIR pins it to a
# persistent directory instead, trading the first TAB after a login for a write
# that outlives it.
_df_lazy_comp() {
	local _tool="$1" _dir _blob _bin _reg _fn
	local -a _gen
	_dir="${DOTFILES_COMPLETION_DIR:-${XDG_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}}/dotfiles/completions}"
	_blob="$_dir/$_tool.bash"
	_bin="$(_dotfiles_tool "$_tool")" || return 0
	if [ ! -r "$_blob" ] || [ "$_bin" -nt "$_blob" ]; then
		case $_tool in
			uv) _gen=(generate-shell-completion bash) ;;
			uvx) _gen=(--generate-shell-completion bash) ;;
			kubectl) _gen=(completion bash) ;;
			*) return 0 ;;
		esac
		[ -d "$_dir" ] || mkdir -p -- "$_dir" || return 0
		if "$_bin" "${_gen[@]}" >|"$_blob.$$.tmp" 2>/dev/null; then
			mv -f -- "$_blob.$$.tmp" "$_blob" || return 0
		else
			rm -f -- "$_blob.$$.tmp"
			return 0
		fi
	fi
	# shellcheck source=/dev/null
	. "$_blob"
	_reg=$(complete -p "$_tool" 2>/dev/null) || return 0
	_fn=${_reg##*-F }
	_fn=${_fn%% *}
	[ "$_fn" = _df_lazy_comp ] && return 0
	"$_fn" "$@"
}

for _df_tool in uv uvx kubectl; do
	complete -o bashdefault -o default -o nosort -F _df_lazy_comp "$_df_tool"
done

unset _df_tool _df_mise_bin
