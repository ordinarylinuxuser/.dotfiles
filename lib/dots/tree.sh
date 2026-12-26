# The pieces as a tree: a piece stands under the one it needs. Read by bin/dots, and by list.sh
# when fzf runs it.
# shellcheck shell=bash

# The list tree has a line for each piece: its name, the piece it stands under, yes or no for on,
# why it cannot work as it is, what it is for, a remark, and new when the owner was not asked
# about it before.

# Why a piece cannot work: the one it stands under is off, or else what it lacks. Reads is_on.
tree_trouble() { # on, the piece it stands under, and what it lacks
    trouble=
    [ "$1" = yes ] || return 0
    if [ -n "$2" ] && [ "${is_on[$2]}" != yes ]; then trouble="needs $2"; else trouble=$3; fi
    # Many of them do not fit beside a piece, and what it lacks is named where there is room
    [[ $trouble != *,*,* ]] || { trouble=${trouble//[!,]/}; trouble="lacks $((${#trouble} + 1)) programs"; }
}

# Each piece as a row. For fzf the name comes first, and for the plain menu its number.
tree_rows() {
    local name up on trouble about remark new glyph sign note number=0 line next
    local -A is_on=()
    local -a lines=()
    mapfile -t lines < "$WORK/tree"
    for line in "${lines[@]}"; do IFS='|' read -r name up on _ <<< "$line"; is_on[$name]=$on; done
    for line in "${lines[@]}"; do
        number=$((number + 1)) glyph='' next=''
        IFS='|' read -r name up on trouble about remark new <<< "$line"
        if [ -n "$up" ]; then
            IFS='|' read -r _ next _ <<< "${lines[number]-}"
            if [ "$next" = "$up" ]; then glyph='├ '; else glyph='└ '; fi
        fi
        tree_trouble "$on" "$up" "$trouble"
        [ -z "$new" ] || remark=new
        if [ "${1:-}" = plain ]; then
            [ "$on" = yes ] && sign=x || sign=' '
            printf '  [%s] %2d %s%*s %s (%s)\n' "$sign" "$number" "$glyph" $((-(14 - ${#glyph}))) "$name" "$about" "$remark"
            # On a line of its own, since both do not fit in 80 columns
            [ -z "$trouble" ] || printf '%25s! %s\n' '' "$trouble"
            continue
        fi
        note=$FAINT$about$PLAIN
        if [ -n "$trouble" ]; then sign="$WARN!$PLAIN" note="$WARN$trouble$PLAIN  $note"
        elif [ "$on" = yes ]; then sign="$GOOD✓$PLAIN"
        else sign=' '; [ -z "$remark" ] || [ -n "$new" ] || note+="$FAINT ($remark)$PLAIN"; fi
        [ -z "$new" ] || note="${TURN}new$PLAIN  $note"
        icon piece "$name"
        printf '%s\tpiece\t%s %s%s%s%s%*s %s\n' "$name" "$sign" "$FAINT" "$glyph" "$PLAIN" "$ICON" $((-(14 - ${#glyph}))) "$name" "$note"
    done
}

# Turns the pieces with these numbers on or off, counted from 0, each from what it was before.
# The one that a piece stands under comes along when it is turned on, unless it was named too.
# Without a number: all of them on, or off when they all are.
tree_turn() {
    local line name up on rest row=0 all=no with=' '
    local -a lines=()
    local -A turned=()
    mapfile -t lines < "$WORK/tree" && [ ${#lines[@]} -gt 0 ] || return 1
    for row in "$@"; do
        turned[$row]=yes
        IFS='|' read -r _ up on _ <<< "${lines[row]-}"
        [ "$on" = yes ] || with+="$up "
    done
    if [ $# = 0 ]; then
        for line in "${lines[@]}"; do IFS='|' read -r _ _ on _ <<< "$line"; [ "$on" = yes ] || all=yes; done
    fi
    for row in "${!lines[@]}"; do
        IFS='|' read -r name up on rest <<< "${lines[row]}"
        if [ $# = 0 ]; then on=$all
        elif [ -n "${turned[$row]-}" ]; then [ "$on" = yes ] && on=no || on=yes
        elif [[ $with == *" $name "* ]]; then on=yes; fi
        printf '%s|%s|%s|%s\n' "$name" "$up" "$on" "$rest" || return 1
    done > "$WORK/tree.new" && mv -- "$WORK/tree.new" "$WORK/tree"
}

# How many are on, how many of those cannot work, and how many are new
tree_count() {
    local name up on trouble new ons=0 not=0 news=0
    local -A is_on=()
    while IFS='|' read -r name _ on _; do is_on[$name]=$on; done < "$WORK/tree"
    while IFS='|' read -r name up on trouble _ _ new; do
        [ -z "$new" ] || news=$((news + 1))
        [ "$on" = yes ] || continue
        ons=$((ons + 1))
        tree_trouble "$on" "$up" "$trouble"
        [ -z "$trouble" ] || not=$((not + 1))
    done < "$WORK/tree"
    printf ' %s✓ %s on%s ' "$GOOD" "$ons" "$PLAIN"
    [ $not = 0 ] || printf ' %s!%s %s not ready ' "$WARN" "$PLAIN" "$not"
    [ $news = 0 ] || printf ' %s%s new%s ' "$TURN" "$news" "$PLAIN"
}

tree_chosen() {
    local name on
    while IFS='|' read -r name _ on _; do [ "$on" != yes ] || echo "$name"; done < "$WORK/tree"
}
