#!/bin/sh
# How full the battery is, for the bar of tmux. Red when it is nearly empty, and with a flash while it
# charges.
for battery in "${1:-/sys/class/power_supply}"/BAT*; do
    [ -r "$battery/capacity" ] && read -r left < "$battery/capacity" && [ -n "$left" ] || continue
    state=''
    [ ! -r "$battery/status" ] || read -r state < "$battery/status"
    if [ "$state" = Charging ]; then sign='#[fg=#{E:@bar_yellow}]󰂄'
    elif [ "$left" -le 15 ]; then sign='#[fg=#{E:@bar_red}]󰁺'
    elif [ "$left" -le 50 ]; then sign='#[fg=#{E:@bar_green}]󰁾'
    else sign='#[fg=#{E:@bar_green}]󰁹'; fi
    echo "$sign #[fg=#{E:@bar_subtext1}]$left%"
    exit
done
