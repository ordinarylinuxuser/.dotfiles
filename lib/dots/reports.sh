# What a run says at its end: how to see the change, and the way back to what was here before. Read by bin/dots.
# shellcheck shell=bash

# What to do before a change shows, for each piece that changed
show_restarts() {
    local list path name file
    local -A said=()
    empty restarts
    for list in add update take remove; do while IFS= read -r path; do
        for name in "${PIECES[@]}"; do
            [ -n "${RESTART[$name]}" ] && [ -z "${said[${RESTART[$name]}]-}" ] || continue
            for file in ${FILES[$name]}; do
                if [[ $path == "$file" || $path == "$file"/* ]]; then
                    said[${RESTART[$name]}]=1
                    if [ $list = remove ] && [ -n "${RESTART_OFF[$name]}" ]; then note restarts "${RESTART_OFF[$name]}"; else note restarts "${RESTART[$name]}"; fi
                    break
                fi
            done
        done
    done < "$WORK/$list"; done
    say_list "To see the change:" "$WORK/restarts"
}

# What the owner had where a file has now been removed: the newest copy that was theirs, and not
# one of dots itself, with the command that brings it back. That command never replaces a file.
show_what_was_before() {
    local archive path yours
    local -A gone=() found=()
    empty broken
    while IFS= read -r path; do
        if [ ! -e "$HOME/$path" ] && [ ! -L "$HOME/$path" ]; then gone[$path]=1; fi
    done < "$WORK/remove"
    [ ${#gone[@]} -gt 0 ] || return 0
    if ! find -H "$BACKUPS" -maxdepth 1 -name '*.tar.yours' -type f > "$WORK/archives" || ! sort -r -o "$WORK/archives" "$WORK/archives"; then
        echo "Could not look for what you had before, in ${BACKUPS/#"$HOME"/\~}."
        return 0
    fi
    while IFS= read -r archive; do
        archive=${archive%.yours}
        [ -e "$archive" ] || continue
        empty hits
        while IFS= read -r yours; do
            [ ! -e "$HOME/$yours" ] && [ ! -L "$HOME/$yours" ] || continue
            for path in "${!gone[@]}"; do
                if [ "${gone[$path]}" = 1 ] && [[ $path == "$yours" || $path == "$yours"/* ]]; then note hits "$yours"; break; fi
            done
        done < "$archive.yours"
        [ -s "$WORK/hits" ] || continue
        if ! tar -tf "$archive" >/dev/null 2>&1; then
            note broken "$archive"
            continue
        fi
        while IFS= read -r yours; do
            found[$archive]+=" $(printf %q "$yours")"
            for path in "${!gone[@]}"; do [[ $path != "$yours" && $path != "$yours"/* ]] || gone[$path]=found; done
        done < "$WORK/hits"
    done < "$WORK/archives"
    say_list "These saved copies cannot be read, and may hold a newer file of yours:" "$WORK/broken"
    [ ${#found[@]} -gt 0 ] || return 0
    echo "${BOLD}What you had before is still saved. To bring it back:$PLAIN"
    for archive in "${!found[@]}"; do printf '  tar -xkf %q -C ~%s\n' "$archive" "${found[$archive]}"; done
    echo
}
