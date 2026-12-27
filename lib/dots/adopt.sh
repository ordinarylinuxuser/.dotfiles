# dots adopt: moves a machine from the old layout, where files in the home folder are links into an old
# clone, onto this setup (DOT-10). Run from a fresh clone beside the old one. It does three things: saves
# what is there, makes the links real files, and puts the fresh clone where the old one was. From there
# it is the usual dots. Read by bin/dots.
#
# Each part leaves alone what is done already, so a run that was stopped is run again. The old clone is
# kept whole beside the new one, and nothing here ever deletes it. What was saved is in ~/.dotfiles-adopt:
#   old      where the old clone was, written last, so with it the rest is there
#   links    each link: its path in the home folder, a tab, and file or folder
#   known    the files of the old clone that git knows, below a folder that was a link. The others there are
#            those of programs, and only move with the folder
#   fine     the checksum and path of each file that nobody changed, so that dots need not ask about it
#   later    old files that the setup has no more, which a changed one may still read
#   dead     links to files that were deleted in the old clone
#   away/    what was taken out of the home folder, since nothing is deleted here
#   done     that nothing is left to do, which the usual dots notes at its end
#   files.tar, yours/ and timers: what the files held, a patch for each edited one, and the user's timers
# shellcheck shell=bash

ADOPT=$HOME/.dotfiles-adopt ASIDE=$HOME/.dotfiles-old
adopt() {
    local old code=0
    [ $# = 0 ] || misused "dots adopt takes no more words"
    can_ask || fail "dots adopt asks before it changes anything, so it needs a terminal"
    # Not lock_home, which stops at a linked folder, and that is what this is for
    exec 8< "$HOME" || fail "cannot read $HOME, so nothing was changed"
    flock -n 8 || fail "dots is already changing this machine in another window"
    # The folder this was typed in can be one that a stranger made, with settings of its own for git
    cd "$HOME" || fail "cannot go to $HOME, so nothing was changed"
    if [ -f "$ADOPT/old" ]; then
        old=$(< "$ADOPT/old")
        [ "$(readlink -f -- "$old")" != "$REPO" ] || { echo "This machine is on the new setup already. To go on with it: $(tilde "$REPO")/bin/dots"; return 0; }
        [ ! -e "$ADOPT/done" ] || { echo "This machine has moved over already. To go on with it: $(tilde "$old")/bin/dots. This clone is one too many: $(tilde "$REPO")"; return 0; }
        [ ! -e "$old" ] || [ ! -e "$ASIDE" ] || { echo "The clones have changed places already. To go on: $(tilde "$old")/bin/dots. This clone is one too many: $(tilde "$REPO")"; return 0; }
        echo "Going on where it was stopped."
    else
        find_old_clone
        look_at_old
        aside_is_free
        typed_yes "Move this machine over." say_old say_all_old || { echo "Stopped. Nothing was changed."; return 1; }
        nobody_uses "$old" "$old" || { echo "Stopped. Nothing was changed."; return 1; }
        save_old || fail "it could not be saved in $(tilde "$ADOPT"), so nothing was changed"
    fi
    # shellcheck disable=SC2034 # for no_room
    CHANGING=yes FINISH_WITH="$(tilde "$REPO")/bin/dots adopt"
    # Stopped between the two names: the old clone has its new one already, and nothing may be made in its place
    if [ -e "$old" ]; then
        cut_loose || fail "not every link could be made a real file. What was made works, and the rest is as it was. Run it again: $(tilde "$REPO")/bin/dots adopt"
        note_the_untouched || fail "chezmoi could not note which files nobody changed. Run it again: $(tilde "$REPO")/bin/dots adopt"
    elif [ ! -d "$ASIDE/.git" ]; then fail "the old clone is neither in $(tilde "$old") nor in $(tilde "$ASIDE"), so nothing was changed"; fi
    swap_clones
    tell_systemd
    exec 8<&-
    printf '\n%s✓%s The links are real files, and the setup is in %s. Now the usual dots.\n\n' "$GOOD" "$PLAIN" "$(tilde "$old")"
    # As a new run, since this one was started from a folder that has another name by now. At its end it does
    # what is left to do here, and so does any later dots or dots apply, when this is stopped at its questions.
    (cd "$HOME" && "$old/bin/dots") || code=$?
    [ $code = 0 ] || printf '\nThe set-up was not finished. To go on with it: %s/bin/dots\n' "$(tilde "$old")"
    return $code
}
# The end of a good run of the usual dots, on a machine that has just moved over
finish_adopting() {
    local old=$REPO
    [ -f "$ADOPT/old" ] && [ ! -e "$ADOPT/done" ] && [ "$(< "$ADOPT/old")" = "$REPO" ] && can_ask || return 0
    put_away_what_nothing_reads || { echo "Some old files could not be moved away. To try that again: dots"; return 0; }
    say_what_is_left
    : > "$ADOPT/done"
}

# What to type for that, on a machine that load found to be on the old layout
how_to_adopt() {
    # An update that an older dots started runs from a copy, for the clone that the files are linked to
    if [ "$CHECKOUT" != "${CHECKOUTS[0]}" ]; then echo "$(tilde "$CHECKOUT")/bin/dots adopt"
    else echo "git clone $(git -C "$CHECKOUT" remote get-url origin 2>/dev/null | without_sign_in || echo '<its address>') ~/.dotfiles-new && ~/.dotfiles-new/bin/dots adopt"; fi
}
# Into old. The fresh clone has to be another one, and as it came.
find_old_clone() {
    load || fail "${LOAD_SAYS:-could not compare this machine with the shared setup}, so nothing was changed"
    [ ${#CHECKOUTS[@]} -gt 0 ] || fail "this machine is not on the old layout, so there is nothing to move. To set it up: dots"
    [ ${#CHECKOUTS[@]} = 1 ] || fail "files here are linked to more than one clone, so nothing was changed: ${CHECKOUTS[*]}"
    old=${CHECKOUTS[0]}
    [ "$(git -C "$REPO" symbolic-ref --quiet --short HEAD)" = master ] && [ -z "$(git -C "$REPO" status --porcelain)" ] || fail "$REPO is not as it was cloned, so nothing was changed"
    # Both clones only get another name, which is no copy and cannot stop halfway
    [ "$(stat -c %d -- "$old" "$REPO" "$HOME" | sort -u | wc -l)" = 1 ] || fail "the two clones and the home folder are not on one disk, so nothing was changed"
}
aside_is_free() {
    [ ! -e "$ASIDE" ] && [ ! -L "$ASIDE" ] || fail "$(tilde "$ASIDE") is there already, and the old clone goes there. Give it another name; nothing was changed"
    [ ! -e "$ADOPT" ] && [ ! -L "$ADOPT" ] || { [ -d "$ADOPT" ] && [ ! -L "$ADOPT" ] && [ ! -e "$ADOPT/old" ]; } || fail "$(tilde "$ADOPT") is something else, so nothing was changed"
}

# git in the old clone, with each name as it is
in_old() { git -C "$old" -c core.quotePath=false "$@"; }
# Against the version that the old clone is of. git says nothing of a file that it was told to leave alone.
what_changed() {
    local file blob
    in_old diff --name-only "$OLD_BASE" > "$WORK/old-edited" && in_old ls-files -v > "$WORK/old-flags" || return 1
    sed -n 's/^[a-zS] //p' "$WORK/old-flags" > "$WORK/old-hidden"
    while IFS= read -r file; do
        [ -f "$old/$file" ] || continue
        blob=$(in_old rev-parse --verify --quiet "$OLD_BASE:$file") && [ "$blob" = "$(git hash-object --no-filters -- "$old/$file")" ] || listed "$file" old-edited || note old-edited "$file"
    done < "$WORK/old-hidden"
}
# What is there, in lists: old-links, old-edited, old-own, old-ignored, old-stashes, old-commits, old-jobs,
# and old-dead
look_at_old() {
    local file line
    echo "Looking at $(tilde "$old")..."
    OLD_BASE=$(git -C "$old" merge-base HEAD origin/master 2>/dev/null) || OLD_BASE=$(git -C "$old" rev-parse HEAD) || fail "git cannot read $old, so nothing was changed"
    empty old-links old-edited old-own old-ignored old-jobs old-dead
    cm execute-template '{{ range .piece }}{{ range $was, $new := (get . "moved" | default dict) }}{{ $was }}
{{ end }}{{ end }}' < /dev/null > "$WORK/old-names" || fail "the list of pieces cannot be read, so nothing was changed"
    walk_links ''
    [ -s "$WORK/old-links" ] || fail "no link into $old was found, so nothing was changed"
    what_changed && in_old status --porcelain --ignored > "$WORK/old-status" && in_old ls-files --others --exclude-standard > "$WORK/old-own" &&
        in_old stash list --format='%gd, %cr: %gs' > "$WORK/old-stashes" && in_old log --format='%h %s' "$OLD_BASE..HEAD" > "$WORK/old-commits" ||
        fail "git cannot read $old, so nothing was changed"
    # Its file is gone from the old clone, and the new one may have it again
    { in_old ls-files && in_old ls-tree -r --name-only "$OLD_BASE"; } | sort -u > "$WORK/old-tracked" || fail "git cannot read $old, so nothing was changed"
    while IFS= read -r file; do
        [ ! -L "$HOME/$file" ] || [ -e "$old/$file" ] || [ -L "$old/$file" ] || [ "$(readlink -m -- "$HOME/$file")" != "$old/$file" ] || note old-dead "$file"
    done < "$WORK/old-tracked"
    sed -n 's/^!! //p' "$WORK/old-status" | grep -vE '^(node_modules|\.cache)/$' > "$WORK/old-ignored"
    # A job goes on with the script that the fresh clone has
    CHECKOUT=$old name_job_scripts
    while IFS=$'\t' read -r _ file line; do job_goes_on "$line" uses "$(readlink -m -- "$file")"; done < "$WORK/job-scripts"
    # One that is itself a link into the clone
    printf '%s\n' "${JOBS[@]}" > "$WORK/old-units"
    while IFS= read -r line; do [ -z "$line" ] || job_goes_on "$line" is "$(readlink -f -- "$line")"; done < "$WORK/old-units"
    sort -u -o "$WORK/old-jobs" "$WORK/old-jobs"
}
# Notes a job that will have another script than now
job_goes_on() { # the job, how it has the file, and the file
    local file=${3#"$old"/}
    [[ $3 == "$old"/* ]] && [ -f "$3" ] || return 0
    if [ ! -e "$REPO/$file" ]; then note old-jobs "$(tilde "$1") $2 $file, which the setup has no more"
    elif ! cmp -s "$old/$file" "$REPO/$file"; then note old-jobs "$(tilde "$1") $2 $file, which is another version now"; fi
}
# Each link that leads to the same path in the old clone, highest first. ~/scripts stays one, since the new
# setup has it too.
walk_links() { # the folder in both, with a / at its end, or nothing
    local entry name
    local -a entries
    find "$old/$1" -mindepth 1 -maxdepth 1 -print0 > "$WORK/entries" && sort -z -o "$WORK/entries" "$WORK/entries" || fail "$old/$1 cannot be read, so nothing was changed"
    mapfile -d '' entries < "$WORK/entries"
    for entry in "${entries[@]}"; do
        name=$1${entry##*/}
        case $name in .git | node_modules | .cache | scripts) continue ;; esac
        if [ -L "$HOME/$name" ]; then
            [ "$(readlink -f -- "$HOME/$name")" = "$(readlink -f -- "$entry")" ] || continue
            note old-links "$name"$'\t'"$([ -d "$entry" ] && echo folder || echo file)"
        elif [ -d "$HOME/$name" ] && [ -d "$entry" ] && [ ! -L "$entry" ]; then walk_links "$name/"; fi
    done
}

say_old() {
    local behind
    behind=$(git -C "$REPO" rev-list --count "$OLD_BASE..HEAD" 2>/dev/null) || behind=
    printf '\n%sThis machine is linked to %s%s, from %s%s\n\n' "$BOLD" "$(tilde "$old")" "$PLAIN" "$(git -C "$old" log -1 --format=%cs "$OLD_BASE")" "${behind:+, $(plural "$behind" change) behind}"
    say_few "Changed by you or a program:" old-edited
    say_few "Commits that are only there:" old-commits
    say_few "Set aside with git stash:" old-stashes
    say_few "New files that are only there:" old-own
    say_few "Files that git ignores there:" old-ignored
    say_few "Links to files that were deleted there, which go:" old-dead
    say_few "Jobs that go on with another script, or with none:" old-jobs
    printf '%sWhat happens:%s\n' "$BOLD" "$PLAIN"
    printf '  1. What the files hold is saved in %s\n' "$(tilde "$ADOPT")"
    printf '  2. %s into it become real files, so nothing depends on it\n' "$(plural "$(count old-links)" link)"
    printf '  3. It becomes %s, with all that is in it, and the new one takes its place\n' "$(tilde "$ASIDE")"
    printf '  4. dots asks which pieces you want, and about the files that were changed\n\n'
}
say_few() { # a title, and a list
    local more
    more=$(($(count "$2") - 6))
    head -n 6 "$WORK/$2" > "$WORK/few" || no_room
    [ $more -le 0 ] || echo "and $more more, with l" >> "$WORK/few"
    say_list "$1" "$WORK/few"
}
say_all_old() {
    local list
    for list in "Links that become real files:|old-links" "Changed by you or a program:|old-edited" "Commits that are only there:|old-commits" "Set aside with git stash:|old-stashes" "New files that are only there:|old-own" "Files that git ignores there:|old-ignored" "Links to files that were deleted there:|old-dead" "Jobs:|old-jobs"; do
        say_list "${list%|*}" "$WORK/${list#*|}"
    done
}

# Programs that have a file of the clone open, or run a script of it, would go on with the old one
nobody_uses() { # the folder whose files count, and the clone whose scripts do
    local answer
    while true; do
        { find /proc/[0-9]*/fd -lname "$1/*" 2>/dev/null; grep -lsazF -- "$2/scripts/" /proc/[0-9]*/cmdline 2>/dev/null; } | cut -d / -f 3 | sort -un | grep -vx "$$" | while IFS= read -r answer; do
            printf '%s (%s)\n' "$(tr -d '\0' 2>/dev/null < "/proc/$answer/comm")" "$answer"
        done > "$WORK/using"
        [ -s "$WORK/using" ] || return 0
        echo
        say_list "These use a file of it right now, and could lose what they write next:" "$WORK/using"
        printf 'Close them, then %sEnter%s looks again, %sg%s goes on all the same, %sq%s stops: ' "$TURN" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
        read_answer || return 1
        case $answer in q) return 1 ;; g) return 0 ;; esac
    done
}

save_old() {
    local name kind file code=0
    echo "Saving..."
    # Once more, since something can have been changed while the questions were open
    what_changed || return 1
    # A save that was stopped halfway is put beside this one
    [ ! -e "$ADOPT" ] || mv -T -- "$ADOPT" "$ADOPT-stopped-$(date +%F-%H%M%S)" || return 1
    mkdir -m 700 -- "$ADOPT" && mkdir -- "$ADOPT/yours" && cp -- "$WORK/old-links" "$ADOPT/links" && cp -- "$WORK/old-dead" "$ADOPT/dead" || return 1
    : > "$ADOPT/known" && : > "$WORK/old-files" || return 1
    while IFS=$'\t' read -r name kind; do
        if [ "$kind" = file ]; then printf '%s\n' "$name" >> "$WORK/old-files"
        else in_old ls-files -- ":(literal)$name" >> "$ADOPT/known" || return 1; fi
    done < "$ADOPT/links"
    cat "$WORK/old-files" "$ADOPT/known" > "$WORK/old-named" || return 1
    while IFS= read -r file; do if [ -e "$old/$file" ] || [ -L "$old/$file" ]; then printf '%s\n' "$file"; fi; done < "$WORK/old-named" > "$WORK/old-all" || return 1
    # Its code 1 is about a file that a program wrote to meanwhile
    tar -cf "$ADOPT/files.tar" -C "$old" --no-recursion --verbatim-files-from -T "$WORK/old-all" || code=$?
    [ $code -le 1 ] && [ "$(tar -tf "$ADOPT/files.tar" | wc -l)" = "$(count old-all)" ] || return 1
    while IFS= read -r file; do save_patch "$file" || return 1; done < "$WORK/old-edited"
    find_untouched || return 1
    timers_now > "$ADOPT/timers"
    printf '%s\n' "$old" > "$ADOPT/old.part" && mv -- "$ADOPT/old.part" "$ADOPT/old"
}
save_patch() { # of one changed file
    local patch=$ADOPT/yours/$1.patch
    mkdir -p -- "$(dirname -- "$patch")" && in_old diff --no-color --no-ext-diff --no-textconv "$OLD_BASE" -- ":(literal)$1" > "$patch" || return 1
    # One that git was told to leave alone
    [ -s "$patch" ] || [ ! -f "$old/$1" ] || { in_old cat-file blob "$OLD_BASE:$1" 2>/dev/null | diff -u --label "a/$1" --label "b/$1" - "$old/$1" > "$patch"; } || [ -s "$patch" ]
}
# Into fine and later: what dots may bring up to date, or take away when the setup has it no more, without a
# question. By what is in each file, and not by what git says of it. The checksum that is noted is taken
# first, so a file that is changed in between has another one here.
find_untouched() {
    local file sum blob
    local -A base=() edited=() renamed=()
    : > "$ADOPT/fine" && : > "$ADOPT/later" && in_old ls-tree -r "$OLD_BASE" > "$WORK/old-base" || return 1
    while IFS=$'\t' read -r blob file; do base[$file]=${blob##* }; done < "$WORK/old-base"
    while IFS= read -r file; do edited[$file]=1; done < "$WORK/old-edited"
    while IFS= read -r file; do renamed[$file]=1; done < "$WORK/old-names"
    while IFS= read -r file; do
        case $file in
            # The app writes these itself. What is shared of it has another place now
            .config/easyeffects/*) continue ;;
            # A .zshrc that stays as it is still reads these. About those with a new name dots asks by itself.
            .[!/]*.zsh) [ -z "${edited[.zshrc]-}" ] && [ -z "${renamed[$file]-}" ] || continue ;;
        esac
        [ -n "${base[$file]-}" ] && [ -f "$old/$file" ] && [ ! -L "$old/$file" ] || continue
        printf '%s\n' "$file"
    done < "$WORK/old-all" > "$WORK/old-maybe" || return 1
    [ -s "$WORK/old-maybe" ] || return 0
    (cd "$old" && tr '\n' '\0' < "$WORK/old-maybe" | xargs -0 sha256sum --zero --) | tr '\0' '\n' > "$WORK/old-sums" &&
        (cd "$old" && git hash-object --no-filters --stdin-paths) < "$WORK/old-maybe" > "$WORK/old-blobs" && [ "$(count old-maybe)" = "$(count old-sums)" ] && [ "$(count old-maybe)" = "$(count old-blobs)" ] || return 1
    while IFS= read -r file && IFS= read -r sum <&3 && IFS= read -r blob <&5; do
        # Only the editor writes the first one, so it is nobody's change
        [ "$file" = .config/nvim/lazy-lock.json ] || [ "$blob" = "${base[$file]}" ] || continue
        if may_be_read "$file"; then printf '%s\n' "$file" >> "$ADOPT/later"; else printf '%s %s\n' "${sum%% *}" "$file" >> "$ADOPT/fine"; fi
    done < "$WORK/old-maybe" 3< "$WORK/old-sums" 5< "$WORK/old-blobs"
}
# The file that reads all others in a folder of settings, into READER
read_by() { # one of the others
    case $1 in
        .config/tmux/*) READER=.config/tmux/tmux.conf ;;
        .config/superfile/*) READER=.config/superfile/config.toml ;;
        .config/nvim/lua/*) READER=.config/nvim/init.lua ;;
        *) READER='' ;;
    esac
}
# One that the setup has no more, while the file that reads it was changed, and so may stay
may_be_read() { # the file. Reads edited of find_untouched
    read_by "$1"
    [ -n "$READER" ] && [ "$1" != "$READER" ] && [ -n "${edited[$READER]-}" ] && [ ! -e "$REPO/home/dot_${1#.}" ]
}
# Out of the home folder, and kept beside what was saved
put_away() { mkdir -p -- "$(dirname -- "$ADOPT/away/$1")" && mv -n -T -- "$HOME/$1" "$ADOPT/away/$1"; }

# A copy takes the place of a link to a file in one move. A folder is not copied: the real one comes out of
# the clone, so that a program with a file open in it goes on, and the clone gets its own files back.
cut_loose() {
    local name kind from to file target part failed=0
    while IFS=$'\t' read -r name kind <&4; do
        from=$old/$name to=$HOME/$name
        if [ "$kind" = file ]; then
            [ -L "$to" ] && [ "$(readlink -f -- "$to")" = "$(readlink -f -- "$from")" ] || continue
            part=$(mktemp -- "$to.XXXXXX") && cp -aL -- "$to" "$part" && cmp -s -- "$from" "$part" && mv -T -- "$part" "$to" || { rm -f -- "$part"; echo "~/$(clean "$name") is still a link."; failed=1; }
            continue
        fi
        if [ -L "$to" ] && [ "$(readlink -f -- "$to")" = "$(readlink -f -- "$from")" ]; then
            # Where a link in it leads, by a way that starts from the folder it is in
            find "$from" -type l ! -lname '/*' -printf '%P\0' > "$WORK/inner" || { failed=1; continue; }
            empty inner-to
            while IFS= read -rd '' file; do readlink -m -- "$from/$file" >> "$WORK/inner-to" || no_room; done < "$WORK/inner"
            trap '' HUP INT TERM
            rm -- "$to" && mv -T -- "$from" "$to" || { [ -e "$to" ] || ln -s -- "$from" "$to"; echo "~/$(clean "$name") is still a link."; failed=1; end_in_order; trap - INT; continue; }
            while IFS= read -rd '' file && IFS= read -r target <&5; do
                [[ $target == "$from"/* ]] || [ "$(readlink -m -- "$to/$file")" = "$target" ] || ln -sfn -- "$target" "$to/$file" || { echo "~/$(clean "$name/$file") leads somewhere else now. It was: $(clean "$target")"; failed=1; }
            done < "$WORK/inner" 5< "$WORK/inner-to"
            end_in_order
            trap - INT
        elif [ ! -e "$to" ] && [ ! -L "$to" ] && [ -d "$from" ]; then mv -T -- "$from" "$to" || { failed=1; continue; }; fi
    done 4< "$ADOPT/links"
    while IFS= read -r file; do
        [ ! -L "$HOME/$file" ] || [ "$(readlink -m -- "$HOME/$file")" != "$old/$file" ] || put_away "$file" || failed=1
    done < "$ADOPT/dead"
    while IFS= read -r file; do
        { [ ! -e "$HOME/$file" ] && [ ! -L "$HOME/$file" ]; } || [ -e "$old/$file" ] || [ -L "$old/$file" ] || printf '%s\0' "$file"
    done < "$ADOPT/known" > "$WORK/give-back" || failed=1
    [ ! -s "$WORK/give-back" ] || (cd "$HOME" && xargs -0 cp -a --parents -t "$old" --) < "$WORK/give-back" || failed=1
    return $failed
}

# So that dots takes them for files that it wrote: it updates or removes them, saved first, and asks only
# about the ones that were changed here
note_the_untouched() {
    local file sum mode
    local -A known=()
    (umask 077 && mkdir -p "$(dirname "$RECORD")") && record > "$WORK/recorded-now" || return 1
    while IFS='|' read -r sum file; do known[$file]=$sum; done < "$WORK/recorded-now"
    while IFS=' ' read -r sum file; do
        # A run that was stopped has done it
        [ "${known[$HOME/$file]-}" != "$sum" ] || continue
        # As it was when it was saved, and not changed since
        [ -f "$HOME/$file" ] && [ ! -L "$HOME/$file" ] && [ "$(checksum "$HOME/$file")" = "$sum" ] || continue
        mode=$(stat -c %a "$HOME/$file") && record_entry "$file" file $((8#$mode)) "$sum" || return 1
    done < "$ADOPT/fine"
}

swap_clones() {
    local key value url
    # Who commits from here is a setting of the old clone. So is an address that a key goes with, but not one
    # that anybody on the way could answer for.
    if [ -d "$old" ]; then
        for key in user.name user.email user.signingkey commit.gpgsign; do value=$(git -C "$old" config --local "$key") && git -C "$REPO" config --local "$key" "$value"; done
        url=$(git -C "$old" remote get-url origin 2>/dev/null) && [ "$url" != "$(git -C "$REPO" remote get-url origin)" ] && [[ $url != http://* && $url != git://* ]] &&
            GIT_TERMINAL_PROMPT=0 timeout --foreground 15 git -C / ls-remote --quiet -- "$url" refs/heads/master > "$WORK/remote" 2>/dev/null < /dev/null && [ -s "$WORK/remote" ] && git -C "$REPO" remote set-url origin "$url" && echo "Updates come from the address of the old clone: $(clean "$(without_sign_in <<< "$url")")"
        nobody_uses "$old/scripts" "$old" || fail "stopped before the clones changed places. The files are real ones by now, and work as before. To go on: $(tilde "$REPO")/bin/dots adopt"
    fi
    if [ -d "$old" ]; then
        # dots would take the new clone in its place for one of the old layout
        CONFIG=/dev/null cm managed --include files | sed "s|^|$HOME/|" > "$WORK/managed-now" && real_places managed-now managed-real || fail "the files of the setup could not be listed. To go on: $(tilde "$REPO")/bin/dots adopt"
        while IFS= read -r value; do [[ $value != "$old"/* ]] || fail "something here still leads to $value. The files are real ones by now, and work as before. Take that link away, and go on with: $(tilde "$REPO")/bin/dots adopt"; done < "$WORK/managed-real"
    fi
    # Both in one go: a job that starts in between would find no script. When only the first was done, the
    # next run does the second.
    trap '' HUP INT TERM
    if [ -d "$old" ]; then mv -T -- "$old" "$ASIDE" || { end_in_order; fail "$(tilde "$old") could not get another name. The files are real ones by now, and work as before"; }; fi
    mv -T -- "$REPO" "$old" || { mv -T -- "$ASIDE" "$old"; end_in_order; fail "the new clone could not take the place of the old one, which is back where it was"; }
    end_in_order
    trap - INT
    repair_worktrees
}
# Other folders with a branch of the old clone, which name it by where it was. One in it has moved too.
repair_worktrees() {
    local tree list=no
    local -a trees=()
    ! git -C "$ASIDE" worktree list --porcelain > "$WORK/worktrees" 2>/dev/null || list=yes
    sed -n 's/^worktree //p' "$WORK/worktrees" > "$WORK/trees"
    while IFS= read -r tree; do
        [ "$tree" != "$old" ] && [ "$tree" != "$ASIDE" ] || continue
        [[ $tree != "$old"/* ]] || tree=$ASIDE/${tree#"$old"/}
        [ ! -d "$tree" ] || trees+=("$tree")
    done < "$WORK/trees"
    { [ $list = yes ] && [ ${#trees[@]} = 0 ]; } || { [ $list = yes ] && git -C "$ASIDE" worktree repair "${trees[@]}" > /dev/null 2>&1; } || echo "Some worktrees of the old clone need: git -C $(tilde "$ASIDE") worktree repair, with the path of each"
}

# Each timer of the user, with whether it is on and when it runs next
timers_now() {
    command -v systemctl >/dev/null || return 0
    timeout 10 systemctl --user show --all --property=Id,LoadState,ActiveState,NextElapseUSecRealtime '*.timer' 2>/dev/null < /dev/null 8<&- |
        awk -F = '/^Id=/ { id = $2 } /^LoadState=/ { load = $2 } /^ActiveState=/ { on = $2 } /^Next/ { next_run = $2 } /^$/ { flush() } END { flush() }
            function flush() { if (id != "") print id "\t" load "\t" on "\t" next_run; id = load = on = next_run = "" }' | sort
}
# systemd keeps a unit as it read it. It is only told to read them again: a timer that is started anew can
# start its job at once.
tell_systemd() {
    local id load on next_run
    [ -s "$ADOPT/timers" ] || return 0
    timeout 30 systemctl --user daemon-reload > /dev/null 2>&1 < /dev/null 8<&- || { echo "systemd did not read the timers again. To do that: systemctl --user daemon-reload"; return 0; }
    timers_now > "$WORK/timers"
    [ -s "$WORK/timers" ] || { echo "systemd did not say how the timers are now. To see them: systemctl --user list-timers --all"; return 0; }
    # By the name as it stands there, since one can hold signs that mean something in a pattern
    awk -F '\t' 'NR == FNR { load[$1] = $2; on[$1] = $3; next }
        !($1 in load) { print $1 " was " $2 " and " $3 ", and is gone"; next }
        load[$1] != $2 || on[$1] != $3 { print $1 " was " $2 " and " $3 ", and is " load[$1] " and " on[$1] }' "$WORK/timers" "$ADOPT/timers" > "$WORK/timers-changed"
    say_list "Timers that are not as before:" "$WORK/timers-changed"
    while IFS=$'\t' read -r id load on next_run; do [ "$on" != active ] || printf '%s, next %s\n' "$id" "${next_run:-not known}"; done < "$WORK/timers" > "$WORK/timers-on"
    say_list "Timers that run:" "$WORK/timers-on"
}

# Once the shared file is there, nothing reads the old ones beside it. The new editor would load every old
# file of plugins, also those with changes of the owner's, so it asks about these.
put_away_what_nothing_reads() {
    local file answer failed=0
    is_shared() { [ -f "$HOME/$1" ] && cmp -s -- "$HOME/$1" "$old/home/dot_${1#.}"; }
    while IFS= read -r file; do
        read_by "$file"
        if is_shared "$READER" && [ -f "$HOME/$file" ] && [ ! -L "$HOME/$file" ] && cmp -s -- "$HOME/$file" "$ASIDE/$file"; then
            put_away "$file" || { echo "~/$(clean "$file") is still there."; failed=1; }
            (cd "$HOME" && rmdir -p --ignore-fail-on-non-empty -- "${file%/*}") 2>/dev/null
        fi
    done < "$ADOPT/later"
    is_shared .config/nvim/init.lua || return $failed
    empty old-plugins
    for file in "$HOME"/.config/nvim/lua/plugins/*; do [ ! -e "$file" ] || [ -e "$old/home/dot_config/nvim/lua/plugins/${file##*/}" ] || note old-plugins "${file#"$HOME"/}"; done
    [ -s "$WORK/old-plugins" ] || return $failed
    echo
    say_list "These are of the editor from before, with changes of yours, and the new one would load them too:" "$WORK/old-plugins"
    printf '%sEnter%s moves them to ~/.dotfiles-adopt/away, %sk%s keeps them there: ' "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
    read_answer || answer=k
    [ "$answer" != k ] || return $failed
    while IFS= read -r file; do put_away "$file" || { echo "~/$(clean "$file") is still there."; failed=1; }; done < "$WORK/old-plugins"
    return $failed
}

say_what_is_left() {
    local file
    local -a stopped=("$ADOPT"-stopped-*)
    printf '\n%sKept from before%s\n' "$BOLD" "$PLAIN"
    printf '  %-20s the old clone, with its stashes and commits\n' "$(tilde "$ASIDE")"
    printf '  %-20s what each file held, and your changes, one patch for each file\n' "$(tilde "$ADOPT")"
    [ ! -e "${stopped[0]}" ] || printf '  %-20s a save that was stopped, with a part of the same\n' "${stopped[@]/#"$HOME"/\~}"
    find "$ADOPT/yours" -name '*.patch' -size +0 -printf '%P\n' 2>/dev/null | sort > "$WORK/patches"
    if [ -s "$WORK/patches" ]; then
        echo
        say_list "Your changes, in ~/.dotfiles-adopt/yours:" "$WORK/patches"
        echo "To have one on this machine: dots local. For all machines: dots edit."
    fi
    echo "dots deletes none of it. Look through them before you do."
}
