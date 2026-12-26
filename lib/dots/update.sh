# Brings the newest version of the shared setup here. The new version shows what it would change,
# from a copy beside the clone, and the clone moves only after the yes. Read by bin/dots.
# shellcheck shell=bash

update() {
    local newest
    can_ask || fail "an update asks before it changes anything, so it needs a terminal"
    [ -f "$CONFIG" ] || fail "no pieces were chosen on this machine yet. Run dots first."
    ready_to_change
    # git gets no hold of the lock, 8, since it can go on cleaning up by itself afterwards
    echo "Looking for a newer version..."
    if ! GIT_TERMINAL_PROMPT=0 timeout --foreground 60 git -C "$CHECKOUT" fetch --quiet origin master 2> "$WORK/fetch" 8<&- || ! newest=$(git -C "$CHECKOUT" rev-parse --verify --quiet 'FETCH_HEAD^{commit}'); then
        readable < "$WORK/fetch" >&2
        fail "could not reach the shared setup, so nothing was changed. Run dots update again once there is a network"
    fi
    # Nothing new, or only changes of this machine that are not shared yet
    if git -C "$CHECKOUT" merge-base --is-ancestor "$newest" HEAD; then
        echo "This is the newest version."
        exec 8<&-
        ASKED_ALREADY=yes
        apply_again && check_after
        return
    fi
    git -C "$CHECKOUT" merge-base --is-ancestor HEAD "$newest" ||
        fail "$CHECKOUT has commits that are not shared, beside new ones that are, so nothing was changed. To see them: git -C $(printf %q "$CHECKOUT") log FETCH_HEAD..HEAD"
    start_new_version "$newest"
}
start_new_version() { # its commit
    local newest=$1 code=0
    # As git itself would write the files, and with an index of its own
    mkdir "$WORK/next" && GIT_INDEX_FILE=$WORK/next-index git -C "$CHECKOUT" read-tree "$newest" &&
        GIT_INDEX_FILE=$WORK/next-index git -C "$CHECKOUT" checkout-index --all --prefix="$WORK/next/" && [ -f "$WORK/next/bin/dots" ] ||
        fail "could not make a copy of the new version, so nothing was changed"
    # The new version takes the lock itself
    exec 8<&-
    bash "$WORK/next/bin/dots" update --from "$CHECKOUT" "$newest" || code=$?
    return $code
}

# The rest of an update, run by the new version
KEPT=()
# Yes when the new version is only what the owner just shared from here, and said yes to
FOLLOWS=no
carry_on() { # the clone, and the commit it is to move to
    local path
    CHECKOUT=$(readlink -e -- "$1") && NEWEST=$(git -C "$CHECKOUT" rev-parse --verify --quiet "$2^{commit}") && MOVES_FROM=$(git -C "$CHECKOUT" rev-parse HEAD) ||
        fail "there is no such version, so nothing was changed"
    if [ -n "${DOTS_FOLLOW:-}" ]; then
        [ "$(git -C "$CHECKOUT" rev-parse "$NEWEST^{tree}")" = "$DOTS_FOLLOW" ] || fail "there is more that is new, so nothing was changed"
        # shellcheck disable=SC2034 # for the parts
        FOLLOWS=yes UNATTENDED=yes
    fi
    git -C "$CHECKOUT" log --format='%s' "$MOVES_FROM..$NEWEST" > "$WORK/news" || fail "git cannot read $CHECKOUT, so nothing was changed"
    # What the clone has now and will not have. A job can run a script from there.
    git -C "$CHECKOUT" -c core.quotePath=false diff --name-only --no-renames --diff-filter=D "$MOVES_FROM" "$NEWEST" -- . ':!home' ':!docs' > "$WORK/leaving" ||
        fail "git cannot read $CHECKOUT, so nothing was changed"
    # The scripts are used from the clone itself, through the link ~/scripts or by a job
    git -C "$CHECKOUT" -c core.quotePath=false diff --name-only --no-renames --diff-filter=d "$MOVES_FROM" "$NEWEST" -- scripts > "$WORK/changing-scripts" && mkdir "$WORK/script-changes" ||
        fail "git cannot read $CHECKOUT, so nothing was changed"
    while IFS= read -r path; do
        mkdir -p "$WORK/script-changes/$(dirname "$path")" &&
            git -C "$CHECKOUT" --literal-pathspecs diff --no-ext-diff --no-color -U2 "$MOVES_FROM" "$NEWEST" -- "$path" | awk '
                /^@@/ { text = 1; sub(/ @@.*/, " @@") }
                text { print; next }
                /^old mode/ { print "- mode " $3 } /^new mode/ { print "+ mode " $3 } /^new file mode/ { print "+ a new script, mode " $4 } /^Binary files/ { print "It is not text, and differs." }
            ' > "$WORK/script-changes/$path" || fail "git cannot read $CHECKOUT, so nothing was changed"
    done < "$WORK/changing-scripts"
    apply_again
}

# Moves the clone, once everything is saved. Out of reach of Ctrl-C, and of a window that is
# closed, since git stopped halfway leaves some files old and some new. When it fails, NOT_MOVED
# says how things are.
move_checkout() {
    local path before from saved room=()
    make_no_room() { local path; for path in "${room[@]}"; do [ ! -e "$WORK/room/$path" ] || mv -- "$WORK/room/$path" "$CHECKOUT/$path"; done; }
    NOT_MOVED="$CHECKOUT moved in the meantime, so nothing was changed. Run dots update again"
    [ "$(git -C "$CHECKOUT" rev-parse HEAD)" = "$MOVES_FROM" ] || return 1
    NOT_MOVED="could not note the state of $CHECKOUT, so nothing was changed"
    # Kept outside of $WORK, so that a run that is killed does not take them along
    while IFS= read -r path; do
        (umask 077 && mkdir -p "$STATE/for-jobs") && mkdir -p "$STATE/for-jobs/$(dirname "$path")" && cp -a -- "$CHECKOUT/$path" "$STATE/for-jobs/$path" || return 1
    done < "$WORK/used-scripts"
    # A file that dots kept for a job, and that the new version has again, makes room
    kept_in_clone
    for path in "${KEPT[@]}"; do
        git -C "$CHECKOUT" cat-file -e "$NEWEST:$path" 2>/dev/null || continue
        room+=("$path")
        # What was changed in it since is the owner's, and goes to the saved copies
        from=$(git -C "$CHECKOUT" rev-list -1 "$MOVES_FROM" -- ":(literal)$path")
        if ! git -C "$CHECKOUT" cat-file blob "$from^:$path" 2>/dev/null | cmp -s - "$CHECKOUT/$path" && ! git -C "$CHECKOUT" cat-file blob "$NEWEST:$path" | cmp -s - "$CHECKOUT/$path"; then
            saved=$BACKUPS/from-the-clone/$(date +%F-%H%M%S)/$path
            (umask 077 && mkdir -p "$(dirname "$saved")" && cp -a -- "$CHECKOUT/$path" "$saved") || { NOT_MOVED="could not save your own version of $path, so nothing was changed"; make_no_room; return 1; }
            echo "The new version has $(clean "$path") again. Yours is saved in ${saved/#"$HOME"/\~}"
        fi
        mkdir -p "$WORK/room/$(dirname "$path")" && mv -- "$CHECKOUT/$path" "$WORK/room/$path" || { make_no_room; return 1; }
    done
    before=$(clone_state) || { make_no_room; return 1; }
    printf '%s %s\n' "$MOVES_FROM" "$NEWEST" > "$STATE/moving" || { make_no_room; return 1; }
    note_in_the_way || { rm -f -- "${STATE:?}/moving"; make_no_room; return 1; }
    trap '' HUP INT TERM
    if setsid --wait git -C "$CHECKOUT" -c core.hooksPath=/dev/null -c gc.auto=0 -c maintenance.auto=false merge --quiet --ff-only --no-autostash --no-overwrite-ignore "$NEWEST" > "$WORK/merge" 2>&1 8<&-; then
        rm -f -- "${STATE:?}/moving"
        keep_for_jobs
        trap - INT; end_in_order
        return 0
    fi
    readable < "$WORK/merge" >&2
    if [ "$(clone_state)" = "$before" ] || { move_back && [ "$(clone_state)" = "$before" ]; }; then
        rm -f -- "${STATE:?}/moving"
        rm -rf -- "${STATE:?}/for-jobs"
        make_no_room
        NOT_MOVED="git could not move $CHECKOUT to the new version, so nothing was changed"
    else
        NOT_MOVED="git stopped halfway while it moved $CHECKOUT, and no file of yours was changed. First put right what git names above. $(how_to_move_on "$NEWEST")"
    fi
    trap - INT; end_in_order
    return 1
}
clone_state() { git -C "$CHECKOUT" status --porcelain --untracked-files=all && git -C "$CHECKOUT" rev-parse HEAD; }
# The files that the move is about: those that come, and those that were there. What is in the way
# of them already is somebody else's, and move_back leaves it alone.
note_in_the_way() {
    local path
    git -C "$CHECKOUT" diff --name-only -z --no-renames --diff-filter=A "$MOVES_FROM" "$NEWEST" > "$WORK/came-all" &&
        git -C "$CHECKOUT" diff --name-only -z --no-renames --diff-filter=a "$MOVES_FROM" "$NEWEST" > "$WORK/was" &&
        git -C "$CHECKOUT" diff-index --name-only -z "$MOVES_FROM" > "$WORK/differed" || return 1
    while IFS= read -rd '' path; do [ -e "$CHECKOUT/$path" ] || [ -L "$CHECKOUT/$path" ] || printf '%s\0' "$path"; done < "$WORK/came-all" > "$WORK/came"
}
move_back() {
    local path
    local -A was=() differed=()
    while IFS= read -rd '' path; do rm -f -- "${CHECKOUT:?}/${path:?}"; [[ $path != */* ]] || (cd "$CHECKOUT" && rmdir -p --ignore-fail-on-non-empty -- "${path%/*}") 2>/dev/null; done < "$WORK/came"
    while IFS= read -rd '' path; do was[$path]=1; done < "$WORK/was"
    while IFS= read -rd '' path; do differed[$path]=1; done < "$WORK/differed"
    # Those that git never got to stay as they are, so that a folder it cannot write in is no trouble
    git -C "$CHECKOUT" diff-index --name-only -z "$MOVES_FROM" > "$WORK/differs-now" || return 1
    while IFS= read -rd '' path; do [ -z "${was[$path]-}" ] || [ -n "${differed[$path]-}" ] || printf '%s\0' "$path"; done < "$WORK/differs-now" > "$WORK/to-go-back"
    [ ! -s "$WORK/to-go-back" ] || git -C "$CHECKOUT" --literal-pathspecs restore --source="$MOVES_FROM" --staged --worktree --pathspec-from-file="$WORK/to-go-back" --pathspec-file-nul 8<&-
}
how_to_move_on() {
    local clone
    clone=$(printf %q "$CHECKOUT")
    echo "To set that right, and lose what you changed in that folder since: rm -f $clone/.git/index.lock; git -C $clone reset --hard $1. Then: $clone/bin/dots apply"
}
# Only when the power went, or git was killed, while the clone was moving. Goes by the files that
# the move is about, wherever they are, since git may not have come to those of dots yet.
cut_off() {
    local from to path
    local -A moves=()
    read -r from to 2>/dev/null < "$STATE/moving" && [ -n "$to" ] && [ "$(git -C "$CHECKOUT" rev-parse HEAD 2>/dev/null)" = "$from" ] || return 1
    if [ ! -e "$CHECKOUT/.git/index.lock" ]; then
        git -C "$CHECKOUT" diff --name-only -z --no-renames "$from" "$to" > "$WORK/moves" && git -C "$CHECKOUT" diff-index --name-only -z "$from" > "$WORK/moved" &&
            git -C "$CHECKOUT" ls-files --others -z > "$WORK/others" || fail "git cannot read $CHECKOUT, so nothing was changed"
        while IFS= read -rd '' path; do moves[$path]=1; done < "$WORK/moves"
        while IFS= read -rd '' path; do [ -z "${moves[$path]-}" ] || { to="$to "; break; }; done < <(cat "$WORK/moved" "$WORK/others")
        # git had not begun
        [[ $to == *' ' ]] || return 1
    fi
    # shellcheck disable=SC2034 # for cannot_change
    REASON="the last update was cut off while git moved $CHECKOUT" STEP=$(how_to_move_on "${to% }")
}

# The files that dots keeps in the clone for a job, into KEPT, as far as they are still there and
# not part of the setup again
kept_in_clone() {
    local path
    KEPT=()
    [ -s "$STATE/kept-for-jobs" ] || return 0
    while IFS= read -r path; do
        [[ " ${KEPT[*]} " != *" $path "* ]] && [ -e "$CHECKOUT/$path" ] && ! git -C "$CHECKOUT" ls-files --error-unmatch -- ":(literal)$path" >/dev/null 2>&1 && KEPT+=("$path")
    done < "$STATE/kept-for-jobs"
    return 0
}
# Puts the files for jobs back in the clone, once it has moved. Also after a run that was killed
# in between.
keep_for_jobs() {
    local path from
    if read -r from _ 2>/dev/null < "$STATE/moving"; then
        if [ "$(git -C "$CHECKOUT" rev-parse HEAD)" != "$from" ]; then rm -f -- "${STATE:?}/moving"
        elif cut_off; then
            return 0
        else
            # git had not begun
            rm -f -- "${STATE:?}/moving"
            rm -rf -- "${STATE:?}/for-jobs"
        fi
    fi
    [ -d "$STATE/for-jobs" ] || return 0
    (cd "$STATE/for-jobs" && find . ! -type d -printf '%P\n') > "$WORK/for-jobs" || return 0
    while IFS= read -r path; do
        [ ! -e "$CHECKOUT/$path" ] || continue
        if mkdir -p "$CHECKOUT/$(dirname "$path")" && cp -a -- "$STATE/for-jobs/$path" "$CHECKOUT/$path"; then printf '%s\n' "$path" >> "$STATE/kept-for-jobs"
        else echo "$(clean "$path") could not be kept for the job that uses it. A copy is in $STATE/for-jobs."; return 0; fi
    done < "$WORK/for-jobs"
    rm -rf -- "${STATE:?}/for-jobs"
    kept_in_clone
}
