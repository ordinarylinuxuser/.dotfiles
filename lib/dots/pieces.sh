# The pieces: reading the list, guessing which suit this machine, and the menu.
# Read by bin/dots. Changes nothing itself: lib/dots/change.sh does that.
# shellcheck shell=bash

# Where the guesses look, so that a test can show them another machine
SYSTEM=${DOTS_TEST_SYSTEM:-}
declare -A ABOUT SUITS SCREEN FOUND ALWAYS SUGGESTED REASON
PIECES=() OFFERED=() MACHINE=

# One line for each piece, from home/.chezmoidata/pieces.toml, read by chezmoi
load_pieces() {
    local name about suits screen found always
    PIECES=()
    cm execute-template '{{ range $name, $p := .piece }}{{ $name }}|{{ $p.about }}|{{ get $p "suits" | default list | join " " }}|{{ get $p "screen" | default false }}|{{ get $p "found" | default "" }}|{{ get $p "always" | default false }}
{{ end }}' < /dev/null > "$WORK/pieces" || fail "the list of pieces cannot be read; nothing was changed"
    while IFS='|' read -r name about suits screen found always; do
        PIECES+=("$name")
        ABOUT[$name]=$about SUITS[$name]=$suits SCREEN[$name]=$screen FOUND[$name]=$found ALWAYS[$name]=$always
    done < "$WORK/pieces"
    [ ${#PIECES[@]} -gt 0 ] || fail "the list of pieces cannot be read; nothing was changed"
}

# The pieces chosen on this machine before
saved_pieces() {
    [ -f "$CONFIG" ] || return 0
    cm execute-template '{{ range (get . "pieces" | default list) }}{{ . }}
{{ end }}' < /dev/null
}
read_saved() { # into the list saved
    saved_pieces > "$WORK/saved" || fail "the saved choice of pieces cannot be read, so nothing was changed: $CONFIG"
    mapfile -t saved < "$WORK/saved"
}

# Whether a desktop can start here. Not asked of this session, which over SSH has none.
has_screen() {
    local folder
    for folder in wayland-sessions xsessions; do
        [ -z "$(find "$SYSTEM/usr/share/$folder" -name '*.desktop' -print -quit 2>/dev/null)" ] || return 0
    done
    return 1
}

machine_kind() {
    if systemd-detect-virt --vm --quiet 2>/dev/null; then echo vm; return; fi
    # The numbers a firmware gives to a case that is carried around
    case $(cat "$SYSTEM/sys/class/dmi/id/chassis_type" 2>/dev/null) in 8 | 9 | 10 | 14 | 30 | 31 | 32) echo laptop; return ;; esac
    if has_screen; then echo desktop; else echo server; fi
}

# For each piece that can be offered here: whether it is suggested, and why. The pieces chosen
# before are named, since an answer of the owner counts for more than any guess.
guess() {
    local name kind screen=yes found chosen=" $* "
    kind=$(machine_kind)
    has_screen || screen=no
    case $kind in vm) MACHINE="a virtual machine" ;; *) MACHINE="a $kind" ;; esac
    [ $screen = yes ] || MACHINE+=" without a screen"
    OFFERED=() SUGGESTED=() REASON=()
    for name in "${PIECES[@]}"; do
        [ "${ALWAYS[$name]}" = false ] || continue
        if [ "${SCREEN[$name]}" = true ] && [ $screen = no ]; then
            [[ $chosen == *" $name "* ]] || continue
            OFFERED+=("$name")
            REASON[$name]="chosen before"
            continue
        fi
        OFFERED+=("$name")
        found=${FOUND[$name]}
        if [[ " ${SUITS[$name]} " != *" $kind "* ]]; then
            REASON[$name]="not usual here"
        elif [ -z "$found" ]; then
            SUGGESTED[$name]=yes REASON[$name]="suits it"
        elif command -v "$found" >/dev/null || [ -x "$SYSTEM$found" ]; then
            SUGGESTED[$name]=yes REASON[$name]="$(basename "$found") is here"
        else
            REASON[$name]="$(basename "$found") is not here"
        fi
    done
}

# Asks for the pieces, starting from the names given, and prints the names chosen. The
# questions go to the terminal, since what is printed is the answer.
choose_pieces() {
    local name labels=() ticked=() line answer i rows
    local -A on=()
    for name in "$@"; do on[$name]=yes; done
    if pretty; then
        for name in "${OFFERED[@]}"; do
            line=$(printf '%-13s %s (%s)' "$name" "${ABOUT[$name]}" "${REASON[$name]}")
            line=${line//,/;} # gum splits what is ticked at each comma
            labels+=("$line")
            [ -z "${on[$name]-}" ] || ticked+=("$line")
        done
        # In a low window gum would draw its first lines out of sight
        rows=$(stty size < /dev/tty) && rows=$((${rows% *} - 6)) || rows=18
        [ "$rows" -le 20 ] || rows=20
        [ "$rows" -ge 3 ] || rows=3
        answer=$(IFS=,; choose_with_gum --no-limit --height "$rows" --header "x ticks a piece, Enter goes on, Esc stops" \
            --selected "${ticked[*]-}" -- "${labels[@]}") || return 1
        while read -r name _; do [ -z "$name" ] || echo "$name"; done <<< "$answer"
        return 0
    fi
    while true; do
        {
            echo
            for i in "${!OFFERED[@]}"; do
                name=${OFFERED[$i]}
                if [ -n "${on[$name]-}" ]; then line=x; else line=' '; fi
                printf '  [%s] %2d %-13s %s (%s)\n' "$line" "$((i + 1))" "$name" "${ABOUT[$name]}" "${REASON[$name]}"
            done
            printf '\nNumbers to turn on or off, Enter to go on, q to stop: '
        } > /dev/tty
        read -r answer < /dev/tty || return 1
        case $answer in '') break ;; q) return 1 ;; esac
        for i in ${answer//[!0-9 ]/ }; do
            i=$((10#$i))
            if [ $i -lt 1 ] || [ $i -gt ${#OFFERED[@]} ]; then echo "No piece has the number $i." > /dev/tty; continue; fi
            name=${OFFERED[$((i - 1))]}
            if [ -n "${on[$name]-}" ]; then on[$name]=; else on[$name]=yes; fi
        done
    done
    for name in "${OFFERED[@]}"; do [ -z "${on[$name]-}" ] || echo "$name"; done
}

menu() {
    local name saved=() chosen
    can_ask || fail "the menu needs a terminal. To put saved choices in place without one: dots apply --unattended"
    load_pieces
    read_saved
    guess "${saved[@]}"
    echo "This looks like $MACHINE."
    show_behind 5
    for name in "${saved[@]}"; do [ -n "${ABOUT[$name]-}" ] || echo "$name is not a piece any more, so it counts as turned off."; done
    ready_to_change
    if [ ! -f "$CONFIG" ]; then
        for name in "${OFFERED[@]}"; do [ -z "${SUGGESTED[$name]-}" ] || saved+=("$name"); done
        echo "The pieces that suit it are ticked. Change what you like: nothing happens before you say yes."
    fi
    chosen=$(choose_pieces "${saved[@]}") || { echo "Stopped. Nothing was changed."; return 1; }
    [ -n "$chosen" ] || fail "no piece was chosen, so nothing was changed"
    mapfile -t saved <<< "$chosen"
    put_in_place "${saved[@]}"
}

apply_again() {
    local saved=() name
    [ -f "$CONFIG" ] || fail "no pieces were chosen on this machine yet. Run dots first."
    can_ask || [ "$UNATTENDED" = yes ] || fail "there is no terminal to ask at. To skip what needs an answer: dots apply --unattended"
    load_pieces
    read_saved
    [ ${#saved[@]} -gt 0 ] || fail "the saved choice of pieces is empty, so nothing was changed: $CONFIG"
    for name in "${saved[@]}"; do
        [ -n "${ABOUT[$name]-}" ] || fail "no piece is called $name, so nothing was changed. The choices are in $CONFIG"
    done
    show_behind
    ready_to_change
    put_in_place "${saved[@]}"
}
