# The list with a live preview, drawn by fzf: the pieces, and what happens to each file. Read by
# bin/dots. fzf also runs this file by itself, for its rows, its answers, and its preview.
# shellcheck shell=bash

# The list as it is now, one line each: the file, its kind, what was answered, and a note. The
# kinds: ask is the owner's and differs, old has a new name, and read is old and still in use.
# These need no answer: new and update, gone for one the setup has no more, turned for one that
# becomes a folder, script for one in the clone, used for one that a job here uses, news for what
# is new in words, and folder and gonefolder for all the new or gone files of one folder. The
# answers: take, keep, or - for none yet. The list of pieces has rows of the kind piece.

list_rows() {
    local path kind answer note sign shown room=${DOTS_WIDTH:-70} width=0 row=0 notes=0
    local -a names=()
    while IFS=$'\t' read -r path kind answer note; do [ ${#note} -le $notes ] || notes=${#note}; done < "$WORK/list"
    room=$((room - 12 - notes))
    [ $room -ge 12 ] || room=12
    while IFS=$'\t' read -r path kind answer note; do
        list_short "${path//$UNSAFE/?}" $room
        names+=("$shown")
        [ ${#shown} -le $width ] || width=${#shown}
    done < "$WORK/list"
    while IFS=$'\t' read -r path kind answer note; do
        shown=${names[row]} row=$((row + 1))
        case $kind-$answer in
            ask-take) sign="$GOOD✓ shared$PLAIN" ;;
            ask-keep) sign="$TURN● mine  $PLAIN" ;;
            ask-*) sign="$WARN?$PLAIN ${BOLD}decide$PLAIN" ;;
            old-take) sign="$GOES✗ remove$PLAIN" ;;
            old-keep) sign="$TURN● leave $PLAIN" ;;
            old-*) sign="$WARN?$PLAIN ${BOLD}old   $PLAIN" ;;
            news-*) sign="$TURN★ news  $PLAIN" ;;
            read-* | used-*) sign="$TURN● stays $PLAIN" ;;
            gone*) sign="$GOES✗ gone  $PLAIN" ;;
            update-* | turned-* | script-*) sign="$PLACE~ update$PLAIN" ;;
            *) sign="$GOOD+ new   $PLAIN" ;;
        esac
        # Counts of lines have the colours of the lines
        if [[ $note =~ ^(\+[0-9]+)\ (-[0-9]+)$ ]]; then
            note="$GOOD${BASH_REMATCH[1]}$PLAIN $GOES${BASH_REMATCH[2]}$PLAIN"
        else
            note=$FAINT$note$PLAIN
        fi
        # News is no file
        if [ "$kind" = news ]; then icon none; else file_icon "$path"; fi
        printf '%s\t%s\t%s\t%s%s%*s\t%s\n' "$path" "$kind" "$sign" "$ICON" "$shown" $((width - ${#shown})) '' "$note"
    done < "$WORK/list"
}

# A path in the room there is, into shown. Its end says the most, so folders go from its start,
# and a name that is still too long loses its middle.
list_short() {
    shown=$1
    while [ ${#shown} -gt "$2" ] && [[ ${shown#…/} == */?* ]]; do shown=${shown#…/} shown=…/${shown#*/}; done
    [ ${#shown} -le "$2" ] || shown=${shown:0:$(($2 / 2 - 1))}…${shown: -$(($2 / 2))}
}

# Answers for the rows with these numbers. A number cannot be misread, as a name with a space at
# its end or a colour code in it can. The answer next goes round. The old list is only replaced
# by a whole new one, so a failure leaves the answers as they are, and as they are shown.
list_answer() {
    local to=$1 row=0 number path kind answer note
    local -A chosen=()
    shift
    for number in "$@"; do chosen[$number]=1; done
    while IFS=$'\t' read -r path kind answer note; do
        if [[ $kind == ask || $kind == old ]] && [ -n "${chosen[$row]-}" ]; then
            case $to-$answer in next-take) answer=keep ;; next-*) answer=take ;; *) answer=$to ;; esac
        fi
        row=$((row + 1))
        printf '%s\t%s\t%s\t%s\n' "$path" "$kind" "$answer" "$note" || return 1
    done < "$WORK/list" > "$WORK/list.new" && mv -- "$WORK/list.new" "$WORK/list"
}

tree_keys() {
    printf '%s\n%s' "$(tree_count)" " ${TURN}Space$PLAIN tick   ${TURN}a$PLAIN all   ${TURN}Enter$PLAIN next   ${TURN}Esc$PLAIN stop"
}

# The file of a row, into path and kind
list_row() {
    local rows
    mapfile -t rows < "$WORK/${2:-list}" && [ -n "${rows[$1]-}" ] || return 1
    IFS=$'\t' read -r path kind _ <<< "${rows[$1]}"
}

# The keys that do something now: in the list, while a name is typed, and with a filter on
list_keys() {
    local kind answers=no old=no
    while IFS=$'\t' read -r _ kind _; do case $kind in ask) answers=yes ;; old) answers=yes old=yes ;; esac; done < "$WORK/list"
    case $1 in
        find) printf '%s' "Type a name   ${TURN}Enter$PLAIN keep   ${TURN}Esc$PLAIN clear"; return ;;
        found) printf '%s' "Only ${BOLD}${2//$UNSAFE/?}$PLAIN shown   ${TURN}Esc$PLAIN all files" ;;
        *) printf '%s' "${TURN}/$PLAIN find   ${TURN}Enter$PLAIN next   ${TURN}Esc$PLAIN stop" ;;
    esac
    [ $answers = yes ] || return 0
    printf '\n%s' "${TURN}Space$PLAIN change  "
    if [ "$1" = found ]; then printf '%s' "${TURN}a$PLAIN take these  ${TURN}m$PLAIN keep these"
    elif [ $old = yes ]; then printf '%s' "${TURN}a$PLAIN take all, old out  ${TURN}m$PLAIN keep all"
    else printf '%s' "${TURN}a$PLAIN take all  ${TURN}m$PLAIN keep all"; fi
}

# How far the answers are, for the line above the list
list_count() {
    local kind answer open=0 take=0 remove=0 keep=0
    while IFS=$'\t' read -r _ kind answer _; do
        case $kind-$answer in
            ask-take) take=$((take + 1)) ;;
            old-take) remove=$((remove + 1)) ;;
            ask-keep | old-keep) keep=$((keep + 1)) ;;
            ask-* | old-*) open=$((open + 1)) ;;
        esac
    done < "$WORK/list"
    if [ $((open + take + remove + keep)) = 0 ]; then printf ' Nothing to decide '; return; fi
    if [ $open = 0 ]; then printf ' %s✓ all decided%s ' "$GOOD" "$PLAIN"; else printf ' %s?%s %s to decide ' "$WARN" "$PLAIN" "$open"; fi
    printf ' %s✓ %s shared%s ' "$GOOD" "$take" "$PLAIN"
    [ $remove = 0 ] || printf ' %s✗ %s remove%s ' "$GOES" "$remove" "$PLAIN"
    printf ' %s● %s mine%s ' "$TURN" "$keep" "$PLAIN"
}

# What stands beside the list, for the row the cursor is on
list_preview() {
    local path kind old new note why shown
    list_row "$1" "$2" || return 0
    if [ "$kind" != piece ] && [ "$kind" != news ]; then
        list_short "${path//$UNSAFE/?}" $((${FZF_PREVIEW_COLUMNS:-60} - 8))
        [ "$shown" = "$path" ] || echo "$FAINT~/${path//$UNSAFE/?}$PLAIN"
    fi
    # What comes from a file goes through readable first, and only then gets its colours
    difference() { "$@" 2>&1 | readable | in_colour || echo "It cannot be compared."; }
    case $kind in
        piece) cat "$WORK/about-$path" ;;
        ask)
            while IFS=$'\t' read -r new why; do [ "$new" != "$path" ] || note=$why; done < "$WORK/ask"
            note=${note:-differs}
            echo "${BOLD}It $note$PLAIN"
            echo "$GOOD+ comes with the shared one$PLAIN   $GOES- only in yours$PLAIN"
            difference show_difference "$path"
            ;;
        update)
            echo "${BOLD}Changed in the shared setup, not by you$PLAIN"
            difference show_difference "$path"
            ;;
        old)
            while IFS='|' read -r old new; do [ "$old" != "$path" ] || break; done < "$WORK/moved"
            echo "${BOLD}Old name: no start file here reads it$PLAIN"
            echo "Now ~/$new"
            if cmp -s "$HOME/$path" "$WORK/shared/$new"; then echo; echo "$GOOD= the same as the new one$PLAIN"; return; fi
            echo "$GOOD+ only in the new one$PLAIN   $GOES- only in this one$PLAIN"
            difference say_changes "$HOME/$path" "$WORK/shared/$new"
            ;;
        read) echo "${BOLD}Old name, but it may still be read here$PLAIN"; echo; while IFS= read -r note; do [[ $note != "$path, "* ]] || echo "${note#"$path, "}"; done < "$WORK/old-read" ;;
        news) echo "${BOLD}New in the shared setup since your version$PLAIN"; echo; while IFS= read -r note; do echo "$TURN★$PLAIN $note"; done < <(readable < "$WORK/news") ;;
        script) echo "${BOLD}Changed in the clone, where ~/scripts and jobs find it$PLAIN"; echo; readable < "$WORK/script-changes/$path" | in_colour ;;
        used) echo "${BOLD}Taken out of the setup, but a job here uses it$PLAIN"; echo "It is kept, and yours to decide about"; echo; while IFS= read -r note; do [[ $note != "$path, "* ]] || echo "${note#"$path, "}"; done < "$WORK/used" ;;
        gone) echo "${BOLD}Not part of your setup any more$PLAIN"; echo "Not changed since dots wrote it"; echo; show_text "$HOME/$path" ;;
        turned) echo "${BOLD}It becomes a folder in the shared setup$PLAIN"; echo "Not changed since dots wrote it, and saved first" ;;
        gonefolder) echo "${BOLD}Not part of your setup any more$PLAIN"; echo "Not changed since dots wrote them"; echo; while IFS= read -r note; do [[ $note != "$path"* ]] || echo "$GOES-$PLAIN ${note//$UNSAFE/?}"; done < "$WORK/remove" ;;
        folder) echo "${BOLD}New folder$PLAIN"; echo; while IFS= read -r note; do [[ $note != "$path"* ]] || echo "$GOOD+$PLAIN ${note//$UNSAFE/?}"; done < "$WORK/add" ;;
        new)
            if [ -L "$WORK/shared/$path" ]; then echo "${BOLD}New link$PLAIN"; echo; echo "to $(leads_to "$WORK/shared/$path")"
            else echo "${BOLD}New file$PLAIN"; echo; show_text "$WORK/shared/$path"; fi
            ;;
    esac
}
show_text() {
    if [ -L "$1" ] || [ ! -f "$1" ]; then echo "A link to $(leads_to "$1")"; return; fi
    if [ -n "$BOLD" ] && command -v bat >/dev/null; then
        readable < "$1" | bat --color=always --style=plain --paging=never --theme=ansi --file-name "$1" 2>/dev/null
    else
        readable < "$1"
    fi
}

# Run by fzf: what is asked for, and for which file
if [ "${BASH_SOURCE[0]}" = "$0" ]; then
    set -uo pipefail
    WORK=$DOTS_WORK
    LOCAL=$HOME/.config/dotfiles/local
    CHANGING=no
    # shellcheck source=lib/dots/terminal.sh
    source "${0%/*}/terminal.sh" || exit 1
    # shellcheck source=lib/dots/work-lists.sh
    source "${0%/*}/work-lists.sh" || exit 1
    # shellcheck source=lib/dots/tree.sh
    source "${0%/*}/tree.sh" || exit 1
    # shellcheck source=lib/dots/share.sh
    source "${0%/*}/share.sh" || exit 1
    # shellcheck source=lib/dots/raise.sh
    source "${0%/*}/raise.sh" || exit 1
    # shellcheck source=lib/dots/local-files.sh
    source "${0%/*}/local-files.sh" || exit 1
    # shellcheck source=lib/dots/edit.sh
    source "${0%/*}/edit.sh" || exit 1
    # shellcheck source=lib/dots/keys.sh
    source "${0%/*}/keys.sh" || exit 1
    # shellcheck source=lib/dots/look.sh
    source "${0%/*}/look.sh" || exit 1
    # shellcheck source=lib/dots/restore.sh
    source "${0%/*}/restore.sh" || exit 1
    # shellcheck source=lib/dots/compare.sh
    source "${0%/*}/compare.sh" || exit 1
    set_colours
    # Only the rows have them, and the rest runs at each move
    case ${1:-} in rows | *-rows) read_icons ;; esac
    case ${1:-} in
        rows) list_rows ;;
        answer) shift; list_answer "$@" ;;
        count) list_count ;;
        change-rows) change_rows ;;
        change-turn) change_turn "$2" ;;
        change-keys) change_keys ;;
        change-preview) change_preview "$2" 2>&1 ;;
        addon-rows) addon_rows ;;
        addon-turn) addon_turn "$2" ;;
        addon-keys) addon_keys ;;
        addon-preview) addon_preview "$2" 2>&1 ;;
        key-preview) key_preview "$2" 2>&1 ;;
        look-preview) look_preview "$2" 2>&1 ;;
        local-preview) local_preview "$2" 2>&1 ;;
        editable-rows) editable_rows tree "${2:-}" ;;
        editable-fold) editable_fold "$2" "$3" ;;
        editable-preview) editable_preview "$2" 2>&1 ;;
        saved-rows) saved_rows ;;
        saved-turn) saved_turn "$2" ;;
        saved-keys) saved_keys ;;
        saved-preview) saved_preview "$2" 2>&1 ;;
        tree-rows) tree_rows ;;
        tree-turn) shift; tree_turn "$@" ;;
        tree-keys) tree_keys ;;
        keys) list_keys "$2" "${FZF_QUERY:-}" ;;
        title) list_row "$2" && if [ "$kind" = news ]; then printf ' What is new '; exit; fi && list_short "${path//$UNSAFE/?}" $((${FZF_PREVIEW_COLUMNS:-60} - 8)) && printf ' ~/%s ' "$shown" ;;
        preview) list_preview "$2" "$3" 2>&1 ;;
    esac
    exit
fi

# The steps, for the top line
STEPS=(Pieces Files Check)
list_steps() {
    local number=0 step line=
    for step in "${STEPS[@]}"; do
        number=$((number + 1))
        if [ $number -lt "$1" ]; then line+="$GOOD✓ $step$PLAIN"
        elif [ $number = "$1" ]; then line+="$BOLD$TURN$number $step$PLAIN"
        else line+="$FAINT$number $step$PLAIN"; fi
        [ $number = ${#STEPS[@]} ] || line+="  ›  "
    done
    printf '%s' "$line"
}

# The room for one row, beside the preview or above it
list_width() {
    local rows cols
    read -r rows cols < <(stty size < /dev/tty)
    if [ "${cols:-80}" -ge 110 ]; then echo $((cols / 2 - 8)); else echo $((${cols:-80} - 8)); fi
}

# fzf, with nothing of the owner's own settings for it. What it runs gets the file through the
# environment, so that no name can be read as a command.
list_with_fzf() {
    local rows cols look
    read -r rows cols < <(stty size < /dev/tty)
    # The first word names the list that the rows are from
    look=(--ansi --layout=reverse --height=100% --style=full --highlight-line --pointer='>' --gutter=' ' --marker='✓ ' --info=hidden
        --delimiter=$'\t' --with-nth 3.. --tabstop 1 --with-shell 'bash -c' --preview "bash \"\$DOTS_LIST\" preview {n} $1" --bind 'ctrl-d:preview-half-page-down,ctrl-u:preview-half-page-up')
    # The keys, the shared files, and the looks there are to add are searched by typing. In the others a letter does
    # something.
    case $1 in keys | schemes | editable) look+=(--bind 'ctrl-u:unix-line-discard') ;; *) look+=(--no-input) ;; esac
    if [ -z "$PLAIN" ]; then look+=(--no-color); else
        look+=(--color 'fg:-1,bg:-1,fg+:-1:bold,bg+:-1,gutter:-1,hl:6,hl+:6:bold,pointer:6,marker:2,border:8,label:-1:bold,preview-label:6:bold,header:-1,footer:-1,info:8,prompt:6,query:-1,scrollbar:8,list-border:6,selected-fg:2')
    fi
    # Beside the list, or below it when that would be too narrow, also after the window changes
    look+=(--preview-window 'right,50%,wrap,<55(down,48%,wrap)')
    [ "${cols:-80}" -ge 110 ] || look+=(--header-border=none --footer-border=none)
    env -u BASH_ENV -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE -u FZF_DEFAULT_COMMAND DOTS_WIDTH="$(list_width)" DOTS_WORK="$WORK" DOTS_LIST="$REPO/lib/dots/list.sh" fzf "${look[@]}" "${@:2}"
}

# Whether the list can be drawn here. An older fzf does not know every option, and then dots
# asks plain questions, as it does without fzf, and says why.
pretty() {
    local rows='' cols='' why=''
    if [ -z "$PRETTY" ]; then
        PRETTY=no
        if [ "${DOTS_PLAIN:-}" != yes ] && [ "${TERM:-dumb}" != dumb ] && read -r rows cols < <(stty size 2>/dev/null < /dev/tty); then
            if ! command -v fzf >/dev/null; then why="fzf is not here"
            elif [ "$rows" -lt 14 ] || [ "$cols" -lt 50 ]; then why="this window is smaller than 50 by 14"
            elif why=$(printf 'x\tx\tx\tx\n' | list_with_fzf list --track --id-nth 1 --footer x --filter x 2>&1 >/dev/null); then PRETTY=yes
            else why="$(tilde "$(command -v fzf)") is too old or does not work: ${why%%$'\n'*}"; fi
            [ $PRETTY = yes ] || printf 'The lists are plain, since %s.\n' "$(clean "$why")" > /dev/tty
        fi
    fi
    [ $PRETTY = yes ]
}
PRETTY=

# Asks for the pieces, in the list tree. Fails when the owner stops.
list_pieces() {
    local name piece kind file package from state least again machine=${MACHINE% without a screen}
    empty pieces-shown
    for name in "${OFFERED[@]}"; do
        note pieces-shown "$name"$'\t'piece
        {
            printf '%s\n\n%s\n\n%s\n' "$BOLD${ABOUT[$name]}$PLAIN" "${REASON[$name]}" "${TURN}Programs$PLAIN"
            while IFS='|' read -r piece kind package from state least; do
                [ "$piece" = "$name" ] || continue
                [ "$from" != Arch ] && from=" ($from)" || from=
                case $kind-$state in
                    *-there) echo "  $GOOD✓$PLAIN $package" ;;
                    *-unsure) echo "  ? $package may be too old: pacman could not say its version" ;;
                    needed-missing) echo "  $WARN!$PLAIN $package$from is missing" ;;
                    useful-missing) echo "    $package$from is not here, and would be useful" ;;
                    *) echo "  $WARN!$PLAIN $package is older than $least" ;;
                esac
            done < "$WORK/programs"
            grep -q "^$name|" "$WORK/programs" || echo "  none"
            [ -z "${NEEDS[$name]}" ] || printf '\n%s\n  %s\n' "${TURN}Needs$PLAIN" "${NEEDS[$name]}"
            printf '\n%s\n' "${TURN}Brings$PLAIN"
            for file in ${FILES[$name]}; do printf '  ~/%s\n' "$file"; done
        } > "$WORK/about-$name" || no_room
    done
    # shellcheck disable=SC2016 # for the shell that fzf starts
    again='transform-footer(bash "$DOTS_LIST" tree-keys)+reload-sync(bash "$DOTS_LIST" tree-rows)'
    tree_rows > "$WORK/tree-rows" || no_room
    list_with_fzf pieces-shown --track --id-nth 1 --header "$(list_steps 1)" --list-label " What do you want on ${machine/#a /this }? " --footer "$(tree_keys)" \
        --bind "space:execute-silent(bash \"\$DOTS_LIST\" tree-turn {n})+$again" --bind "a:execute-silent(bash \"\$DOTS_LIST\" tree-turn)+$again" \
        < "$WORK/tree-rows" > /dev/null
}

# How many lines would come and go, or what else is there
list_note() {
    local line come=0 go=0 code=0
    if [ -L "$1" ]; then echo "a link here"
    elif [ -d "$1" ]; then echo "a folder here"
    elif [ ! -e "$1" ]; then echo "deleted here"
    elif [ ! -f "$1" ] || [ -L "$2" ] || [ ! -f "$2" ]; then echo "something else here"
    else
        diff --text "$1" "$2" > "$WORK/note" || code=$?
        [ $code -le 1 ] || return 1
        [ $code -ne 0 ] || { echo "= same"; return; }
        while IFS= read -r line; do case $line in '>'*) come=$((come + 1)) ;; '<'*) go=$((go + 1)) ;; esac; done < "$WORK/note"
        echo "+$come -$go"
    fi
}

# The files of one list, where those in the same folder are one row
list_folders() {
    local path folder last=''
    local -A size=()
    folder_of() { folder=$1; [[ $1 != */*/* ]] || { folder=${1#*/}; folder=${1%%/*}/${folder%%/*}/; }; }
    while IFS= read -r path; do folder_of "$path"; size[$folder]=$((${size[$folder]-0} + 1)); done < "$WORK/$1"
    while IFS= read -r path; do
        folder_of "$path"
        if [ "${size[$folder]}" = 1 ]; then note list "$path"$'\t'"$2"$'\t-\t'
        elif [ "$folder" != "$last" ]; then note list "$folder"$'\t'"$3"$'\t-\t'"${size[$folder]} files"; last=$folder; fi
    done < "$WORK/$1"
}

# Every file that would change, for the list
make_list() {
    local path new why note
    empty list
    [ -z "$NEWEST" ] || note list "What is new"$'\tnews\t-\t'"$(count news) changes"
    while IFS=$'\t' read -r path why; do
        note=$(list_note "$HOME/$path" "$WORK/shared/$path") || fail "$path cannot be compared, so nothing was changed"
        note list "$path"$'\task\t-\t'"$note"
    done < "$WORK/ask"
    while IFS= read -r path; do note list "$path"$'\tturned\t-\tbecomes a folder'; done < "$WORK/settled"
    while IFS='|' read -r path new; do
        note=$(list_note "$HOME/$path" "$WORK/shared/$new") || note="cannot be compared"
        note list "$path"$'\told\t-\t'"$note"
    done < "$WORK/old-files"
    list_folders remove gone gonefolder
    while IFS= read -r path; do
        note=$(list_note "$HOME/$path" "$WORK/shared/$path") || fail "$path cannot be compared, so nothing was changed"
        note list "$path"$'\tupdate\t-\t'"$note"
    done < "$WORK/update"
    [ ! -f "$WORK/changing-scripts" ] || while IFS= read -r path; do note list "$path"$'\tscript\t-\tin the clone'; done < "$WORK/changing-scripts"
    list_folders add new folder
    while IFS= read -r path; do note list "$path"$'\tused\tkeep\ta job uses it'; done < "$WORK/used-names"
    while IFS= read -r note; do note list "${note%%, *}"$'\tread\tkeep\t'; done < "$WORK/old-read"
}

# Asks about every file at once: fills the lists take, leave, and tidy. A file without an answer
# stays the owner's. Fails when the owner stops.
decide_in_list() {
    local path why old kind answer rows again leave_search
    local -A answers=() wanted=()
    # As if every shared file were taken, to see which old files could go
    cut -f 1 "$WORK/ask" > "$WORK/take" || no_room
    find_old_files
    empty leave tidy unanswered old-left
    # What the plan has settled by itself: files dots wrote that become a folder
    cp -- "$WORK/settled" "$WORK/take" || no_room
    make_list
    [ -s "$WORK/list" ] || return 0
    rows=$(DOTS_WIDTH=$(list_width) list_rows) || no_room
    # Keys pressed while an answer is being noted are dropped by fzf. The rows show it, and a
    # file without an answer stays the owner's. The answers a and m are for the rows shown, which
    # is what {*n} numbers.
    # shellcheck disable=SC2016 # for the shell that fzf starts
    {
        again='transform-list-label(bash "$DOTS_LIST" count)+reload-sync(bash "$DOTS_LIST" rows)'
        # In this order: with the search before the query is cleared, the rows do not come back
        leave_search='clear-query+search()+hide-input+rebind(space,a,m,/)+transform-footer(bash "$DOTS_LIST" keys list)+clear-screen'
        printf '%s\n' "$rows" | list_with_fzf list --track --id-nth 1 --nth 2 --exact --no-sort --prompt 'find: ' --header "$(list_steps 2)" --list-label "$(list_count)" \
            --footer "$(list_keys list)" \
            --bind 'focus:transform-preview-label:bash "$DOTS_LIST" title {n}' --bind 'change:first' \
            --bind '/:show-input+clear-query+search()+unbind(space,a,m,/)+transform-footer(bash "$DOTS_LIST" keys find)' \
            --bind 'enter:transform:if [ "$FZF_INPUT_STATE" != enabled ]; then echo accept; elif [ -z "$FZF_QUERY" ] || [ "$FZF_MATCH_COUNT" = 0 ]; then echo '"'$leave_search'"'; else echo "hide-input+rebind(space,a,m,/)+transform-footer(bash \"\$DOTS_LIST\" keys found)+clear-screen"; fi' \
            --bind 'esc:transform:if [ "$FZF_INPUT_STATE" = enabled ] || [ "$FZF_MATCH_COUNT" != "$FZF_TOTAL_COUNT" ]; then echo '"'$leave_search'"'; else echo abort; fi' \
            --bind "space:execute-silent(bash \"\$DOTS_LIST\" answer next {n})+$again" \
            --bind "a:execute-silent(bash \"\$DOTS_LIST\" answer take {*n})+$again" \
            --bind "m:execute-silent(bash \"\$DOTS_LIST\" answer keep {*n})+$again" > /dev/null || return 1
    }
    while IFS=$'\t' read -r path kind answer _; do
        case $kind in ask) answers[$path]=$answer ;; old) [ "$answer" != take ] || wanted[$path]=1 ;; esac
    done < "$WORK/list"
    while IFS=$'\t' read -r path why; do
        case ${answers[$path]-} in
            take) note take "$path" ;;
            keep) note leave "$path" ;;
            -) note leave "$path"; note unanswered "$path" ;;
            *) fail "the answer about $path was lost, so nothing was changed" ;;
        esac
    done < "$WORK/ask"
    # Looked at again: a start file that is kept can still read one of them
    find_old_files
    while IFS='|' read -r old _; do
        if [ -n "${wanted[$old]-}" ]; then note tidy "$old"; else note old-left "$old"; fi
    done < "$WORK/old-files"
}
