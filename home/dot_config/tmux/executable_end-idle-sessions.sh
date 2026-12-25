#!/bin/sh
# Ends the sessions that were made for one terminal window, once the window is gone and
# nothing runs in them. tmux.conf calls it when a window closes or goes to another session.
# A session keeps running when it was renamed, when it was detached on purpose, or when a
# shell in it still has any program: in front, in the background, or suspended.
tmux list-sessions -F '#{session_id} #{session_attached} #{?@keep,kept,} #{session_name}' |
    grep -E '^\$[0-9]+ 0  window-[0-9]+$' | cut -d ' ' -f 1 |
    while read -r session; do
        shells=$(tmux list-panes -s -t "$session" -F '#{pane_pid}') || continue
        idle=yes
        for shell in $shells; do
            # The pane's own process must be a shell that is waiting for a command
            case $(ps -o comm= -p "$shell") in zsh | -zsh | bash | -bash | sh | -sh) ;; *) idle=no ;; esac
            [ -z "$(ps -o pid= --ppid "$shell")" ] || idle=no
        done
        [ -z "$shells" ] || [ $idle = no ] || tmux kill-session -t "$session"
    done
