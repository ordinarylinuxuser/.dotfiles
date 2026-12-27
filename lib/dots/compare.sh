# How this machine differs from the shared setup: dots status and dots diff. Changes nothing.
# Read by bin/dots.
# shellcheck shell=bash

# Each file or link chezmoi wrote here: its checksum, a bar, and its whole path
record() {
    [ -s "$RECORD" ] || return 0
    cm state get-bucket --bucket entryState --format json > "$WORK/record.json" || return 1
    cm execute-template '{{ range $path, $entry := include "'"$WORK"'/record.json" | fromJson }}{{ if ne $entry.type "dir" }}{{ get $entry "contentsSHA256" }}|{{ $path }}
{{ end }}{{ end }}' < /dev/null
}

# Where each path of a list really is, one line each, or it fails
real_places() {
    tr '\n' '\0' < "$WORK/$1" | xargs -0r readlink -m -- > "$WORK/$2" && [ "$(count "$1")" = "$(count "$2")" ]
}

# Everything the loop over the files needs, asked once and not for each file. When it fails and
# knows why, that is in LOAD_SAYS.
LOAD_SAYS=
load() {
    local top file shared sum
    local path folder targets=()
    cm managed --include dirs > "$WORK/folders" && cm managed --include files,symlinks > "$WORK/managed" || return 1
    # chezmoi stops at the first file it cannot read, so those are left out and named instead
    while IFS= read -r path; do
        [ -d "$HOME/$path" ] || { [ ! -e "$HOME/$path" ] && [ ! -L "$HOME/$path" ]; } || echo "$path"
    done < "$WORK/folders" > "$WORK/blocking"
    : > "$WORK/unread"
    while IFS= read -r path; do
        while IFS= read -r folder; do [[ $path != "$folder"/* ]] || continue 2; done < "$WORK/blocking"
        if [ -f "$HOME/$path" ] && [ ! -r "$HOME/$path" ]; then echo "$path" >> "$WORK/unread"; else targets+=("$HOME/$path"); fi
    done < "$WORK/managed"
    [ -s "$WORK/blocking" ] || [ -s "$WORK/unread" ] || targets=()
    if ! cm status --include files,symlinks "${targets[@]}" > "$WORK/status"; then
        [ ! -s "$RECORD" ] || cm state dump >/dev/null 2>&1 || LOAD_SAYS="chezmoi's record is damaged. It can be moved away safely: $RECORD"
        return 1
    fi
    # Where each of those files really is, one line each
    while IFS= read -r path; do printf '%s\n' "$HOME/${path:3}" || return 1; done < "$WORK/status" > "$WORK/named"
    real_places named real || return 1
    # The files chezmoi has written here before, each with the checksum of what it wrote
    RECORDED=()
    record > "$WORK/recorded" || return 1
    while IFS='|' read -r sum file; do RECORDED[$file]=$sum; done < "$WORK/recorded"
    # The entries that are links in the shared setup itself, such as ~/scripts
    LINKS=()
    cm managed --include symlinks > "$WORK/links" || return 1
    while IFS= read -r file; do LINKS[$file]=1; done < "$WORK/links"
    # The checkouts of the old layout that files here are linked to, also files that are the
    # same, and what was changed in each. A folder is asked about once.
    CHECKOUTS=() EDITED=()
    local -A asked=()
    # Asked of every piece, also of one that is off, and of the folder of each file written here
    # before, since a link of the old layout may still be there
    CONFIG=/dev/null cm managed --include files > "$WORK/every" || return 1
    for file in "${!RECORDED[@]}"; do
        file=${file#"$HOME"/}
        [[ $file != */* ]] || printf '%s\n' "${file%/*}" >> "$WORK/every" || return 1
    done
    while IFS= read -r path; do printf '%s\n' "$HOME/$path" || return 1; done < "$WORK/every" > "$WORK/every-named"
    real_places every-named every-real || return 1
    while IFS= read -r path && IFS= read -r file <&3; do
        if [ "$file" = "$REAL_HOME/$path" ] || checkout_of "$file"; then continue; fi
        folder=$file
        [ -d "$folder" ] || folder=${file%/*}
        folder=${folder:-/}
        [ -z "${asked[$folder]-}" ] && [ -d "$folder" ] || continue
        asked[$folder]=1
        # git is only asked about the highest folder it has not spoken of
        folder=$(holds_git "$folder") || continue
        [ -z "${asked[git $folder]-}" ] || continue
        asked[git $folder]=1
        if ! top=$(LC_ALL=C git -C "$folder" rev-parse --show-toplevel 2>&1); then
            [[ $top == *"not a git repository"* ]] || { LOAD_SAYS="git cannot tell whether $folder is in a checkout: $top"; return 1; }
            continue
        fi
        # Only a clone from before the old files went has this one
        [ -f "$top/sync-dotfiles.sh" ] || continue
        CHECKOUTS+=("$top")
        # Edits that were committed here and never shared count too
        shared=$(git -C "$top" merge-base HEAD origin/master 2>/dev/null) || shared=HEAD
        git -C "$top" diff --name-only -z "$shared" > "$WORK/edited" || return 1
        while IFS= read -rd '' file; do EDITED[$top/$file]=1; done < "$WORK/edited"
    done < "$WORK/every" 3< "$WORK/every-real"
}

# The nearest folder above that git may know as a checkout, without starting a program. Fails
# when there is none. A folder that cannot be looked into is one that git has to judge.
holds_git() {
    local folder=$1
    while true; do
        if [ -e "$folder/.git" ] || [ -L "$folder/.git" ] || [ ! -x "$folder/" ]; then printf '%s\n' "${folder:-/}"; return 0; fi
        [ -n "$folder" ] || return 1
        folder=${folder%/*}
    done
}

# Whether this real path is in a checkout of the old layout that load has found
checkout_of() {
    local top
    for top in "${CHECKOUTS[@]}"; do [[ $1 != "$top"/* ]] || return 0; done
    return 1
}

# A file that the setup only makes when there is none is the owner's from that moment. Named here,
# and not looked up, so that it also holds once the piece itself is gone.
made_once() { [[ $1 == .config/dotfiles/* || $1 == .gitconfig ]]; }

# One line for each file that differs: its kind, a tab, and its path in the home folder
differences() {
    local line real code path target folder
    load || return 1
    # A file or a dead link where the shared setup has a folder
    while IFS= read -r path; do differs blocking || return 1; done < "$WORK/blocking"
    while IFS= read -r path; do differs unread || return 1; done < "$WORK/unread"
    while IFS= read -r line && IFS= read -r real <&3; do
        code=${line:0:2} path=${line:3}
        # Also when it is a link. Only the mode of a local settings file is told, since no one else
        # may read those
        if made_once "$path" && { [ -L "$HOME/$path" ] || { [ "$path" = .gitconfig ] && [ -e "$HOME/$path" ]; }; }; then continue; fi
        if [ -n "${LINKS[$path]-}" ]; then
            # Two links that lead to the same place are the same, however each is written
            if [ "$code" != ' A' ] && target=$(cm cat "$HOME/$path") && [ -n "$target" ]; then
                if [[ $target != /* ]]; then folder=$HOME/$path target=$(cd "${folder%/*}" && pwd -P)/$target; fi
                [ "$real" != "$(readlink -m -- "$target")" ] || continue
            fi
        elif [ "$real" != "$REAL_HOME/$path" ] && [ -e "$real" ] && checkout_of "$real"; then
            # The old layout: git knows what was changed, and the rest is only its age
            if [ -n "${EDITED[$real]-}" ]; then differs changed; else differs linked; fi || return 1
            continue
        fi
        case $code in
            ?' ') ;; # changed here, to what the shared setup has now
            ' A') differs missing ;;
            ?A) differs deleted ;;
            ' '?) if [ -n "${RECORDED[$HOME/$path]-}" ]; then differs waiting; else differs earlier; fi ;;
            *) differs changed ;;
        esac || return 1
    done < "$WORK/status" 3< "$WORK/real"
}
differs() { printf '%s\t%s\n' "$1" "$path"; }

show_kind() {
    local kind path
    while IFS=$'\t' read -r kind path; do [ "$kind" != "$1" ] || printf '%s\n' "$path"; done < "$WORK/differences" > "$WORK/of-kind"
    say_list "$2" "$WORK/of-kind"
}

# Each local settings file that says something, with the notes in it. A comment that looks like
# a setting is left out, since it may be an old value.
show_local() {
    local file title="Kept on this machine on purpose, in ~/.config/dotfiles/local:"
    local -a looks
    [ -d "$LOCAL" ] || return 0
    # The looks are data, and there can be many, so they are only counted
    find -L "$LOCAL" -path "$LOCAL/looks" -prune -o -type f -size +0 -print | sort > "$WORK/local" || echo "Not every file in ~/.config/dotfiles/local can be read."
    while IFS= read -r file; do
        [ -z "$title" ] || echo "$title"
        title=
        echo "  $(clean "${file#"$LOCAL"/}")"
        if grep -Iq . "$file"; then
            sed -nE 's/^[[:space:]]*(#+|--+)[[:space:]]*(.*[^[:space:]])[[:space:]]*$/      \2/p' "$file" |
                grep -vE '=|^ *(export|set|setw|alias|bind|local|source) ' | tr -d '\000-\010\013-\037\177'
        fi
    done < "$WORK/local"
    looks=("$LOCAL"/looks/*)
    if [ -f "${looks[0]}" ]; then
        [ -z "$title" ] || echo "$title"
        title=
        printf '  looks/\n      %s. To see them: dots theme\n' "$(plural ${#looks[@]} look)"
    fi
    [ -n "$title" ] || echo
}

# The changes that are shared and not here yet, by their titles, into the list behind. Fails with 1
# when the shared setup cannot be reached, and with 2 when git cannot read the clone.
OFFLINE=no
find_behind() { # how long to wait for the network
    if [ $ASKED_ALREADY != yes ]; then
        OFFLINE=no
        GIT_TERMINAL_PROMPT=0 timeout --foreground "${1:-15}" git -C "$CHECKOUT" fetch --quiet origin master 2>/dev/null 8<&- || OFFLINE=yes
    fi
    [ $OFFLINE = no ] && git -C "$CHECKOUT" rev-parse --verify --quiet 'FETCH_HEAD^{commit}' >/dev/null || return 1
    empty behind
    git -C "$CHECKOUT" log --format=%s HEAD..FETCH_HEAD -- home bin lib scripts .chezmoiroot > "$WORK/behind" 2>/dev/null || return 2
}
show_behind() {
    local ahead dirty code=0
    find_behind "${1:-15}" || code=$?
    if [ $code = 1 ]; then
        printf 'Could not reach the shared setup, so this may not be the newest version.\n\n'
        return
    fi
    if [ $code != 0 ] || ! ahead=$(git -C "$CHECKOUT" rev-list --count FETCH_HEAD..HEAD -- home .chezmoiroot) ||
        ! dirty=$(git -C "$CHECKOUT" status --porcelain --untracked-files=all -- home .chezmoiroot); then
        printf 'git could not tell whether this machine is behind the shared setup.\n\n'
        return
    fi
    [ ! -s "$WORK/behind" ] || printf 'This machine is behind the shared setup by %s change(s). To see and take them: dots update\n\n' "$(count behind)"
    if [ "$ahead" != 0 ] || [ -n "$dirty" ]; then
        printf 'The repo here has changes under home/ that are not shared yet, and files are compared with those.\n\n'
    fi
}

# Files chezmoi wrote that the setup has no more, and that are still here
leftovers() {
    local path
    local -A wanted=()
    while IFS= read -r path; do wanted[$path]=1; done < "$WORK/managed"
    for path in "${!RECORDED[@]}"; do
        path=${path#"$HOME"/}
        if made_once "$path" || [ -n "${wanted[$path]-}" ]; then continue; fi
        if [ -e "$HOME/$path" ] || [ -L "$HOME/$path" ]; then echo "$path"; fi
    done | sort
}

# Whether a place for private files is really inside a git checkout, which can be public. An
# answer of git that is not clear counts as inside.
inside_a_checkout() {
    local place parent answer
    for place in "$LOCAL" "$CONFIG" "$RECORD" "$BACKUPS"; do
        parent=$(readlink -m "$place")
        while [ ! -d "$parent" ]; do parent=$(dirname "$parent"); done
        answer=$(LC_ALL=C git -C "$parent" rev-parse --is-inside-work-tree 2>&1)
        if [[ $answer != *"not a git repository"* ]]; then
            echo "${place/#"$HOME"/\~} is really inside a git checkout, at $(readlink -m "$place")."
            return 0
        fi
    done
    return 1
}

# Private files must not be readable by others, or land in a public checkout, which a linked
# folder of the old layout can cause
show_exposed() {
    local place
    if place=$(inside_a_checkout); then
        echo "Careful: $place"
        echo "Make the linked folder a real one before keeping private settings there."
        echo
        return
    fi
    if is_open; then
        echo "Careful: other users of this computer can read ~/.config/dotfiles. To close it: chmod 700 ~/.config/dotfiles"
        echo
    fi
}

is_open() { [ -d "$LOCAL" ] && [ -n "$(find -L "$HOME/.config/dotfiles" -maxdepth 0 -perm /077)" ]; }
# The pieces that are on and not ready, and the private values that are missing, into two lists
find_not_ready() { load_programs && not_ready "$@" > "$WORK/not-ready" && private_missing "$@" > "$WORK/private-missing"; }

status() {
    local pieces=() chosen what step
    differences > "$WORK/differences" || fail "${LOAD_SAYS:-could not compare this machine with the shared setup}"
    show_behind
    show_exposed
    while IFS=$'\t' read -r what step; do [ -z "$what" ] || printf '%s. To go on: %s\n\n' "$what" "$step"; done <<< "$(stopped_runs)"
    # A config can also hold only lines of the owner's
    chosen=$(saved_pieces) || fail "the saved choice of pieces cannot be read: $CONFIG"
    [ -n "$chosen" ] || printf 'This machine is not set up yet, so it is compared with every piece.\n\n'
    show_kind blocking "In the way of a folder of the shared setup:"
    show_kind unread "Cannot be read, so not compared:"
    show_kind changed "Changed here:"
    show_kind deleted "Deleted here:"
    show_kind waiting "Waiting from an update:"
    show_kind earlier "Here before set-up, and different:"
    show_kind missing "Missing:"
    leftovers > "$WORK/leftovers" || fail "could not list what is not part of the setup any more"
    say_list "Not part of your setup any more, and still here:" "$WORK/leftovers"
    show_kind linked "Linked to the old layout, not changed here:"
    [ ${#CHECKOUTS[@]} = 0 ] || printf 'To move this machine over from the old layout: %s\n\n' "$(how_to_adopt)"
    if [ -n "$chosen" ]; then
        load_pieces
        pieces_on > "$WORK/on" && mapfile -t pieces < "$WORK/on" && find_not_ready "${pieces[@]}" || fail "could not tell which pieces are ready"
        say_unsure "${pieces[@]}"
        say_list "On, but not ready. What to do about it: dots apply" "$WORK/not-ready"
        say_list "Private values that are still needed:" "$WORK/private-missing"
        read_addons "${pieces[@]}"
        say_list "Add-ons that are not here at their version. To fetch them: dots apply" "$WORK/addons-off"
        say_list "Add-ons at another version, since you changed something in there:" "$WORK/addons-yours"
        say_list "Lines of a lock file that name no add-on, so they were left out:" "$WORK/addons-bad"
    fi
    show_local
    [ -s "$WORK/differences" ] || [ -s "$WORK/leftovers" ] || echo "Nothing differs from the shared setup."
}

# A copy of the shared setup as it would be here, made once
make_shared_copy() {
    [ ! -d "$WORK/shared" ] || return 0
    # -m: chezmoi rounds the times it writes, and tar warns about one in the future
    mkdir "$WORK/shared" && cm archive --format tar | tar -x -m -C "$WORK/shared"
}

say_folder() { # what is in a folder that stands where the shared setup has something else
    echo "- yours is a folder, with:"
    (cd "$HOME/$1" && find . -mindepth 1 ! -type d -printf '-   %P\0' | sort -z | tr '\n\0' '?\n')
}
leads_to() { # on one line, whatever is in the name
    local target
    target=$(readlink "$1") && printf '%s\n' "$(clean "$target")"
}

# The changes in the files named, as taking the shared ones would make them: a line with + would
# come, and one with - is only here and would go. That is the way of git and of chezmoi.
show_diffs() {
    local path trouble=0
    make_shared_copy || return 1
    echo "Lines with + would come from the shared setup, lines with - are only in yours and would go."
    for path in "$@"; do
        printf '\n── %s\n' "$path"
        show_difference "$path" || trouble=1
    done
    return $trouble
}
show_difference() {
    local path=$1 ours yours trouble=0
    if [ -L "$HOME/$path" ]; then
        echo "- yours is a link to $(leads_to "$HOME/$path")"
    elif [ -d "$HOME/$path" ]; then
        say_folder "$path" || trouble=1
    elif [ ! -e "$HOME/$path" ]; then
        echo "  It is not on this machine."
    elif [ ! -f "$HOME/$path" ]; then
        echo "- yours is a pipe, a socket, or a device"
    fi
    if [ -L "$WORK/shared/$path" ]; then
        [ ! -f "$HOME/$path" ] || [ -L "$HOME/$path" ] || echo "- yours is a file"
        echo "+ the shared one is a link to $(leads_to "$WORK/shared/$path")"
    elif [ -f "$HOME/$path" ]; then
        say_changes "$HOME/$path" "$WORK/shared/$path" || trouble=1
        ours=$(stat -c %a "$WORK/shared/$path") && yours=$(stat -L -c %a "$HOME/$path") || trouble=1
        [ "$ours" = "$yours" ] || printf -- '- yours has mode %s\n+ the shared one has mode %s\n' "$yours" "$ours"
    fi
    return $trouble
}

# The lines that differ between two files, with a few around them
say_changes() {
    local line lines come=0 go=0 code=0 into=$WORK/changes-$BASHPID
    diff -U 2 -- "$1" "$2" > "$into" || code=$?
    [ $code -ne 0 ] || return 0
    [ $code -eq 1 ] || return 1
    mapfile -t lines < "$into" || return 1
    # The first two lines name the files, unless it only says that something is not text
    if [[ ${lines[0]-} != "--- "* ]]; then echo "  It is not text, and differs."; return 0; fi
    lines=("${lines[@]:2}")
    for line in "${lines[@]}"; do case $line in +*) come=$((come + 1)) ;; -*) go=$((go + 1)) ;; esac; done
    echo "  Lines that would come: $come. Lines that would go: $go."
    for line in "${lines[@]}"; do
        case $line in
            @@*) line=${line#@@ -}; printf '\n  from line %s:\n' "${line%%[, ]*}" ;;
            +* | -*) printf '%s %s\n' "${line:0:1}" "${line:1}" ;;
            *) printf '  %s\n' "${line:1}" ;;
        esac || return 1
    done
}

diffs() {
    local kind path paths=()
    if [ $# -gt 0 ]; then
        cm managed --include files,symlinks > "$WORK/managed" || fail "could not read the shared setup"
        for path in "$@"; do
            path=${path#"$HOME"/}
            listed "$path" managed || fail "$path is not a file of the shared setup"
            paths+=("$path")
        done
    else
        differences > "$WORK/differences" || fail "${LOAD_SAYS:-could not compare this machine with the shared setup}"
        while IFS=$'\t' read -r kind path; do
            case $kind in
                linked) ;; # a file of the old layout that nobody changed here is only older
                unread) printf '%s cannot be read.\n\n' "$(clean "$path")" ;;
                blocking) printf '%s is in the way of a folder.\n\n' "$(clean "$path")" ;;
                *) paths+=("$path") ;;
            esac
        done < "$WORK/differences"
    fi
    [ ${#paths[@]} -gt 0 ] || { echo "Nothing differs from the shared setup."; return; }
    show_diffs "${paths[@]}" | readable | if [ -t 1 ]; then in_colour; else cat; fi || fail "could not show every change"
}
