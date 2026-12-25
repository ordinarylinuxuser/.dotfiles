# dots share: from a change made here to a pull request (DOT-03). It touches neither the home
# folder nor the files of the clone: the commit is made beside them, and only a branch comes of it.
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
        else printf '%s\t%s\t  %s%s%s\n' "$number" "$kind" "$BOLD" "$shown" "$PLAIN"; fi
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
    local newer answer code=0
    STEPS=(Changes Check)
    case ${1:-} in
        --send) [ $# = 2 ] || { usage >&2; exit 1; } ;;
        -*) usage >&2; exit 1 ;;
    esac
    can_ask || fail "dots share asks before anything leaves this machine, so it needs a terminal"
    [ -n "$(saved_pieces)" ] || fail "no pieces were chosen on this machine yet. Run dots first"
    ! not_guarded || fail "$REASON, so nothing can be shared. To mend that: $STEP"
    # git would make up an address, from the login name and the name of this machine
    { [ -n "${GIT_AUTHOR_EMAIL:-${EMAIL:-}}" ] || git -C "$CHECKOUT" config --get-regexp '^(user|author)\.email$' >/dev/null; } &&
        AUTHOR=$(git -C "$CHECKOUT" -c user.useConfigOnly=true var GIT_AUTHOR_IDENT 2>/dev/null) || fail "git does not know who you are, so nothing can be shared. It takes: git config --global user.name and user.email"
    lock_home
    ! cannot_change || fail "$REASON, so nothing was shared${STEP:+. $STEP}"
    [ -w "$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-path objects)" ] && [ -w "$(git -C "$CHECKOUT" rev-parse --path-format=absolute --git-path refs/heads)" ] || fail "$CHECKOUT/.git cannot be written to, so nothing was shared. To see whose it is: ls -la $(printf %q "$CHECKOUT/.git")"
    if [ "${1:-}" = --send ]; then send "$2"; return; fi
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
        printf '\n%s\n\n' "$(list_steps 2)"
        aside say_public || fail "what becomes public cannot be shown, so nothing left this machine"
        code=0
        aside look_for_private "$BASE..$COMMIT" > "$WORK/private-found" 2>&1 || code=$?
        [ $code != 0 ] || break
        [ $code = 1 ] || { readable < "$WORK/private-found" >&2; fail "it could not be checked for private details, so nothing left this machine"; }
        say_found
        read_answer || return 1
        [ "$answer" != q ] || { echo "Stopped. Nothing left this machine."; return 1; }
    done
    printf '  %s✓ No private details found%s\n\n' "$GOOD" "$PLAIN"
    ask_title || { echo "Stopped. Nothing left this machine."; return 1; }
    aside make_commit "$TITLE" || fail "the change could not be put together, so nothing left this machine"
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
    local kind file part on source blob tree path name=${AUTHOR% <*} mail=${AUTHOR##*<}
    mail=${mail%%>*}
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
    tree=$(GIT_INDEX_FILE=$index git -C "$CHECKOUT" write-tree) && COMMIT=$(printf 'dotfiles: %s\n' "$1" |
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
        git_diff "$BASE" "$COMMIT" -- ":(literal)$source" | sed '1,/^@@/d; /^@@/d; /^\\ No newline/d' > "$WORK/public" && [ -s "$WORK/public" ] || return 1
        sed -E 's/^([+-])/\1 /' "$WORK/public" | readable | in_colour | sed 's/^/    /'
    done 4< "$WORK/shared-files" 5< "$WORK/shared-sources"
    while IFS=$'\t' read -r _ file part on _ <&4; do
        [ "$on" = yes ] || continue
        ! marked late "$file" "$part" || late=yes
        ! marked newer "$file" "$part" || newer=yes
    done 4< "$WORK/changes"
    [ $late = no ] || printf '\n  %s! A line of it comes after the local settings are read, so it wins over them on every machine.%s\n' "$WARN" "$PLAIN"
    [ $newer = no ] || printf '\n  %s! A part of it takes back what is newer in the shared setup.%s\n' "$WARN" "$PLAIN"
    echo
}
say_found() {
    printf '  %s✗ Private details, so this cannot be shared%s\n' "$GOES" "$PLAIN"
    readable < "$WORK/private-found" | sed 's/^/      /'
    printf '      %s→ Keep it in ~/.config/dotfiles/local, or take the tick away%s\n\n  %sEnter%s goes back to the list, q stops: ' "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
}
# What the change does, in the words of the owner, which become public too
ask_title() {
    local usual code
    usual="change $(sed 's|.*/||' "$WORK/shared-files" | sort -u | head -n 3 | paste -sd ' ')"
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
    local who
    who=$(git -C "$CHECKOUT" log -1 --format='%an <%ae>' "$COMMIT")
    printf '\n  It goes on a branch, with a pull request that you merge yourself.\n  Public with it: %s\n\n' "${who//$UNSAFE/?}"
}
# The branches that GitHub has, since this clone only knows of master
taken_names() { GIT_TERMINAL_PROMPT=0 timeout --foreground 20 git -C "$CHECKOUT" ls-remote --heads origin > "$WORK/taken" 2> "$WORK/push" 8<&- || { : > "$WORK/taken"; return 1; }; }
free_branch() { # the title
    local slug number=1 name
    slug=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | LC_ALL=C sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g' | cut -c1-32 | sed 's/-$//')
    name=dotfiles/${slug:-change}
    while git -C "$CHECKOUT" show-ref --verify --quiet "refs/heads/$name" || { [ -f "$WORK/taken" ] && grep -q $'\t'"refs/heads/$name\$" "$WORK/taken"; }; do
        number=$((number + 1))
        name=dotfiles/${slug:-change}-$number
    done
    printf '%s' "$name"
}

# What was shared here and is not in a pull request yet: the branch, the commit the owner said yes
# to, and whether it is on GitHub already
note_unsent() { # with a third word, that it is on GitHub
    (umask 077 && mkdir -p "$STATE") && write_unsent "$1" "$(printf '%s\t%s\t%s' "$1" "$2" "${3:-here}")"
}
forget_unsent() { [ ! -f "$STATE/unsent" ] || write_unsent "$1"; }
# The whole list anew in one move, so that a run that is stopped leaves the old or the new one
write_unsent() { # the branch, and its line, or nothing to take it out
    (umask 077 && { [ ! -f "$STATE/unsent" ] || awk -F '\t' -v b="$1" '$1 != b' "$STATE/unsent"; [ -z "${2:-}" ] || printf '%s\n' "$2"; } > "$STATE/unsent.new") && mv -f -- "$STATE/unsent.new" "$STATE/unsent" || return 1
    [ -s "$STATE/unsent" ] || rm -f -- "${STATE:?}/unsent"
}
# Those that still wait: the branch is there, and master does not have its change yet
still_unsent() {
    local branch commit where
    [ -f "$STATE/unsent" ] || return 0
    while IFS=$'\t' read -r branch commit where; do
        git -C "$CHECKOUT" show-ref --verify --quiet "refs/heads/$branch" && ! in_master "$branch" || continue
        printf '%s\t%s\t%s\n' "$branch" "$commit" "$where"
    done < "$STATE/unsent"
}
# Lets go of those whose change is in master, and of a note without a branch
forget_done() {
    local branch
    [ -f "$STATE/unsent" ] || return 0
    still_unsent | cut -f 1 > "$WORK/still" || no_room
    while IFS=$'\t' read -r branch _; do listed "$branch" still || done_with; done < <(cat -- "$STATE/unsent")
}
in_master() { # whether putting this branch into master would change nothing
    local tree
    tree=$(git -C "$CHECKOUT" merge-tree --write-tree refs/remotes/origin/master "refs/heads/$1" 2>/dev/null) && [ "$tree" = "$(git -C "$CHECKOUT" rev-parse 'refs/remotes/origin/master^{tree}' 2>/dev/null)" ]
}

# Pushes a branch that dots share made, and opens its pull request. What cannot be sent stays
# here, and can be sent later. No other branch goes this way, since nobody saw what is in it.
send() {
    local branch=$1 noted where title url remote there state code=0
    IFS=$'\t' read -r noted where < <(awk -F '\t' -v b="$branch" '$1 == b { print $2 "\t" $3 }' "$STATE/unsent" 2>/dev/null)
    [ -n "$noted" ] || fail "$branch is no change that dots share left here. dots check lists those"
    if ! git -C "$CHECKOUT" show-ref --verify --quiet "refs/heads/$branch"; then
        forget_unsent "$branch"
        fail "the branch $branch is gone from $CHECKOUT, so there is nothing to send"
    fi
    [ "$(git -C "$CHECKOUT" rev-parse "refs/heads/$branch")" = "$noted" ] || fail "$branch changed since you said yes to it. To send it as it is now, use git"
    echo "Sending it..."
    if ! GIT_TERMINAL_PROMPT=0 timeout --foreground 20 git -C "$CHECKOUT" fetch --quiet origin '+refs/heads/master:refs/remotes/origin/master' 2> "$WORK/push" 8<&- || ! taken_names; then not_sent; fi
    there=$(awk -F '\t' -v r="refs/heads/$branch" '$2 == r { print $1 }' "$WORK/taken")
    if in_master "$branch"; then
        done_with "The shared setup has this change already."
        return
    fi
    # An older pull request can have had the same name of a branch, so it has to hold this commit.
    # It was there, and its pull request came to an end, also when that was merged with an edit
    if [ "$where" = sent ]; then
        state=$(cd "$CHECKOUT" && timeout --foreground 30 gh pr view "$branch" --json state,commits -q "select(any(.commits[]; .oid == \"$noted\")) | .state" 2>/dev/null < /dev/null 8<&-)
        if [ "$state" = MERGED ] || [ "$state" = CLOSED ] || { [ -z "$state" ] && [ -z "$there" ]; }; then
            done_with "Its pull request is ${state:-over}${state:+ on GitHub}, so there is nothing to send. What still differs here can be shared anew: dots share"
            return
        fi
    fi
    # Looked at once more, since the rules can be newer than the yes
    if ! look_for_private "$noted~..$noted" >&2; then
        [ -z "$there" ] || fail "$branch is on GitHub already, so what is named above is public. Change that value, and take the branch away: git -C $(printf %q "$CHECKOUT") push origin --delete $branch"
        fail "$branch was not sent"
    fi
    title=$(git -C "$CHECKOUT" log -1 --format=%s "$noted")
    if [ -n "$there" ] && [ "$there" != "$noted" ]; then
        # Another machine took the name. Its change stays as it is
        remote=$(free_branch "${title#dotfiles: }") && note_unsent "$remote" "$noted" && git -C "$CHECKOUT" branch -m "$branch" "$remote" && forget_unsent "$branch" || fail "git cannot rename the branch $branch, so it was not sent"
        branch=$remote
    fi
    if ! GIT_TERMINAL_PROMPT=0 timeout --foreground 60 git -C "$CHECKOUT" -c core.hooksPath=/dev/null push --quiet --no-follow-tags origin "refs/heads/$branch:refs/heads/$branch" 2> "$WORK/push" 8<&-; then not_sent; fi
    note_unsent "$branch" "$noted" sent
    echo "Opening the pull request..."
    git -C "$CHECKOUT" diff --name-only "$noted~" "$noted" | sed 's/^/- /; 1i Shared from a machine with dots share:\n' > "$WORK/body"
    if command -v gh >/dev/null; then
        url=$(cd "$CHECKOUT" && { timeout --foreground 30 gh pr view "$branch" --json url,state -q 'select(.state == "OPEN") | .url' 2>/dev/null < /dev/null | grep . ||
            timeout --foreground 60 gh pr create --head "$branch" --base master --title "$title" --body-file "$WORK/body" 2> "$WORK/gh" < /dev/null; } 8<&-) || code=1
    else
        code=1
        echo "gh is missing, which opens a pull request. To install it: sudo pacman -S --needed github-cli" > "$WORK/gh"
    fi
    if [ $code != 0 ]; then
        say_trouble "$WORK/gh"
        remote=$(git -C "$CHECKOUT" remote get-url origin | sed -E 's#^(git@|ssh://git@)github\.com[:/]#https://github.com/#; s#\.git$##')
        fail "the branch $branch is on GitHub, and has no pull request yet. To open one:"$'\n'"  dots share --send $branch$([[ $remote != https://github.com/* ]] || printf '\n  or %s' "$remote/compare/$branch?expand=1")"
    fi
    done_with
    printf '\n%s✓%s Shared. The pull request is for you to merge:\n  %s\n\nUntil it is merged and this machine is updated, the change stays here as yours. Do both before you share more of the same file.\n' "$GOOD" "$PLAIN" "$url"
}
not_sent() {
    say_trouble "$WORK/push"
    [ "$where" != sent ] || fail "GitHub cannot be reached. The branch $branch is there already, and has no pull request yet. To try again:"$'\n'"  dots share --send $branch"
    fail "it could not be sent. It is safe on the branch $branch here, and nothing was changed. To try again:"$'\n'"  dots share --send $branch"
}
done_with() { # what to say
    forget_unsent "$branch"
    git -C "$CHECKOUT" branch -q -D "$branch" 2>/dev/null
    [ $# = 0 ] || echo "$1"
}
# What git or gh said, without its hints, and without a sign-in that stands in an address
say_trouble() { grep -v '^hint:' "$1" | tail -n 4 | sed -E 's#([a-z]+://)[^/@ ]*@#\1#g' | readable >&2; }
