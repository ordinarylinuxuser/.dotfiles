# Starts tmux in a new terminal window. Two settings, for ~/.config/dotfiles/local/zsh-early.zsh:
#   tmux_start=yes|no       whether this window starts tmux; without it, only Alacritty and Yakuake do
#   tmux_window=own|same    a session of its own for each window, or Home in all of them
dots_tmux() { # the window closes with its session
  local -F began=$EPOCHREALTIME
  # The shell inside takes the marks away once it is ready. Where none is started, or it is no zsh,
  # tmux does so after 2 seconds, as long as the session is still there by then.
  tmux "$@" \; run-shell -b "sleep 2; if tmux has-session -t '#{session_id}' 2>/dev/null; then rm -f '$dots_marks/$$'; fi" || return
  # One that ends at once has something wrong with it, and closing the window would lock you out
  (( EPOCHREALTIME - began < 0.5 )) || exit
  return 1
}
# A shell that was given a command is there for that
if [[ -o interactive && -z $TMUX && -z $ZSH_EXECUTION_STRING ]] && command -v tmux &>/dev/null && zmodload zsh/datetime; then
  if [[ -z $tmux_start ]]; then
    # Yakuake has no name of its own in TERM, so it is known by the program that opened this shell
    [[ $TERM == alacritty ]] || { read -r tmux_parent < /proc/$PPID/comm } 2>/dev/null
    [[ $TERM != alacritty && $tmux_parent != yakuake ]] || tmux_start=yes
    unset tmux_parent
  fi
  if [[ $tmux_start == yes ]]; then
    if [[ ${tmux_window:-own} == same ]]; then
      dots_tmux new-session -A -e DOTS_OUTER=$$ -s Home
    elif ! tmux has-session -t '=Home' 2>/dev/null; then
      # Of several windows that open at once, one makes Home, and the others go on below
      dots_tmux new-session -e DOTS_OUTER=$$ -s Home 2>/dev/null
    elif [[ -z $(tmux list-clients -t '=Home') ]]; then
      dots_tmux attach-session -t '=Home'
    fi
    # The name says that the session belongs to a window: see end-idle-sessions.sh
    dots_tmux new-session -e DOTS_OUTER=$$ -s "window-$$" \; set-option detach-on-destroy on
    print -u2 "tmux did not stay open, so this is a shell without it. To see what is wrong: dots check"
  fi
fi
unfunction dots_tmux
