# The add-ons of the shell, tmux, and the editor. Each piece that has any names a lock file, which
# holds the exact version of each, and dots brings those (DOT-20). Nothing else ever updates one.
# Read by bin/dots.
# shellcheck shell=bash

ADDONS=$HOME/.local/share/dotfiles/addons
EDITOR_ADDONS=$HOME/.local/share/nvim/lazy

# The lock file that counts: the one in the home folder, or the one that this run will put there
lock_in_force() { # its path in the home folder
    local list
    for list in add update take; do
        if [ -f "$WORK/$list" ] && listed "$1" "$list"; then printf '%s' "$WORK/shared/$1"; return; fi
    done
    if [ -f "$WORK/both" ] && listed "$1" both; then printf '%s' "$WORK/merged/$1"; return; fi
    printf '%s' "$HOME/$1"
}
# Every add-on of the pieces named, as lines of the list addons: the group, its name, its address,
# its commit, and here, other for another version, yours for one that the owner changed, or
# missing. The groups are zsh, tmux, and nvim. Those to fetch are in addons-off, the owner's own in
# addons-yours, and lines that are no add-on in addons-bad.
read_addons() { # the pieces
    local name lock file group addon url commit state folder chosen=" $* "
    empty addons addons-off addons-yours addons-bad
    [ "${DOTS_ADDONS:-}" != no ] || return 0
    while IFS='|' read -r name lock; do
        [[ $chosen == *" $name "* ]] || continue
        file=$(lock_in_force "$lock")
        [ -r "$file" ] || continue
        group=${lock%/*} group=${group##*/}
        while read -r addon url commit; do
            [[ $addon =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ && $commit =~ ^[0-9a-f]{40}$ ]] && { [ "$group" = nvim ] || is_address "$url"; } || { note addons-bad "~/$lock: $(clean "$addon")"; continue; }
            find_addon "$group" "$addon" "$commit"
            note addons "$group|$addon|$url|$commit|$state"
            case $state in here) ;; yours) note addons-yours "$(tilde "$folder")" ;; *) note addons-off "$addon, for $name" ;; esac
        done < <(lines_of_lock "$file")
    done < "$WORK/addon-locks"
}
lines_of_lock() {
    if [[ $1 == *.json ]]; then sed -nE 's/^ *"([^"]+)": *\{.*"commit": *"([0-9a-f]+)".*/\1 - \2/p' "$1"; else tr -d '\r' < "$1" | grep -v '^[[:space:]]*\(#\|$\)'; fi
}
# Only from the web, whatever the lock file says, since git knows addresses that run a program
is_address() { [[ $1 =~ ^https://[A-Za-z0-9.-]+/[A-Za-z0-9._~/-]+$ || ( -n ${DOTS_TEST_SYSTEM:-} && $1 == /* ) ]]; }
# Into folder, where it is or would be, and into state. Without a program where that will do, since
# there are many of them.
find_addon() { # the group, its name, and the commit it should have
    local head=''
    folder=$ADDONS/$1/$2
    [ "$1" != nvim ] || folder=$EDITOR_ADDONS/$2
    if [ -r "$folder/.git/HEAD" ]; then
        read -r head < "$folder/.git/HEAD"
        [[ $head != 'ref: refs/heads/'* ]] || [ ! -r "$folder/.git/${head#ref: }" ] || read -r head < "$folder/.git/${head#ref: }"
    fi
    # Asked of the folder itself, and never of a repo that it is in
    [[ $head =~ ^[0-9a-f]{40}$ ]] || [ ! -e "$folder/.git" ] || head=$(git -C "$folder" rev-parse HEAD 2>/dev/null) || head=
    if [ "$head" = "$3" ]; then state=here
    elif is_yours "$folder" "$1"; then state=yours
    elif [ -n "$head" ]; then state=other
    else state=missing; fi
}
# Whether the owner has put something in the folder of an add-on: an edit, a file, or a commit.
# When git cannot tell, it counts as theirs, since what is not is deleted. zsh makes the .zwc files
# by itself.
is_yours() { # its folder, and its group
    local head fetched='' changes
    if [ ! -e "$1/.git" ]; then [ "${2:-}" != nvim ] && [ -n "$(ls -A -- "$1" 2>/dev/null)" ]; return; fi
    if [ "${2:-}" = nvim ]; then
        # The editor fetches these itself, and stops only at an edit
        changes=$(git -C "$1" ls-files --deleted --modified 2>/dev/null) || return 0
        [ -n "$(grep -vx 'doc/tags' <<< "$changes")" ]
        return
    fi
    changes=$(git -C "$1" status --porcelain --ignored --untracked-files=all 2>/dev/null) || return 0
    [ -z "$(grep -v '\.zwc$' <<< "$changes")" ] || return 0
    # dots makes no branch and no stash
    changes=$(git -C "$1" for-each-ref 2>/dev/null) && [ -z "$changes" ] || return 0
    head=$(git -C "$1" rev-parse HEAD 2>/dev/null) && [ -r "$1/.git/FETCH_HEAD" ] || return 0
    # It is still at what was last fetched
    read -r fetched _ < "$1/.git/FETCH_HEAD"
    [ "$head" != "$fetched" ]
}

# Brings each to its version, those of the shell and tmux side by side. One that cannot be fetched
# is named, and what is there stays: the program starts without it, or with the one from before.
fetch_addons() { # the pieces
    local group addon url commit state editor=no going=0
    read_addons "$@"
    tidy_addons
    say_list "Not at the version of the setup, since you changed something in there. To give that up, delete the folder, and then: dots apply" "$WORK/addons-yours"
    [ -s "$WORK/addons-off" ] || return 0
    printf '%sFetching %s...%s\n' "$FAINT" "$(plural "$(count addons-off)" add-on)" "$PLAIN"
    trap 'echo; echo "Stopped. The files are in place. To get the rest of the add-ons: dots apply"; exit 130' INT
    while IFS='|' read -r group addon url commit state; do
        case $state in here | yours) continue ;; esac
        if [ "$group" = nvim ]; then editor=yes; continue; fi
        [ $going -lt 6 ] || { wait -n; going=$((going - 1)); }
        fetch_one "$group" "$addon" "$url" "$commit" 8<&- &
        FETCHES+=($!) going=$((going + 1))
    done < "$WORK/addons"
    wait
    FETCHES=()
    [ $editor = no ] || fetch_editor
    trap - INT
    read_addons "$@"
    say_list "Could not be fetched, so those programs do without. To try again: dots apply" "$WORK/addons-off"
}

# Takes out the ones that their lock file does not name any more, since a folder that stays would keep
# an add-on of the owner's with the same name from starting. After read_addons, and only for a lock
# file that it could read.
tidy_addons() {
    local folder group
    [ -s "$WORK/addons" ] && [ ! -s "$WORK/addons-bad" ] || return 0
    empty addons-gone
    for folder in "${ADDONS:?}"/*/*; do
        [ -d "$folder" ] || continue
        group=${folder%/*}
        grep -q "^${group##*/}|" "$WORK/addons" && ! grep -qF "${group##*/}|${folder##*/}|" "$WORK/addons" && ! is_yours "$folder" || continue
        rm -rf -- "${folder:?}" && note addons-gone "${folder##*/}, for $(kind_of "${group##*/}")"
    done
    say_list "Add-ons taken out, since they are not in the list any more:" "$WORK/addons-gone"
}
kind_of() { if [ "$1" = tmux ]; then echo tmux; else echo "the shell"; fi; }

# What is being fetched right now, which ends with dots
FETCHES=()
stop_fetches() {
    local fetch
    [ ${#FETCHES[@]} -gt 0 ] || return 0
    for fetch in "${FETCHES[@]}"; do pkill -TERM -P "$fetch"; done 2>/dev/null
    # Each takes out what it had halfway
    wait "${FETCHES[@]}" 2>/dev/null
}
# Runs something slow so that Ctrl-C ends it at once, which bash else only does after it
stoppable() {
    local code=0
    "$@" 8<&- &
    FETCHES=($!)
    wait "${FETCHES[0]}" || code=$?
    FETCHES=()
    return $code
}
# Runs a program whose git goes to the web itself, and never asks for anything: a git setting of
# the owner can send all of GitHub through ssh. The longest address wins there, so each letter
# that a name can start with has a line.
over_https() {
    local host letter arg number=0
    local -a set=() hosts=(github.com codeberg.org)
    for arg in "$@"; do [[ ! $arg =~ ^https://([A-Za-z0-9.-]+)/ ]] || hosts+=("${BASH_REMATCH[1]}"); done
    for host in "${hosts[@]}"; do for letter in {a..z} {A..Z} {0..9} '~'; do
        set+=("GIT_CONFIG_KEY_$number=url.https://$host/$letter.insteadOf" "GIT_CONFIG_VALUE_$number=https://$host/$letter")
        number=$((number + 1))
    done; done
    env GIT_CONFIG_COUNT=$number "${set[@]}" GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=true GIT_SSH_COMMAND='ssh -oBatchMode=yes' "$@"
}

# The newest commit of a project. Not from the folder that dots was started in: git would read the
# settings of a repo there, which can be a stranger's, and they can name a program for an address.
newest_commit() { # its address
    local said
    said=$(over_https timeout --foreground 15 git -C / ls-remote -- "$1" HEAD 2>/dev/null) || return 1
    said=${said%%[[:space:]]*}
    [[ $said =~ ^[0-9a-f]{40}$ ]] && printf '%s' "$said"
}

# Into a new folder, or nothing is left of it. Without its files when it is only looked at, since
# a filter that the owner set for git would run on them.
fetch_commit() { # the folder, the address, the commit, and look for only that
    rm -rf -- "${1:?}" && mkdir -p "$1" && git init --quiet --template= "$1" 2>/dev/null &&
        over_https timeout 60 git -C "$1" -c core.hooksPath=/dev/null fetch --quiet --depth 1 "$2" "$3" 2>/dev/null && { [ "${4:-}" = look ] || {
        git -C "$1" -c core.hooksPath=/dev/null -c advice.detachedHead=false checkout --quiet --detach "$3" 2>/dev/null && [ "$(git -C "$1" rev-parse HEAD)" = "$3" ]; }; } || { rm -rf -- "${1:?}"; return 1; }
}
# Fails with 2 when the owner has changed something in its folder, which stays as it is then
fetch_one() { # the group, its name, its address, and its commit
    local folder part
    folder=$ADDONS/$1/$2
    part=$folder.part
    is_address "$3" || return 1
    # The power went between the two moves below
    [ -e "$folder" ] || [ ! -e "$folder.old" ] || mv -- "$folder.old" "$folder"
    ! is_yours "$folder" || return 2
    fetch_commit "$part" "$3" "$4" || return 1
    # In one move, so that a program never finds half of it
    rm -rf -- "${folder:?}.old"
    [ ! -e "$folder" ] || mv -- "$folder" "$folder.old"
    mv -- "$part" "$folder" && rm -rf -- "${folder:?}.old"
}
# The editor brings its own, from its lock file
fetch_editor() {
    command -v nvim >/dev/null || return 0
    run_editor 300 '+Lazy! restore' +qa
    # What it needs to show colours, so that its first start does not wait for that
    run_editor 320 '+lua require("config.languages").build_parsers()' +qa
}
run_editor() { stoppable editor_without_a_window "$@"; } # the most seconds it may take, and what it is given
editor_without_a_window() {
    # Not in the folder that dots was started in, as with git. This runs beside dots, which stays there.
    cd / || return 0
    over_https timeout --kill-after=5 "$1" nvim --headless "${@:2}" < /dev/null > "$WORK/editor-said" 2> "$WORK/editor-errors" || true
}

# What dots has fetched for the shell and tmux, as the lists addons-go and addons-kept, for those
# in which the owner changed something
list_fetched() {
    local folder
    empty addons-go addons-kept
    for folder in "${ADDONS:?}"/*/*; do
        [ -d "$folder" ] || continue
        if [[ $folder != *.part && $folder != *.old ]] && is_yours "$folder"; then note addons-kept "$(tilde "$folder")"; else note addons-go "$folder"; fi
    done
}
remove_addons() {
    local folder
    list_fetched
    while IFS= read -r folder; do rm -rf -- "${folder:?}"; done < "$WORK/addons-go"
    # Only what is empty now
    rmdir -- "${ADDONS:?}"/* "${ADDONS:?}" 2>/dev/null
    return 0
}
