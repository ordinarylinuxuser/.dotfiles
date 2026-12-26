# dots theme: one look for the terminal, tmux, the editor, the file manager, and the lists (DOT-12).
# A look is a file of colours. dots fills a template for each program with those of the look in use, in
# ~/.local/share/dotfiles/look, where the settings of each program read them. The shared looks are in
# lib/dots/looks. Those added here, and the owner's own, are in ~/.config/dotfiles/local/looks, and the
# pick of this machine is in ~/.config/dotfiles/local/look. Read by bin/dots, and by list.sh when fzf
# runs it.
# shellcheck shell=bash

SHARED_LOOKS=${BASH_SOURCE[0]%/*}/looks
LOOK_FILES=${BASH_SOURCE[0]%/*}/look
LOOK_DIR=$HOME/.local/share/dotfiles/look
SCHEMES=https://github.com/tinted-theming/schemes
# Each program that follows the look: its template, its piece, what a person calls it, whether it has a
# look at once or once it is started again, and where it reads it when that is a folder of its own
FOLLOWS_LOOK='alacritty.toml|terminal|Alacritty|now
tmux.conf|sessions|tmux|now
fzf|search|the lists|now
nvim.json|editor|Neovim|later
konsole.colorscheme|konsole|Konsole and Yakuake|later|.local/share/konsole/Dots.colorscheme
superfile.toml|files|the file manager|later|.config/superfile/theme/dots.toml'

theme() {
    local name='' where
    local -a on=()
    case ${1:-},$# in
        ,0 | --add,1 | --add,2 | --own,2 | --update,1) ;;
        --own,1) misused "--own needs a name for your look" ;;
        -*) misused "dots theme does not take: $*" ;;
        *,1) name=$1 ;;
        *) misused "dots theme takes one name" ;;
    esac
    read_on
    mapfile -t on < "$WORK/on"
    case ${1:-} in
        --add) add_look "${2:-}" "${on[@]}"; return ;;
        --own) own_look "$2" "${on[@]}"; return ;;
        --update) update_looks "${on[@]}"; return ;;
    esac
    list_looks
    if [ -z "$name" ]; then
        if ! can_ask; then look_rows plain; return; fi
        name=$(pick_look looks ' Which look? ' "${TURN}Enter$PLAIN use it   ${TURN}Esc$PLAIN stop") || { echo "Nothing was changed."; return 0; }
    fi
    where=$(where_is "$name") || fail "there is no look '$(clean "$name")' here. The ones there are: dots theme. To get it from the collection: dots theme --add $(printf %q "$(clean "$name")")"
    is_whole "$where" || fail "the look $name cannot be used: $(tr '\n' ' ' < "$WORK/look-wrong")"
    use_look "$name" "${on[@]}"
    offer_to_all "$name"
}

is_look_name() { [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ && $1 != shared ]]; }
# Each look as a line of the list looks: its name, its title, whose it is, and its file. One of this
# machine wins over a shared one with its name.
list_looks() {
    local file name whose title
    empty looks
    for file in "$LOCAL"/looks/* "$SHARED_LOOKS"/*; do
        name=${file##*/} title=
        [ -f "$file" ] && is_look_name "$name" && ! grep -q "^$name|" "$WORK/looks" || continue
        case $file in "$SHARED_LOOKS"/*) whose=shared ;; *) whose=yours; ! grep -qs '^# From ' "$file" || whose=added ;; esac
        title=$(sed -n 's/^title[[:space:]]*//p' "$file" | head -n 1)
        title=${title//|/ }
        note looks "$name|${title//$UNSAFE/?}|$whose|$file"
    done
}
where_is() { awk -F '|' -v name="$1" '$1 == name { print $4; found = 1; exit } END { exit !found }' "$WORK/looks"; }
# The same for one name, without a look at all the others
file_of_look() {
    local file
    is_look_name "$1" || return 1
    for file in "$LOCAL/looks/$1" "$SHARED_LOOKS/$1"; do [ ! -f "$file" ] || { printf '%s' "$file"; return; }; done
    return 1
}
shared_look() { grep -v '^#' "$SHARED_LOOKS/shared" | head -n 1; }
# The one that this machine picked, or else the shared one
look_in_use() {
    local name=''
    [ ! -r "$LOCAL/look" ] || name=$(grep -vE '^[[:space:]]*(#|$)' "$LOCAL/look" | head -n 1)
    name=${name//[[:space:]]/}
    printf '%s' "${name:-$(shared_look)}"
}
# Why it is not, in the list look-wrong, and the colours that are hard to read in look-hard
is_whole() { # its file
    empty look-wrong look-hard
    [ -r "$1" ] && awk -v what=check -f "$LOOK_FILES/look.awk" "$1" 2>/dev/null > "$WORK/look-said" || { note look-wrong "it cannot be read"; return 1; }
    sed -n 's/^bad\t//p' "$WORK/look-said" | readable > "$WORK/look-wrong"
    sed -n 's/^hard\t//p' "$WORK/look-said" > "$WORK/look-hard"
    [ ! -s "$WORK/look-wrong" ]
}

look_rows() {
    local name title whose sign now
    now=$(look_in_use)
    while IFS='|' read -r name title whose _; do
        if [ "${1:-}" = plain ]; then
            [ "$name" = "$now" ] && sign='*' || sign=' '
            printf '  %s %-24s %-46s %s\n' "$sign" "$name" "$title" "$whose"
        else
            if [ "$name" = "$now" ]; then sign="$GOOD●$PLAIN"; else sign="$FAINT○$PLAIN"; fi
            printf '%s\t%s\t%s %-22s %s%s%s\n' "$name" "$whose" "$sign" "$name" "$FAINT" "$title" "$PLAIN"
        fi
    done < "$WORK/looks"
    [ "${1:-}" != plain ] || printf '\n  * is the one in use\n'
}
# Its name, from the list looks
pick_look() { # looks or schemes, the title, and what the keys do
    local answer number
    if pretty; then
        look_rows > "$WORK/look-rows" || no_room
        # shellcheck disable=SC2016 # for the shell that fzf starts
        # On the one in use
        number=$(awk -F '|' -v name="$(look_in_use)" '$1 == name { print NR }' "$WORK/looks")
        # shellcheck disable=SC2016
        answer=$(list_with_fzf "$1" --bind "load:pos(${number:-1})" --list-label "$2" --footer " $3" --preview 'bash "$DOTS_LIST" look-preview {1}' < "$WORK/look-rows") || return 1
        printf '%s' "${answer%%$'\t'*}"
        return
    fi
    { cut -d '|' -f 1,2 "$WORK/looks" | tr '|' ' ' | cat -n; printf '\nNumber of the look, Enter to stop: '; } > /dev/tty
    read_answer || return 1
    number=${answer//[!0-9]/}
    [ -n "$number" ] && sed -n "$((10#$number))s/|.*//p" "$WORK/looks" | grep .
}

# The look as it will be, drawn in its own colours on its own background
look_preview() { # its name
    local file title whose key value text='' width=${FZF_PREVIEW_COLUMNS:-60} length=0 line='' ground
    local -A of=()
    IFS='|' read -r _ title whose file < <(grep "^$1|" "$WORK/looks")
    printf '%s%s%s\n' "$BOLD" "$title" "$PLAIN"
    case $whose in shared) echo "Comes with the setup" ;; added) echo "Added on this machine" ;; yours) echo "Your own, on this machine" ;; *) echo "From the collection of Tinted Theming" ;; esac
    if [ "$whose" = collection ]; then
        file=$WORK/schemes/$(scheme_of "$1") && awk -v what=convert -f "$LOOK_FILES/look.awk" "$file" > "$WORK/previewed" 2>/dev/null
        file=$WORK/previewed
    fi
    if ! is_whole "$file"; then printf '\nIt cannot be used:\n'; sed 's/^/  /' "$WORK/look-wrong"; return; fi
    while read -r key value || [ -n "$key" ]; do
        value=${value%$'\r'}
        [[ $value =~ ^#([0-9A-Fa-f]{2})([0-9A-Fa-f]{2})([0-9A-Fa-f]{2})$ ]] && of[$key]="$((16#${BASH_REMATCH[1]}));$((16#${BASH_REMATCH[2]}));$((16#${BASH_REMATCH[3]}))"
    done < "$file"
    echo
    [ -n "$PLAIN" ] || { echo "Its colours cannot be shown here."; return; }
    ground=$'\e[48;2;'"${of[base]}m"
    dab() { line+=$'\e[38;2;'"${of[$1]}m$2"; length=$((length + ${#2})); }
    pill() { line+=$'\e[48;2;'"${of[$1]}m"$'\e[38;2;'"${of[$2]}m $3 $ground"; length=$((length + ${#3} + 2)); }
    drawn() { printf '%s  %s%*s%s\n' "$ground" "$line" $((width > length + 2 ? width - length - 2 : 0)) '' "$PLAIN"; line='' length=0; }
    drawn
    pill blue crust work; dab text ' '; pill mauve crust '1 edit'; dab text ' '; pill surface0 subtext1 '2 server'; drawn
    drawn
    dab green '➜ '; dab teal ' project '; dab blue 'git:('; dab red master; dab blue ') '; dab yellow '✗ '; dab green 'ls '; dab text '-a'; drawn
    dab blue 'docs  src  '; dab yellow 'README.md  '; dab green 'run.sh  '; dab text notes.txt; drawn
    drawn
    dab overlay2 '-- What each day has'; drawn
    dab mauve 'function '; dab blue 'total'; dab overlay2 '('; dab maroon 'days'; dab overlay2 ')'; drawn
    dab mauve '  local '; dab text 'sum '; dab sky '= '; dab peach '0'; drawn
    dab blue '  print'; dab overlay2 '('; dab green '"busy"'; dab overlay2 ')'; drawn
    dab mauve 'end'; drawn
    drawn
    dab green '+ comes   '; dab red '- goes   '; dab yellow '! look at this'; drawn
    drawn
    for key in red peach yellow green teal sky blue lavender mauve pink; do line+=$'\e[48;2;'"${of[$key]}m   $ground"; length=$((length + 3)); done
    drawn
    drawn
    [ ! -s "$WORK/look-hard" ] || { text=$(tr '\n' ' ' < "$WORK/look-hard"); printf '\n%s!%s Hard to read on this background: %s\n' "$WARN" "$PLAIN" "${text% }"; }
}

# Notes the pick, unless it is the shared one, which a machine without a pick follows
use_look() { # its name, and the pieces that are on
    local name=$1 pick=$LOCAL/look
    shift
    lock_home
    [ ! -d "$pick" ] || fail "~/.config/dotfiles/local/look is a folder, and dots notes the look in a file with that name. Move it, and try again"
    (umask 077 && mkdir -p "$LOCAL") || fail "cannot make ~/.config/dotfiles/local"
    if [ "$name" = "$(shared_look)" ] && [ ! -L "$pick" ]; then
        rm -f -- "${pick:?}" || fail "cannot change ~/.config/dotfiles/local/look"
    else
        printf '# The look of this machine, picked with dots theme\n%s\n' "$name" > "$WORK/pick" && write_whole "$WORK/pick" "$pick" ||
            fail "cannot write ~/.config/dotfiles/local/look, so nothing was changed"
    fi
    fill_look && place_look "$@" || fail "the look $name could not be written"
    printf '%s✓%s The look is %s now.\n' "$GOOD" "$PLAIN" "$name"
    say_when "$@"
}

# Whether the other machines get it too, those that picked none
offer_to_all() { # its name
    local answer code=0
    can_ask && [ "$1" != "$(shared_look)" ] && is_whole "$(file_of_look "$1")" || return 0
    # A test holds the shared looks to that
    if [ -s "$WORK/look-hard" ]; then echo "  It stays on this machine, since a look with colours that are hard to read cannot be the shared one. To make a copy with others: dots theme --own <name>"; return 0; fi
    printf '\n%sFor your other machines too?%s   %sa%s all that picked no look of their own   %sEnter%s only this one: ' "$BOLD" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
    read_answer || answer=
    [ "$answer" = a ] || return 0
    # shellcheck disable=SC2034 # for the parts that share
    STEPS=(Look Check) MERGES=unknown NEW_LOOK=$1 AFTER_YES=mark_as_sent
    ready_to_share
    start_from_newest
    # Both would change the same line, and the later one could never be merged
    if code=$(ask_github pr list --state open --limit 100 --json url,files --jq '.[] | select(any(.files[]; .path == "lib/dots/looks/shared")) | .url' | head -n 1) && [ -n "$code" ]; then
        fail "another look for all machines waits already, so nothing left this machine. Merge or close that first: $(clean "$code")"
    fi
    code=0
    aside make_look "use the look $1 everywhere" || code=$?
    case $code in
        0) ;;
        3) echo "It is the shared one already. This machine gets that with: dots update"; return 0 ;;
        4) fail "the shared setup has another look with the name $1, so nothing left this machine. Give yours a name of its own: dots theme --own" ;;
        *) fail "the change could not be put together, so nothing left this machine" ;;
    esac
    show_and_check || fail "nothing left this machine. Take that out with: dots theme --own $1"
    say_yes_and_send make_look "use the look $1 everywhere"
}
SENT_LOOK='# Sent to all machines, so this file goes once that is the shared look. Sent on top of'
# This machine follows the shared look again, once that is the one it sent
mark_as_sent() {
    printf '# The look of this machine, picked with dots theme\n%s %s\n%s\n' "$SENT_LOOK" "$BASE" "$NEW_LOOK" > "$WORK/pick" && write_whole "$WORK/pick" "$LOCAL/look" ||
        echo "~/.config/dotfiles/local/look could not be written, so this machine keeps its own pick."
}
# Without its remarks, but with where it is from. A shared one gets no newer version from there.
bare_look() { sed '/^# From/{s/ Newer versions come with .*//;b};/^#/d' "$1"; }
same_colours() { [ "$(sed '/^#/d' "$1")" = "$(sed '/^#/d' "$2")" ]; }
# A commit on BASE that makes it the shared one, with its file when that is only here. Into COMMIT.
make_look() { # its title. Reads NEW_LOOK
    local index=$WORK/share-index file blob source=lib/dots/looks/$NEW_LOOK
    rm -f -- "$index"
    GIT_INDEX_FILE=$index git -C "$CHECKOUT" read-tree "$BASE" || return 1
    empty shared-files shared-sources
    git -C "$CHECKOUT" cat-file blob "$BASE:lib/dots/looks/shared" > "$WORK/shared-was" || return 1
    [ "$(grep -v '^#' "$WORK/shared-was" | head -n 1)" != "$NEW_LOOK" ] || return 3
    { grep '^#' "$WORK/shared-was"; echo "$NEW_LOOK"; } > "$WORK/shared-now" || return 1
    put_in() { blob=$(git -C "$CHECKOUT" hash-object -w --no-filters --stdin < "$1") && GIT_INDEX_FILE=$index git -C "$CHECKOUT" update-index --add --cacheinfo "100644,$blob,$2" && note shared-files "$2" && note shared-sources "$2"; }
    put_in "$WORK/shared-now" lib/dots/looks/shared || return 1
    file=$(file_of_look "$NEW_LOOK") && bare_look "$file" > "$WORK/look-sent" || return 1
    if git -C "$CHECKOUT" cat-file blob "$BASE:$source" > "$WORK/look-there" 2>/dev/null; then
        [[ $file == "$SHARED_LOOKS"/* ]] || same_colours "$WORK/look-there" "$WORK/look-sent" || return 4
    else put_in "$WORK/look-sent" "$source" || return 1; fi
    commit_index "$index" "$1"
}
# After the look that was sent from here came back as the shared one, also when there is another by now
follow_shared() {
    local name own base kept
    [ -f "$LOCAL/look" ] && [ ! -L "$LOCAL/look" ] && base=$(sed -n "s/^$SENT_LOOK \([0-9a-f]\{40,64\}\)\$/\1/p" "$LOCAL/look" | head -n 1) && [ -n "$base" ] || return 0
    name=$(look_in_use) own=$LOCAL/looks/$name
    is_look_name "$name" && [ -f "$SHARED_LOOKS/$name" ] || return 0
    [ "$name" = "$(shared_look)" ] || git -C "$CHECKOUT" log --no-color --no-ext-diff --no-textconv --format= -p "$base..HEAD" -- lib/dots/looks/shared 2>/dev/null | grep -xF "+$name" > /dev/null || return 0
    rm -f -- "${LOCAL:?}/look"
    # Its copy here would hide what changes in the shared one later
    [ -f "$own" ] && [ ! -L "$own" ] && same_colours "$own" "$SHARED_LOOKS/$name" || return 0
    if grep '^#' "$own" | grep -qvE '^# (From |sum=|Change what you like, save, and close|to dim, surface and base are)'; then
        # With remarks of the owner's, which nobody else has
        kept=$STATE/look-$name.before
        (umask 077 && mkdir -p "$STATE") && cp -- "$own" "$kept" || return 0
        echo "The look $name is one of the shared looks now. Yours, with your remarks in it: $(tilde "$kept")"
    fi
    rm -f -- "${own:?}"
}
say_when() { # the pieces that are on
    local piece name when to now='' later='' on=" $* "
    while IFS='|' read -r _ piece name when to; do
        [[ $on == *" $piece "* ]] && can_follow "$to" && [ "$piece-$TMUX_WAITS" != sessions-yes ] || continue
        if [ "$when" = now ]; then now+=", $name"; else later+=", $name"; fi
    done <<< "$FOLLOWS_LOOK"
    [ -z "$now" ] || printf '  At once: %s\n' "${now#, }"
    [ -z "$later" ] || printf '  Once you start them again: %s\n' "${later#, }"
}
# Not where the owner has a file of their own in its place
can_follow() { [ -z "$1" ] || [ ! -e "$HOME/$1" ] || is_written_by_dots "$HOME/$1"; } # the last part of its line

# Fills the templates with the look in use, into the list folder look
fill_templates() {
    local name where file
    local -a templates=()
    empty look-wrong
    while IFS='|' read -r file _; do templates+=("$LOOK_FILES/$file"); done <<< "$FOLLOWS_LOOK"
    name=$(look_in_use)
    if ! where=$(file_of_look "$name") || ! is_whole "$where"; then
        LOOK_FAILS=yes
        where=$SHARED_LOOKS/$(shared_look)
    fi
    mkdir -p "$WORK/look" && awk -v what=fill -v out="$WORK/look" -f "$LOOK_FILES/look.awk" "$where" "${templates[@]}"
}
LOOK_FAILS=no
# What the settings of the programs read. Before those are written, since Alacritty reads them at once.
# Quiet when nothing changed.
fill_look() {
    local file outside
    follow_shared
    fill_templates || return 1
    [ $LOOK_FAILS = no ] || printf '%s!%s The look %s of this machine cannot be used, so it has the shared one. To pick another: dots theme\n' "$WARN" "$PLAIN" "$(clean "$(look_in_use)")"
    mkdir -p "$LOOK_DIR" || return 1
    while IFS='|' read -r file _ _ _ outside; do
        [ -z "$outside" ] || continue
        cmp -s "$WORK/look/$file" "$LOOK_DIR/$file" && continue
        write_whole "$WORK/look/$file" "$LOOK_DIR/$file" || return 1
    done <<< "$FOLLOWS_LOOK"
}
# The programs that look for a colour scheme in a folder of their own, and a tmux that runs, which has
# read the colours before
place_look() { # the pieces that are on
    local file to piece code=0 failed=0 on=" $* "
    while IFS='|' read -r file piece _ _ to; do
        [ -n "$to" ] || continue
        if [[ $on != *" $piece "* ]]; then take_out "$HOME/$to"; continue; fi
        ! cmp -s "$WORK/look/$file" "$HOME/$to" || continue
        if ! can_follow "$to"; then echo "~/$to is yours, so it stays, and does not follow the look."; continue; fi
        mkdir -p "$HOME/${to%/*}" && write_whole "$WORK/look/$file" "$HOME/$to" || { echo "~/$to could not be written."; failed=1; }
    done <<< "$FOLLOWS_LOOK"
    # Each time, since one that did not answer before has the old colours
    if [[ $on == *' sessions '* ]] && command -v tmux >/dev/null; then
        # It hands what it writes to over to its server, which would keep a caller of dots waiting
        timeout 3 tmux source-file "$LOOK_DIR/tmux.conf" > /dev/null 2>&1 < /dev/null 8<&- || code=$?
        [ $code != 124 ] || { TMUX_WAITS=yes; echo "tmux did not answer, so it takes the look at the next run, or once it is started again."; }
    fi
    return $failed
}
TMUX_WAITS=no
# The programs that do not have the look in use, for dots check. One with a file of the owner's never does.
without_the_look() { # the pieces that are on
    local file to piece name on=" $* "
    fill_templates || return 1
    while IFS='|' read -r file piece name _ to; do
        [[ $on == *" $piece "* ]] || continue
        can_follow "$to" || continue
        if [ -z "$to" ]; then to=$LOOK_DIR/$file; else to=$HOME/$to; fi
        cmp -s "$WORK/look/$file" "$to" || echo "$name"
    done <<< "$FOLLOWS_LOOK"
}
is_written_by_dots() { [ -f "$1" ] && [ ! -L "$1" ] && head -n 1 "$1" | grep -q '^# Written by dots'; }
remove_look() {
    local to
    rm -rf -- "${LOOK_DIR:?}"
    while IFS='|' read -r _ _ _ _ to; do [ -z "$to" ] || take_out "$HOME/$to"; done <<< "$FOLLOWS_LOOK"
    # fzf stops when it is told of a file that is gone
    timeout 3 tmux set-environment -gu FZF_DEFAULT_OPTS_FILE > /dev/null 2>&1 < /dev/null 8<&- || true
}
# With the folders that it leaves empty
take_out() {
    ! is_written_by_dots "$1" || rm -f -- "${1:?}"
    [ ! -d "${1%/*}" ] || (cd "$HOME" && folder=${1%/*} && rmdir -p --ignore-fail-on-non-empty -- "${folder#"$HOME"/}") 2>/dev/null || true
}

# The newest collection of Tinted Theming into the folder schemes. It holds colours only, and what is
# read from it are names and colours, so nothing of it runs.
fetch_schemes() {
    local url=${DOTS_TEST_SCHEMES:-$SCHEMES} commit
    [ -z "${DOTS_TEST_SCHEMES:-}" ] || [ -n "${DOTS_TEST_SYSTEM:-}" ] || url=$SCHEMES
    commit=$(newest_commit "$url") && stoppable fetch_commit "$WORK/schemes" "$url" "$commit" look && take_schemes "$commit" || fail "the collection of looks could not be reached, so nothing was changed"
    COLLECTION=${commit:0:7}
}
COLLECTION=''
# Its files, without what the owner's git would run on them, and with a link as the plain text it is
take_schemes() { # the commit
    mkdir -p "$WORK/schemes/.git/info" && printf '* -filter -ident -text -eol -working-tree-encoding\n' > "$WORK/schemes/.git/info/attributes" || return 1
    git -C "$WORK/schemes" -c core.hooksPath=/dev/null -c core.symlinks=false -c core.fsmonitor=false checkout --quiet "$1" -- base16 base24 2>/dev/null ||
        git -C "$WORK/schemes" -c core.hooksPath=/dev/null -c core.symlinks=false -c core.fsmonitor=false checkout --quiet "$1" -- base16 2>/dev/null
}
# As a look, with where it is from and a sum that tells an edit of the owner's
convert_scheme() { # the scheme, such as base16/nord.yaml, and the file to write
    awk -v what=convert -f "$LOOK_FILES/look.awk" "$WORK/schemes/$1" > "$2.colours" 2>/dev/null && is_whole "$2.colours" || return 1
    { printf '# From Tinted Theming: %s, at %s. Newer versions come with dots theme --update\n# sum=%s\n' "$1" "$COLLECTION" "$(sha256sum < "$2.colours" | cut -d ' ' -f 1)"; cat -- "$2.colours"; } > "$2" && rm -f -- "$2.colours"
}
# The one with more colours, where the collection has both
scheme_of() { local folder; for folder in base24 base16; do [ ! -f "$WORK/schemes/$folder/$1.yaml" ] || [ -L "$WORK/schemes/$folder/$1.yaml" ] || { printf '%s' "$folder/$1.yaml"; return; }; done; return 1; }

add_look() { # its name, or none for the list, and the pieces that are on
    local name=$1 file scheme to
    shift
    can_ask || [ -n "$name" ] || fail "dots theme --add shows a list, so it needs a terminal. Without one, give it a name"
    [ -z "$name" ] || is_look_name "$name" || fail "'$(clean "$name")' is no name of a look, such as nord or tokyo-night-dark"
    echo "Getting the collection..."
    fetch_schemes
    if [ -z "$name" ]; then
        list_schemes
        name=$(pick_look schemes " $(count looks) looks to add " "${TURN}Enter$PLAIN add and use it   ${TURN}Esc$PLAIN stop") && is_look_name "$name" || { echo "Nothing was changed."; return 0; }
    fi
    if ! scheme=$(scheme_of "$name"); then
        empty near
        for file in "$WORK"/schemes/base{24,16}/*"$name"*.yaml; do [ ! -f "$file" ] || { file=${file##*/}; note near "${file%.yaml}"; }; done
        sort -u "$WORK/near" | head -n 12 > "$WORK/near-few"
        say_list "Looks with '$name' in their name:" "$WORK/near-few"
        fail "the collection has no look '$name'. To see all of them: dots theme --add"
    fi
    to=$LOCAL/looks/$name
    lock_home
    if [ -e "$to" ] && ! is_as_added "$to"; then fail "~/.config/dotfiles/local/looks/$name is there already, and is yours, so nothing was changed"; fi
    convert_scheme "$scheme" "$WORK/new-look" || fail "the look $name could not be read, so nothing was changed"
    (umask 077 && mkdir -p "$LOCAL/looks") && write_whole "$WORK/new-look" "$to" || fail "cannot write ~/.config/dotfiles/local/looks/$name, so nothing was changed"
    say_hard "$name"
    use_look "$name" "$@"
    printf '  To take it out again, pick another look, and then: rm ~/.config/dotfiles/local/looks/%s\n' "$name"
    offer_to_all "$name"
}
say_hard() { [ ! -s "$WORK/look-hard" ] || printf '%s!%s Some colours of %s are hard to read on its background: %s\n' "$WARN" "$PLAIN" "$1" "$(tr '\n' ' ' < "$WORK/look-hard")"; }
# Every one of the collection, as the list looks. The folder with more colours comes first.
list_schemes() {
    find "$WORK"/schemes/base{24,16} -maxdepth 1 -regextype posix-extended -regex '.*/[A-Za-z0-9][A-Za-z0-9_-]*\.yaml' -type f -print0 2>/dev/null | xargs -0 awk '
        FNR == 1 { name = FILENAME; sub(/.*\//, "", name); sub(/\.yaml$/, "", name) }
        /^name:/ && name ~ /^[A-Za-z0-9][A-Za-z0-9_-]*$/ && !(name in seen) {
            seen[name] = 1; title = $0; sub(/^name:[ \t]*/, "", title); gsub(/[^A-Za-z0-9 .,()&+_-]/, "", title)
            print name "|" title "|collection|-"
        }' 2>/dev/null | sort > "$WORK/looks"
    [ -s "$WORK/looks" ] || fail "the collection could not be read, so nothing was changed"
}
# Whether an added look is as dots wrote it
is_as_added() { [ -f "$1" ] && grep -q '^# From Tinted Theming: ' "$1" && [ "$(sed -n 's/^# sum=//p' "$1" | head -n 1)" = "$(sed '1,2d' "$1" | sha256sum | cut -d ' ' -f 1)" ]; }

update_looks() { # the pieces that are on
    local file name scheme now
    empty updated looks-yours looks-gone
    now=$(look_in_use)
    list_looks
    grep '|added|' "$WORK/looks" > "$WORK/looks-added" || { echo "No looks were added here. To add one: dots theme --add"; return 0; }
    echo "Getting the collection..."
    fetch_schemes
    lock_home
    while IFS='|' read -r name _ _ file; do
        if ! is_as_added "$file"; then note looks-yours "$name"; continue; fi
        scheme=$(sed -n '1s/^# From Tinted Theming: \(base[0-9]*\/[A-Za-z0-9_-]*\.yaml\), .*/\1/p' "$file")
        if [ -z "$scheme" ] || [ ! -f "$WORK/schemes/$scheme" ] || [ -L "$WORK/schemes/$scheme" ] || ! convert_scheme "$scheme" "$WORK/new-look"; then note looks-gone "$name"; continue; fi
        ! cmp -s <(sed 1,2d "$file") <(sed 1,2d "$WORK/new-look") || continue
        write_whole "$WORK/new-look" "$file" && note updated "$name" || fail "cannot write $(tilde "$file")"
    done < "$WORK/looks-added"
    say_list "Newer now:" "$WORK/updated"
    say_list "Changed by you, so left as they are:" "$WORK/looks-yours"
    say_list "Not in the collection any more, so left as they are:" "$WORK/looks-gone"
    [ -s "$WORK/updated" ] || { echo "Every other look is the newest already."; return 0; }
    listed "$now" updated || return 0
    fill_look && place_look "$@" || fail "the look $now could not be written"
    say_when "$@"
}

# A copy of the look in use under a new name, open in the editor. It is a draft until it can be used,
# and the draft stays when this is stopped.
own_look() { # its name, and the pieces that are on
    local name=$1 from to draft editor=${EDITOR:-} answer code
    shift
    can_ask || fail "dots theme --own opens an editor, so it needs a terminal"
    is_look_name "$name" || fail "'$(clean "$name")' cannot be the name of a look. Letters, digits, and dashes can"
    choose_editor "dots theme --own $name"
    list_looks
    to=$LOCAL/looks/$name draft=$LOCAL/looks/.$name.draft
    [ ! -e "$to" ] || ! is_as_added "$to" || fail "$name is a look that was added, and an update would take your changes. Give yours a name of its own"
    (umask 077 && mkdir -p "$LOCAL/looks") || fail "cannot make ~/.config/dotfiles/local/looks"
    if [ -e "$to" ]; then from=$to; else from=$(where_is "$(look_in_use)") || from=$SHARED_LOOKS/$(shared_look); fi
    if [ -e "$to" ]; then cat -- "$to"; else
        printf '# Change what you like, save, and close this file. From text to overlay the greys go from bright\n# to dim, surface and base are backgrounds, and the rest are colours.\n'
        sed -e '/^#/d' -e "s/^title .*/title $name/" "$from"
    fi > "$WORK/own-before" || no_room
    if [ -s "$draft" ]; then echo "Going on with what you wrote before."; else
        write_whole "$WORK/own-before" "$draft" || fail "cannot write ~/.config/dotfiles/local/looks, so nothing was changed"
    fi
    trap 'echo; keep_draft; exit 130' INT
    while true; do
        code=0
        edit_file "$editor" "$draft" || code=$?
        if cmp -s "$draft" "$WORK/own-before"; then
            rm -f -- "${draft:?}"
            [ $code = 0 ] || fail "the editor $editor ended with an error, and nothing was written"
            echo "You changed nothing, so nothing was changed."
            return 0
        fi
        if [ $code != 0 ]; then echo "The editor $editor ended with an error."; keep_draft; return 1; fi
        ! is_whole "$draft" || break
        say_list "It cannot be used like this:" "$WORK/look-wrong"
        printf 'Enter opens it again, q stops: ' > /dev/tty
        read_answer && [ "$answer" != q ] || { keep_draft; return 1; }
    done
    trap - INT
    lock_home
    write_whole "$draft" "$to" || { keep_draft; return 1; }
    rm -f -- "${draft:?}"
    say_hard "$name"
    use_look "$name" "$@"
    printf '  To change it again: dots theme --own %s\n' "$name"
    offer_to_all "$name"
}
keep_draft() { printf 'Stopped. The look is as it was. What you wrote is kept, and this opens it again: dots theme --own %s\n' "$name"; }
