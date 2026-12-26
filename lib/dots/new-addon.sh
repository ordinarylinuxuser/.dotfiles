# dots addons --add: a new add-on of tmux or the shell, by its address. It gets a line in the lock
# file here, at the newest commit of today, which dots share sends to the other machines (DOT-20).
# Read by bin/dots.
# shellcheck shell=bash

add_addon() { # its address, and the pieces that are on
    local address=$1 url name commit day='' archived='' group also piece lock looked=$WORK/new-addon
    shift
    can_ask || fail "dots addons --add asks first, so it needs a terminal"
    url=$(whole_address "$address") || fail "'$address' is no address of a project. Give it as https://github.com/who/name, or for GitHub as who/name"
    name=${url##*/}
    echo "Looking at $url..."
    empty gone
    printf '%s %s\n' "$name" "$url" > "$WORK/projects" || no_room
    ask_github_about < "$WORK/projects" > "$WORK/facts" 2>/dev/null
    read -r _ commit day archived < "$WORK/facts"
    [ -n "${commit:-}" ] || commit=$(over_https timeout --foreground 15 git ls-remote -- "$url" HEAD 2>/dev/null)
    commit=${commit%%[[:space:]]*}
    [[ $commit =~ ^[0-9a-f]{40}$ ]] || fail "$url could not be reached, or there is no project there, so nothing was changed"
    stoppable fetch_commit "$looked" "$url" "$commit" look || fail "$url could not be fetched, so nothing was changed"
    which_kind "$looked" "$@"
    IFS='|' read -r piece lock < <(piece_of "$group")
    [[ " $* " == *" $piece "* ]] || fail "$name is for $(kind_of "$group"), and the piece $piece is off here, so nothing would start it. To turn it on: dots"
    [ -f "$HOME/$lock" ] || fail "~/$lock is not here. To bring it back: dots apply"
    not_there_yet
    STEPS=(Check)
    typed_yes "1 add-on to add here." say_new_addon say_new_addon || { echo "Stopped. Nothing was changed."; return 1; }
    lock_home
    # Another window can have been quicker
    not_there_yet
    put_addon
}
piece_of() { awk -F '|' -v g="$1" '{ n = split($2, part, "/"); if (part[n - 1] == g) { print; exit } }' "$WORK/addon-locks"; }
not_there_yet() {
    local other
    other=$(lines_of_lock "$HOME/$lock" | awk -v name="$name" -v url="$url" '$2 == url { print url; exit } $1 == name { print $2; exit }')
    [ "$other" != "$url" ] || fail "$url is in ~/$lock already. To bring it to a newer version: dots addons"
    [ -z "$other" ] || fail "another project has the name $name in ~/$lock already: $(clean "$other")"
}

# As git and is_address want it: from GitHub's short form, or from a link to a page of the project
whole_address() {
    local url=$1
    [[ ! $url =~ ^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9._-]+$ ]] || url=https://github.com/$url
    [[ ! $url =~ ^(www\.)?github\.com/ ]] || url=https://$url
    [[ ! $url =~ ^https://(www\.)?github\.com/([^/?#]+/[^/?#]+) ]] || url=https://github.com/${BASH_REMATCH[2]}
    while [[ $url == */ ]]; do url=${url%/}; done
    url=${url%.git}
    [[ $url != https://github.com/* || $url == https://github.com/*/* ]] || return 1
    is_address "$url" && is_name "${url##*/}" && printf '%s' "$url"
}

# Into group and name, by the files at its top. One that is for both goes where its piece is on, and
# to tmux when both are, with the other part in also.
which_kind() { # the folder it was fetched to, and the pieces that are on
    local mode type file piece
    local -a tmux=() shell=()
    while read -r mode type _ file; do
        case $type,$file in
            blob,*.tmux) [ "$mode" = 100644 ] || tmux+=("${file%.tmux}") ;;
            blob,*.plugin.zsh) shell+=("${file%.plugin.zsh}") ;;
        esac
    done < <(git -C "$1" ls-tree "$commit")
    also=''
    if [ ${#tmux[@]} -gt 0 ] && [ ${#shell[@]} -gt 0 ]; then
        piece=$(piece_of tmux)
        if [[ " ${*:2} " == *" ${piece%%|*} "* ]]; then also="It has a part for the shell too, which is not loaded."; else tmux=(); fi
    fi
    if [ ${#tmux[@]} -gt 0 ]; then
        group=tmux
        # Many are called just that, such as catppuccin/tmux
        [ "$name" != tmux ] || [ ${#tmux[@]} != 1 ] || ! is_name "${tmux[0]}" || name=${tmux[0]}
        return
    fi
    group=zsh
    # The shell looks for a file with the name of the folder
    [[ " ${shell[*]} " != *" $name "* ]] || return 0
    if [ ${#shell[@]} = 1 ] && is_name "${shell[0]}"; then name=${shell[0]}; return; fi
    fail "$name has no .tmux file to run and no .plugin.zsh file at its top, so it is no add-on of tmux or the shell, and nothing was changed. One of the editor goes in ~/.config/nvim/lua/plugins"
}
is_name() { [[ $1 =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]]; }

say_new_addon() {
    local mark
    printf '\n%s\n\n  %sNew, for %s, on this machine only:%s\n' "$(list_steps 1)" "$BOLD" "$(kind_of "$group")" "$PLAIN"
    printf '  %s+%s %s at %s%s\n    %s\n' "$TURN" "$PLAIN" "$name" "${commit:0:7}" "${day:+, of $day}" "$url"
    mark=$(looked_after "$day" "$archived")
    [ -z "$mark" ] || printf '    %sIts project: %s%s\n' "$WARN" "$mark" "$PLAIN"
    [ -z "$also" ] || printf '    %s\n' "$also"
    printf '\n  It is code of somebody else that runs as you.\n\n'
}

put_addon() {
    local code=0
    stoppable fetch_one "$group" "$name" "$url" "$commit" || code=$?
    [ $code != 2 ] || fail "$(tilde "$ADDONS/$group/$name") is there already with something of yours in it, so nothing was changed"
    [ $code = 0 ] || fail "$name could not be fetched, so nothing was changed"
    new_line "$HOME/$lock" "$name $url $commit" || {
        rm -rf -- "${ADDONS:?}/${group:?}/${name:?}"
        fail "~/$lock could not be written, so $name is not added"
    }
    empty raise-restarts
    note_restart "$group"
    printf '\n%s✓%s Added %s.\n\n' "$GOOD" "$PLAIN" "$name"
    say_list "To see it:" "$WORK/raise-restarts"
    if [ "$group" = tmux ]; then echo "Its settings go in ~/.config/tmux/tmux.conf, above the line that starts the add-ons."
    else echo "Its settings go in ~/.config/zsh/pieces/addons.zsh."; fi
    printf 'To send it to your other machines: dots share\nTo take it out: delete its line in ~/%s, and then: dots apply\n' "$lock"
}
# Above the ones that stay last, where the file names any
new_line() { # the lock file, and the line
    change_lock "$1" -v line="$2" '
        /^# Stays last/ && !done { print line; done = 1 }
        { print }
        END { if (!done) print line }'
}
