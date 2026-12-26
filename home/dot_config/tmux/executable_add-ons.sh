#!/bin/sh
# Starts the add-ons that dots has fetched, in the order of addons.lock, and then your own, which
# the settings of this machine name as before: set -g @plugin 'who/name'. One that is not here yet
# is left out, and one that fails does not stop the others.
set -u
ours=$HOME/.local/share/dotfiles/addons/tmux
failed=

start_from() { # the folder of one add-on
    for start in "$1"/*.tmux; do
        [ ! -x "$start" ] || "$start" >/dev/null 2>&1 || failed="$failed ${1##*/}"
    done
}
# A line of the lock file cannot lead out of the folder
# shellcheck disable=SC2013 # a name has no spaces
for name in $(sed -nE 's/^([A-Za-z0-9][A-Za-z0-9._-]*)[[:space:]].*/\1/p' "$HOME/.config/tmux/addons.lock" 2>/dev/null); do
    # The one that brings back sessions has no place in a tmux that dots only asks for its keys
    [ "$name" = tmux-continuum ] && [ -n "${DOTS_KEYS:-}" ] || start_from "$ours/$name"
done
for name in $(sed -nE "s|^[[:space:]]*set(-option)? +-g +@plugin +['\"]?[^'\"/ ]+/([A-Za-z0-9][A-Za-z0-9._-]*).*|\\2|p" "$HOME/.config/dotfiles/local/tmux.conf" 2>/dev/null); do
    [ -d "$ours/$name" ] || start_from "$HOME/.tmux/plugins/$name"
done

[ -n "$failed" ] && [ -z "${DOTS_KEYS:-}" ] || exit 0
# While tmux starts there is no window yet that could show it, so this waits up to ten seconds for one
{
    tries=0
    while [ "$tries" -lt 20 ]; do
        client=$(tmux list-clients -F '#{client_name}' | head -n 1)
        [ -z "$client" ] || { tmux display-message -c "$client" -d 8000 "These add-ons did not start:$failed"; exit; }
        tries=$((tries + 1))
        sleep 0.5
    done
} >/dev/null 2>&1 &
