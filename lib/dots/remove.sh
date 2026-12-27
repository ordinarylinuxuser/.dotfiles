# Takes the whole setup out of this machine: every file dots put here and nobody changed since.
# Local settings, changed files, saved copies, and programs stay. Read by bin/dots.
# shellcheck shell=bash

remove_setup() {
    local failed=0 path folder
    can_ask || fail "dots remove asks first, so it needs a terminal"
    STEPS=(Check)
    lock_home
    settle_stopped_restore
    if [ ! -s "$RECORD" ]; then
        if was_stopped remove; then
            grep . "$STATE/unfinished-remove" > "$WORK/remove"
            show_what_was_before
            note_end remove setup
            rmdir --ignore-fail-on-non-empty -- "$STATE" 2>/dev/null
            echo "$GOOD✓$PLAIN Done. The dots remove that was stopped had taken out every file."
            return 0
        fi
        [ -z "$(saved_pieces)" ] || fail "dots has no record of what it put here, so it cannot tell which files are its own, and nothing was changed. Run dots apply first, which notes the ones that are the same, and then dots remove"
        echo "The setup is not in place on this machine, so there is nothing to take out."
        return 0
    fi
    load_pieces
    load || fail "${LOAD_SAYS:-could not read what dots has put here}, so nothing was changed"
    [ ${#CHECKOUTS[@]} -eq 0 ] || fail "this machine is on the old layout, linked to ${CHECKOUTS[0]}, so nothing was changed. To move it over: $(how_to_adopt)"
    # Nothing is wanted any more, so all that is on record is left over
    empty managed differing add update take leave tidy same settled
    plan_removals
    note_fingerprints
    list_fetched
    typed_yes "$(count remove) to remove." say_removal say_every_file || { echo "Stopped. Nothing was changed."; return 1; }
    printf '\n%sSaving them, then removing...%s\n\n' "$FAINT" "$PLAIN"
    (umask 077 && mkdir -p "$STATE" "$BACKUPS") || fail "cannot make the folders dots needs, so nothing was changed"
    # The choice of pieces is saved with them
    [ ! -f "$CONFIG" ] || [ -L "$CONFIG" ] || note take "${CONFIG#"$HOME"/}"
    back_up || fail "could not save the files in $BACKUPS, so nothing was changed"
    # With what a stopped run took out before, for the hint at the end
    { ! was_stopped remove || grep . "$STATE/unfinished-remove"; cat "$WORK/remove"; } | sort -u > "$WORK/remove-ever" || no_room
    note_start remove "$(cat "$WORK/remove-ever")" || fail "no room to write in $STATE, so nothing was changed"
    CHANGING=yes
    # The command itself goes last, since it is needed as long as something is left
    cp -- "$WORK/remove" "$WORK/remove-all" && cp -- "$WORK/remove-from" "$WORK/remove-from-all" || no_room
    empty remove remove-from
    while IFS= read -r path && IFS= read -r folder <&3; do
        [ "$path" != .local/bin/dots ] || continue
        note remove "$path"
        note remove-from "$folder"
    done < "$WORK/remove-all" 3< "$WORK/remove-from-all"
    remove_files || failed=1
    [ ! -s "$WORK/closed" ] || failed=1
    say_list "Kept, because you changed it:" "$WORK/kept"
    say_list "Kept, since a job here uses it:" "$WORK/used"
    say_list "Kept, since it cannot be read:" "$WORK/closed"
    say_list "Could not be removed, or changed just now:" "$WORK/not-removed"
    [ $failed = 0 ] || fail "not everything could be removed; the lines above say what. Run $(dots_name) remove to finish"
    if listed .local/bin/dots remove-all; then
        real_folder .local/bin/dots > "$WORK/remove-from" && echo .local/bin/dots > "$WORK/remove" || no_room
        remove_files || fail "the command dots could not be removed. Run $(dots_name) remove to finish"
    fi
    cp -- "$WORK/remove-all" "$WORK/remove" || no_room
    forget_choices
    remove_addons
    remove_look
    rm -rf -- "${RECORD:?}" "${STATE:?}/kept-for-jobs" "${STATE:?}/merging" "${STATE:?}/shell-starts"
    note_end remove setup restore
    rmdir --ignore-fail-on-non-empty -- "$STATE" 2>/dev/null
    show_restarts
    cp -- "$WORK/remove-ever" "$WORK/remove" || no_room
    show_what_was_before
    printf 'Your own settings stay in ~/.config/dotfiles/local, and the programs stay installed.\n'
    printf 'All saved copies are in %s. To bring back a file: %s restore\n' "${BACKUPS/#"$HOME"/\~}" "${CHECKOUT/#"$HOME"/\~}/bin/dots"
    if [ ! -s "$WORK/kept" ] && [ ! -s "$WORK/used" ]; then printf 'The setup itself is still in %s. Nothing dots put here uses it any more.\n' "${CHECKOUT/#"$HOME"/\~}"; fi
    echo
    echo "$GOOD✓$PLAIN Done. To put the setup back: ${CHECKOUT/#"$HOME"/\~}/bin/dots"
}
# The choice of pieces goes, and what the owner added to that file stays. Read back before it
# counts, since a choice can be written over many lines.
forget_choices() {
    local before after
    [ -f "$CONFIG" ] || return 0
    if awk '
            /^\[/ && !skip { data = $0 ~ /^\[data\]/ }
            data && !skip && /^[[:space:]]*(pieces|asked)[[:space:]]*=/ { skip = 1 }
            skip { if (/\][[:space:]]*(#.*)?$/) skip = 0; next }
            { print }' "$CONFIG" > "$WORK/rest" && before=$(all_but_pieces) && after=$(CONFIG=$WORK/rest all_but_pieces) &&
        [ "$before" = "$after" ] && [ -z "$(CONFIG=$WORK/rest saved_pieces)" ]; then
        if ! grep -qvE '^([[:space:]]*|\[data\]|# The choices of the shared setup on this machine\..*)$' "$WORK/rest"; then rm -f -- "${CONFIG:?}" && return 0
        elif (umask 077 && cp -- "$WORK/rest" "$CONFIG.part") && mv -- "$CONFIG.part" "$(readlink -f "$CONFIG")"; then return 0; fi
    fi
    echo "Your choice of pieces is still in ${CONFIG/#"$HOME"/\~}, since it could not be taken out of there."
    echo
}
say_removal() {
    printf '\n%s\n\n' "$(list_steps 1)"
    say_stopped
    say_part "$GOES✗" remove "to remove, as dots put them here"
    say_part "$TURN●" kept "kept, because you changed them" names
    say_part "$TURN●" closed "kept, since they cannot be read" names
    say_part "$TURN●" used "kept, since a job here uses them" names
    say_part "$GOES✗" addons-go "add-ons of the shell and tmux to remove, which are not saved"
    say_part "$TURN●" addons-kept "add-ons kept, because you changed something in there" names
    say_closed_jobs
    printf '  Your local settings, your saved copies, and the programs stay.\n  The files are saved first, in %s\n\n' "${BACKUPS/#"$HOME"/\~}"
}
