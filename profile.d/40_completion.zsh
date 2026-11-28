#!/bin/zsh
# 40_completion.zsh — tab completion for interactive zsh (DR-017, DR-018, DR-058).
#
# What it does: brew shellenv, compinit, `mise activate`, and completions for
# uv/uvx/kubectl. The generators emit `#compdef` files, which is zsh's own lazy
# mechanism: compinit registers them from a $fpath directory and the function
# bodies load on the first TAB that needs them, so a shell start never evals a
# completion blob (DR-041). compinit scans fpath at startup, so unlike bash the
# file has to exist by then — it is written only when it is missing or older
# than the tool, never on a schedule (DR-058). The directory is under the
# runtime directory (tmpfs): no disk writes, and nothing outlives a logout to
# go stale. `mise activate` stays eager — it is a hook, not a completion.
#
# Gate: zsh only, interactive only. Side effects: PATH (brew), the completion
# directory, compdump.

[ -n "$ZSH_VERSION" ] || { printf '%s\n' "dotfiles: zsh-only snippet sourced under a non-zsh shell; skipping" >&2; return 0; }

bindkey -e

case "$-" in
	*i*) ;;
	*) return 0 ;;
esac

# The allowlist helpers live in the entrypoint (DR-058). A shell whose rc file
# was deployed before that (a stale copy of src-dotfiles.sh, while profile.d/ is
# read from the repository) has none: say it once instead of one "command not
# found" per tool, and leave the shell without generated completions.
if ! command -v _dotfiles_mise >/dev/null 2>&1 || ! command -v _dotfiles_tool >/dev/null 2>&1; then
	printf '%s\n' "dotfiles: this shell's entrypoint predates profile.d/40_completion.zsh — re-run deploy.sh" >&2
	return 0
fi

[ -x /home/linuxbrew/.linuxbrew/bin/brew ] && eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv zsh || true)"

# The generated #compdef files are the autoload stubs: they must be in fpath
# before compinit reads it, and this directory comes first so it wins over any
# stale copy a distribution package left behind. DOTFILES_COMPLETION_DIR pins
# the location; the default is the runtime directory (tmpfs), so the first
# interactive zsh after a login writes each missing blob once (~25 ms for uv,
# ~20 ms for uvx) instead of every shell paying for a guard.
_df_comp_dir="${DOTFILES_COMPLETION_DIR:-${XDG_RUNTIME_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}}/dotfiles/completions}"
[ -d "$_df_comp_dir" ] || mkdir -p -- "$_df_comp_dir"
fpath=("$_df_comp_dir" $fpath)

# `mise activate` is the one eager generator (DR-041 kept it: it is a hook, not
# a completion). Profiled 2026-11-18 (DR-045): ~28 ms net in zsh, of which
# ~9 ms is the spawn and the rest an inline `mise hook-env` — the same call the
# prompt makes before every command. DOTFILES_MISE_SHIMS=1 gives a PATH export
# (~8 ms) and no per-prompt hook, at the cost of per-directory tool switching.
_df_mise_bin="$(_dotfiles_mise)"
if [ -n "$_df_mise_bin" ]; then
	if [ "${DOTFILES_MISE_SHIMS:-0}" = 1 ]; then
		eval "$("$_df_mise_bin" activate zsh --shims || true)"
	else
		eval "$("$_df_mise_bin" activate zsh || true)"
	fi
fi

# Write a blob only when it is missing or older than the tool that generates it.
for _df_tool in uv uvx kubectl; do
	_df_bin="$(_dotfiles_tool "$_df_tool")" || continue
	_df_file="$_df_comp_dir/_$_df_tool"
	if [ -e "$_df_file" ] && [ ! "$_df_bin" -nt "$_df_file" ]; then
		continue
	fi
	case $_df_tool in
		uv) _df_gen=(generate-shell-completion zsh) ;;
		uvx) _df_gen=(--generate-shell-completion zsh) ;;
		kubectl) _df_gen=(completion zsh) ;;
		*) continue ;;
	esac
	if "$_df_bin" "${_df_gen[@]}" >|"$_df_file.$$.tmp" 2>/dev/null; then
		mv -f -- "$_df_file.$$.tmp" "$_df_file"
	else
		rm -f -- "$_df_file.$$.tmp"
	fi
done

# compinit runs after the writes: it reads the #compdef lines from fpath now,
# and the function bodies load on the first completion that needs them.
autoload -U compinit
compinit
setopt COMPLETE_IN_WORD

unset _df_comp_dir _df_tool _df_bin _df_file _df_gen _df_mise_bin
