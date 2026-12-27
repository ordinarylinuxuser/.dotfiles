# What the helper scripts share. They read it, and it is no helper itself.
#
# A helper says at its top what dots run shows of it, each in a comment of its own line:
#   about:    what it does, in a few words
#   needs:    each program it cannot work without, as program=package
#   private:  a file in ~/.dotfiles-private, and the names in it that it cannot work without
# The lines after those, up to the first that is no comment, are its help.
# shellcheck shell=bash

stop() { echo "Error: $1" >&2; exit 1; }

# What stands at the top of a helper, for its --help and for dots run
explain() { # its file, or none for the one that runs
    awk 'NR == 1 { next } !/^#/ { exit } /^# (needs|private|shellcheck)[: ]/ { next } { sub(/^# ?/, ""); sub(/^about: /, ""); print }' "${1:-$0}"
}

# A name can come from somebody else, such as that of a network, and must not draw on the terminal
readable() { LC_ALL=C tr -d '\000-\010\013-\037\177' | LC_ALL=C sed 's/\xc2[\x80-\x9f]//g'; }

need() { # programs, each as program=package
    local one
    for one; do command -v "${one%%=*}" > /dev/null || stop "${one%%=*} is not here. To get it: sudo pacman -S --needed ${one#*=}"; done
}

# Lets the person pick one of the rows it is given, each a value, a tab, and what to show. Prints the value.
pick() { # the question
    local rows count number shown
    rows=$(readable)
    [ -n "$rows" ] || return 1
    if ! [ -t 2 ] || ! { : < /dev/tty; } 2> /dev/null; then
        echo "$1 Say which one, since there is no terminal to ask at:" >&2
        cut -f 2- <<< "$rows" | sed 's/^/  /' >&2
        return 1
    fi
    if command -v fzf > /dev/null; then
        env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE fzf --height=40% --layout=reverse --border --delimiter=$'\t' --with-nth=2.. --prompt "$1 " <<< "$rows" | cut -f 1
        return "${PIPESTATUS[0]}"
    fi
    count=$(wc -l <<< "$rows")
    shown=$(cut -f 2- <<< "$rows" | awk '{ printf "%3d  %s\n", NR, $0 }')
    printf '%s\n%s Number, or Enter to stop: ' "$shown" "$1" >&2
    read -r number < /dev/tty || return 1
    [[ $number =~ ^[0-9]{1,4}$ ]] && [ "$((10#$number))" -ge 1 ] && [ "$((10#$number))" -le "$count" ] || return 1
    sed -n "$((10#$number))p" <<< "$rows" | cut -f 1
}
