# What every part of dots uses: chezmoi, the terminal, and the places of private files.
# Read by bin/dots.
# shellcheck shell=bash

# A program that fails must never look like an answer, such as no files or no difference. So what
# a program prints goes to a file under $WORK or into a variable, with its exit code checked, and
# never straight into a loop, where the exit code is lost (ERR-023).

UNATTENDED=no
CHANGING=no

# chezmoi, always with our own config and record, never the ones it would look for by itself
cm() {
    local config=$CONFIG record=$RECORD
    [ -f "$config" ] || config=/dev/null
    # Looking makes no record. Only a change does, and that one has to be kept.
    [ -s "$record" ] || [ "$CHANGING" = yes ] || record=$WORK/record.db
    chezmoi --source "$REPO" --config "$config" --config-format toml --persistent-state "$record" \
        --cache "$WORK/cache" --no-pager "$@"
}

can_ask() { [ "$UNATTENDED" = no ] && [ -t 0 ] && [ -t 1 ]; }

# A name as it may be printed
clean() { printf '%s' "${1//[[:cntrl:]]/?}"; }

# A title, and the lines of a file, unless it is empty. A name can hold anything, so what could
# move the cursor or change a colour is shown as a question mark.
say_list() {
    local line
    [ -s "$2" ] || return 0
    echo "${BOLD-}$1${PLAIN-}"
    while IFS= read -r line; do printf '  %s\n' "${line//[[:cntrl:]]/?}"; done < "$2"
    echo
}

listed() { # whether a line is in a list under $WORK
    local line
    while IFS= read -r line; do [ "$line" != "$1" ] || return 0; done < "$WORK/$2"
    return 1
}
count() {
    local lines
    mapfile -t lines < "$WORK/$1" && echo "${#lines[@]}"
}

# Keys pressed before a question is there must not answer it
forget_typed() { while read -rsn 1000 -t 0.05 _ < /dev/tty; do :; done; }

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

# Whether a place for private files is really inside a git checkout, which can be public. An
# answer of git that is not clear counts as inside.
inside_a_checkout() {
    local place parent answer
    for place in "$LOCAL" "$CONFIG" "$RECORD" "$BACKUPS"; do
        parent=$(readlink -m "$place")
        while [ ! -d "$parent" ]; do parent=$(dirname "$parent"); done
        answer=$(LC_ALL=C git -C "$parent" rev-parse --is-inside-work-tree 2>&1)
        if [[ $answer != *"not a git repository"* ]]; then
            echo "${place/#"$HOME"/\~} is really inside a git checkout, at $(readlink -m "$place")."
            return 0
        fi
    done
    return 1
}
