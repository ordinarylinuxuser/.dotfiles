# The pieces: reading the list, guessing which suit this machine, and the menu.
# Read by bin/dots. Changes nothing itself: lib/dots/change.sh does that.
# shellcheck shell=bash

# Where the guesses look, so that a test can show them another machine
SYSTEM=${DOTS_TEST_SYSTEM:-}
declare -A ABOUT SUITS SCREEN FOUND ALWAYS FILES NEEDS WAS_IN RESTART RESTART_OFF SUGGESTED REASON NEW UNDER
PIECES=() OFFERED=() MACHINE=
# The pieces the owner has been asked about before, and those to note as such, each name between
# spaces
ASKED=' ' ASKED_NOW=' '

# One line for each piece, from the files in home/.chezmoidata, read by chezmoi
load_pieces() { read_pieces || fail "the list of pieces cannot be read; nothing was changed"; }
# Those that are on here, as the list on, for a command that needs a machine that is set up
read_on() {
    [ -n "$(saved_pieces)" ] || fail "no pieces were chosen on this machine yet. Run dots first"
    load_pieces
    pieces_on > "$WORK/on" || fail "chezmoi cannot read the choice of pieces"
}
read_pieces() {
    local name about suits screen found always files needs was_in restart restart_off
    PIECES=()
    cm execute-template '{{ range $name, $p := .piece }}{{ $name }}|{{ $p.about }}|{{ get $p "suits" | default list | join " " }}|{{ get $p "screen" | default false }}|{{ get $p "found" | default "" }}|{{ get $p "always" | default false }}|{{ $p.files | join " " }}|{{ get $p "needs_piece" | default "" }}|{{ get $p "was_in" | default "" }}|{{ get $p "restart" | default "" }}|{{ get $p "restart_off" | default "" }}
{{ end }}{{ range $name, $p := .piece }}{{ range $what, $package := (get $p "programs" | default dict) }}+program|{{ $name }}|needed|{{ $what }}|{{ $package }}
{{ end }}{{ range $what, $package := (get $p "better_with" | default dict) }}+program|{{ $name }}|useful|{{ $what }}|{{ $package }}
{{ end }}{{ range (get $p "local" | default list) }}+local|{{ $name }}|{{ . }}
{{ end }}{{ with get $p "try" | default "" }}+try|{{ $name }}|{{ . | replace "|" "¦" }}
{{ end }}{{ with get $p "addons" | default "" }}+addons|{{ $name }}|{{ . }}
{{ end }}+idea|{{ $name }}|{{ get $p "advised" }}|{{ get $p "chosen" }}|{{ get $p "change" }}|{{ get $p "gain" }}|{{ get $p "cost" }}|{{ get $p "keys" }}
{{ range $file, $values := (get $p "private" | default dict) }}+private|{{ $name }}|{{ $file }}|{{ $values }}
{{ end }}{{ end }}' < /dev/null > "$WORK/pieces" || return 1
    empty all-programs private tries local-files ideas addon-locks
    while IFS='|' read -r name about suits screen found always files needs was_in restart restart_off; do
        # The lists for programs.sh, read here too since each start of chezmoi takes a while
        case $name in
            +program) note all-programs "$about|$suits|$screen|$found"; continue ;;
            # Its bars were changed for the way here, since they part the fields
            +try) note tries "$about|${suits//¦/|}"; continue ;;
            +local) note local-files "$about|$suits"; continue ;;
            +addons) note addon-locks "$about|$suits"; continue ;;
            +idea) note ideas "$about|$suits|$screen|$found|$always|$files|$needs"; continue ;;
            +private) note private "$about|$suits|$screen"; continue ;;
        esac
        PIECES+=("$name")
        ABOUT[$name]=$about SUITS[$name]=$suits SCREEN[$name]=$screen FOUND[$name]=$found ALWAYS[$name]=$always FILES[$name]=$files
        NEEDS[$name]=$needs WAS_IN[$name]=$was_in RESTART[$name]=$restart RESTART_OFF[$name]=$restart_off
    done < "$WORK/pieces"
    [ ${#PIECES[@]} -gt 0 ]
}

# The pieces chosen on this machine before
saved_pieces() {
    [ -f "$CONFIG" ] || return 0
    cm execute-template '{{ range (get . "pieces" | default list) }}{{ . }}
{{ end }}' < /dev/null
}
# The pieces that are on here: the ones chosen, and those that were a part of one of them. The
# template pieces-on decides, as it does for .chezmoiignore.
pieces_on() {
    local chosen
    chosen=$(saved_pieces) || return 1
    [ -n "$chosen" ] || return 0
    cm execute-template '{{ $on := includeTemplate "pieces-on" . | fromJson }}{{ range $name, $p := .piece }}{{ if and (has $name $on) (not (get $p "always")) }}{{ $name }}
{{ end }}{{ end }}' < /dev/null
}
# Into the lists saved and gone: the pieces that are on, and the names that no piece has any more
read_saved() {
    local name
    saved_pieces > "$WORK/chosen" && pieces_on > "$WORK/saved" &&
        cm execute-template '{{ if hasKey . "asked" }}known{{ range .asked }}
{{ . }}{{ end }}{{ end }}' < /dev/null > "$WORK/asked-before" || fail "the saved choice of pieces cannot be read, so nothing was changed: $CONFIG"
    mapfile -t saved < "$WORK/saved"
    gone=()
    while IFS= read -r name; do [ -n "${ABOUT[$name]-}" ] || gone+=("$name"); done < "$WORK/chosen"
    ASKED=' '
    if [ -s "$WORK/asked-before" ]; then
        while IFS= read -r name || [ -n "$name" ]; do [ "$name" = known ] || ASKED+="$name "; done < "$WORK/asked-before"
    elif [ -f "$CONFIG" ]; then
        # A config from before this was noted: only what has come apart since is new to it
        for name in "${PIECES[@]}"; do [ -n "${WAS_IN[$name]}" ] || [ "${ALWAYS[$name]}" = true ] || ASKED+="$name "; done
    fi
    ASKED_NOW=$ASKED
    for name in "${saved[@]}"; do note_asked "$name"; done
}
note_asked() { [[ $ASKED_NOW == *" $1 "* ]] || ASKED_NOW+="$1 "; }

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
    local name kind screen=yes found chosen=" $* " later=()
    kind=$(machine_kind)
    has_screen || screen=no
    case $kind in vm) MACHINE="a virtual machine" ;; *) MACHINE="a $kind" ;; esac
    [ $screen = yes ] || MACHINE+=" without a screen"
    OFFERED=() SUGGESTED=() REASON=() NEW=()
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
        elif is_there "$found"; then
            SUGGESTED[$name]=yes REASON[$name]="${found##*/} found"
        else
            REASON[$name]="no ${found##*/}"
        fi
    done
    order_as_tree
    # On a machine that was set up before, a piece it has not been asked about comes first, or
    # first under the one it needs. One
    # that was a part of another is no news: the owner was asked about that one.
    [ -s "$WORK/chosen" ] || return 0
    for name in "${OFFERED[@]}"; do
        if [[ -z ${WAS_IN[$name]} && $ASKED != *" $name "* && $chosen != *" $name "* ]]; then NEW[$name]=yes; else later+=("$name"); fi
    done
    [ ${#NEW[@]} -gt 0 ] || return 0
    found=("${OFFERED[@]}") OFFERED=()
    for name in "${found[@]}"; do [ -z "${NEW[$name]-}" ] || { OFFERED+=("$name"); REASON[$name]=new; }; done
    OFFERED+=("${later[@]}")
    order_as_tree
}
# Each piece under the one it needs, when that one is offered too
order_as_tree() {
    local name under order=() offered=" ${OFFERED[*]} "
    UNDER=()
    for name in "${OFFERED[@]}"; do [ -z "${NEEDS[$name]}" ] || [[ $offered != *" ${NEEDS[$name]} "* ]] || UNDER[$name]=${NEEDS[$name]}; done
    for name in "${OFFERED[@]}"; do
        [ -z "${UNDER[$name]-}" ] || continue
        order+=("$name")
        for under in "${OFFERED[@]}"; do [ "${UNDER[$under]-}" != "$name" ] || order+=("$under"); done
    done
    # None is ever lost: one that found no place comes last
    for name in "${OFFERED[@]}"; do [[ " ${order[*]} " == *" $name "* ]] || order+=("$name"); done
    OFFERED=("${order[@]}")
}
# The new pieces, for a run without the menu
say_new() {
    local name
    empty new-pieces
    for name in "${OFFERED[@]}"; do [ -z "${NEW[$name]-}" ] || note new-pieces "$name: ${ABOUT[$name]}"; done
    say_list "New in the shared setup, and off here. To choose, run dots:" "$WORK/new-pieces"
}

# Whether the piece it needs is not among the ones given
lacks_piece() { # the piece, then those that are on
    [ -n "${NEEDS[$1]-}" ] && [[ " ${*:2} " != *" ${NEEDS[$1]} "* ]]
}
# What a piece that is on needs from one that is off, one line for each that is off
unmet() {
    local name
    local -A by=()
    for name in "$@"; do ! lacks_piece "$name" "$@" || by[${NEEDS[$name]}]+="${by[${NEEDS[$name]}]:+, }$name"; done
    for name in "${!by[@]}"; do echo "$name is off, but needed by ${by[$name]}" || return 1; done
}

# Asks for the pieces, starting from the names given, and prints the names chosen. The
# questions go to the terminal, since what is printed is the answer.
choose_pieces() {
    local name answer i chosen=" $* "
    local -a turned
    empty tree
    for name in "${OFFERED[@]}"; do
        [[ $chosen == *" $name "* ]] && i=yes || i=no
        note tree "$name|${UNDER[$name]-}|$i|${TROUBLE[$name]-}|${ABOUT[$name]}|${REASON[$name]}|${NEW[$name]-}"
    done
    if pretty; then
        list_pieces || return 1
        tree_chosen
        return
    fi
    while true; do
        { echo; tree_rows plain; printf '\nNumbers to turn on or off, Enter to go on, q to stop: '; } > /dev/tty
        read_answer || return 1
        case $answer in '') break ;; q) return 1 ;; esac
        turned=()
        for i in ${answer//[!0-9 ]/ }; do
            i=$((10#$i))
            if [ $i -lt 1 ] || [ $i -gt ${#OFFERED[@]} ]; then echo "No piece has the number $i." > /dev/tty; continue; fi
            turned+=($((i - 1)))
        done
        [ ${#turned[@]} = 0 ] || tree_turn "${turned[@]}" || no_room
    done
    tree_chosen
}

menu() {
    local name saved=() gone=() chosen
    can_ask || fail "the menu needs a terminal. To put saved choices in place without one: dots apply --unattended"
    load_pieces
    read_saved
    guess "${saved[@]}"
    # Asked here once, and not in each subshell
    pretty || echo "This looks like $MACHINE."
    show_behind 5
    for name in "${gone[@]}"; do echo "$name is not a piece any more, so it counts as turned off."; done
    ready_to_change
    load_programs || fail "cannot tell which programs are here; nothing was changed"
    pretty || say_unsure "${OFFERED[@]}"
    if [ ! -s "$WORK/chosen" ]; then
        for name in "${OFFERED[@]}"; do [ -z "${SUGGESTED[$name]-}" ] || saved+=("$name"); done
        pretty || echo "The pieces that suit it are ticked. Change what you like: nothing happens before you say yes."
    fi
    chosen=$(choose_pieces "${saved[@]}") || { echo "Stopped. Nothing was changed."; return 1; }
    [ -n "$chosen" ] || fail "no piece was chosen, so nothing was changed"
    mapfile -t saved <<< "$chosen"
    for name in "${OFFERED[@]}"; do note_asked "$name"; done
    put_in_place "${saved[@]}"
}

apply_again() {
    local saved=() gone=() name code=0
    [ -f "$CONFIG" ] || fail "no pieces were chosen on this machine yet. Run dots first."
    can_ask || [ "$UNATTENDED" = yes ] || fail "there is no terminal to ask at. To skip what needs an answer: dots apply --unattended"
    load_pieces
    read_saved
    [ -s "$WORK/chosen" ] || fail "the saved choice of pieces is empty, so nothing was changed: $CONFIG"
    # A name that was a piece once is a retired one. Any other is a slip of the pen.
    for name in "${gone[@]}"; do
        [[ -s $WORK/asked-before && $ASKED == *" $name "* ]] || fail "no piece is called $name, so nothing was changed. The choices are in $CONFIG"
        echo "$name is not a piece any more, so it counts as turned off."
    done
    [ ${#saved[@]} -gt 0 ] || fail "none of the pieces chosen here is left, so nothing was changed. Run dots to choose."
    guess "${saved[@]}"
    [ -n "$NEWEST" ] || [ $ASKED_ALREADY = yes ] || show_behind
    ready_to_change
    put_in_place "${saved[@]}" || code=$?
    say_new
    return $code
}
