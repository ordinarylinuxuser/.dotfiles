# dots share: from a change made here to a commit the owner said yes to (DOT-03). This half touches
# neither the home folder nor the files of the clone, since the commit is made beside them. The way
# from there to GitHub and back is in send.sh.
# Read by bin/dots, and by list.sh when fzf runs it.
# shellcheck shell=bash

# The list changes has a line for each file with its parts under it: the kind, the number of the
# file, the number of the part, yes or no for ticked, and what to show. The kinds: file, part, and
# not for a file that cannot be shared this way, with the reason. The parts themselves are in the
# folder parts, by those numbers.
change_rows() {
    local kind file part on shown next number=0 branch sign
    local -a lines=()
    mapfile -t lines < "$WORK/changes"
    for next in "${lines[@]}"; do
        number=$((number + 1))
        IFS=$'\t' read -r kind file part on shown <<< "$next"
        next=${lines[number]-}
        if [ "$kind" = part ]; then
            if [ "${next%%$'\t'*}" = part ]; then branch=├; else branch=└; fi
            if [ "${1:-}" = plain ]; then
                [ "$on" = yes ] && sign=x || sign=' '
                printf '  [%s] %3d %s %s\n' "$sign" "$number" "$branch" "$shown"
            else
                [ "$on" = yes ] && sign="$GOOD✓$PLAIN" || sign=' '
                printf '%s\tpart\t%s %s%s%s %s\n' "$number" "$sign" "$FAINT" "$branch" "$PLAIN" "$shown"
            fi
        elif [ "${1:-}" = plain ]; then printf '\n  %s\n' "$shown"
        else
            # Its name comes first, and what is said of it after two spaces
            file_icon "${shown%%  *}"
            printf '%s\t%s\t  %s%s%s%s\n' "$number" "$kind" "$ICON" "$BOLD" "$shown" "$PLAIN"
        fi
    done
}
# Ticks the part with this number or takes the tick away, and for a file all its parts
change_turn() {
    local line kind file part on shown chosen of to=yes number=0
    local -a lines=()
    mapfile -t lines < "$WORK/changes" && [ -n "${lines[$1 - 1]-}" ] || return 1
    IFS=$'\t' read -r chosen of _ on _ <<< "${lines[$1 - 1]}"
    [ "$chosen" != not ] || return 0
    [ "$on" != yes ] || to=no
    if [ "$chosen" = file ]; then
        to=no
        for line in "${lines[@]}"; do
            IFS=$'\t' read -r kind file part on _ <<< "$line"
            [ "$kind" != part ] || [ "$file" != "$of" ] || [ "$on" = yes ] || marked newer "$file" "$part" || to=yes
        done
    fi
    for line in "${lines[@]}"; do
        number=$((number + 1))
        IFS=$'\t' read -r kind file part on shown <<< "$line"
        if [ "$kind" = part ] && { [ $number = "$1" ] || { [ "$chosen" = file ] && [ "$file" = "$of" ] && { [ $to = no ] || ! marked newer "$file" "$part"; }; }; }; then on=$to; fi
        printf '%s\t%s\t%s\t%s\t%s\n' "$kind" "$file" "$part" "$on" "$shown" || return 1
    done > "$WORK/changes.new" && mv -- "$WORK/changes.new" "$WORK/changes"
}
change_keys() {
    local on ticked=0
    while IFS=$'\t' read -r _ _ _ on _; do [ "$on" != yes ] || ticked=$((ticked + 1)); done < "$WORK/changes"
    if [ $ticked = 0 ]; then printf ' nothing ticked yet\n'; else printf ' %s✓ %s to share%s\n' "$GOOD" "$ticked" "$PLAIN"; fi
    printf '%s' " ${TURN}Space$PLAIN tick   ${TURN}Enter$PLAIN next   ${TURN}Esc$PLAIN stop"
}
change_preview() {
    local kind file part shown line
    local -a parts=()
    line=$(sed -n "$1p" "$WORK/changes") && IFS=$'\t' read -r kind file part _ shown <<< "$line" || return 0
    case $kind in
        not) cat "$WORK/parts/$file/why"; return ;;
        file)
            echo "Space ticks all its parts."
            echo
            mapfile -t parts < <(cd "$WORK/parts/$file" && printf '%s\n' [0-9]* | sort -n)
            (cd "$WORK/parts/$file" && cat -- "${parts[@]}")
            ;;
        part)
            echo "Your other machines would get this:"
            ! marked newer "$file" "$part" || echo "This is newer in the shared setup, and you kept yours. Sharing it takes the newer one back on every machine."
            ! marked late "$file" "$part" || echo "It comes after the local settings are read, so it wins over them on every machine."
            echo
            cat "$WORK/parts/$file/$part"
            ;;
    esac | from_line | readable | in_colour
}
from_line() { sed 's/^@@ -[0-9,]* +\([0-9]*\).*/  from line \1:/'; }

# Whether a part comes after the local settings are read, or only takes a newer shared one back
marked() { [ -f "$WORK/parts/$2/$1" ] && grep -qx "$3" "$WORK/parts/$2/$1"; } # late or newer, the file, the part

# Why a change cannot be shared from here yet, into REASON and STEP. The private check has to be
# there, and to run at each commit, also at one that is made by hand.
not_guarded() {
    local hooks
    REASON='' STEP=''
    hooks=$(git -C "$CHECKOUT" config --type=path core.hooksPath)
    [[ -z $hooks || $hooks == /* ]] || hooks=$CHECKOUT/$hooks
    hooks=$(readlink -m -- "${hooks:-/}")
    if ! command -v gitleaks >/dev/null; then
        REASON="gitleaks is missing, which finds private details" STEP="sudo pacman -S --needed gitleaks"
    elif [ "$hooks" = "$(readlink -m -- "$CHECKOUT/tools/hooks")" ] && [ -x "$hooks/pre-commit" ]; then return 1
    elif [ "$hooks" = "$(readlink -m -- "$CHECKOUT/.workflow/hooks")" ] && grep -qE '"chain": *"tools/hooks"' "$CHECKOUT/.workflow/config.json" 2>/dev/null; then return 1
    else
        REASON="commits in $CHECKOUT are not checked for private details" STEP="git -C $(printf %q "$CHECKOUT") config core.hooksPath tools/hooks"
    fi
}
# Set-up turns the check on for the clone, unless hooks of another kind are there
guard_the_clone() {
    [ -d "$CHECKOUT/tools/hooks" ] && [ -z "$(git -C "$CHECKOUT" config core.hooksPath)" ] || return 0
    [ -n "$(find "$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-path hooks)" ! -type d ! -name '*.sample' -print -quit 2>/dev/null)" ] || git -C "$CHECKOUT" config core.hooksPath tools/hooks
}

share() {
    local answer code=0
    STEPS=(Changes Check) MERGES=unknown
    case ${1:-} in
        --send) [ $# = 2 ] || misused "--send needs the name of one branch" ;;
        -*) misused "dots share does not take: $1" ;;
    esac
    ready_to_share
    if [ "${1:-}" = --send ]; then send "$2"; return; fi
    start_from_newest
    find_changes "$@"
    if [ ! -s "$WORK/changes" ]; then
        echo "Nothing here differs from the shared setup, so there is nothing to share."
        say_scripts
        return 0
    fi
    say_scripts
    while true; do
        pick_parts || { echo "Stopped. Nothing left this machine."; return 1; }
        code=0
        aside make_commit "a change" || code=$?
        case $code in
            0) ;;
            3) echo "Nothing was ticked, so nothing left this machine."; return 0 ;;
            4)
                printf '\n%s would be empty with what you ticked, and an empty file is taken away from every machine.\n%sEnter%s goes back to the list, q stops: ' "$EMPTIED" "$TURN" "$PLAIN" > /dev/tty
                read_answer && [ "$answer" != q ] || { echo "Stopped. Nothing left this machine."; return 1; }
                continue
                ;;
            *) fail "the change could not be put together, so nothing left this machine" ;;
        esac
        ! show_and_check || break
        printf '      %s→ Keep it in ~/.config/dotfiles/local, or take the tick away%s\n\n  %sEnter%s goes back to the list, q stops: ' "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
        read_answer || return 1
        [ "$answer" != q ] || { echo "Stopped. Nothing left this machine."; return 1; }
    done
    say_yes_and_send make_commit "change $(sed 's|.*/||' "$WORK/shared-files" | sort -u | head -n 3 | paste -sd ' ')"
}
# Why nothing can be shared from here now, or the lock. dots add asks the same.
ready_to_share() {
    can_ask || fail "dots share asks before anything leaves this machine, so it needs a terminal"
    [ -n "$(saved_pieces)" ] || fail "no pieces were chosen on this machine yet. Run dots first"
    ! not_guarded || fail "$REASON, so nothing can be shared. To mend that: $STEP"
    # git would make up an address, from the login name and the name of this machine
    { [ -n "${GIT_AUTHOR_EMAIL:-${EMAIL:-}}" ] || git -C "$CHECKOUT" config --get-regexp '^(user|author)\.email$' >/dev/null; } &&
        AUTHOR=$(git -C "$CHECKOUT" -c user.useConfigOnly=true var GIT_AUTHOR_IDENT 2>/dev/null) || fail "git does not know who you are, so nothing can be shared. It takes: git config --global user.name and user.email"
    lock_home
    ! cannot_change || fail "$REASON, so nothing was shared${STEP:+. $STEP}"
    [ -w "$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-path objects)" ] && [ -w "$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-path refs/heads)" ] || fail "$CHECKOUT/.git cannot be written to, so nothing was shared. To see whose it is: ls -la $(printf %q "$CHECKOUT/.git")"
}
# The newest shared version into BASE, which a change starts from
start_from_newest() {
    local newer code=0
    forget_done
    command -v gh >/dev/null || echo "gh is missing, so the pull request will be yours to open, from an address at the end. With it, dots opens that: sudo pacman -S --needed github-cli"
    echo "Looking for a newer version..."
    find_behind 15 || code=$?
    [ $code != 2 ] || fail "git cannot read $CHECKOUT"
    BASE=$(git -C "$CHECKOUT" rev-parse --verify --quiet "$([ $code = 0 ] && echo FETCH_HEAD || echo origin/master)^{commit}") || fail "git does not know the shared version, so nothing was shared"
    [ $code = 0 ] || echo "There is no network. What you share is kept here on a branch, to send later."
    git -C "$CHECKOUT" merge-base --is-ancestor HEAD "$BASE" || fail "$CHECKOUT has commits that are not shared, so nothing was shared. To see them: git -C $(printf %q "$CHECKOUT") log origin/master..HEAD"
    newer=$(git -C "$CHECKOUT" log --format=%h "HEAD..$BASE" -- home .chezmoiroot) || fail "git cannot read $CHECKOUT"
    [ -z "$newer" ] || fail "this machine is behind the shared setup, and a change has to start from the newest version. Run dots update first"
}
# Nothing private was found. What makes the commit is run once more, with its title
say_yes_and_send() { # what makes it, and the usual title
    local answer code
    printf '  %s✓ No private details found%s\n\n' "$GOOD" "$PLAIN"
    ask_title "$2" || { echo "Stopped. Nothing left this machine."; return 1; }
    aside "$1" "$TITLE" || fail "the change could not be put together, so nothing left this machine"
    if [ $OFFLINE = no ]; then
        code=0
        github_merges || code=$?
        case $code in 0) MERGES=yes ;; 1) MERGES=no ;; esac
    fi
    aside typed_yes "Share \"$TITLE\"." say_where say_public || { echo "Stopped. Nothing left this machine."; return 1; }
    [ $OFFLINE = yes ] || taken_names || true
    BRANCH=$(free_branch "$TITLE")
    # Only now does the commit come into the clone
    { aside git -C "$CHECKOUT" rev-list --objects "$COMMIT" "^$BASE" | cut -d ' ' -f 1 | aside git -C "$CHECKOUT" pack-objects -q --stdout | git -C "$CHECKOUT" unpack-objects -q; } || fail "git cannot keep the change, so nothing left this machine"
    # The note first: one without a branch is never listed, and a branch without a note is lost
    note_unsent "$BRANCH" "$COMMIT" || fail "it could not be noted, so nothing left this machine"
    if ! git -C "$CHECKOUT" branch --no-track "$BRANCH" "$COMMIT"; then
        forget_unsent "$BRANCH"
        fail "git cannot make the branch, so nothing left this machine"
    fi
    # Before it is sent, which can end the run in many ways
    [ -z "${AFTER_YES:-}" ] || $AFTER_YES
    if [ $OFFLINE = yes ]; then
        printf 'It is kept on the branch %s here, and nothing left this machine. To send it once there is a network:\n  dots share --send %s\n' "$BRANCH" "$BRANCH"
        return 1
    fi
    send "$BRANCH"
}

# Runs something with a place of its own for what git writes. A change that was stopped leaves no
# copy in the clone that way, also not of the private detail it was stopped for.
aside() {
    local clone
    clone=$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-common-dir)/objects && mkdir -p "$WORK/objects" || no_room
    GIT_OBJECT_DIRECTORY=$WORK/objects GIT_ALTERNATE_OBJECT_DIRECTORIES=$clone "$@"
}

# The files that differ from the shared setup, each in its parts, into the list changes
find_changes() { # the names of files or folders, or none for all
    local kind path source number=0 name found blob mode
    local -a names=() kinds=() paths=()
    # By source: its blob and mode at BASE. By path: the blob and checksum of the shared copy.
    local -A blob_of=() shared_blob=() shared_sum=()
    declare -gA MODES=()
    empty changes
    mkdir "$WORK/parts" || no_room
    differences > "$WORK/differences" || fail "${LOAD_SAYS:-could not compare this machine with the shared setup}"
    make_shared_copy || fail "could not read the shared setup"
    for name in "$@"; do
        case $(readlink -m -- "$name")/ in "$(readlink -m -- "$CHECKOUT/scripts")"/*) say_scripts; echo "The scripts are files of $CHECKOUT itself, so git shares them, and not dots share."; exit 1 ;; esac
        found=$(name_in_setup "$name") || fail "$name is no file of the setup. To share a new one, a piece has to bring it"
        names+=("$found")
    done
    while IFS=$'\t' read -r kind path; do
        if [ $# -gt 0 ]; then
            for name in "${names[@]}" ''; do [[ -n $name && $path != "$name" && $path != "$name"/* ]] || break; done
            [ -n "$name" ] || continue
        fi
        case $kind in
            changed | earlier | deleted | blocking | unread) kinds+=("$kind") paths+=("$path") ;;
            *) if [ $# = 1 ] && [ "$path" = "${names[0]}" ]; then echo "$(clean "$path") is not changed here. The shared one is newer, or not here yet: dots apply"; exit 0; fi ;;
        esac
    done < "$WORK/differences"
    if [ ${#paths[@]} = 0 ]; then
        [ $# = 0 ] || { echo "It is the same as the shared one."; exit 0; }
        return 0
    fi
    # Asked once for all of them, since there can be hundreds
    seq ${#paths[@]} | (cd "$WORK/parts" && xargs mkdir) || no_room
    cm source-path "${paths[@]/#/$HOME/}" > "$WORK/sources" && [ "$(count sources)" = ${#paths[@]} ] || fail "chezmoi does not know where each file comes from"
    git -C "$CHECKOUT" ls-tree -r -z "$BASE" -- home > "$WORK/tree" || fail "git cannot read $CHECKOUT"
    while IFS= read -rd '' source; do
        read -r mode _ blob <<< "${source%%$'\t'*}"
        source=${source#*$'\t'}
        blob_of[$source]=$blob MODES[$source]=$mode
    done < "$WORK/tree"
    for path in "${paths[@]}"; do [ ! -f "$WORK/shared/$path" ] || [ -L "$WORK/shared/$path" ] || printf '%s\n' "$path"; done > "$WORK/shared-here" || no_room
    (cd "$WORK/shared" && git hash-object --no-filters --stdin-paths) < "$WORK/shared-here" > "$WORK/shared-blobs" && [ "$(count shared-here)" = "$(count shared-blobs)" ] || fail "could not read the shared setup"
    while IFS= read -r path && IFS= read -r blob <&3; do shared_blob[$path]=$blob; done < "$WORK/shared-here" 3< "$WORK/shared-blobs"
    (cd "$WORK/shared" && tr '\n' '\0' < "$WORK/shared-here" | xargs -0r sha256sum --zero --) | tr '\0' '\n' > "$WORK/shared-sums" || fail "could not read the shared setup"
    while IFS= read -r path; do shared_sum[${path:66}]=${path:0:64}; done < "$WORK/shared-sums"
    while IFS= read -r source <&5; do
        kind=${kinds[number]} path=${paths[number]} source=${source#"$REPO"/}
        number=$((number + 1))
        if [ "$kind" = deleted ]; then not_this_way "it was deleted here, which cannot be shared yet"; continue
        elif [ "$kind" = unread ]; then not_this_way "it cannot be read"; continue; fi
        printf '%s\n%s\n' "$path" "$source" > "$WORK/parts/$number/names" || no_room
        if [ "$kind" = blocking ] || [ -L "$HOME/$path" ] || [ -L "$WORK/shared/$path" ] || [ ! -f "$HOME/$path" ]; then not_this_way "one of the two is a link or a folder"
        elif [[ $source == *.tmpl ]]; then
            if [ $# = 0 ]; then not_this_way "it is made from a template. Name it, and dots opens that: dots share $(printf %q "$path")"
            else edit_template "$path" "$source"; fi
        elif [ "${blob_of[$source]-none}" != "${shared_blob[$path]-}" ]; then not_this_way "it is made by a script of the setup"
        else split_change "$WORK/shared/$path" "$HOME/$path"; fi
    done 5< "$WORK/sources"
    # What the parts say is from files, which can hold anything, and can be cut inside a letter.
    # iconv drops such a piece, and ends with 1 for it
    { iconv -c -f UTF-8 -t UTF-8 < "$WORK/changes" || [ $? = 1 ]; } | readable > "$WORK/changes.new" && [ "$(count changes)" = "$(count changes.new)" ] && mv -- "$WORK/changes.new" "$WORK/changes" || no_room
}
# The name from the home folder, for a file or folder named from there, from here, or in full
name_in_setup() {
    local name=${1%/} path try
    for try in "${name#"$HOME"/}" "$(realpath -m -s --relative-to="$HOME" -- "$name")"; do
        while IFS= read -r path; do
            if [ "$path" = "$try" ] || [[ $path == "$try"/* ]]; then printf '%s' "$try"; return 0; fi
        done < "$WORK/managed"
    done
    return 1
}
# The scripts of ~/scripts are in the clone itself, so git shares them
say_scripts() {
    local changed
    changed=$(git -C "$CHECKOUT" status --porcelain -- scripts 2>/dev/null) && [ -n "$changed" ] || return 0
    printf 'Changed in the clone itself, and shared from there with git:\n%s\n' "$changed" | readable
}
not_this_way() { # sets a row for the file that find_changes is at
    note changes "not"$'\t'"$number"$'\t0\tno\t'"${path//$UNSAFE/?}  $1"
    printf 'This one cannot be shared here:\n%s\n' "$1" > "$WORK/parts/$number/why" || no_room
}
# A template cannot be made from its result, so the owner changes it, with the difference beside it
edit_template() { # the path, and its template
    local old=$WORK/parts/$number/template new=$WORK/parts/$number/${2##*/}
    git -C "$CHECKOUT" cat-file blob "$BASE:$2" > "$old" && cp -- "$old" "$new" || no_room
    echo "$(clean "$1") is made from a template. This is what you changed in the result:"
    git_diff --no-index -- "$WORK/shared/$1" "$HOME/$1" | sed '1,/^@@/{/^@@/!d}' | from_line | readable | in_colour
    printf '\nYour editor opens the template, for you to make the same change there. Enter goes on, q stops: '
    read_answer && [ "$answer" != q ] || { echo "Stopped. Nothing left this machine."; exit 1; }
    # Without the lock, which an editor in a window of its own would keep
    ${EDITOR:-vi} "$new" < /dev/tty > /dev/tty 8<&- || fail "the editor ended with an error, so nothing left this machine. It was: ${EDITOR:-vi}"
    while [ -f "$new" ] && cmp -s "$old" "$new"; do
        printf 'Nothing changed in the template yet. Save it in the editor, then Enter; q stops: '
        read_answer && [ "$answer" != q ] || { echo "Stopped. Nothing left this machine."; exit 1; }
    done
    [ -f "$new" ] || fail "the editor took the template away, so nothing left this machine"
    split_change "$old" "$new"
}
# One part for each place that differs, in a file of its own, and its row
split_change() { # the shared file, and the one from here
    local code=0
    local folder=$WORK/parts/$number
    # The one from here can change in the meantime
    cp -- "$2" "$folder/new" && printf '%s\n' "$1" > "$folder/old" || no_room
    # A zero anywhere can make git call the file no text, and then it shows nothing of it
    if LC_ALL=C grep -qaP '\x00' -- "$1" "$folder/new"; then not_this_way "it is not text"; return; fi
    git_diff --no-index -- "$1" "$folder/new" > "$folder/all" || code=$?
    [ $code -le 1 ] || no_room
    [ -s "$folder/all" ] && find_newer || true
    LC_ALL=C awk -v to="$folder/" -v number="$number" -v path="${path//$UNSAFE/?}" -v late="$folder/late" -v newer="$folder/newer" -v rows="$WORK/changes" '
        function row(   text) {
            if (!n) return
            if (reads && line > reads && comes != "") print n >> late
            text = comes != "" ? comes : "without: " goes
            gsub(/\t/, " ", text)
            if (n in is_newer) text = "(newer in the shared setup) " text
            list = list "part\t" number "\t" n "\tno\tline " (line ? line : 1) "  " substr(text, 1, 60) "\n"
        }
        BEGIN { while ((getline part < newer) > 0) is_newer[part] }
        FILENAME ~ /\/new$/ { if (/dotfiles\/local/ && !/^[ \t]*(#|--|\/\/|")/) reads = FNR; next }
        /^@@/ { row(); n++; match($0, /\+[0-9]+/); line = substr($0, RSTART + 1, RLENGTH - 1) + 0; comes = goes = "" }
        n { print > (to n) }
        n && comes == "" && /^\+.*[^ \t\r]/ { comes = substr($0, 2) }
        n && goes == "" && /^-.*[^ \t\r]/ { goes = substr($0, 2) }
        /^@@/ && n > 1 { close(to (n - 1)) }
        END {
            row(); if (!n) exit 3
            printf "file\t%s\t0\tno\t%s  %d part%s\n%s", number, path, n, n == 1 ? "" : "s", list >> rows
        }' "$folder/new" "$folder/all" || code=$?
    case $code in 0 | 1) ;; 3) not_this_way "only its mode differs, which cannot be shared yet" ;; *) no_room ;; esac
}
# When the owner kept a file at an update, it also differs in what became newer since. Those parts
# are where the file from here is still as dots last wrote it, which a checksum tells.
find_newer() {
    local sum=${RECORDED[$HOME/$path]-} commit
    [ -n "$sum" ] && [[ $source != *.tmpl ]] && [ "${shared_sum[$path]-}" != "$sum" ] || return 0
    while IFS= read -r commit; do
        git -C "$CHECKOUT" cat-file blob "$commit:$source" > "$folder/was" 2>/dev/null && [ "$(sha256sum < "$folder/was")" = "$sum  -" ] || continue
        git_diff --no-index -- "$folder/was" "$folder/new" > "$folder/mine"
        awk '
            /^@@/ {
                match($0, /\+[0-9]+(,[0-9]+)?/); split(substr($0, RSTART + 1, RLENGTH - 1), new, ",")
                from = new[1] + 0; to = new[2] == "" ? from : new[2] == 0 ? from + 1 : from + new[2] - 1
                if (FILENAME == mine) { mine_from[++n] = from; mine_to[n] = to; next }
                part++; touched = 0
                for (i = 1; i <= n; i++) if (from <= mine_to[i] && mine_from[i] <= to) touched = 1
                if (!touched) print part
            }' mine="$folder/mine" "$folder/mine" "$folder/all" > "$folder/newer" || no_room
        return 0
    done < <(git -C "$CHECKOUT" log --format=%H -n 200 "$BASE" -- ":(literal)$source")
}
# A difference with none of the settings of the owner or of a file in the repo for how it looks
git_diff() {
    env -u GIT_DIFF_OPTS -u GIT_EXTERNAL_DIFF git -C "$CHECKOUT" -c core.quotePath=false diff --text --no-ext-diff --no-textconv --no-color --no-renames --no-relative \
        --unified=0 --inter-hunk-context=0 --src-prefix=a/ --dst-prefix=b/ -O/dev/null "$@"
}

pick_parts() {
    local again answer number
    if pretty; then
        change_rows > "$WORK/change-rows" || no_room
        # shellcheck disable=SC2016 # for the shell that fzf starts
        again='transform-footer(bash "$DOTS_LIST" change-keys)+reload-sync(bash "$DOTS_LIST" change-rows)'
        # shellcheck disable=SC2016
        list_with_fzf changes --track --id-nth 1 --header "$(list_steps 1)" --list-label ' What do you want to share? ' --footer "$(change_keys)" --preview 'bash "$DOTS_LIST" change-preview {1}' \
            --bind "space:execute-silent(bash \"\$DOTS_LIST\" change-turn {1})+$again" < "$WORK/change-rows" > /dev/null
        return
    fi
    while true; do
        { change_rows plain; printf '\nNumbers to tick, d and a number for the difference, Enter to go on, q to stop: '; } > /dev/tty
        read_answer || return 1
        case $answer in
            '') return 0 ;;
            q) return 1 ;;
            d*) number=${answer//[!0-9]/}; change_preview "${number:-1}" | in_pages ;;
            *) for number in ${answer//[!0-9 ]/ }; do change_turn $((10#$number)) 2>/dev/null || echo "No part has the number $number." > /dev/tty; done ;;
        esac
    done
}

# A commit on BASE with the ticked parts, into COMMIT. It is in no branch yet, and is made with an
# index of its own, so that neither the clone nor a hook has a part in it. Fails with 3 when
# nothing is ticked.
make_commit() { # its title
    local kind file part on source blob path
    local -a order=()
    local -A ticked=() parts=()
    local index=$WORK/share-index
    rm -f -- "$index"
    GIT_INDEX_FILE=$index git -C "$CHECKOUT" read-tree "$BASE" || return 1
    empty shared-files shared-sources
    while IFS=$'\t' read -r kind file part on _; do
        [ "$kind" = part ] || continue
        parts[$file]+=" $part"
        [ "$on" = yes ] || continue
        [ -n "${ticked[$file]-}" ] || order+=("$file")
        ticked[$file]+=" $part"
    done < "$WORK/changes"
    for file in "${order[@]}"; do
        { IFS= read -r path && IFS= read -r source; } < "$WORK/parts/$file/names" || return 1
        # shellcheck disable=SC2086 # the numbers of the parts
        put_together "$WORK/parts/$file" ${ticked[$file]} || return 1
        # With every part it has to be the file from here
        [ "${ticked[$file]}" != "${parts[$file]}" ] || cmp -s "$WORK/parts/$file/result" "$WORK/parts/$file/new" || return 1
        # chezmoi takes an empty file away, unless its name says that it may be empty
        if [[ ${source##*/} != *empty_* ]] && ! grep -q -a '[^[:space:]]' "$WORK/parts/$file/result"; then EMPTIED=$path; return 4; fi
        blob=$(git -C "$CHECKOUT" hash-object -w --path="$source" --stdin < "$WORK/parts/$file/result") || return 1
        [ -n "${MODES[$source]-}" ] && GIT_INDEX_FILE=$index git -C "$CHECKOUT" update-index --cacheinfo "${MODES[$source]},$blob,$source" || return 1
        note shared-files "$path"
        note shared-sources "$source"
    done
    [ -s "$WORK/shared-files" ] || return 3
    commit_index "$index" "$1"
}
# What is in an index as a commit on BASE, by the owner alone, into COMMIT
commit_index() { # the index, and the title
    local tree name=${AUTHOR% <*} mail=${AUTHOR##*<}
    mail=${mail%%>*}
    tree=$(GIT_INDEX_FILE=$1 git -C "$CHECKOUT" write-tree) && COMMIT=$(printf 'dotfiles: %s\n' "$2" |
        GIT_AUTHOR_NAME=$name GIT_AUTHOR_EMAIL=$mail GIT_COMMITTER_NAME=$name GIT_COMMITTER_EMAIL=$mail git -C "$CHECKOUT" commit-tree "$tree" -p "$BASE")
}
# The shared file with only the ticked parts in it. Where a part comes to stand depends on those
# before it that were left out, so the numbers are worked out again.
put_together() { # the folder of the file, and the parts
    local folder=$1 part
    shift
    rm -rf -- "${folder:?}/apply" && mkdir "$folder/apply" && cp -- "$(< "$folder/old")" "$folder/apply/file" || return 1
    {
        printf -- '--- a/file\n+++ b/file\n'
        for part in $(printf '%s\n' "$@" | sort -n); do cat "$folder/$part"; done | awk '
            /^@@/ {
                match($0, /-[0-9]+(,[0-9]+)?/); split(substr($0, RSTART + 1, RLENGTH - 1), old, ","); if (old[2] == "") old[2] = 1
                match($0, /\+[0-9]+(,[0-9]+)?/); split(substr($0, RSTART + 1, RLENGTH - 1), new, ","); if (new[2] == "") new[2] = 1
                first = old[2] == 0 ? old[1] + 1 : old[1]
                at = first + moved
                printf "@@ -%d,%d +%d,%d @@\n", old[1], old[2], at, new[2]
                moved += new[2] - old[2]; next
            }
            { print }'
    } > "$folder/patch"
    (cd "$folder/apply" && GIT_CEILING_DIRECTORIES=$folder git -c core.whitespace= -c apply.whitespace=nowarn apply --unidiff-zero --whitespace=nowarn ../patch) && cp -- "$folder/apply/file" "$folder/result"
}

look_for_private() { (cd "$CHECKOUT" && "$REPO/tools/private-check" range "$1"); }

# Every line that becomes public
say_public() {
    local path source part file on late=no newer=no
    printf '  %sThis becomes public:%s\n' "$BOLD" "$PLAIN"
    while IFS= read -r path <&4 && IFS= read -r source <&5; do
        printf '\n  %s\n' "${path//$UNSAFE/?}"
        git_diff "$BASE" "$COMMIT" -- ":(literal)$source" | sed '1,/^@@/d; /^@@/d; /^\\ No newline/d' > "$WORK/public" || return 1
        if [ ! -s "$WORK/public" ]; then
            # Only a new file with nothing in it has nothing to show
            ! git -C "$CHECKOUT" cat-file -e "$BASE:$source" 2>/dev/null && [ "$(git -C "$CHECKOUT" cat-file -s "$COMMIT:$source")" = 0 ] || return 1
            echo "    (an empty file)"
        fi
        sed -E 's/^([+-])/\1 /' "$WORK/public" | readable | in_colour | sed 's/^/    /'
    done 4< "$WORK/shared-files" 5< "$WORK/shared-sources"
    [ ! -f "$WORK/changes" ] || while IFS=$'\t' read -r _ file part on _ <&4; do
        [ "$on" = yes ] || continue
        ! marked late "$file" "$part" || late=yes
        ! marked newer "$file" "$part" || newer=yes
    done 4< "$WORK/changes"
    [ $late = no ] || printf '\n  %s! A line of it comes after the local settings are read, so it wins over them on every machine.%s\n' "$WARN" "$PLAIN"
    [ $newer = no ] || printf '\n  %s! A part of it takes back what is newer in the shared setup.%s\n' "$WARN" "$PLAIN"
    echo
}
# The second step, for a change and for a new piece: shows all of COMMIT, and has it checked. Fails
# when there is a private detail, and ends the run when that cannot be told.
show_and_check() {
    local code=0
    printf '\n%s\n\n' "$(list_steps 2)"
    aside say_public || fail "what becomes public cannot be shown, so nothing left this machine"
    aside look_for_private "$BASE..$COMMIT" > "$WORK/private-found" 2>&1 || code=$?
    [ $code != 0 ] || return 0
    [ $code = 1 ] || { readable < "$WORK/private-found" >&2; fail "it could not be checked for private details, so nothing left this machine"; }
    printf '  %s✗ Private details, so this cannot be shared%s\n' "$GOES" "$PLAIN"
    readable < "$WORK/private-found" | sed 's/^/      /'
    return 1
}
# What the change does, in the words of the owner, which become public too
ask_title() {
    local usual=$1 code
    while true; do
        forget_typed
        printf '  What does it do, in a few words? Enter takes "%s", q stops: ' "${usual//$UNSAFE/?}" > /dev/tty
        read_answer || return 1
        [ "$answer" != q ] || return 1
        TITLE=${answer:-$usual}
        TITLE=${TITLE//$UNSAFE/ }
        TITLE=${TITLE:0:60}
        code=0
        printf '%s\n' "$TITLE" | "$REPO/tools/private-check" text > "$WORK/private-found" 2>&1 || code=$?
        case $code in
            0) return 0 ;;
            1) echo "  That has a private detail in it. Try other words." > /dev/tty ;;
            *) fail "it could not be checked for private details, so nothing left this machine" ;;
        esac
    done
}
say_where() {
    local who merger
    case $MERGES in
        yes) merger="GitHub merges once its check passes" ;;
        no) merger="you merge yourself" ;;
        *) merger="GitHub merges once its check passes, where it is set up for that. Anywhere else you merge it" ;;
    esac
    who=$(git -C "$CHECKOUT" log -1 --format='%an <%ae>' "$COMMIT")
    printf '\n  It goes on a branch, with a pull request that %s.\n  Public with it: %s\n\n' "$merger" "${who//$UNSAFE/?}"
}
