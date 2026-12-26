# disable sort when completing `git checkout`
zstyle ':completion:*:git-checkout:*' sort false

# set descriptions format to enable group support
# NOTE: don't use escape sequences (like '%F{red}%d%f') here, fzf-tab will ignore them
zstyle ':completion:*:descriptions' format '[%d]'

# set list-colors to enable filename colorizing
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}

# force zsh not to show completion menu, which allows fzf-tab to capture the unambiguous prefix
zstyle ':completion:*' menu no

# preview directory's content with eza when completing cd
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'tree -C -L 2 $realpath'

# NOTE: fzf-tab does not follow FZF_DEFAULT_OPTS by default
zstyle ':fzf-tab:*' fzf-flags --ansi --multi --bind=tab:accept --style full --height=50% --min-height 10+
#zstyle ':fzf-tab:*' popup-min-size 80 20
# To make fzf-tab follow FZF_DEFAULT_OPTS.
# NOTE: This may lead to unexpected behavior since some flags break this plugin. See Aloxaf/fzf-tab#455.
#zstyle ':fzf-tab:*' use-fzf-default-opts yes

# switch group using `<` and `>`
zstyle ':fzf-tab:*' switch-group '<' '>'

# An icon before each file and folder. fzf-tab has the list in a file by now, and reads its own part
# of each line behind the first NUL, so what stands before that is only for the eye. Not in the
# console without a desktop, which has no such letters, and not in a list that is very long.
dots-tab-list() {
  local file=$tmp_dir/completions.$$ each line shown name sign number colour codeset
  local -i skip=0 count=0
  # Where each row that is a file is, by the text it shows, and - for a text that two rows share
  local -A icons place entry
  local -a lines
  zmodload zsh/langinfo 2>/dev/null && codeset=$langinfo[CODESET]
  if [[ $codeset == UTF-8 && $TERM != linux && $DOTS_ICONS != no && -r ~/.config/zsh/file-icons ]] && (( $#_ftb_compcap <= 2000 )); then
    for each in $_ftb_compcap; do
      shown=${each%%$'\2'*}
      entry=("${(@0)each#*$'\2'}")
      if [[ -n $place[$shown] ]]; then place[$shown]=-
      elif (( $+entry[realdir] )); then place[$shown]=$entry[realdir]${(Q)entry[word]}
      else place[$shown]=-; fi
    done
  fi
  if [[ -n ${(M)place:#[^-]*} ]]; then
    # The lines at the top name the groups
    [[ "$*" =~ '--header-lines=([0-9]+)' ]] && skip=$match[1]
    while read -r name number colour; do
      [[ $name == \#* ]] || icons[$name]=$'\e['$colour'm'${(#):-0x$number}$'\e[0m '
    done < ~/.config/zsh/file-icons
    while IFS= read -r line; do
      if (( ++count > skip )); then
        shown=${${line#*$'\0'}%%$'\0'*} sign=
        name=$place[$shown]
        if [[ $name != (|-) ]]; then
          if [[ -d $name ]]; then sign=$icons[/]
          elif [[ -e $name || -L $name ]]; then sign=${icons[${name:t}]:-${icons[.${name:e}]:-${icons[(e)*]}}}; fi
        fi
        # fzf-tab knows the group of a line by the colour that it starts with, so that stays first
        if [[ -n $sign ]]; then
          if [[ $line == (#b)($'\e['[0-9\;]#m)(*) ]]; then line=$match[1]$sign$match[1]$match[2]; else line=$'\e[0m'$sign$line; fi
        fi
      fi
      lines+=("$line")
    done < $file
    print -rl -- "${(@)lines}" > $file
  fi
  fzf "$@" < $file
}
zstyle ':fzf-tab:*' fzf-command dots-tab-list
