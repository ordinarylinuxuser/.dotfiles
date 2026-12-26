#!/bin/sh
# Whether nothing runs in a pane, by the number of its process: that is a shell which waits for a
# command, with no program in front, in the background, or suspended.
case $(ps -o comm= -p "$1") in zsh | -zsh | bash | -bash | sh | -sh) ;; *) exit 1 ;; esac
[ -z "$(ps -o pid= --ppid "$1")" ]
