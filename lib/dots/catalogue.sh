# dots list: every piece, with its state here and what the owner decided about it, and config on
# this machine that no piece has. That is found by name, and nothing in it is read (DOT-17).
# Read by bin/dots.
# shellcheck shell=bash

# The list catalogue has a line for each row: its kind, its name, and what to show. The kinds:
# piece, found for config worth a piece, rest for all the other names, and - for a heading. What
# stands beside a row is in the folder about, by its number.
catalogue() { # a piece, or none for all
    local line number=0 kind name
    [ $# -le 1 ] || misused "dots list takes one piece"
    load_pieces
    load_programs || fail "could not tell which programs are here"
    catalogue_pieces
    if [ $# = 1 ]; then
        while IFS=$'\t' read -r kind name _; do
            number=$((number + 1))
            [ "$kind $name" != "piece $1" ] || { cat "$WORK/about/$number"; return; }
        done < "$WORK/catalogue"
        fail "there is no piece $(clean "$1"). To see them all: dots list"
    fi
    catalogue_found
    if can_ask && pretty; then
        line=$(awk -F '\t' '{ print NR "\t" $1 "\t" $3 }' "$WORK/catalogue" | list_with_fzf catalogue --track --id-nth 1 --header "$(catalogue_signs)" --list-label ' Every piece ' \
            --footer " ${TURN}Enter$PLAIN open it   ${TURN}Esc$PLAIN close" --preview 'cat "$DOTS_WORK/about/"{1}') || return 0
        IFS=$'\t' read -r number _ <<< "$line"
        IFS=$'\t' read -r kind name _ < <(sed -n "${number}p" "$WORK/catalogue")
        case $kind in
            piece) menu && check_after ;;
            found) add_piece "$name" ;;
            rest) in_pages < "$WORK/about/$number" ;;
        esac
        return
    fi
    catalogue_signs
    echo
    echo
    cut -f 3 "$WORK/catalogue"
    printf '\nMore about one of them: dots list <piece>. To make a piece of what is in none: dots add <file or folder>\n'
}
catalogue_signs() { printf '%s' "$GOOD●$PLAIN on   $FAINT○$PLAIN off   $WARN!$PLAIN not ready"; }
catalogue_row() { note catalogue "$1"$'\t'"$2"$'\t'"$3"; } # what stands beside it is written by the caller

catalogue_pieces() {
    local name sign state word colour advised chosen change gain cost keys kind package need title at=0 on trouble width=0
    local -A ideas=()
    empty catalogue
    mkdir "$WORK/about" || no_room
    on=" $(pieces_on | tr '\n' ' ')" || fail "chezmoi cannot read the choice of pieces"
    # shellcheck disable=SC2086 # the names of the pieces
    not_ready $on > "$WORK/not-ready" || no_room
    while IFS='|' read -r name keys; do ideas[$name]=$keys; done < "$WORK/ideas"
    for name in "${PIECES[@]}"; do [ ${#name} -le $width ] || width=${#name}; done
    for name in "${PIECES[@]}"; do
        IFS='|' read -r advised chosen change gain cost keys <<< "${ideas[$name]-}"
        trouble=$(sed -n "s/^$name: //p" "$WORK/not-ready")
        if [ "${ALWAYS[$name]}" != true ] && [[ $on != *" $name "* ]]; then sign="$FAINT○$PLAIN" state=off
        elif [ -n "$trouble" ]; then sign="$WARN!$PLAIN" state="on, but not ready: $trouble"
        else sign="$GOOD●$PLAIN" state=on; fi
        case $chosen in keep) colour=$GOOD ;; drop) colour=$GOES ;; replace | redo) colour=$WARN ;; *) colour=$TURN ;; esac
        printf -v word '%-8s' "$chosen"
        printf -v title "%-${width}s" "$name"
        icon piece "$name"
        catalogue_row piece "$name" "$sign $ICON$title  $colour$word$PLAIN $FAINT${ABOUT[$name]}$PLAIN"
        at=$((at + 1))
        {
            printf '%s%s%s  %s\n\n  Here          %s\n  Suits         %s\n' "$BOLD" "$name" "$PLAIN" "${ABOUT[$name]}" "$state" "${SUITS[$name]:-every machine}"
            for kind in needed useful; do
                [ $kind = needed ] && title=Needs || title="Better with"
                while IFS='|' read -r need word package _ state _; do
                    [ "$need $word" = "$name $kind" ] || continue
                    case $state in there) sign="$GOOD✓$PLAIN" ;; unsure) sign="$WARN?$PLAIN" ;; *) sign="$GOES✗$PLAIN" ;; esac
                    printf '  %-13s %s %s\n' "$title" "$sign" "$package"
                    title=
                done < "$WORK/programs"
            done
            [ -z "${NEEDS[$name]}" ] || printf '  Stands under  %s\n' "${NEEDS[$name]}"
            printf '\n  %sChosen%s        %s%s%s\n' "$BOLD" "$PLAIN" "$colour" "$chosen" "$PLAIN"
            [ "$advised" = "$chosen" ] || printf '  Suggested     %s\n' "$advised"
            [ -z "$change" ] || printf '\n  %s\n\n  You gain      %s\n  It costs      %s\n  Keys          %s\n\n  %sNothing changes until an update shows it to you.%s\n' "$change" "$gain" "$cost" "$keys" "$FAINT" "$PLAIN"
        } > "$WORK/about/$at" || no_room
    done
}

# Config here that no piece has, by name: what is worth a piece, and the others together
catalogue_found() {
    local path what at others title
    find_config
    at=$(count catalogue)
    [ -s "$WORK/worth" ] || [ -s "$WORK/others" ] || return 0
    catalogue_row - - ""
    catalogue_row - - "${BOLD}Here, and in no piece$PLAIN  ${FAINT}by name only$PLAIN"
    printf 'Config on this machine that no piece has, so your other machines do not have it.\nIt was found by its name, and nothing in it was read.\n' > "$WORK/about/$((at + 1))" && cp -- "$WORK/about/$((at + 1))" "$WORK/about/$((at + 2))" || no_room
    at=$((at + 2))
    while IFS='|' read -r path what; do
        printf -v title '%-26s' "${path//$UNSAFE/?}"
        catalogue_row found "$path" "$TURN+$PLAIN $title $FAINT$what$PLAIN"
        at=$((at + 1))
        printf '%s~/%s%s\n%s\n\n  Enter makes a piece of it. You see all of it first, the private\n  check runs, and it goes the way of dots share. The same by its\n  name: dots add %q\n' "$BOLD" "${path//$UNSAFE/?}" "$PLAIN" "$what" "$path" > "$WORK/about/$at" || no_room
    done < "$WORK/worth"
    others=$(count others)
    [ "$others" != 0 ] || return 0
    catalogue_row rest rest "  $others more, mostly what programs keep for themselves"
    { printf 'To make a piece of one: dots add <file or folder>\n\n'; readable < "$WORK/others" | sed 's/^/  /'; } > "$WORK/about/$((at + 1))" || no_room
}
# Into worth, with what it is, and into others
find_config() {
    local path what
    local -A known=()
    empty worth others
    cm execute-template '{{ range $path, $what := .found }}{{ $path }}|{{ $what }}
{{ end }}' < /dev/null > "$WORK/known" && find_never || fail "the list of config to look for cannot be read"
    what_pieces_have
    while IFS='|' read -r path what; do
        known[$path]=1
        who_has "$path"
        if [ -e "$HOME/$path" ] && [ $OWNER = nobody ]; then note worth "$path|$what"; fi
    done < "$WORK/known"
    for path in "$HOME"/.config/* "$HOME"/.config/.[!.]* "$HOME"/.[!.]*; do look_at_name "${path#"$HOME"/}"; done
}
find_never() {
    cm execute-template '{{ range .found_never.names }}{{ . }}
{{ end }}' < /dev/null > "$WORK/never" && cm execute-template '{{ range .found_never.like }}{{ . }}
{{ end }}' < /dev/null > "$WORK/never-like" && [ -s "$WORK/never" ] && [ -s "$WORK/never-like" ] && mapfile -t NEVER < "$WORK/never" && mapfile -t NEVER_LIKE < "$WORK/never-like"
}
NEVER=() NEVER_LIKE=()
# Whether something is never shared, by where it is, or by the name of it or of a folder it is in
never_shared() {
    local asked=${1,,} name
    for name in "${NEVER[@]}"; do [[ $asked != "$name" && $asked != "$name"/* ]] || return 0; done
    for name in "${NEVER_LIKE[@]}"; do
        # shellcheck disable=SC2053 # a pattern
        [[ $asked != $name && $asked != */$name && $asked != $name/* && $asked != */$name/* ]] || return 0
    done
    return 1
}
look_at_name() { # a name in the home folder. A folder that a piece has a part of is looked into
    local path=$1 below
    { [ -e "$HOME/$path" ] || [ -L "$HOME/$path" ]; } && [ -z "${known[$path]-}" ] || return 0
    case $path in .config | .local | .cache | .Trash*) return 0 ;; esac
    [ ! "$HOME/$path" -ef "$CHECKOUT" ] || return 0
    who_has "$path"
    case $OWNER in
        nobody) note others "$path" ;;
        part) for below in "$HOME/$path"/* "$HOME/$path"/.[!.]*; do look_at_name "${below#"$HOME"/}"; done ;;
    esac
}
# The files and folders of every piece, also of one that is off, and what they were called before
what_pieces_have() {
    local name path
    HAVE=()
    for name in "${PIECES[@]}"; do for path in ${FILES[$name]}; do HAVE+=("$path"); done; done
    cm execute-template '{{ range .piece }}{{ range $old, $new := (get . "moved" | default dict) }}{{ $old }}
{{ end }}{{ end }}' < /dev/null > "$WORK/moved-names" || fail "the list of pieces cannot be read"
    while IFS= read -r path; do HAVE+=("$path"); done < "$WORK/moved-names"
}
HAVE=()
# Whether a piece has a file or folder, into OWNER: all, part, or nobody. private is for what is
# never shared.
who_has() {
    local path
    OWNER=private
    ! never_shared "$1" || return 0
    OWNER=all
    for path in "${HAVE[@]}"; do [[ $1 != "$path" && $1 != "$path"/* ]] || return 0; done
    OWNER=part
    for path in "${HAVE[@]}"; do [[ $path != "$1"/* ]] || return 0; done
    OWNER=nobody
}
