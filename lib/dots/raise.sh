# dots addons: shows each add-on with its state, and raises the ones ticked, here and on purpose.
# A raised version is a change of the owner's in a lock file, so dots share sends it to the other
# machines, and dots addons --back takes the shared ones again (DOT-20). Read by bin/dots, and by
# list.sh when fzf runs it.
# shellcheck shell=bash

addons() {
    local -a on=()
    case ${1:-},$# in ,0 | --back,1 | --add,2) ;; *) usage >&2; exit 1 ;; esac
    [ -n "$(saved_pieces)" ] || fail "no pieces were chosen on this machine yet. Run dots first"
    load_pieces
    pieces_on > "$WORK/on" && mapfile -t on < "$WORK/on" || fail "chezmoi cannot read the choice of pieces"
    if [ "${1:-}" = --back ]; then addons_back "${on[@]}"; return; fi
    if [ "${1:-}" = --add ]; then add_addon "$2" "${on[@]}"; return; fi
    read_addons "${on[@]}"
    [ -s "$WORK/addons" ] || { echo "No piece that is on here has add-ons."; return 0; }
    echo "Asking each project for its newest version..."
    ask_projects
    if ! can_ask; then addon_rows plain; return 0; fi
    STEPS=(Add-ons Check)
    pick_addons || { echo "Stopped. Nothing was changed."; return 1; }
    grep '^yes|' "$WORK/raise" > "$WORK/ticked" || { echo "Nothing was ticked, so nothing was changed."; return 0; }
    typed_yes "$(plural "$(count ticked)" add-on) to raise here." say_raise say_raise || { echo "Stopped. Nothing was changed."; return 1; }
    lock_home
    raise_ticked "${on[@]}"
}

# For each add-on: the newest commit, its day, and whether its project is archived. Each into the
# list raise, as no or yes for ticked, then those, and what to say about it.
ask_projects() {
    local group addon url commit state newest day archived words mark can how asked=yes
    local -A new_of=() day_of=() archived_of=() url_of=() checked=()
    # The editor knows which versions its own settings allow
    if grep -q '^nvim|' "$WORK/addons" && command -v nvim >/dev/null; then
        run_editor 120 -c "luafile $REPO/lib/dots/behind.lua"
        while IFS='|' read -r _ addon url newest how; do
            is_address "$url" || continue
            url_of[nvim/$addon]=${url%.git}
            [ "$how" != checked ] || checked[nvim/$addon]=1
            [[ ! $newest =~ ^[0-9a-f]{40}$ ]] || new_of[nvim/$addon]=$newest
        done < <(grep '^+addon|' "$WORK/editor-said")
    fi
    while IFS='|' read -r group addon url _; do [ "$url" = - ] || url_of[$group/$addon]=$url; done < "$WORK/addons"
    for addon in "${!url_of[@]}"; do printf '%s %s\n' "$addon" "${url_of[$addon]}"; done > "$WORK/projects" || no_room
    ask_github_about < "$WORK/projects" > "$WORK/facts" || asked=no
    while read -r addon newest day archived; do
        day_of[$addon]=$day archived_of[$addon]=$archived
        [[ $addon == nvim/* ]] || new_of[$addon]=$newest
    done < "$WORK/facts"
    # Without GitHub's own answer, git still says what is newest
    while IFS='|' read -r group addon url _; do
        [ "$group" != nvim ] && [ -z "${new_of[$group/$addon]-}" ] || continue
        newest=$(over_https timeout --foreground 15 git ls-remote -- "$url" HEAD 2>/dev/null) && [[ ${newest%%[[:space:]]*} =~ ^[0-9a-f]{40}$ ]] && new_of[$group/$addon]=${newest%%[[:space:]]*}
    done < "$WORK/addons"
    empty raise
    while IFS='|' read -r group addon url commit state; do
        newest=${new_of[$group/$addon]-} day=${day_of[$group/$addon]-} archived=${archived_of[$group/$addon]-} can=no mark=
        if [ "$state" = missing ]; then words="not here yet: dots apply"
        elif [ -n "$newest" ] && [ "$newest" != "$commit" ]; then words="newer${day:+, of $day}" can=yes
        elif [ -n "$newest" ] || { [ "$group" = nvim ] && [ -n "${checked[nvim/$addon]-}" ]; }; then words=current
        elif listed "$group/$addon" gone; then words="its project is gone, or private now"
        else words="could not be checked"; fi
        mark=
        [ "$words" = "could not be checked" ] || listed "$group/$addon" gone || mark=$(looked_after "$day" "$archived")
        note raise "no|$can|$group|$addon|$url|$commit|$newest|$words|$mark"
    done < "$WORK/addons"
    [ $asked = yes ] || echo "GitHub did not say which projects are archived or quiet. For that: gh auth login"
}
# What to say of a project that nobody may look after, if anything
looked_after() { # the day of its newest change, and true when it is archived
    if [ "$2" = true ]; then echo "archived"
    elif [ -z "$1" ]; then echo "whether it is looked after could not be checked"
    elif [[ $1 < $(date -d '1 year ago' +%F) ]]; then echo "no change since $1"; fi
}
# In one question for all: the name, the newest commit, its day, and true for archived. Those
# whose project is not there any more go to the list gone.
ask_github_about() {
    local addon url number=0 owner name try
    local -a names=() queries=()
    empty gone
    while read -r addon url; do
        [[ $url =~ ^https://github\.com/([A-Za-z0-9._-]+)/([A-Za-z0-9._-]+)$ ]] || continue
        owner=${BASH_REMATCH[1]} name=${BASH_REMATCH[2]}
        queries+=(" a$number: repository(owner: \"$owner\", name: \"$name\") { isArchived defaultBranchRef { target { oid ... on Commit { committedDate } } } }")
        names+=("$addon")
        number=$((number + 1))
    done
    [ $number -gt 0 ] || return 0
    command -v gh >/dev/null || return 1
    # With one that is gone, gh gives the raw answer in place of the lines asked for, so those are
    # taken out of the question, and it is asked once more
    for try in 1 2; do
        [ ${#queries[@]} -gt 0 ] || return 0
        timeout --foreground 40 gh api graphql -f query="query {${queries[*]} }" --jq '.data | to_entries[] | select(.value.defaultBranchRef) | [.key[1:], .value.defaultBranchRef.target.oid, .value.defaultBranchRef.target.committedDate[:10], .value.isArchived] | map(tostring) | join(" ")' 2>/dev/null < /dev/null > "$WORK/github-said" && break
        while read -r number; do
            [ -n "${names[number]-}" ] || continue
            note gone "${names[number]}"
            unset "queries[number]"
        done < <(grep -oE '"a[0-9]+": *null' "$WORK/github-said" | tr -dc '0-9\n')
        [ $try = 1 ] && [ -s "$WORK/gone" ] || break
    done
    grep -E '^[0-9]+ [0-9a-f]{40} [0-9-]{10} (true|false)$' "$WORK/github-said" > "$WORK/github-knows" || return 1
    while read -r number name; do [ -z "${names[number]-}" ] || printf '%s %s\n' "${names[number]}" "$name"; done < "$WORK/github-knows"
}

addon_rows() {
    local on can group addon words mark sign last='' number=0 title
    while IFS='|' read -r on can group addon _ _ _ words mark; do
        number=$((number + 1))
        case $group in zsh) title="The shell" ;; tmux) title=tmux ;; *) title="The editor" ;; esac
        printf -v shown '%-28s' "$addon"
        if [ "${1:-}" = plain ]; then
            [ "$group" = "$last" ] || printf '\n  %s\n' "$title"
            [ "$on" = yes ] && sign=x || sign=' '
            printf '  [%s] %3d %s %s%s\n' "$sign" "$number" "$shown" "$words" "${mark:+  ($mark)}"
        else
            if [ "$on" = yes ]; then sign="$GOOD✓$PLAIN"; elif [ "$can" = yes ]; then sign="$TURN↑$PLAIN"; else sign=' '; fi
            case $group in zsh) icon place shell ;; tmux) icon place tmux ;; *) icon place editor ;; esac
            [ "$group" != "$last" ] || { title='' ICON=${ICON:+  }; }
            printf '%s\t%s\t%s %s%s%-10s%s %s %s%s%s%s\n' "$number" "$can" "$sign" "$ICON" "$BOLD" "$title" "$PLAIN" "$shown" "$([ "$can" = yes ] || printf '%s' "$FAINT")" "$words" "$PLAIN" "${mark:+  $WARN$mark$PLAIN}"
        fi
        last=$group
    done < "$WORK/raise"
}
addon_turn() { # the number, or all
    awk -F '|' -v OFS='|' -v n="$1" '
        NR == FNR { if ($2 == "yes") { can++; if ($1 == "yes") on++ } next }
        n == "all" && $2 == "yes" { $1 = on == can ? "no" : "yes" }
        FNR == n && $2 == "yes" { $1 = $1 == "yes" ? "no" : "yes" }
        { print }' "$WORK/raise" "$WORK/raise" > "$WORK/raise.new" && mv -- "$WORK/raise.new" "$WORK/raise"
}
addon_keys() {
    local ticked can
    ticked=$(grep -c '^yes|' "$WORK/raise") can=$(grep -c '^[a-z]*|yes|' "$WORK/raise")
    if [ "$can" = 0 ]; then printf ' each has the newest version, as far as could be checked\n'; else printf ' %s of %s newer ones ticked\n' "$ticked" "$can"; fi
    printf '%s' " ${TURN}Space$PLAIN tick   ${TURN}a$PLAIN all   ${TURN}Enter$PLAIN next   ${TURN}Esc$PLAIN stop"
}
addon_preview() {
    local group addon url commit newest words mark
    IFS='|' read -r _ _ group addon url commit newest words mark < <(sed -n "$1p" "$WORK/raise")
    [ "$url" != - ] || url=$(sed -n "s|^$group/$addon ||p" "$WORK/projects")
    printf '%s%s%s\n%s\n\n  Here      %s\n' "$BOLD" "$addon" "$PLAIN" "$url" "${commit:0:7}"
    [ -z "$newest" ] || [ "$newest" = "$commit" ] || printf '  Newest    %s\n\n  What changed:\n  %s/compare/%s...%s\n' "${newest:0:7}" "$url" "${commit:0:7}" "${newest:0:7}"
    printf '\n  %s\n' "$words"
    case $mark in archived) printf '\n  Its project is archived, so nothing in it is mended any more.\n' ;; ?*) printf '\n  %s\n' "$mark" ;; esac
}
pick_addons() {
    local again answer number
    if pretty; then
        addon_rows > "$WORK/addon-rows" || no_room
        # shellcheck disable=SC2016 # for the shell that fzf starts
        again='transform-footer(bash "$DOTS_LIST" addon-keys)+reload-sync(bash "$DOTS_LIST" addon-rows)'
        # shellcheck disable=SC2016
        list_with_fzf addons --track --id-nth 1 --header "$(list_steps 1)" --list-label ' Which add-ons go to a newer version? ' --footer "$(addon_keys)" --preview 'bash "$DOTS_LIST" addon-preview {1}' \
            --bind "space:execute-silent(bash \"\$DOTS_LIST\" addon-turn {1})+$again" --bind "a:execute-silent(bash \"\$DOTS_LIST\" addon-turn all)+$again" < "$WORK/addon-rows" > /dev/null
        return
    fi
    while true; do
        { addon_rows plain; printf '\nNumbers to raise, a for all, Enter to go on, q to stop: '; } > /dev/tty
        read_answer || return 1
        case $answer in
            '') return 0 ;;
            q) return 1 ;;
            a) addon_turn all ;;
            *) for number in ${answer//[!0-9 ]/ }; do addon_turn $((10#$number)); done ;;
        esac
    done
}
say_raise() {
    local addon commit newest mark
    printf '\n%s\n\n  %sGo to a newer version, on this machine only:%s\n' "$(list_steps 2)" "$BOLD" "$PLAIN"
    while IFS='|' read -r _ _ _ addon _ commit newest _ mark; do printf '  %s↑%s %-28s %s → %s%s\n' "$TURN" "$PLAIN" "$addon" "${commit:0:7}" "${newest:0:7}" "${mark:+  $mark}"; done < "$WORK/ticked"
    printf '\n  Each is code of somebody else that runs as you.\n\n'
}

raise_ticked() { # the pieces
    local group addon url commit newest lock code
    local -a editor=()
    empty raised not-raised raise-restarts raising
    trap stop_raising INT
    while IFS='|' read -r _ _ group addon url commit newest _; do
        if [ "$group" = nvim ]; then editor+=("$addon"); continue; fi
        code=0
        lock=$(lock_of "$group") && stoppable fetch_one "$group" "$addon" "$url" "$newest" || code=$?
        if [ $code = 2 ]; then note not-raised "$addon, since you changed something in $(tilde "$ADDONS/$group/$addon")"
        elif [ $code != 0 ]; then note not-raised "$addon, which could not be fetched"
        elif raise_line "$HOME/$lock" "$addon" "$commit" "$newest"; then note raised "$addon"; note_restart "$group"
        else note not-raised "$addon, since ~/$lock could not be written. To bring the old version back: dots apply"; fi
    done < "$WORK/ticked"
    [ ${#editor[@]} = 0 ] || raise_editor "${editor[@]}"
    trap - INT
    say_list "Raised here:" "$WORK/raised"
    say_list "Not raised, and as they were:" "$WORK/not-raised"
    [ -s "$WORK/raised" ] || return 1
    sort -u "$WORK/raise-restarts" > "$WORK/restarts" || no_room
    say_list "To try them:" "$WORK/restarts"
    printf 'To send them to your other machines: dots share\nTo go back to the shared versions:   dots addons --back\n'
    [ ! -s "$WORK/not-raised" ]
}
# The editor brings its own from its lock file, so that gets exactly the commits of the yes first
raise_editor() { # the add-ons
    local addon commit newest lock
    lock=$HOME/$(lock_of nvim) || return 0
    for addon in "$@"; do
        IFS='|' read -r _ _ _ _ _ commit newest _ < <(grep "^yes|yes|nvim|${addon//./\\.}|" "$WORK/ticked")
        if raise_line "$lock" "$addon" "$commit" "$newest"; then note raising "$addon|$commit|$newest"
        else note not-raised "$addon, since $(tilde "$lock") could not be written"; fi
    done
    run_editor 300 "+Lazy! restore $*" +qa
    settle_editor
}
# Those that came, and for the others the old line again
settle_editor() {
    local addon commit newest lock folder state
    lock=$HOME/$(lock_of nvim) || return 0
    while IFS='|' read -r addon commit newest; do
        find_addon nvim "$addon" "$newest"
        if [ "$state" = here ]; then note raised "$addon"; note_restart nvim; continue; fi
        raise_line "$lock" "$addon" "$newest" "$commit"
        if [ "$state" = yours ]; then note not-raised "$addon, since you changed something in $(tilde "$folder")"
        else note not-raised "$addon, which the editor could not bring"; fi
    done < "$WORK/raising"
    empty raising
}
# Ctrl-C, and what was raised before it stays
stop_raising() {
    trap '' INT
    stop_fetches
    settle_editor
    printf '\nStopped.\n'
    say_list "Raised here:" "$WORK/raised"
    [ ! -s "$WORK/raised" ] || echo "To go back to the shared versions: dots addons --back"
    exit 130
}
# What to do before a raised add-on shows, as its piece says
note_restart() { # the group
    local name lock
    while IFS='|' read -r name lock; do
        [[ $lock != */"$1"/* ]] || note raise-restarts "${RESTART[$name]}"
    done < "$WORK/addon-locks"
}
lock_of() { awk -F '|' -v g="$1" '{ n = split($2, part, "/"); if (part[n - 1] == g) { print $2; found = 1; exit } } END { exit !found }' "$WORK/addon-locks"; }
# Fails when it has no such line
raise_line() { # the lock file, the add-on, and its old and new commit
    change_lock "$1" -v name="$2" -v old="$3" -v new="$4" '
        { sub(/\r$/, ""); first = $1; gsub(/[":]/, "", first) }
        first == name && index($0, old) { sub(old, new); done = 1 }
        { print }
        END { exit !done }'
}
# Leaves the file whole when there is no room, or when awk fails
change_lock() { # the lock file, and what awk is given
    local file
    file=$(readlink -f -- "$1") || return 1
    shift
    cp -p -- "$file" "$file.part" 2>/dev/null && awk "$@" "$file" 2>/dev/null > "$file.part" && mv -- "$file.part" "$file" || { rm -f -- "${file:?}.part"; return 1; }
}

addons_back() { # the pieces
    local name lock chosen=" $* "
    can_ask || fail "dots addons --back asks first, so it needs a terminal"
    ready_to_change
    make_shared_copy || fail "could not read the shared setup, so nothing was changed"
    empty take tidy remove update same settled
    while IFS='|' read -r name lock; do
        [[ $chosen == *" $name "* ]] && [ -f "$WORK/shared/$lock" ] && ! cmp -s "$WORK/shared/$lock" "$HOME/$lock" || continue
        note take "$lock"
    done < "$WORK/addon-locks"
    [ -s "$WORK/take" ] || { echo "Each lock file is the shared one already."; fetch_addons "$@"; return 0; }
    note_looks
    typed_yes "The add-ons go back to the shared versions." say_addons_back say_addons_back || { echo "Stopped. Nothing was changed."; return 1; }
    still_as_shown
    (umask 077 && mkdir -p "$STATE" "$BACKUPS") && back_up || fail "could not save your lock files in $BACKUPS, so nothing was changed"
    [ -z "$SAVED" ] || printf 'Yours are saved in %s. To bring one back: dots restore\n' "$(tilde "$SAVED")"
    CHANGING=yes
    apply_files force take || fail "the lock files could not be put back"
    empty take
    fetch_addons "$@"
    echo "$GOOD✓$PLAIN Done."
}
say_addons_back() {
    local lock
    printf '\n'
    say_list "Will be the shared one again, with yours saved first:" "$WORK/take"
    empty changes
    while IFS= read -r lock; do
        lines_of_lock "$HOME/$lock" > "$WORK/lock-here"
        lines_of_lock "$WORK/shared/$lock" > "$WORK/lock-shared"
        awk 'FILENAME == ARGV[1] { here[$1] = $3; next }
            !($1 in here) { print $1 ", which comes back"; next }
            here[$1] != $3 { print $1 ", " substr(here[$1], 1, 7) " → " substr($3, 1, 7) }
            { delete here[$1] }
            END { for (name in here) print name ", which is only in yours" }' "$WORK/lock-here" "$WORK/lock-shared" >> "$WORK/changes"
    done < "$WORK/take"
    say_list "What changes:" "$WORK/changes"
}

# A lock file that changed here and in the shared setup, line by line. What was raised, added, or
# taken out here and is not shared yet stays so. All else is as shared, also an add-on that both
# sides raised, since the other machines have that one by now. Their names go to a list. Fails when
# the order or the notes were changed here too, which a line for itself does not show.
merge_lock() { # as shared before, what was shared since, as it is here, as shared now, and the list
    awk -v lost="$5" '
        function id(line, part) { split(line, part); gsub(/[":]/, "", part[1]); return part[1] }
        { sub(/\r$/, ""); text = $0; sub(/,[ \t]*$/, "", text); entry = text ~ /[0-9a-f]{40}/ && text !~ /^[ \t]*#/; name = id(text) }
        FILENAME == ARGV[1] { if (entry) { base[name] = text; known[text] = 1; names[++n] = name } else notes = notes text "\n"; next }
        FILENAME == ARGV[2] { if (entry) known[text] = 1; next }
        FILENAME == ARGV[3] { if (entry) { if (!(name in mine)) here[++m] = name; mine[name] = text } else my_notes = my_notes text "\n"; next }
        { line[++count] = text; is_entry[count] = entry; if (entry) shared[name] = 1; if (text ~ /^[ \t]*}[ \t]*$/) json = 1 }
        function put(what) { out[++o] = what }
        function put_added(i) {
            if (!added) for (i = 1; i <= m; i++) if (!(here[i] in shared) && !(here[i] in base) && !(mine[here[i]] in known)) put(mine[here[i]])
            added = 1
        }
        END {
            for (i = 1; i <= n; i++) if (names[i] in mine) was = was names[i] " "
            for (i = 1; i <= m; i++) if (here[i] in base) is = is here[i] " "
            if (notes != my_notes || was != is) exit 3
            for (i = 1; i <= count; i++) {
                if (!is_entry[i]) {
                    if (line[i] ~ /^# Stays last/ || (json && line[i] ~ /^[ \t]*}/)) put_added()
                    put(line[i]); continue
                }
                name = id(line[i])
                if (!(name in mine)) { if (!(name in base)) put(line[i]) }
                else if (mine[name] in known || mine[name] == line[i]) put(line[i])
                else if (line[i] == base[name]) put(mine[name])
                else { put(line[i]); print name > lost }
            }
            put_added()
            for (i = 1; i <= o; i++) print out[i] (json && out[i] ~ /"commit"/ && out[i + 1] ~ /"commit"/ ? "," : "")
        }' "$1" "$2" "$3" "$4"
}
