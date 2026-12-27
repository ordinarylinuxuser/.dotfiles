#!/bin/bash
# about: Turn a network connection on or off, such as a VPN
# needs: nmcli=networkmanager
#
# toggle_network_connection.sh [up|down] [name...]
#
# Without a name you pick from the connections there are. Without up or down it changes to the other one.
# shellcheck source=scripts/helper-base.sh
source "$(dirname "$(readlink -f "$0")")/helper-base.sh" || exit 1
case ${1-} in -h | --help) explain; exit 0 ;; -*) stop "unknown option: $1" ;; esac
action=
case ${1-} in
    up | down) action=$1; shift ;;
    '') ;;
    *) stop "first up or down, and then the names" ;;
esac
need nmcli=networkmanager

# The connection's own state: "activated" while it is up, empty while it is down. Fails when it cannot be asked.
state_of() { LC_ALL=C nmcli -g GENERAL.STATE connection show "$1" 2> /dev/null; }
if [ $# = 0 ]; then
    # The name last, since it can hold the sign between the fields
    rows=$(LC_ALL=C nmcli -e no -g UUID,ACTIVE,TYPE,NAME connection show) || stop "NetworkManager does not say which connections there are"
    set -- "$(awk -F : -v want="$action" '
        $3 == "loopback" || (want == "up" && $2 == "yes") || (want == "down" && $2 == "no") { next }
        { name = $0; sub(/^[^:]*:[^:]*:[^:]*:/, "", name); print $1 "\t" ($2 == "yes" ? "on   " : "off  ") name }' <<< "$rows" | pick "Which connection?")"
    [ -n "$1" ] || { echo "Nothing was changed."; exit 1; }
fi

failed=0
for network; do
    if ! nmcli connection show "$network" &> /dev/null; then
        echo "Error: there is no connection '$network'." >&2
        failed=1
        continue
    fi
    name=$(LC_ALL=C nmcli -e no -g connection.id connection show "$network" 2> /dev/null | readable)
    is=$(state_of "$network") || stop "NetworkManager does not say how '$network' is"
    name=${name:-$network} to=$action
    [ -n "$to" ] || { [ "$is" = activated ] && to=down || to=up; }
    if [ "$to" = up ] && [ "$is" = activated ]; then echo "'$name' is on already."; continue; fi
    if [ "$to" = down ] && [ -z "$is" ]; then echo "'$name' is off already."; continue; fi
    nmcli connection "$to" "$network" > /dev/null
    # What it says now, and not what was asked of it
    is=$(state_of "$network") || stop "NetworkManager does not say how '$name' is now"
    if [ "$to" = up ] && [ "$is" = activated ]; then echo "'$name' is on."
    elif [ "$to" = down ] && [ -z "$is" ]; then echo "'$name' is off."
    else
        echo "Error: '$name' could not be turned $([ "$to" = up ] && echo on || echo off). It is ${is:-off}." >&2
        failed=1
    fi
done
exit $failed
