# dots help, and Tab for dots. Read by cases.sh.
# shellcheck shell=bash

case_help_has_every_command() { # and every option that dots takes, each on a line of its own that fits
    set_up; dots help > /tmp/all; sed -n '/^case \${1:-menu} in/,/^esac/p' /new/bin/dots | sed -nE 's/^    ([a-z]+)\).*/\1/p' | grep -vx menu > /tmp/takes; [ "$(wc -l < /tmp/takes)" -gt 12 ] || die "too few found"
    while read -r name; do grep -qE "^  $name( |\$)" /tmp/all || die "dots $name is not in the help"; done < /tmp/takes
    while read -r file name; do
        options=$(sed -nE '/case \$\{1:-\}/,/esac/p; /= --from/p' "/new/lib/dots/$file" | grep -oE -- '--[a-z]+' | sort -u); [ -n "$options" ] || die "no options found in $file"
        for option in $options; do sed -n "/^  $name /,/^  [a-z]/p" /tmp/all | grep -qE "^    $option " || die "dots $name $option is not in the help"; done
    done <<< $'raise.sh addons\nlook.sh theme\nshare.sh share\nrestore.sh restore'
    for name in $(grep -oE '^command\|[a-z]+' /new/lib/dots/commands | cut -d '|' -f 2); do
        [ "$name" = help ] || grep -qx "$name" /tmp/takes || die "dots takes no $name"; dots help "$name" > /tmp/one || die "no help for $name"; cat /tmp/one >> /tmp/all; [ "$(dots "$name" --help)" = "$(cat /tmp/one)" ] || die "dots $name --help is another"
    done
    out=$(awk 'length > 80' /tmp/all); [ -z "$out" ] || die "too wide: $out"; ! grep -q $'\e' /tmp/all || die "colours in plain text"
}
case_help_when_misused() { # only what is about that command, then what was wrong
    set_up; for try in 'addons --add|--add needs the address' 'addons --nope|does not take: --nope' 'theme --own|--own needs a name' 'share --send|--send needs' 'restore --from|--from needs' 'restore --nope|does not take: --nope' 'apply --nope|does not take: --nope' 'local a b|takes one name' 'list a b|takes one piece' 'add|takes one file'; do
        # shellcheck disable=SC2086 # the words of a command
        out=$(dots ${try%|*} 2>&1 </dev/null) && die "dots ${try%|*} passes"; says "$out" "${try#*|}"; name=${try%|*}; says "$out" "dots ${name%% *}"; says_not "$out" 'Look things up'
    done
    out=$(dots nope 2>&1) && die "it passes"; says "$out" 'Look things up'; says "$out" 'there is no command nope'; out=$(dots help nope 2>&1) && die "it passes"; says "$out" 'there is no command nope'; [ "$(dots help)" = "$(dots --help)" ] || die "--help"
    # Also before the programs that dots needs are here
    mkdir /few; for tool in bash awk readlink dirname mktemp rm cat pkill; do ln -s /usr/bin/$tool /few/; done; says "$(PATH=/few "$DOTFILES/bin/dots" help 2>&1)" 'Look things up'
}
case_tab_for_dots() { # each command, its options, and what goes after them, with what it does
    new_machine server; shell_add_ons; choose '"shell", "shell-addons", "sessions", "search"'; quietly >/dev/null 2>&1; mkdir -p "$LOCAL/looks" ~/.local/share/dotfiles/backups ~/w; cp /new/lib/dots/looks/mocha "$LOCAL/looks/evening"; : > ~/.local/share/dotfiles/backups/2026-01-02-030405-1.tar; printf 'dotfiles/a-change\tabc\there\n' > ~/.local/state/dotfiles/unsent; at_the_prompt; types w 'cd ~/w'; press w Enter
    tab() { press w C-u; types w "$1"; press w Tab; shift; for want; do until_shows w "$want"; done; seen=$(screen w); press w Escape; sleep 0.3; }
    tab 'dots ' addons 'Send a change'; tab 'dots addons ' '--add' 'Go back to the shared'; tab 'dots theme ' '--own' rose-pine 'Rose Pine' evening; says_not "$seen" shared; tab 'dots theme --' '--update'; tab 'dots local ' tmux.conf 'keys, bar, add-ons'; tab 'dots list ' 'Help with shell'; tab 'dots list s' 'tmux and the session list'; tab 'dots help ' restore; tab 'dots run ' toggle-hdr 'Turn HDR'; tab 'dots add' 'Make a new piece'
    for try in 'dots theme --own ev|evening' 'dots restore --from 2026|2026-01-02-030405-1' 'dots share --send dot|dotfiles/a-change' 'dots share .zshr|.zshrc'; do press w C-u; types w "${try%|*}"; press w Tab; until_true '[[ $(screen w | grep "dots" | tail -n 1) == *"${try#*|}"* ]]'; done
}
