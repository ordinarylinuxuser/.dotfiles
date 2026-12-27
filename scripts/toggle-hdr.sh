#!/bin/bash
# about: Turn HDR of a monitor on or off, under KDE
# needs: kscreen-doctor=kscreen
#
# toggle-hdr.sh [monitor] [on|off]
#
# Without a monitor you pick from those that are connected and have HDR. Without on or off it changes to
# the other one.
# shellcheck source=scripts/helper-base.sh
source "$(dirname "$(readlink -f "$0")")/helper-base.sh" || exit 1
case ${1-} in -h | --help) explain; exit 0 ;; -*) stop "unknown option: $1" ;; esac
[ $# -le 2 ] || stop "it takes a monitor, and on or off"
monitor=${1-} want=${2-}
case $monitor in on | off) [ -z "$want" ] || stop "first the monitor, then on or off"; want=$monitor monitor='' ;; esac
case $want in '' | on | off) ;; *) stop "on or off, and not: $want" ;; esac
need kscreen-doctor=kscreen

# Each connected monitor with what it says of HDR: enabled, disabled, or incapable
monitors() {
    local said
    said=$(LC_ALL=C kscreen-doctor -o 2> /dev/null) || return 1
    sed 's/\x1b\[[0-9;]*m//g' <<< "$said" | awk '
        function tell() { if (name != "" && connected) print name "\t" (hdr == "" ? "incapable" : hdr) }
        /^Output:/ { tell(); name = $3; connected = 0; hdr = "" }
        $1 == "connected" { connected = 1 }
        $1 == "HDR:" { hdr = $2 }
        END { tell() }'
}
all=$(monitors) || stop "KDE does not say which monitors there are. This works only in its session"
[ -n "$all" ] || stop "no monitor is connected"
hdr_of() { awk -F '\t' -v name="$1" '$1 == name { print $2 }' <<< "$all"; }

if [ -z "$monitor" ]; then
    rows=$(awk -F '\t' '$2 != "incapable" { print $1 "\t" $1 ", HDR is " ($2 == "enabled" ? "on" : "off") }' <<< "$all")
    [ -n "$rows" ] || stop "none of the connected monitors has HDR: $(cut -f 1 <<< "$all" | paste -sd ' ')"
    monitor=$(pick "Which monitor?" <<< "$rows") || exit 1
fi
is=$(hdr_of "$monitor")
case $is in
    '') stop "no monitor '$monitor' is connected. There are: $(cut -f 1 <<< "$all" | paste -sd ' ')" ;;
    incapable) stop "$monitor has no HDR" ;;
    enabled) is=on ;;
    *) is=off ;;
esac
[ -n "$want" ] || { [ "$is" = on ] && want=off || want=on; }
if [ "$is" != "$want" ]; then
    [ "$want" = on ] && to=enable || to=disable
    kscreen-doctor "output.$monitor.hdr.$to" "output.$monitor.wcg.$to" > /dev/null || stop "KDE could not change $monitor"
    # What it says now, and not what was asked of it. It can take a moment.
    for _ in 1 2 3 4 5; do
        all=$(monitors) || stop "KDE does not say how $monitor is now"
        [ "$(hdr_of "$monitor")" != "${to}d" ] || break
        sleep 0.5
    done
    [ "$(hdr_of "$monitor")" = "${to}d" ] || stop "HDR of $monitor is still $is"
fi
echo "HDR of $monitor is $want."
