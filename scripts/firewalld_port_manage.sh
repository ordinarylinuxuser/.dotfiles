#!/bin/bash
# about: See, open, or close a port of the firewall
# needs: firewall-cmd=firewalld sudo=sudo
#
# firewalld_port_manage.sh [list]
# firewalld_port_manage.sh open|close <port>/<tcp|udp>
#
# Without words you see the open ports, and pick one to close or open another. A change holds at once
# and after a restart. It is about the default zone, and asks for your password.
# shellcheck source=scripts/helper-base.sh
source "$(dirname "$(readlink -f "$0")")/helper-base.sh" || exit 1
case ${1-} in -h | --help) explain; exit 0 ;; '' | list | open | close) ;; *) stop "list, open, or close, and not: $1" ;; esac
action=${1-} port=${2-}
[ $# -le 2 ] || stop "one port at a time"
need firewall-cmd=firewalld sudo=sudo

fire() { LC_ALL=C sudo firewall-cmd "$@"; }
is_port() { # a port or a range of them, with its protocol
    local from to
    [[ $1 =~ ^([0-9]{1,5})(-([0-9]{1,5}))?/(tcp|udp|sctp|dccp)$ ]] || return 1
    from=$((10#${BASH_REMATCH[1]})) to=$((10#${BASH_REMATCH[3]:-${BASH_REMATCH[1]}}))
    [ $from -ge 1 ] && [ $to -le 65535 ] && [ $from -le $to ]
}
ask_port() {
    local answer kind
    read -rp "Which port? " answer < /dev/tty || return 1
    if [[ $answer != */* ]]; then
        kind=$(printf 'tcp\ttcp, for nearly all programs\nudp\tudp\n' | pick "tcp or udp?") || return 1
        answer=$answer/$kind
    fi
    printf '%s' "$answer"
}

fire --state > /dev/null 2>&1 || stop "firewalld is not running, or sudo said no. To start it: sudo systemctl start firewalld"
# Those that are open now, and those that are after a restart
now=$(fire --list-ports) && later=$(fire --permanent --list-ports) || stop "firewalld does not say which ports are open"
rows=$(tr ' ' '\n' <<< "$now $later" | sed '/^$/d' | sort -Vu | while IFS= read -r one; do
    note=
    [[ " $later " == *" $one "* ]] || note=', until the next restart'
    [[ " $now " == *" $one "* ]] || note=', from the next restart on'
    printf '%s\t%s%s\n' "$one" "$one" "$note"
done)
if [ "$action" = list ]; then
    if [ -n "$rows" ]; then cut -f 2 <<< "$rows"; else echo "No port is open by itself. Services can be: sudo firewall-cmd --list-services"; fi
    exit 0
fi
if [ -z "$action" ]; then
    port=$({ [ -z "$rows" ] || awk -F '\t' '{ print $1 "\tclose  " $2 }' <<< "$rows"; printf 'open\topen another port\n'; } | pick "Open ports:") || { echo "Nothing was changed."; exit 1; }
    if [ "$port" = open ]; then action=open port=$(ask_port) || { echo "Nothing was changed."; exit 1; }; else action=close; fi
elif [ -z "$port" ]; then
    if [ "$action" = close ]; then
        [ -n "$rows" ] || stop "no port is open"
        port=$(pick "Which port?" <<< "$rows") || { echo "Nothing was changed."; exit 1; }
    else
        [ -t 0 ] || stop "say which port, such as 8080/tcp"
        port=$(ask_port) || { echo "Nothing was changed."; exit 1; }
    fi
fi
port=${port,,}
is_port "$port" || stop "'$port' is no port. It is a number up to 65535 with tcp or udp, such as 8080/tcp"

[ "$action" = open ] && to=add || to=remove
# Each by itself, since a reload would drop the rules that other programs have made for now
fire "--$to-port=$port" > /dev/null
fire --permanent "--$to-port=$port" > /dev/null
# What it says now, and not what was asked of it
asks() { # yes or no, by what it prints, since sudo ends with 1 too when it refuses
    local said
    said=$(fire "$@" 2> /dev/null)
    [[ $said = yes || $said = no ]] && echo "$said"
}
is_open=$(asks --query-port="$port") && stays=$(asks --permanent --query-port="$port") || stop "firewalld does not say how $port is now"
case $action-$is_open-$stays in
    open-yes-yes) echo "$port is open." ;;
    close-no-no) echo "$port is closed." ;;
    *) stop "$port is $([ $is_open = yes ] && echo open || echo closed) now, and $([ $stays = yes ] && echo open || echo closed) after a restart. A range or a service can still hold it" ;;
esac
