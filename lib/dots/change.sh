# The six steps every change goes through: lock, check, show and ask, back up, write, remove.
# Read by bin/dots.
# shellcheck shell=bash

# Step 1. Nothing is changed when it fails.
lock_home() {
    local place
    # The home folder itself is the lock, so that two checkouts cannot change it at once, and
    # nothing is made in it before the yes
    exec 8< "$HOME" || fail "cannot read $HOME; nothing was changed"
    flock -n 8 || fail "dots is already changing this machine in another window"
    # Private files would become public there
    ! place=$(inside_a_checkout) || fail "$place Make the linked folder a real one first; nothing was changed"
}
# Step 2, before any question. Nothing is changed when it fails.
ready_to_change() {
    lock_home
    keep_for_jobs
    ! cannot_change || fail "$REASON, so nothing was changed${DETAILS:+:$'\n'$DETAILS}${STEP:+$'\n'"$STEP"}"
}
# Whether something stops every change here. Into REASON, with the next step in STEP and the files
# it is about in DETAILS. dots check asks the same.
cannot_change() {
    local place branch
    REASON='' STEP='' DETAILS=''
    if place=$(inside_a_checkout); then
        REASON="${place%.}" STEP="Make the linked folder a real one first."
    elif cut_off; then
        return 0
    elif branch=$(git -C "$CHECKOUT" symbolic-ref --quiet --short HEAD); [ "$branch" != master ]; then
        REASON="$CHECKOUT is on ${branch:-no branch}, not master" STEP="git -C $(printf %q "$CHECKOUT") switch master"
    elif [ -L "$LOCAL/leave-out" ] && [ ! -e "$LOCAL/leave-out" ]; then
        REASON="$LOCAL/leave-out leads nowhere" STEP="rm $(printf %q "$LOCAL/leave-out")"
    else
        # Asked in full, whatever the owner's git hides
        kept_in_clone
        if ! DETAILS=$(git -C "$CHECKOUT" status --porcelain --untracked-files=all --ignored -- home bin lib .chezmoiroot "${KEPT[@]/#/:(exclude,literal)}"); then
            REASON="git cannot read $CHECKOUT" DETAILS=''
        elif [ -n "$DETAILS" ]; then
            REASON="$CHECKOUT has changes that are not shared" STEP="git -C $(printf %q "$CHECKOUT") status --ignored --untracked-files=all"
        fi
    fi
    [ -n "$REASON" ]
}

# A run that changes something leaves a note until it is done, so that the next one can say that
# it was stopped. The kinds: setup, for the menu, dots apply, and dots update, then restore and
# remove. The note of a restore names the files.
note_start() { (umask 077 && printf '%s\n' "${2:-}" > "$STATE/unfinished-$1.part" && mv -- "$STATE/unfinished-$1.part" "$STATE/unfinished-$1"); }
note_end() {
    local kind
    for kind in "$@"; do rm -f -- "${STATE:?}/unfinished-$kind"; done
}
was_stopped() { [ -e "$STATE/unfinished-$1" ]; }
# Each kind of run that was stopped: what to say of it, a tab, and the next step
stopped_runs() {
    local dots
    dots=$(dots_name)
    ! was_stopped setup || printf 'The last set-up was stopped before it was done\t%s\n' "$dots apply"
    ! was_stopped remove || printf 'The last dots remove was stopped before it was done\t%s\n' "$dots remove"
    ! was_stopped restore || printf 'The last dots restore was stopped, so not every file may be back\t%s\n' "$dots restore"
}
say_stopped() {
    local what
    while IFS=$'\t' read -r what _; do [ -z "$what" ] || printf '  %s!%s %s.\n\n' "$WARN" "$PLAIN" "$what"; done <<< "$(stopped_runs)"
}
# How to start dots here, also once its link is gone
dots_name() { if [ -x "$HOME/.local/bin/dots" ]; then echo dots; else echo "${CHECKOUT/#"$HOME"/\~}/bin/dots"; fi; }

# The checksum of a file, or of where a link leads, as chezmoi's record has it
checksum() {
    local target sum
    if [ -L "$1" ]; then
        target=$(readlink "$1") && sum=$(printf %s "$target" | sha256sum)
    else
        sum=$(sha256sum 2>/dev/null < "$1")
    fi 2>/dev/null || return 1
    echo "${sum%% *}"
}

# What a file is now, to see later whether it changed since it was shown
fingerprint() {
    local target mode sum
    if [ -L "$1" ]; then
        target=$(readlink "$1") && echo "link ${target//$'\n'/ }"
    elif [ -d "$1" ]; then
        (cd "$1" && find . -printf '%p %y %s %T@\n' | sort | sha256sum)
    elif [ -e "$1" ]; then
        mode=$(stat -c %a "$1") && sum=$(checksum "$1") && echo "$mode $sum"
    else
        echo nothing
    fi
}

# The same for less work, kept from the moment a file is compared until the owner has answered
declare -A SHOWN
# How each file about to be replaced or removed looked when it was decided on
declare -A FINGERPRINTS
quick_fingerprint() {
    if [ -d "$1" ] && [ ! -L "$1" ]; then
        (cd "$1" && find . -printf '%p %y %s %T@ %C@\n' | sort | sha256sum)
    elif [ -e "$1" ] || [ -L "$1" ]; then
        stat -c '%f %s %i %y %z' -- "$1"
    else
        echo nothing
    fi
}
remember() { [ -n "${SHOWN[$1]-}" ] || SHOWN[$1]=$(quick_fingerprint "$HOME/$1") || SHOWN[$1]=unknown; }

# The config chezmoi and dots read, with the pieces named. Every other line of it is the owner's.
write_choices() {
    local file=$1 old=$2 line names before after asked
    shift 2
    names=$(printf '%s\n' "$@")
    [ -s "$old" ] || printf '# The choices of the shared setup on this machine. dots writes the line with the pieces.\n[data]\n' > "$file.old" || no_room
    [ ! -s "$old" ] || cp -- "$old" "$file.old" || no_room
    before=$(CONFIG=$old pieces_on && CONFIG=$old saved_pieces) || fail "the saved choice of pieces cannot be read, so nothing was changed: $old"
    TURNED_ON='' TURNED_OFF=''
    while IFS= read -r line; do [ -z "$line" ] || [ "${ALWAYS[$line]-}" = true ] || [[ $'\n'$names$'\n' == *$'\n'"$line"$'\n'* ]] || [[ "$TURNED_OFF " == *" $line "* ]] || TURNED_OFF+=" $line"; done <<< "$before"
    while IFS= read -r line; do [[ $'\n'$before$'\n' == *$'\n'"$line"$'\n'* ]] || TURNED_ON+=" $line"; done <<< "$names"
    line=$(printf '"%s", ' "$@")
    line="pieces = [${line%, }]"
    # The pieces the owner was asked about, so that one is new only once
    # shellcheck disable=SC2086 # one word for each name
    asked=$(printf '"%s", ' $ASKED_NOW)
    asked="asked = [${asked%, }]"
    # The same choice needs no writing, in whatever order it was saved
    if [ -s "$old" ] && [ "$ASKED_NOW" = "$ASKED" ] && [ -s "$WORK/asked-before" ] && [ -z "$TURNED_ON$TURNED_OFF" ]; then
        cp -- "$file.old" "$file" || no_room
        return
    fi
    # Only in the table [data], where the pieces are
    awk -v line="$line"$'\n'"$asked" '
        /^\[/ { data = $0 ~ /^\[data\][[:space:]]*(#.*)?$/ && !done; print; if (data) { print line; done = 1 }; next }
        data && /^[[:space:]]*(pieces|asked)[[:space:]]*=/ { next }
        { print }
        END { if (!done) print "[data]\n" line }' "$file.old" > "$file" || no_room
    # Read back, since a choice that is not whole would turn pieces off, and a line of the
    # owner's could look like one of ours
    if ! before=$(CONFIG=$file.old all_but_pieces) || ! after=$(CONFIG=$file all_but_pieces) ||
        [ "$before" != "$after" ] || [ "$(CONFIG=$file saved_pieces)" != "$names" ]; then
        fail "the pieces could not be written into $old, so nothing was changed. It needs these lines under [data]:"$'\n'"$line"$'\n'"$asked"
    fi
}
# Everything else a config says. chezmoi prints nothing for a value it cannot write out, such as
# inf, so that is no answer.
all_but_pieces() {
    local data rest
    data=$(cm execute-template '{{ omit . "pieces" "asked" "chezmoi" "piece" | toJson }}' < /dev/null) &&
        rest=$(cm execute-template '{{ omit .chezmoi.config "data" | toJson }}' < /dev/null) &&
        [ -n "$data" ] && [ -n "$rest" ] && printf '%s\n' "$data" "$rest"
}

# Where the folder of a file really is, which a link can change
real_folder() { local path=$HOME/$1; readlink -m -- "${path%/*}"; }

under_a_blocker() {
    local folder
    while IFS= read -r folder; do [[ $1 != "$folder"/* ]] || return 0; done < "$WORK/blocking"
    return 1
}

# Step 3, the plan: what each file needs, in lists under $WORK
make_plan() {
    local kind path sum
    local -A differs=() sums=()
    empty settled unanswered old-left add update ask take leave same differing both lost
    differences > "$WORK/differences.new" || fail "${LOAD_SAYS:-could not compare this machine with the shared setup}; nothing was changed"
    mv -- "$WORK/differences.new" "$WORK/differences" || no_room
    [ ${#CHECKOUTS[@]} -eq 0 ] || fail "this machine is on the old layout, linked to ${CHECKOUTS[0]}. Nothing was changed. To move it over: $(how_to_adopt)"
    while IFS=$'\t' read -r kind path; do
        differs[$path]=1
        note differing "$path"
        case $kind in
            missing) note add "$path" ;;
            waiting) note update "$path" ;;
            changed) both_changed "$path" || note ask "$path"$'\t'"was changed here" ;;
            deleted) note ask "$path"$'\t'"was deleted here" ;;
            earlier) note ask "$path"$'\t'"was here before" ;;
            blocking)
                remember "$path"
                # One that we wrote, and that an update now makes a folder, needs no question
                if [ "$(checksum "$HOME/$path")" = "${RECORDED[$HOME/$path]-none}" ]; then
                    note take "$path"
                    note settled "$path"
                else
                    note ask "$path"$'\t'"is in the way of a folder"
                fi
                ;;
            *) fail "$path cannot be compared ($kind); nothing was changed" ;;
        esac
    done < "$WORK/differences"
    while IFS=$'\t' read -r path _; do remember "$path"; done < "$WORK/ask"
    # Files that are the same already, and that chezmoi does not know, or knows as they were
    # before. The checksum noted is that of the shared file, so an edit made from now on shows.
    make_shared_copy || fail "could not read the shared setup, so nothing was changed"
    (cd "$WORK/shared" && find . -type f -print0 | xargs -0r sha256sum -z --) > "$WORK/sums" || fail "could not read the shared setup, so nothing was changed"
    while IFS= read -rd '' sum; do sums[${sum#*  ./}]=${sum%% *}; done < "$WORK/sums"
    while IFS= read -r path; do
        if [ -n "${differs[$path]-}" ] || under_a_blocker "$path"; then continue; fi
        # The owner's, and what it leads to can be away
        if made_once "$path" && [ -L "$HOME/$path" ]; then continue; fi
        sum=${sums[$path]-}
        [ -n "$sum" ] || sum=$(checksum "$WORK/shared/$path") || fail "$path cannot be read from the copy of the shared setup, so nothing was changed"
        [ "$sum" != "${RECORDED[$HOME/$path]-}" ] || continue
        # Looked at once more, since what is noted as the same is not asked about
        [ -L "$WORK/shared/$path" ] || cmp -s "$WORK/shared/$path" "$HOME/$path" ||
            fail "$path changed in the meantime, or cannot be compared, so nothing was changed. Run dots again."
        note same "$sum $path"
    done < "$WORK/managed"
    plan_removals
}
# A lock file of add-ons that changed here and in the update has a line for each add-on, so both
# changes fit in it, and there is nothing to choose. What was worked out is kept until it is
# written, since the clone has moved by then, and a run that is stopped could not do it again.
both_changed() {
    local source=home/dot_${1#.} merged=$WORK/merged/$1 kept=$STATE/merging/$1
    grep -q "|${1//./\\.}$" "$WORK/addon-locks" && [ -f "$HOME/$1" ] && [ ! -L "$HOME/$1" ] && mkdir -p "$(dirname "$merged")" || return 1
    if [ -z "$NEWEST" ]; then
        [ -f "$kept.merged" ] && cmp -s "$kept.mine" "$HOME/$1" && cp -- "$kept.merged" "$merged" || return 1
    else
        ! git -C "$CHECKOUT" diff --quiet "$MOVES_FROM" "$NEWEST" -- "$source" || return 1
        git -C "$CHECKOUT" show "$MOVES_FROM:$source" > "$WORK/lock-before" 2>/dev/null &&
            git -C "$CHECKOUT" log -p --format= --no-ext-diff --no-color "$MOVES_FROM..$NEWEST" -- "$source" | sed -n 's/^+\([^+]\)/\1/p' > "$WORK/lock-since" &&
            make_shared_copy && merge_lock "$WORK/lock-before" "$WORK/lock-since" "$HOME/$1" "$WORK/shared/$1" "$WORK/lost" > "$merged" && [ -s "$merged" ] || return 1
    fi
    # With nothing new in it, it is only a change of the owner's
    if cmp -s "$merged" "$HOME/$1"; then note leave "$1"; return; fi
    remember "$1"
    note both "$1"
}
keep_merged() {
    local path
    while IFS= read -r path; do
        (umask 077 && mkdir -p "$(dirname "$STATE/merging/$path")") && cp -- "$HOME/$path" "$STATE/merging/$path.mine" && cp -- "$WORK/merged/$path" "$STATE/merging/$path.merged" || return 1
    done < "$WORK/both"
}
# Files the setup has no more: ours to remove only when unchanged since they were noted, and when
# no job here uses them
plan_removals() {
    local path sum folder
    empty remove remove-from kept closed
    leftovers > "$WORK/leftovers" || fail "could not list what is not part of the setup any more, so nothing was changed"
    find_used leftovers
    while IFS= read -r path; do
        # One of the setup that was asked about is not left over
        if listed "$path" differing || listed "$path" used-names; then continue; fi
        sum=
        if [ -L "$HOME/$path" ] || { [ -f "$HOME/$path" ] && [ -r "$HOME/$path" ]; }; then
            sum=$(checksum "$HOME/$path") || fail "$path cannot be compared, so nothing was changed"
        elif [ -f "$HOME/$path" ]; then
            note closed "$path"
            continue
        fi
        if [ "$sum" = "${RECORDED[$HOME/$path]}" ]; then
            note remove "$path"
            folder=$(real_folder "$path") || fail "cannot tell where $path is, so nothing was changed"
            note remove-from "$folder"
        else
            note kept "$path"
        fi
    done < "$WORK/leftovers"
}

# Step 3, the questions: fills the lists take and leave. Fails when the owner stops.
ask_about_each() {
    local path why answer=
    while IFS=$'\t' read -r path why <&4; do
        case $answer in
            take-all | keep-all) ;;
            *) if [ "$UNATTENDED" = yes ]; then answer=keep-all; else answer=$(ask_about "$path" "$why"); fi ;;
        esac
        case $answer in
            take*) note take "$path" ;;
            keep*) note leave "$path" ;;
            *) return 1 ;;
        esac
    done 4< "$WORK/ask"
}

# What was answered was about each file as it was shown, so one that changed since ends the run
note_fingerprints() {
    local path now
    FINGERPRINTS=()
    cat "$WORK/take" "$WORK/tidy" > "$WORK/to-look-at" || no_room
    [ ! -f "$WORK/both" ] || cat "$WORK/both" >> "$WORK/to-look-at" || no_room
    while IFS= read -r path; do
        ! mounted_in "$HOME/$path" || fail "something is mounted in $path, and would be emptied. Unmount it first; nothing was changed"
        now=$(fingerprint "$HOME/$path") || fail "$path cannot be read, so it cannot be saved; nothing was changed"
        [ -z "${SHOWN[$path]-}" ] || [ "${SHOWN[$path]}" = "$(quick_fingerprint "$HOME/$path")" ] ||
            fail "$path changed in the meantime, so nothing was changed. Run dots again."
        FINGERPRINTS[$path]=$now
    done < "$WORK/to-look-at"
}
# Whether a drive or a share is mounted in a folder. The kernel writes a space in a name as \040.
mounted_in() {
    local real point
    if [ ! -d "$1" ] || [ -L "$1" ]; then return 1; fi
    real=$(readlink -f "$1")
    cat /proc/self/mountinfo > "$WORK/mounts" && [ -s "$WORK/mounts" ] ||
        fail "cannot tell whether something is mounted in ${1#"$HOME"/}, so nothing was changed"
    while read -r _ _ _ _ point _; do
        [[ $(printf '%b' "${point//\\/\\0}")/ != "$real"/* ]] || return 0
    done < "$WORK/mounts"
    return 1
}
is_as_shown() {
    local now
    now=$(fingerprint "$HOME/$1") && [ "${FINGERPRINTS[$1]-}" = "$now" ]
}
still_as_shown() {
    local path
    for path in "${!FINGERPRINTS[@]}"; do is_as_shown "$path" || fail "$path changed in the meantime, so nothing was changed. Run dots again."; done
}

# Step 4: everything about to be replaced or removed, and what was the same already, in one
# archive. No archive, no change.
back_up() {
    local path file now list
    local -A ours=()
    empty to-save yours
    for list in take remove tidy update same both; do
        [ $list != both ] || [ -f "$WORK/both" ] || continue
        while IFS= read -r path; do
            [ $list != same ] || path=${path#* } # there the checksum comes first
            if [ -e "$HOME/$path" ] || [ -L "$HOME/$path" ]; then note to-save "$path"; fi
        done < "$WORK/$list" || return 1
    done
    SAVED=
    [ -s "$WORK/to-save" ] || return 0
    now=$(date +%F-%H%M%S) || return 1
    file=$BACKUPS/$now-$$.tar
    # Which of them are the owner's own, for when they are wanted back
    while IFS= read -r path; do ours[$path]=1; done < "$WORK/settled"
    while IFS= read -r path; do
        [ -n "${ours[$path]-}" ] || { [ ! -e "$HOME/$path" ] && [ ! -L "$HOME/$path" ]; } || note yours "$path"
    done < "$WORK/to-look-at"
    if (umask 077 && tar -cf "$file.part" -C "$HOME" --hard-dereference --verbatim-files-from -T "$WORK/to-save") &&
        holds_all "$file.part" && (umask 077 && cp -- "$WORK/yours" "$file.yours") && mv -- "$file.part" "$file"; then
        SAVED=$file
        return 0
    fi
    rm -f -- "${file:?}.part" "${file:?}.yours"
    return 1
}

# Whether an archive has every file it should. tar leaves out sockets, which hold nothing.
holds_all() {
    local path wanted held
    wanted=$(while IFS= read -r path; do printf '%s\0' "$HOME/$path"; done < "$WORK/to-save" |
        xargs -0 sh -c 'exec find "$@" ! -type s -printf "x\n"' sh | wc -l) || return 1
    held=$(tar -tf "$1" | wc -l) || return 1
    [ "$held" -eq "$wanted" ]
}

# chezmoi, for the files in the lists named. All three options of a careful run are needed:
# without the first, chezmoi replaces a file it never wrote and says nothing.
apply_files() {
    local how=(--less-interactive --error-on-conflict --keep-going) list path files=()
    [ "$1" != force ] || how=(--force)
    shift
    for list in "$@"; do
        while IFS= read -r path; do files+=("$HOME/$path"); done < "$WORK/$list" || return 1
    done
    [ ${#files[@]} -gt 0 ] || return 0
    # chezmoi is told to leave folders alone, so that the ones here keep their modes
    printf '%s\0' "${files[@]}" | xargs -0 dirname -z -- | sort -zu > "$WORK/folders-for" || return 1
    make_folders < "$WORK/folders-for" || return 1
    cm apply --include files,symlinks "${how[@]}" "${files[@]}" < /dev/null
}

# Those that are not there yet, closed to others where the shared setup has them closed
make_folders() {
    local folder path mode
    local -a new
    while IFS= read -rd '' folder; do
        new=() path=$folder
        while [ ! -d "$path" ]; do new=("$path" "${new[@]}") path=${path%/*}; done
        for path in "${new[@]}"; do
            mode=755
            [ ! -d "$WORK/shared/${path#"$HOME"/}" ] || mode=$(stat -c %a "$WORK/shared/${path#"$HOME"/}") || return 1
            if [[ $mode == *00 ]]; then (umask 077 && mkdir -- "$path") || return 1; else mkdir -- "$path" || return 1; fi
        done
    done
}

merge_files() {
    local path file
    while IFS= read -r path; do
        file=$(readlink -f -- "$HOME/$path") && cp -p -- "$file" "$file.part" && cat -- "$WORK/merged/$path" > "$file.part" && mv -- "$file.part" "$file" ||
            { rm -f -- "${file:?}.part"; echo "~/$path could not be written."; return 1; }
    done < "$WORK/both"
    rm -rf -- "${STATE:?}/merging"
}
# Tells chezmoi of files that are the same already, which it does not write and so does not
# note by itself. Known to it, they follow updates, and go when their piece is turned off.
note_the_same() {
    local line sum path mode type
    while IFS= read -r line; do
        sum=${line%% *} path=${line#* }
        if [ -L "$WORK/shared/$path" ]; then type=symlink mode=0; else
            type=file
            mode=$(stat -c %a "$WORK/shared/$path") || return 1
            mode=$((8#$mode))
        fi
        record_entry "$path" $type "$mode" "$sum" || return 1
    done < "$WORK/same"
}
# One file or link in chezmoi's record, as if it had written that
record_entry() { # the path, file or symlink, the mode as a number, and the checksum
    cm state set --bucket entryState --key "$HOME/$1" --value "{\"type\":\"$2\",\"mode\":$3,\"contentsSHA256\":\"$4\"}"
}

# Step 5
write_files() {
    local path below failed=0
    empty replace freed
    while IFS= read -r path; do
        if listed "$path" blocking; then
            # A file where a folder has to be. It has been saved, so its place can be freed,
            # and the files that go under it can be added.
            if [ -d "$HOME/$path" ] && [ ! -L "$HOME/$path" ]; then continue; fi
            if ! is_as_shown "$path"; then
                echo "$(clean "$path") changed just now, so it was left as it is."
                failed=1
                continue
            fi
            rm -f -- "${HOME:?}/${path:?}" || failed=1
            while IFS= read -r below; do [[ $below != "$path"/* ]] || note freed "$below"; done < "$WORK/managed"
        else
            note replace "$path"
        fi
    done < "$WORK/take"
    # One at a time, each looked at just before it goes
    while IFS= read -r path <&5; do
        if ! is_as_shown "$path"; then
            echo "$(clean "$path") changed just now, so it was left as it is."
            failed=1
            continue
        fi
        empty one
        note one "$path"
        apply_files force one || failed=1
    done 5< "$WORK/replace"
    apply_files careful add update freed || failed=1
    note_the_same || failed=1
    return $failed
}

# Step 6: files the setup has no more, each looked at again just before it goes
remove_files() {
    local path folder now failed=0
    empty not-removed
    while IFS= read -r path && IFS= read -r folder <&3; do
        if ! now=$(real_folder "$path"); then
            note not-removed "$path"
            failed=1
        elif { [ ! -e "$HOME/$path" ] && [ ! -L "$HOME/$path" ]; } || [ "$now" != "$folder" ]; then
            # It went with its folder, which may be a link to another place by now
            cm state delete --bucket entryState --key "$HOME/$path" || failed=1
        elif { [ -L "$HOME/$path" ] || [ ! -d "$HOME/$path" ]; } && [ "$(checksum "$HOME/$path")" = "${RECORDED[$HOME/$path]}" ] &&
            rm -f -- "${HOME:?}/${path:?}" && cm state delete --bucket entryState --key "$HOME/$path"; then
            # The folders it leaves empty, up to the first that is not
            [[ $path != */* ]] || (cd "$HOME" && rmdir -p --ignore-fail-on-non-empty -- "${path%/*}") 2>/dev/null
        else
            note not-removed "$path"
            failed=1
        fi
    done < "$WORK/remove" 3< "$WORK/remove-from"
    return $failed
}

# Settings of git that are the owner's, with a name and a sign-in, move to where git looks for
# those, and so stay in force. Before the shared file takes their place, so that a run that is
# stopped has them in both places and never in none. What is in ~/.gitconfig already comes after
# them, since it won before too.
keep_git_settings() {
    local from=$HOME/.config/git/config to=$HOME/.gitconfig part
    listed .config/git/config take && [ -f "$from" ] || return 0
    # An address that is not in full starts from the folder that the file is in
    awk '/^[ \t]*\[/ { inside = tolower($0) ~ /^[ \t]*\[include/ }
        inside && match($0, /^[ \t]*[Pp][Aa][Tt][Hh][ \t]*=[ \t]*"?/) && substr($0, RLENGTH + 1, 1) !~ /[\/~%]/ { $0 = substr($0, 1, RLENGTH) "~/.config/git/" substr($0, RLENGTH + 1) }
        { print }' "$from" > "$WORK/own-git" || return 1
    if [ -s "$to" ] && [ ! "$to" -ef "$from" ]; then
        # A run that was stopped can have done it already
        ! cmp -s -n "$(wc -c < "$WORK/own-git")" "$WORK/own-git" "$to" || return 0
        { echo; cat -- "$to"; } >> "$WORK/own-git" || return 1
        # A link stays one, and the file that it leads to gets them
        to=$(readlink -f -- "$to") || return 1
    elif [ -L "$to" ] && [ ! -e "$to" ]; then
        echo "~/.gitconfig is a link that leads nowhere, so your own git settings are only in the saved copy."
        return 1
    fi
    part=$to.part
    (umask 077 && cp -- "$WORK/own-git" "$part") || return 1
    if [ -s "$to" ] && [ ! "$to" -ef "$from" ]; then chmod --reference="$to" -- "$part" || return 1; fi
    mv -f -- "$part" "$to" || return 1
    echo "Your own git settings are in ~/.gitconfig now, and win over the shared ones."
}

# Whether the last question can be left out. Each test has to say so by itself, so that one
# that fails for another reason leads to the question and never past it.
nothing_to_write() { [ ! -s "$WORK/both" ] && [ ! -s "$WORK/add" ] && [ ! -s "$WORK/update" ] && [ ! -s "$WORK/remove" ] && [ ! -s "$WORK/take" ] && [ ! -s "$WORK/tidy" ]; }
nothing_to_do() {
    nothing_to_write && [ ! -s "$WORK/addons-off" ] && [ -s "$1" ] && [ -z "$NEWEST" ] && [ -z "$TURNED_ON" ] && [ -z "$TURNED_OFF" ]
}

# All six steps, for the pieces named. ready_to_change has done the first two.
put_in_place() {
    local failed=0 saved_config config_was nothing=no stopped=no undone=no choices=same
    saved_config=$(readlink -m "$CONFIG") && [[ $saved_config == /* ]] || fail "cannot tell where $CONFIG is, so nothing was changed"
    config_was=$(fingerprint "$saved_config") || fail "cannot read $saved_config, so nothing was changed"
    ! was_stopped setup || stopped=yes
    ! was_stopped remove || undone=yes
    write_choices "$WORK/chezmoi.toml" "$saved_config" "$@"
    unmet "$@" > "$WORK/unmet" || no_room
    CONFIG=$WORK/chezmoi.toml
    [ $FOLLOWS = no ] || [ -z "$(stopped_runs)" ] || fail "a run was stopped, so nothing was changed"
    settle_stopped_restore
    make_plan
    if [ $FOLLOWS = yes ]; then
        nothing_to_write && [ -z "$TURNED_ON" ] && [ -z "$TURNED_OFF" ] || fail "there is more to do here, so nothing was changed"
    fi
    if [ "$UNATTENDED" = no ] && pretty; then
        decide_in_list || { echo "Stopped. Nothing was changed."; return 1; }
        ! nothing_to_do "$saved_config" || say_list "Old files that may still be read here, so they stay:" "$WORK/old-read"
    else
        echo
        [ -z "$NEWEST" ] || say_list "New in the shared setup:" "$WORK/news"
        say_short "Will be added:" "$WORK/add"
        say_short "Will be updated:" "$WORK/update"
        say_short "Will be removed, since it is not part of your setup any more:" "$WORK/remove"
        cut -f 1 "$WORK/ask" > "$WORK/asked-files" || no_room
        [ "$UNATTENDED" = yes ] || say_list "Yours, and different from the shared setup. You are asked about each:" "$WORK/asked-files"
        ask_about_each && offer_to_tidy || { echo "Stopped. Nothing was changed."; return 1; }
    fi
    note_fingerprints
    read_addons "$@"
    ! nothing_to_do "$saved_config" || nothing=yes
    if [ "$UNATTENDED" = no ] && [ $nothing = no ]; then
        ask_to_go_ahead || { echo "Stopped. Nothing was changed."; return 1; }
        printf '\n%sSaving yours, then writing...%s\n\n' "$FAINT" "$PLAIN"
    fi
    still_as_shown
    (umask 077 && mkdir -p "$(dirname "$RECORD")" "$BACKUPS" "$HOME/.config/dotfiles") || fail "cannot make the folders dots needs, so nothing was changed"
    # These are for the owner alone, also when somebody made them by hand before
    chmod go-rwx "$HOME/.config/dotfiles" "$BACKUPS" || fail "cannot make $HOME/.config/dotfiles private, so nothing was changed"
    # What a run that was killed left of an archive
    find -H "$BACKUPS" -maxdepth 1 -name '*.tar.part' -type f -delete
    back_up || fail "could not save your files in $BACKUPS, so nothing was changed"
    # Saving can take a while, and a program may have written in the meantime
    still_as_shown
    # Most of its lines are the owner's, who can have written one since
    [ "$(fingerprint "$saved_config")" = "$config_was" ] || fail "$saved_config changed in the meantime, so nothing was changed. Run dots again."
    # Saved before the files are written, so that a run that is stopped can be finished by the
    # next. Written beside its place first, so that nothing has changed when that fails.
    if ! cmp -s "$WORK/chezmoi.toml" "$saved_config"; then
        choices=new
        (umask 077 && cp -- "$WORK/chezmoi.toml" "$saved_config.part") || { rm -f -- "$saved_config.part"; fail "could not save the choices, so nothing was changed"; }
    fi
    if [ $nothing = no ] && ! note_start setup; then rm -f -- "$saved_config.part"; fail "no room to write in $STATE, so nothing was changed"; fi
    keep_merged || { rm -f -- "$saved_config.part"; fail "no room to write in $STATE, so nothing was changed"; }
    if [ -n "$NEWEST" ] && ! move_checkout; then
        rm -f -- "$saved_config.part"
        [ $stopped = yes ] || note_end setup
        fail "$NOT_MOVED"
    fi
    CONFIG=$saved_config CHANGING=yes
    [ $choices = same ] || mv -- "$saved_config.part" "$saved_config" || fail "could not save the choices. Run dots to choose them again"
    # An empty record says as little as none, and chezmoi cannot open it
    if [ -e "$RECORD" ] && [ ! -s "$RECORD" ]; then rm -f -- "${RECORD:?}" || fail "cannot use $RECORD"; fi
    keep_git_settings || failed=1
    fill_look || { echo "The look could not be written, so some programs have colours of their own."; failed=1; }
    write_files || failed=1
    merge_files || failed=1
    remove_files || failed=1
    place_look "$@" || failed=1
    if [ $failed = 0 ]; then
        remove_old_files || failed=1
    else
        say_list "Old files that were left, since not everything else worked:" "$WORK/tidy"
    fi
    [ -z "$SAVED" ] || printf '%sYour files from before are saved in%s\n  %s\n\n' "$BOLD" "$PLAIN" "${SAVED/#"$HOME"/\~}"
    say_list "Left as it is, and different from the shared setup:" "$WORK/leave"
    say_list "Not part of your setup any more, and kept because you changed it:" "$WORK/kept"
    say_list "Not part of your setup any more, and kept since it cannot be read:" "$WORK/closed"
    say_list "Kept, since a job here uses it. The setup has it no more, so it is yours to decide about:" "$WORK/used"
    say_list "Could not be removed, or changed just now:" "$WORK/not-removed"
    show_what_was_before
    # Otherwise it was said at the last question
    [ "$UNATTENDED$nothing" = nono ] || say_list "Pieces that need another one. To turn it on: dots" "$WORK/unmet"
    private_missing "$@" > "$WORK/private-missing" || echo "Could not tell which private values are missing."
    say_list "Private values these pieces still need:" "$WORK/private-missing"
    show_restarts
    # Last, since Ctrl-C at its question ends the run. First things first when a step failed.
    if [ $failed = 0 ]; then note_end setup remove; else DOTS_INSTALL=no; fi
    [ $failed != 0 ] || fetch_addons "$@"
    guard_the_clone || true
    if not_guarded; then printf 'Private details would not be stopped here: %s.\n  %s\n\n' "$REASON" "$STEP"; fi
    # The files are new, so what failed before is no reason for a plain shell
    rm -rf -- "${STATE:?}/shell-starts"
    show_missing_programs core "$@"
    [ $failed = 0 ] || fail "not everything could be done; the lines above say what. Run dots apply to finish"
    [ "$UNATTENDED" = no ] || [ ! -s "$WORK/leave" ] || return 1
    if [ $undone = yes ]; then echo "$GOOD✓$PLAIN Done. The setup is in place again, after a dots remove that was stopped."
    elif [ $stopped = yes ]; then echo "$GOOD✓$PLAIN Done. The run before was stopped, and this one finished it."
    elif [ "$nothing" = yes ]; then echo "$GOOD✓$PLAIN Done. Nothing had to change."; else echo "$GOOD✓$PLAIN Done."; fi
}
