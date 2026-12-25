# Nothing in the setup may lock anybody out (D-DOT-034). Each start leaves a mark, and one that
# gets as far as waiting for a key takes all marks away. A mark that stays is of a failed start
# when its shell is gone, has started itself again, or has been at it for 20 seconds. After two of
# those, this shell is a plain one. Everything here is built into zsh, so it takes no time.
# Read by ~/.zprofile when zsh signs you in, or else by ~/.zshrc.
dots_marks=~/.local/state/dotfiles/shell-starts
dots_plain=no
dots_begin() {
  setopt local_options null_glob
  local mark was
  local -i failed=0 going=0
  local -a old
  # The window that opened tmux and the shell inside it are one start, so this one takes its mark
  [[ -z $DOTS_OUTER ]] || zf_rm -f $dots_marks/$DOTS_OUTER 2>/dev/null
  unset DOTS_OUTER
  old=($dots_marks/*(Nms+20))
  for mark in $dots_marks/*(N); do
    # One that became another program, such as tmux, did all that was asked of it
    if [[ ${mark:t} != $$ ]] && { read -r was < /proc/${mark:t}/comm } 2>/dev/null; then
      if [[ $was != zsh ]]; then zf_rm -f $mark 2>/dev/null; continue; fi
      (( $old[(Ie)$mark] )) || continue
      going+=1
    fi
    # A shell that starts itself again keeps its number, and adds to its mark
    was=x
    { read -r was < $mark } 2>/dev/null
    failed+=${#was}
  done
  if (( failed >= 2 )); then
    dots_plain=yes
    path=(~/bin ~/.local/bin $path)
    PROMPT='plain %1~ %# '
    print -u2 "This is a plain shell, since the last starts of your setup did not get to their end."
    (( going == 0 )) || print -u2 "$going of them are still at it: look at those windows first."
    print -u2 "  dots check   says what is wrong"
    print -u2 "  try-again    starts your setup again"
    return
  fi
  { zf_mkdir -p $dots_marks && print -rn x >> $dots_marks/$$ } 2>/dev/null
}
dots_end() { zf_rm -f $dots_marks/*(N) 2>/dev/null }
try-again() { dots_end; exec zsh }
# What breaks the first prompt comes after every file is read, so the marks go only once the line
# editor waits for a key: it looks at this file then, which always has an answer.
dots_ready() { zle -F $1; exec {1}<&-; dots_end; unfunction dots_ready }
# A line that was typed ahead is taken without waiting, and it says as much
dots_typed() { dots_end; preexec_functions=(${preexec_functions:#dots_typed}) }

# Only a shell that is going to ask for keys can lock anybody out. dots check asks for no marks,
# since it starts shells that may fail.
if [[ -o interactive && -o zle && -z $ZSH_EXECUTION_STRING$ZSH_SCRIPT$DOTS_NO_MARKS ]] && zmodload -F zsh/files b:zf_mkdir b:zf_rm 2>/dev/null; then
  dots_begin
  if [[ $dots_plain == no ]]; then
    exec {dots_fd}</dev/null && zle -F $dots_fd dots_ready
    unset dots_fd
    preexec_functions+=(dots_typed)
  else
    # No file after this one is read, ~/.zlogin and the like included
    unsetopt rcs
  fi
fi
