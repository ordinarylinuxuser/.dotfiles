# Starts tmux in a new terminal window. Two settings, for ~/.config/dotfiles/local/zsh-early.zsh:
#   tmux_start=yes|no       whether this window starts tmux; without it, only Alacritty and Yakuake do
#   tmux_window=own|same    a session of its own for each window, or Home in all of them
if [[ -o interactive && -z $TMUX ]] && command -v tmux &>/dev/null; then
  if [[ -z $tmux_start ]]; then
    # Yakuake has no name of its own in TERM, so it is known by the program that opened this shell
    [[ $TERM == alacritty ]] || read -r tmux_parent 2>/dev/null < /proc/$PPID/comm
    [[ $TERM != alacritty && $tmux_parent != yakuake ]] || tmux_start=yes
    unset tmux_parent
  fi
  if [[ $tmux_start == yes ]]; then
    # The window closes with tmux, and stays a plain shell when tmux cannot start
    if [[ ${tmux_window:-own} == same ]]; then
      tmux new-session -A -s Home && exit
    elif ! tmux has-session -t '=Home' 2>/dev/null; then
      # Of several windows that open at once, one makes Home, and the others go on below
      tmux new-session -s Home 2>/dev/null && exit
    elif [[ -z $(tmux list-clients -t '=Home') ]]; then
      tmux attach-session -t '=Home' && exit
    fi
    # The name says that the session belongs to a window: see end-idle-sessions.sh
    tmux new-session -s "window-$$" \; set-option detach-on-destroy on && exit
  fi
fi
