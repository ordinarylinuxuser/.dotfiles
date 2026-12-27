# dots run: the helper scripts, what each does, and why one cannot work here (DOT-15). A helper says all
# that itself, at its top, as scripts/helper-base.sh has it. Read by bin/dots.
# shellcheck shell=bash

run_helper() { # its name and what it is to get, or nothing for the list
    local want=${1-} number='' name file about why code=0
    list_helpers
    [ -s "$WORK/helpers" ] || fail "there are no helper scripts in $(tilde "$CHECKOUT/scripts")"
    if [ -z "$want" ]; then
        if ! can_ask; then helper_rows plain; return; fi
        if pretty; then
            tell_of_helpers
            helper_rows > "$WORK/helper-rows" || no_room
            # shellcheck disable=SC2016 # for the shell that fzf starts
            number=$(list_with_fzf helpers --track --list-label ' Your helpers ' --footer " ${TURN}Enter$PLAIN run it   ${TURN}Esc$PLAIN close" \
                --preview 'cat "$DOTS_WORK/helper-about/"{1}' < "$WORK/helper-rows") || return 0
            number=${number%%$'\t'*}
        else
            { helper_rows plain; echo; } > /dev/tty
            ask_number "$(count helpers)" 'Number to run' || return 0
        fi
        IFS=$'\t' read -r name file about why < <(sed -n "${number}p" "$WORK/helpers")
    else
        shift
        find_helper "$want"
    fi
    [ -z "$why" ] || fail "$name cannot work here: $why"
    # With the terminal that dots has, and the end that the helper has
    "$file" "$@" || code=$?
    return $code
}

# By its whole name, or by a part that only one has
find_helper() {
    local line
    line=$(awk -F '\t' -v want="${1%.sh}" '
        $1 == want { whole = $0 }
        index($1, want) { part = $0; parts++ }
        index($1, want) { all = all " " $1 }
        END { if (whole != "") print whole; else if (parts == 1) print part; else if (parts > 1) print "\t" all }' "$WORK/helpers")
    [[ $line != $'\t'* ]] || fail "more than one helper has '$(clean "$1")' in its name:${line#$'\t'}"
    [ -n "$line" ] || fail "there is no helper '$(clean "$1")'. Those there are: $(cut -f 1 "$WORK/helpers" | paste -sd ' ')"
    IFS=$'\t' read -r name file about why <<< "$line"
}

# The list helpers has a line for each: its name, its file, what it does, and why it cannot work here, or
# nothing. Those that can come first.
list_helpers() {
    local file name about needs private one why
    empty helpers helpers-off
    for file in "$CHECKOUT"/scripts/*.sh; do
        [ -f "$file" ] && [ -x "$file" ] || continue
        about=$(helper_says about "$file")
        [ -n "$about" ] || continue
        name=${file##*/} name=${name%.sh} why=
        needs=$(helper_says needs "$file") private=$(helper_says private "$file")
        for one in $needs; do
            command -v "${one%%=*}" > /dev/null || why+="${why:+, }no ${one%%=*}, from the package ${one#*=}"
        done
        for one in ${private#* }; do
            has_private "${private%% *}" "$one" || why+="${why:+, }no $one in ~/.dotfiles-private/${private%% *}"
        done
        note "helpers${why:+-off}" "$name"$'\t'"$file"$'\t'"$(clean "$about")"$'\t'"$why"
    done
    cat "$WORK/helpers-off" >> "$WORK/helpers" || no_room
}
# What stands beside each row, by its number. It is read from the top of the helper, and none of them runs.
tell_of_helpers() {
    local name file about why number=0
    mkdir -p "$WORK/helper-about" || no_room
    while IFS=$'\t' read -r name file about why; do
        number=$((number + 1))
        {
            [ -z "$why" ] || printf '%s! It cannot work here:%s %s\n\n' "$WARN" "$PLAIN" "$why"
            (source "$CHECKOUT/scripts/helper-base.sh" && explain "$file") | readable
        } > "$WORK/helper-about/$number" || no_room
    done < "$WORK/helpers"
}
helper_says() { # which line of its top, and the file
    sed -nE "/^#/!q; s/^# $1: //p" "$2" | head -n 1
}

helper_rows() { # plain, or for fzf with its number first
    local name file about why number=0 width=0 sign
    while IFS=$'\t' read -r name _; do [ ${#name} -le $width ] || width=${#name}; done < "$WORK/helpers"
    while IFS=$'\t' read -r name file about why; do
        number=$((number + 1))
        if [ "${1:-}" = plain ]; then
            printf '%3d  %-*s  %s\n' $number $width "$name" "$about"
            [ -z "$why" ] || printf '%*s! %s\n' $((width + 7)) '' "$why"
            continue
        fi
        [ -n "$why" ] && sign="$WARN!$PLAIN" || sign="$GOOD●$PLAIN"
        printf '%s\thelper\t%s %-*s  %s\n' $number "$sign" $width "$name" "$FAINT$about$PLAIN"
    done < "$WORK/helpers"
}
