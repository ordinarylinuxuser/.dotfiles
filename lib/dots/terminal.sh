# What dots prints and asks in the terminal: names made safe, colours, pages, and keys typed
# early. Read by bin/dots, and by list.sh when fzf runs it.
# shellcheck shell=bash

can_ask() { [ "$UNATTENDED" = no ] && [ -t 0 ] && [ -t 1 ]; }

# What a name may not print. In a loop over many names it is used by itself, without a subshell.
UNSAFE='[[:cntrl:]]'
# A name as it may be printed
clean() { printf '%s' "${1//$UNSAFE/?}"; }

# A number with its word: plural 2 file, or plural 1 'file is' 'files are'
plural() { if [ "$1" = 1 ]; then echo "$1 $2"; else echo "$1 ${3:-$2s}"; fi; }
# A place in the home folder, as a person writes it
tilde() { printf '%s' "${1/#"$HOME"/\~}"; }

# A title, and the lines of a file, unless it is empty. A name can hold anything, so what could
# move the cursor or change a colour is shown as a question mark.
say_list() {
    local line
    [ -s "$2" ] || return 0
    echo "${BOLD-}$1${PLAIN-}"
    while IFS= read -r line; do printf '  %s\n' "${line//$UNSAFE/?}"; done < "$2"
    echo
}

# Keys pressed before a question is there must not answer it
forget_typed() { while read -rsn 1000 -t 0.05 _ < /dev/tty; do :; done; }

# A line typed as an answer, into answer. Arrow keys and the like leave a code of their own in it,
# which is no part of what was meant.
read_answer() {
    answer=
    read -r answer < /dev/tty || return 1
    while [[ $answer =~ $'\e'(\[[0-9\;]*[A-Za-z~]|O[A-Za-z])? ]]; do answer=${answer/"${BASH_REMATCH[0]}"/}; done
}

# An address without the sign-in that can stand in it
without_sign_in() { sed -E 's#([a-z]+://)[^/@ ]*@#\1#g'; }
# Text of a file for the terminal, where a control character could hide or change a line
readable() { tr '\000-\010\013-\037\177' '?' | LC_ALL=C sed 's/\xc2[\x80-\x9f]/?/g'; }

# Colours by what they mean. Every one comes with a sign or a word.
set_colours() {
    if [ -n "${NO_COLOR:-}" ] || [ "${TERM:-dumb}" = dumb ]; then
        GOOD='' WARN='' GOES='' TURN='' PLACE='' BOLD='' FAINT='' PLAIN=''
    else
        GOOD=$'\e[32m' WARN=$'\e[33m' GOES=$'\e[31m' TURN=$'\e[36m' PLACE=$'\e[35m' BOLD=$'\e[1m' FAINT=$'\e[2m' PLAIN=$'\e[0m'
    fi
}

# Green for what would come and red for what would go, as git and chezmoi have it. The signs say
# the same, so nothing is lost without colour. Comes after readable, which would stop the colour.
in_colour() {
    if [ -z "$PLAIN" ]; then
        cat
    else
        LC_ALL=C sed -E "s/^([+].*)\$/$GOOD\\1$PLAIN/; s/^(-.*)\$/$GOES\\1$PLAIN/; s/^(── .*)\$/$BOLD\\1$PLAIN/; s/^(  from line [0-9]+:)\$/$PLACE\\1$PLAIN/"
    fi
}

# To the terminal, in pages when it is longer than the window. What it is given has been through
# readable.
in_pages() {
    if command -v less >/dev/null; then
        LESS='' less -FRX > /dev/tty
    elif command -v more >/dev/null; then
        MORE='' more > /dev/tty # a small system has only this one
    else
        cat > /dev/tty
    fi
}

# The icons, from the list beside this file. They need a Nerd Font, which the terminals of the setup
# have. The console without a desktop has none, and DOTS_ICONS=no turns them off.
declare -A ICON_OF=()
read_icons() {
    local kind name number colour sign
    [ "${DOTS_ICONS:-}" != no ] && [[ ${TERM:-dumb} != dumb && $TERM != linux ]] || return 0
    # Without its language on this machine, a shell writes the number and not the letter
    printf -v sign '\uf024'
    [ ${#sign} = 1 ] || return 0
    while read -r kind name number colour; do
        [[ $kind != \#* && -n $kind ]] || continue
        # An E or F in five places, or four
        if [ ${#number} = 4 ]; then printf -v sign '%b' "\\u$number"; else printf -v sign '%b' "\\U000$number"; fi
        ICON_OF[$kind $name]=${PLAIN:+$'\e['"${colour}m"}$sign$PLAIN
    done < <(cat "${BASH_SOURCE[0]%/*}/icons"; sed -n 's/^[^#]/file &/p' "${BASH_SOURCE[0]%/lib/dots/*}/home/dot_config/zsh/file-icons")
}
# Into ICON: the icon with a space after it, two spaces where a list has icons and this has none, or
# nothing without icons
icon() { # what it is for, or none, and its name
    ICON=
    [ ${#ICON_OF[@]} != 0 ] || return 0
    ICON="${ICON_OF[$1 ${2:-}]:-${ICON_OF[$1 -]:- }} "
}
# The same for a file, by its whole name or else its ending
file_icon() { # its path, with a / at the end for a folder
    local name=${1##*/}
    if [ -z "$name" ]; then icon file /
    elif [ -n "${ICON_OF[file $name]:-}" ]; then icon file "$name"
    elif [[ $name == *.* && -n ${ICON_OF[file .${name##*.}]:-} ]]; then icon file ".${name##*.}"
    else icon file '*'; fi
}
