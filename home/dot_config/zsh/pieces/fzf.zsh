# FZF settings
export FZF_BASE="$HOME/.fzf"

# Its colours, from the look of this machine: dots theme
[[ -r ~/.local/share/dotfiles/look/fzf ]] && export FZF_DEFAULT_OPTS_FILE=~/.local/share/dotfiles/look/fzf
# fzf stops when that is gone, and a shell inside another one inherits it
[[ -z $FZF_DEFAULT_OPTS_FILE || -r $FZF_DEFAULT_OPTS_FILE ]] || unset FZF_DEFAULT_OPTS_FILE

export FZF_DEFAULT_COMMAND="fd --hidden --exclude='.snapshots' --exclude='.git' --exclude='node_modules' --exclude='.gradle' --exclude='.settings' --color=always"

export FZF_DEFAULT_OPTS="
--tmux center,60%
--min-height 10+
--ansi
--multi
--style full
--layout reverse
--input-label ' Input ' --header-label ' File Type '
--border none
--bind 'result:transform-list-label:
	if [[ -z \$FZF_QUERY ]]; then
		echo \" \$FZF_MATCH_COUNT items \"
	else
		echo \" \$FZF_MATCH_COUNT matches for [\$FZF_QUERY] \"
	fi
	'
--bind 'focus:transform-preview-label:[[ -n {} ]] && printf \" Previewing [%s] \" {}'
--bind 'ctrl-r:change-list-label( Reloading the list )+reload(sleep 2; git -c core.fsmonitor=false ls-files)'"

export FZF_CTRL_T_COMMAND=$FZF_DEFAULT_COMMAND

# CTRL-Y copies the command, with whatever reaches the clipboard here. In tmux that can be
# the terminal itself, which also works over SSH.
if [[ -n $WAYLAND_DISPLAY ]] && command -v wl-copy &>/dev/null; then
	_fzf_copy='wl-copy'
elif [[ -n $DISPLAY ]] && command -v xclip &>/dev/null; then
	_fzf_copy='xclip -selection clipboard'
elif command -v pbcopy &>/dev/null; then
	_fzf_copy='pbcopy'
elif [[ -n $TMUX ]]; then
	_fzf_copy='tmux load-buffer -w -'
fi
if [[ -n $_fzf_copy ]]; then
	export FZF_CTRL_R_OPTS="
  --bind 'ctrl-y:execute-silent(printf %s {2..} | $_fzf_copy)+abort'
  --color header:italic
  --header 'Press CTRL-Y to copy command into clipboard'"
fi
unset _fzf_copy

# Preview file content using bat (https://github.com/sharkdp/bat)
export FZF_CTRL_T_OPTS="--preview 'bat -n -- {}'"
export FZF_ALT_C_COMMAND="$FZF_DEFAULT_COMMAND --type d"

# Print tree structure in the preview window
export FZF_ALT_C_OPTS="--preview 'tree -C -- {}'"

# - The first argument to the function ($1) is the base path to start traversal
# - See the source code (completion.{bash,zsh}) for the details.
_fzf_compgen_path() {
	fd --hidden --follow --exclude=".git" --exclude="node_modules" --exclude=".gradle" --exclude=".settings" . "$1"
}

# Use fd to generate the list for directory completion
_fzf_compgen_dir() {
	fd --type d --hidden --follow --exclude=".git" --exclude="node_modules" --exclude=".gradle" --exclude=".settings" . "$1"
}

# Advanced customization of fzf options via _fzf_comprun function
# - The first argument to the function is the name of the command.
# - You should make sure to pass the rest of the arguments to fzf.
_fzf_comprun() {
	local command=$1
	shift

	case "$command" in
	cd) fzf --tmux --preview 'tree -C -- {} | head -200' "$@" ;;
	export | unset) fzf --tmux --preview "eval 'echo \$'{}" "$@" ;;
	ssh) fzf --tmux --preview 'case {} in -* | @* | +*) ;; *) dig {} ;; esac' "$@" ;;
	*) fzf --tmux --preview 'bat -n --color=always -- {}' "$@" ;;
	esac
}

# Setup fzf
# ---------
# One that was installed by hand comes last, also when this shell got it from another one: nothing keeps
# it up to date, and an old one cannot draw the lists of dots
path=("${(@)path:#$FZF_BASE/bin}")
[[ ! -d $FZF_BASE/bin ]] || path+=("$FZF_BASE/bin")
export PATH

command -v fzf &>/dev/null && source <(fzf --zsh)
