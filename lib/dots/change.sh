# The six steps every change goes through: lock, check, show and ask, back up, write, remove.
# Read by bin/dots.
# shellcheck shell=bash

# Steps 1 and 2, before any question. Nothing is changed when one of them fails.
ready_to_change() {
    local place dirty branch
    # The home folder itself is the lock, so that two checkouts cannot change it at once, and
    # nothing is made in it before the yes
    exec 8< "$HOME" || fail "cannot read $HOME; nothing was changed"
    flock -n 8 || fail "dots is already changing this machine in another window"
    # Private files would become public there
    ! place=$(inside_a_checkout) || fail "$place Make the linked folder a real one first; nothing was changed"
    branch=$(git -C "$REPO" symbolic-ref --quiet --short HEAD)
    [ "$branch" = master ] || fail "$REPO is on ${branch:-no branch}, not master, so nothing was changed"
    if [ -L "$LOCAL/leave-out" ] && [ ! -e "$LOCAL/leave-out" ]; then fail "$LOCAL/leave-out leads nowhere, so nothing was changed"; fi
    # Asked in full, whatever the owner's git hides
    dirty=$(git -C "$REPO" status --porcelain --untracked-files=all --ignored -- home bin lib .chezmoiroot) || fail "git cannot read $REPO, so nothing was changed"
    [ -z "$dirty" ] || fail "$REPO has changes that are not shared, so nothing was changed:"$'\n'"$dirty"
}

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
looks() {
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
declare -A LOOKS
quick_look() {
    if [ -d "$1" ] && [ ! -L "$1" ]; then
        (cd "$1" && find . -printf '%p %y %s %T@ %C@\n' | sort | sha256sum)
    elif [ -e "$1" ] || [ -L "$1" ]; then
        stat -c '%f %s %i %y %z' -- "$1"
    else
        echo nothing
    fi
}
remember() { [ -n "${SHOWN[$1]-}" ] || SHOWN[$1]=$(quick_look "$HOME/$1") || SHOWN[$1]=unknown; }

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

# Asks about one file that is in the way or was changed here. Prints take, keep, take-all,
# keep-all, or stop.
ask_about() {
    local path=$1 why=$2 answer
    while true; do
        forget_typed
        printf '%s %s\n  d see the difference, t take the shared one and save mine, k keep mine,\n  T take for all left, K keep for all left, q stop: ' "$BOLD$(clean "$path")$PLAIN" "$why" > /dev/tty
        read -r answer < /dev/tty || answer=q
        case $answer in
            d) show_diffs "$path" 2>&1 | readable | in_colour | in_pages ;;
            t) echo take; return ;;
            k) echo keep; return ;;
            T) echo take-all; return ;;
            K) echo keep-all; return ;;
            q) echo stop; return ;;
        esac
    done
}

# The last question. Only a typed y or yes goes ahead, so that no key pressed too early, and no
# text pasted by accident, can say it. That is also why it is not a list to choose from.
ask_to_go_ahead() {
    local answer total question
    total=$(($(count add) + $(count update) + $(count take) + $(count remove) + $(count tidy)))
    case $total in
        0) question="Only the choice of pieces changes." ;;
        1) question="1 file to change." ;;
        *) question="$total files to change." ;;
    esac
    while true; do
        say_check
        forget_typed
        printf '%s%s Go ahead?%s   %sy%s yes   %sl%s list all   %sEnter%s stops: ' "$BOLD" "$question" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
        read -r answer < /dev/tty || return 1
        case $answer in
            l)
                {
                    say_list "Will be added:" "$WORK/add"
                    say_list "Will be updated:" "$WORK/update"
                    say_list "Will be replaced, with yours saved first:" "$WORK/take"
                    say_list "Will be removed:" "$WORK/remove"
                    say_list "Will be removed, with yours saved first:" "$WORK/tidy"
                    say_list "Stays as it is:" "$WORK/leave"
                } | in_pages
                ;;
            [yY] | [yY][eE][sS]) return 0 ;;
            *) return 1 ;;
        esac
    done
}

# What the yes is for. The files that are the owner's now are named, as far as they fit.
say_check() {
    printf '\n%s\n\n' "$(list_steps 3)"
    [ -z "$TURNED_ON" ] || printf '  %sPieces on %s%s\n' "$BOLD" "$PLAIN" "$TURNED_ON"
    [ -z "$TURNED_OFF" ] || printf '  %sPieces off%s%s\n' "$BOLD" "$PLAIN" "$TURNED_OFF"
    [ -z "$TURNED_ON$TURNED_OFF" ] || echo
    say_list "$WARN!$PLAIN$BOLD Pieces that need another one:" "$WORK/unmet"
    say_part "$GOOD+" add "new"
    say_part "$PLACE~" update "updated"
    say_part "$WARN!" take "replaced by the shared one" names
    say_part "$GOES✗" remove "not part of your setup any more, removed" names
    say_part "$GOES✗" tidy "old, removed" names
    say_part "$TURN●" leave "kept as yours" names
    say_part "$TURN●" old-left "old, and left where they are" names
    [ ! -s "$WORK/unanswered" ] || printf '  %s?%s %s of these had no answer\n\n' "$WARN" "$PLAIN" "$(count unanswered)"
    ! pretty || say_list "Old files that stay, since they may still be read:" "$WORK/old-read"
    [ ! -s "$WORK/take" ] && [ ! -s "$WORK/remove" ] && [ ! -s "$WORK/tidy" ] || printf '  Yours are saved first, in %s\n\n' "${BACKUPS/#"$HOME"/\~}"
}
say_part() { # a sign, a list, what happens to it, and whether to name the files
    local path number=0
    [ -s "$WORK/$2" ] || return 0
    printf '  %s %s%s %s\n' "$1" "$(count "$2")" "$PLAIN" "$3"
    if [ "${4:-}" = names ]; then
        while IFS= read -r path; do
            number=$((number + 1))
            [ $number -le 8 ] || continue
            printf '      %s\n' "${path//$UNSAFE/?}"
        done < "$WORK/$2"
        [ $number -le 8 ] || printf '      and %s more, which l lists\n' $((number - 8))
    fi
    echo
}

# A list for the preview: a folder with many files is one line, and l shows them all
say_short() {
    [ -s "$2" ] || return 0
    echo "$1"
    awk -F / '
        { line[NR] = $0; group[NR] = NF > 2 ? $1 "/" $2 : $0; size[group[NR]]++ }
        END {
            for (i = 1; i <= NR; i++) {
                if (size[group[i]] <= 6) print "  " line[i]
                else if (!(group[i] in told)) { told[group[i]]; print "  " group[i] "/ (" size[group[i]] " files)" }
            }
        }' "$2" | readable || fail "cannot show what would change, so nothing was changed"
    echo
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
    local kind path sum folder
    local -A differs=() sums=()
    empty settled unanswered old-left add update ask take leave remove remove-from same kept
    differences > "$WORK/differences.new" || fail "could not compare this machine with the shared setup; nothing was changed"
    mv -- "$WORK/differences.new" "$WORK/differences" || no_room
    [ ${#CHECKOUTS[@]} -eq 0 ] || fail "this machine is on the old layout, linked to ${CHECKOUTS[0]}. dots cannot move it over yet; nothing was changed"
    while IFS=$'\t' read -r kind path; do
        differs[$path]=1
        case $kind in
            missing) note add "$path" ;;
            waiting) note update "$path" ;;
            changed) note ask "$path"$'\t'"was changed here" ;;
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
        sum=${sums[$path]-}
        [ -n "$sum" ] || sum=$(checksum "$WORK/shared/$path") || fail "$path cannot be read from the copy of the shared setup, so nothing was changed"
        [ "$sum" != "${RECORDED[$HOME/$path]-}" ] || continue
        # Looked at once more, since what is noted as the same is not asked about
        [ -L "$WORK/shared/$path" ] || cmp -s "$WORK/shared/$path" "$HOME/$path" ||
            fail "$path changed in the meantime, or cannot be compared, so nothing was changed. Run dots again."
        note same "$sum $path"
    done < "$WORK/managed"
    # Files the setup has no more: ours to remove only when unchanged since they were noted
    leftovers > "$WORK/leftovers" || fail "could not list what is not part of the setup any more, so nothing was changed"
    while IFS= read -r path; do
        [ -z "${differs[$path]-}" ] || continue
        sum=
        if [ -L "$HOME/$path" ] || { [ -f "$HOME/$path" ] && [ -r "$HOME/$path" ]; }; then
            sum=$(checksum "$HOME/$path") || fail "$path cannot be compared, so nothing was changed"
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
note_looks() {
    local path now
    LOOKS=()
    cat "$WORK/take" "$WORK/tidy" > "$WORK/to-look-at" || no_room
    while IFS= read -r path; do
        ! mounted_in "$HOME/$path" || fail "something is mounted in $path, and would be emptied. Unmount it first; nothing was changed"
        now=$(looks "$HOME/$path") || fail "$path cannot be read, so it cannot be saved; nothing was changed"
        [ -z "${SHOWN[$path]-}" ] || [ "${SHOWN[$path]}" = "$(quick_look "$HOME/$path")" ] ||
            fail "$path changed in the meantime, so nothing was changed. Run dots again."
        LOOKS[$path]=$now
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
    now=$(looks "$HOME/$1") && [ "${LOOKS[$1]-}" = "$now" ]
}
still_as_shown() {
    local path
    for path in "${!LOOKS[@]}"; do is_as_shown "$path" || fail "$path changed in the meantime, so nothing was changed. Run dots again."; done
}

# Step 4: everything about to be replaced or removed, and what was the same already, in one
# archive. No archive, no change.
back_up() {
    local path file now list
    local -A ours=()
    empty to-save yours
    for list in take remove tidy same; do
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
    if (umask 077 && tar -cf "$file.part" -C "$HOME" --verbatim-files-from -T "$WORK/to-save") &&
        holds_all "$file.part" && { [ ! -s "$WORK/yours" ] || (umask 077 && cp -- "$WORK/yours" "$file.yours"); } && mv -- "$file.part" "$file"; then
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
    printf '%s\0' "${files[@]}" | xargs -0 dirname -z -- | sort -zu | xargs -0 mkdir -p -- || return 1
    cm apply --include files,symlinks "${how[@]}" "${files[@]}" < /dev/null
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
        cm state set --bucket entryState --key "$HOME/$path" --value "{\"type\":\"$type\",\"mode\":$mode,\"contentsSHA256\":\"$sum\"}" || return 1
    done < "$WORK/same"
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

# Whether the last question can be left out. Each test has to say so by itself, so that one
# that fails for another reason leads to the question and never past it.
nothing_to_do() {
    [ ! -s "$WORK/add" ] && [ ! -s "$WORK/update" ] && [ ! -s "$WORK/remove" ] && [ ! -s "$WORK/take" ] && [ ! -s "$WORK/tidy" ] &&
        [ -s "$1" ] && [ -z "$TURNED_ON" ] && [ -z "$TURNED_OFF" ]
}

# All six steps, for the pieces named. ready_to_change has done the first two.
put_in_place() {
    local failed=0 saved_config config_was nothing=no
    saved_config=$(readlink -m "$CONFIG") && [[ $saved_config == /* ]] || fail "cannot tell where $CONFIG is, so nothing was changed"
    config_was=$(looks "$saved_config") || fail "cannot read $saved_config, so nothing was changed"
    write_choices "$WORK/chezmoi.toml" "$saved_config" "$@"
    unmet "$@" > "$WORK/unmet" || no_room
    CONFIG=$WORK/chezmoi.toml
    make_plan
    if [ "$UNATTENDED" = no ] && pretty; then
        decide_in_list || { echo "Stopped. Nothing was changed."; return 1; }
        ! nothing_to_do "$saved_config" || say_list "Old files that may still be read here, so they stay:" "$WORK/old-read"
    else
        echo
        say_short "Will be added:" "$WORK/add"
        say_short "Will be updated:" "$WORK/update"
        say_short "Will be removed, since it is not part of your setup any more:" "$WORK/remove"
        cut -f 1 "$WORK/ask" > "$WORK/asked-files" || no_room
        [ "$UNATTENDED" = yes ] || say_list "Yours, and different from the shared setup. You are asked about each:" "$WORK/asked-files"
        ask_about_each && offer_to_tidy || { echo "Stopped. Nothing was changed."; return 1; }
    fi
    note_looks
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
    [ "$(looks "$saved_config")" = "$config_was" ] || fail "$saved_config changed in the meantime, so nothing was changed. Run dots again."
    # Saved before the files are written, so that a run that is stopped can be finished by the next
    if ! cmp -s "$WORK/chezmoi.toml" "$saved_config" &&
        ! (umask 077 && cp "$WORK/chezmoi.toml" "$saved_config.part" && mv -- "$saved_config.part" "$saved_config"); then
        fail "could not save the choices, so nothing was changed"
    fi
    CONFIG=$saved_config CHANGING=yes
    # An empty record says as little as none, and chezmoi cannot open it
    if [ -e "$RECORD" ] && [ ! -s "$RECORD" ]; then rm -f -- "${RECORD:?}" || fail "cannot use $RECORD"; fi
    write_files || failed=1
    remove_files || failed=1
    if [ $failed = 0 ]; then
        remove_old_files || failed=1
    else
        say_list "Old files that were left, since not everything else worked:" "$WORK/tidy"
    fi
    [ -z "$SAVED" ] || printf '%sYour files from before are saved in%s\n  %s\n\n' "$BOLD" "$PLAIN" "${SAVED/#"$HOME"/\~}"
    say_list "Left as it is, and different from the shared setup:" "$WORK/leave"
    say_list "Not part of your setup any more, and kept because you changed it:" "$WORK/kept"
    say_list "Could not be removed, or changed just now:" "$WORK/not-removed"
    show_what_was_before
    # Otherwise it was said at the last question
    [ "$UNATTENDED$nothing" = nono ] || say_list "Pieces that need another one. To turn it on: dots" "$WORK/unmet"
    private_missing "$@" > "$WORK/private-missing" || echo "Could not tell which private values are missing."
    say_list "Private values these pieces still need:" "$WORK/private-missing"
    show_restarts
    # Last, since Ctrl-C at its question ends the run. First things first when a step failed.
    [ $failed = 0 ] || DOTS_INSTALL=no
    show_missing_programs core "$@"
    [ $failed = 0 ] || fail "not everything could be done; the lines above say what. Run dots apply to finish"
    [ "$UNATTENDED" = no ] || [ ! -s "$WORK/leave" ] || return 1
    if [ "$nothing" = yes ]; then echo "$GOOD✓$PLAIN Done. Nothing had to change."; else echo "$GOOD✓$PLAIN Done."; fi
}
