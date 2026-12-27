# Tab for dots: its commands, their options, and what goes after those, each with what it does. All
# from the list that dots help reads.
_dots() {
  local repo=${commands[dots]:A:h:h} own=~/.config/dotfiles/local
  local kind name args offers does at= wants= expl
  local -a dots_commands dots_options names
  [[ -r $repo/lib/dots/commands ]] || return 1
  while IFS='|' read -r kind name args offers does; do
    case $kind in
      command)
        at=$name
        [[ -z $name ]] || dots_commands+=("$name:$does")
        [[ $name != $words[2] || ( $CURRENT != 3 && $args != *...* ) ]] || wants=$offers
        ;;
      option)
        [[ $at == $words[2] ]] || continue
        dots_options+=("$name:$does")
        # After an option comes what that one takes
        [[ $CURRENT != 4 || $name != $words[3] ]] || { wants=$offers; break; }
        ;;
    esac
  done < $repo/lib/dots/commands
  if (( CURRENT == 2 )); then _describe -t commands 'command' dots_commands; return; fi
  # The list at once, and not first the -- that all options begin with
  compstate[list]='list force'
  # Under a tag of their own, since zsh shows what it knows as options only after a dash
  (( CURRENT != 3 )) || (( ! $#dots_options )) || _describe -t dots-options 'option' dots_options
  case $wants in
    commands) _describe -t commands 'command' dots_commands ;;
    looks)
      names=($own/looks/*(N) $repo/lib/dots/looks/*(.N))
      names=("${(@f)$(awk '$1 == "title" && !seen[name = substr(FILENAME, match(FILENAME, /[^\/]*$/))]++ { sub(/^title +/, ""); print name ":" $0 }' $names)}")
      _describe -t looks 'look' names
      ;;
    own-looks) names=($own/looks/*(N:t)); _wanted looks expl 'look of your own' compadd -a names ;;
    locals)
      names=("${(@f)$(awk 'FNR == 1 { print substr(FILENAME, match(FILENAME, /[^\/]*$/)) ":" $0 }' $repo/lib/dots/local/*)}")
      _describe -t settings 'settings of this machine' names
      ;;
    pieces)
      names=("${(@f)$(awk -F '"' '/^\[piece\./ { name = $0; gsub(/^\[piece\.|\].*$/, "", name) } /^about = / { print name ":" $2 }' $repo/home/.chezmoidata/*.toml)}")
      _describe -t pieces 'piece' names
      ;;
    helpers)
      names=("${(@f)$(awk '/^# about: / { sub(/^# about: /, ""); name = FILENAME; gsub(/^.*\/|\.sh$/, "", name); print name ":" $0; nextfile }' $repo/scripts/*.sh)}")
      _describe -t helpers 'helper' names
      ;;
    copies) names=(~/.local/share/dotfiles/backups/*.tar(NOn:t:r)); _wanted -V copies expl 'saved copy, newest first' compadd -a names ;;
    branches) names=(${${(f)"$(cat ~/.local/state/dotfiles/unsent 2>/dev/null)"}%%$'\t'*}); _wanted branches expl 'branch' compadd -a names ;;
    paths) _files ;;
    # In the home folder, wherever this is typed
    files) if [[ $PREFIX == [/~]* ]]; then _files; else _files -W ~; fi ;;
  esac
}
(( $+functions[compdef] )) && compdef _dots dots
