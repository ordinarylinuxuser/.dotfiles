# dots add: makes a piece of config that is on this machine and in no piece yet. It goes the way
# of dots share: all of it is shown, the private check runs, and nothing leaves before the yes.
# Read by bin/dots.
# shellcheck shell=bash

# No more than this of one piece, since every machine gets all of it
MOST_FILES=60 MOST_BYTES=1000000

add_piece() { # a file or folder, from the home folder, from here, or in full
    local path answer
    STEPS=("What it is" Check) MERGES=unknown
    [ $# = 1 ] && [[ $1 != -* ]] || misused "dots add takes one file or folder"
    ready_to_share
    load_pieces
    find_never || fail "the list of what is never shared cannot be read"
    what_pieces_have
    path=$(name_at_home "$1") || fail "$(clean "$1") is not in your home folder"
    fit_for_a_piece "$path"
    PIECE_PATH=$path
    start_from_newest
    ask_about_piece "$path" || { echo "Stopped. Nothing left this machine."; return 1; }
    aside make_piece "add the piece $NAME" || fail "chezmoi cannot keep these files under their own names, so nothing left this machine. A name in it can mean something to chezmoi, such as remove_ or .chezmoi"
    show_and_check || fail "nothing left this machine. Take those out of ~/$(clean "$path"), into a file that is only here, and try again"
    echo "It is off everywhere until it is chosen. Once it is merged, turn it on with: dots"
    say_yes_and_send make_piece "add the piece $NAME"
}
name_at_home() {
    local try
    for try in "$(realpath -m -s -- "$HOME/${1#"$HOME"/}")" "$(realpath -m -s -- "$1")"; do
        [[ $try == "$HOME"/?* && $try != *$'\n'* ]] && { [ -e "$try" ] || [ -L "$try" ]; } || continue
        printf '%s' "${try#"$HOME"/}"
        return
    done
    return 1
}
# Ends the run, with why, when this cannot be a piece. What can be one is copied once, into the
# folder new-home, and only that copy is looked at, shown, and shared from then on: a program can
# write into the real one at any moment.
fit_for_a_piece() {
    local path=$1 file shown folder
    shown="~/$(clean "$path")"
    who_has "$path"
    case $OWNER in
        private) fail "$shown can hold keys, sign-ins, or what you typed, so dots never shares it" ;;
        all) fail "$shown is in a piece already. To share what you changed in it: dots share" ;;
        part) fail "a piece has a part of $shown already. Name what is in no piece: dots list" ;;
    esac
    # The list of pieces and its patterns take these signs, and no others
    [[ $path =~ ^[A-Za-z0-9._/@+-]+$ ]] || fail "$shown has a sign in its name that a piece cannot have. Letters, numbers, and . _ @ + - are fine"
    [[ /$path/ != */.git/* ]] || fail "$shown is in the records of git, which can hold a sign-in, so dots never shares it"
    folder=$HOME/$path
    while [ "$folder" != "$HOME" ]; do [ ! -L "$folder" ] || fail "$shown is a link, or in one, and what that leads to is not in it"; folder=${folder%/*}; done
    empty left-out
    look_at_files "$HOME" "$path"
    if [ ! -s "$WORK/new-all" ]; then
        read -r file < "$WORK/left-out"
        fail "there is nothing in $shown that can be shared: $file"
    fi
    say_list "Left out of the piece, and only here:" "$WORK/left-out"
    # The folders above it are as any others, whatever their modes are here, since a mode would
    # give the folder another name in the setup
    # The folders in it come with their modes, and nothing from a .git comes at all
    find "$HOME/$path" -name .git -prune -o -type d -printf "$path/%P\\0" > "$WORK/new-folders" && while IFS= read -r file; do printf '%s\0' "${file#"$HOME"/}"; done < "$WORK/new-all" >> "$WORK/new-folders" &&
        mkdir "$WORK/new-home" && tar -C "$HOME" -c --null --no-recursion -T "$WORK/new-folders" | tar -x -p --delay-directory-restore -C "$WORK/new-home" || fail "$shown could not be copied, so nothing left this machine"
    # What changed while it was copied
    empty left-out
    look_at_files "$WORK/new-home" "$path"
    [ ! -s "$WORK/left-out" ] || fail "$shown changed just now, so nothing left this machine. Try again"
    while IFS= read -r file; do printf '%s\n' "${file#"$WORK/new-home/"}"; done < "$WORK/new-all" > "$WORK/new-files" || no_room
}
# The files that can be shared, into new-all, and why the others cannot, into left-out
look_at_files() { # the home folder or its copy, and the path in it
    local file name why bytes=0 size shown
    shown="~/$(clean "$2")"
    # One more than there can be is enough to know
    find "$1/$2" -name .git -prune -o ! -type d -print 2> "$WORK/new-unread" | head -n $((MOST_FILES + 1)) > "$WORK/new-found" || true
    [ ! -s "$WORK/new-unread" ] || [ "$(count new-found)" -gt $MOST_FILES ] || fail "$shown cannot be read"
    [ -s "$WORK/new-found" ] || fail "there is no file in $shown"
    [ "$(count new-found)" -le $MOST_FILES ] || fail "$shown has more than $MOST_FILES files, so it holds more than settings. Name the part that you wrote"
    empty new-all
    while IFS= read -r file; do
        name=${file#"$1"/}
        why=
        if never_shared "$name"; then why="can hold keys, sign-ins, or what you typed"
        elif [ -L "$file" ]; then why="is a link"
        elif [ ! -f "$file" ] || [ ! -r "$file" ]; then why="cannot be read"
        elif LC_ALL=C grep -qaP '\x00' -- "$file"; then why="is not text"
        # chezmoi takes a file away that only has spaces and empty lines
        elif [ -s "$file" ] && ! grep -q -a '[^[:space:]]' -- "$file"; then why="holds only empty lines"; fi
        if [ -n "$why" ]; then note left-out "~/$(clean "$name") $why"; continue; fi
        size=$(wc -c < "$file") && bytes=$((bytes + size)) || fail "~/$(clean "$name") cannot be read"
        note new-all "$file"
    done < "$WORK/new-found"
    [ $bytes -le $MOST_BYTES ] || fail "$shown is larger than settings are. Name the part that you wrote"
}
ask_about_piece() { # sets NAME, PURPOSE, MACHINES, and PROGRAM
    local program=${1##*/} usual kind package what kinds before code hint=
    program=${program#.}
    program=${program%%.*}
    # As a name can be: it starts with a letter, and has 14 signs at most
    usual=$(printf '%s' "$program" | tr '[:upper:]' '[:lower:]' | LC_ALL=C tr -cd 'a-z0-9-' | LC_ALL=C sed 's/^[0-9-]*//' | cut -c1-14)
    kinds=$(printf '%s\n' "${SUITS[@]}" | tr ' ' '\n' | grep . | sort -u | tr '\n' ' ')
    names_before > "$WORK/names-before" || fail "git cannot tell which pieces there were before, so nothing left this machine"
    before=" $(tr '\n' ' ' < "$WORK/names-before") "
    [[ $usual =~ ^[a-z][a-z0-9-]+$ ]] && [ -z "${ABOUT[$usual]-}" ] && [[ $before != *" $usual "* ]] || usual=
    [ -z "$usual" ] || hint=" Enter takes \"$usual\","
    printf '\n%s\n\n  ~/%s\n\n' "$(list_steps 1)" "$(clean "$1")"
    while true; do
        ask_line "What is the piece called?$hint q stops:" || return 1
        NAME=${answer:-$usual}
        if [[ ! $NAME =~ ^[a-z][a-z0-9-]{1,13}$ ]]; then echo "  Small letters, numbers, and -, from 2 to 14 of them, with a letter first."
        elif [ -n "${ABOUT[$NAME]-}" ] || [[ $before == *" $NAME "* ]]; then echo "  There is or was a piece of that name."
        else break; fi
    done
    while true; do
        ask_line "What is it for, in a few words? q stops:" || return 1
        PURPOSE=$answer
        if [ -z "$PURPOSE" ] || [ ${#PURPOSE} -gt 40 ]; then echo "  From 1 to 40 letters, since it stands in the menu."
        elif [[ $PURPOSE == *[\|\"\\{}]* || $PURPOSE =~ [[:cntrl:]] ]]; then echo "  Without | \" \\ { or }."
        else
            code=0
            printf '%s\n' "$PURPOSE" | "$REPO/tools/private-check" text > "$WORK/private-found" 2>&1 || code=$?
            case $code in
                0) break ;;
                1) echo "  That has a private detail in it. Try other words." ;;
                *) fail "it could not be checked for private details, so nothing left this machine" ;;
            esac
        fi
    done
    while true; do
        ask_line "Which machines is it for: ${kinds% }? Enter takes all, q stops:" || return 1
        MACHINES=${answer:-$kinds}
        MACHINES=${MACHINES//,/ }
        what=
        [ -n "${MACHINES// /}" ] || { echo "  Name at least one."; continue; }
        for kind in $MACHINES; do [[ " $kinds" == *" $kind "* ]] || what=$kind; done
        [ -n "$what" ] || break
        echo "  $(clean "$what") is no kind of machine."
    done
    # The program it is for, when it has the name of the file or folder and a package that pacman
    # knows. One that is not from Arch is from the AUR, as far as pacman can tell.
    PROGRAM=
    if [[ $program =~ ^[a-zA-Z0-9_+-]+$ ]] && command -v "$program" >/dev/null && package=$(pacman -Qqo -- "$(command -v "$program")" 2>/dev/null) && [[ $package =~ ^[a-zA-Z0-9][a-zA-Z0-9@._+-]*$ ]]; then
        ! pacman -Qqm -- "$package" >/dev/null 2>&1 || package+=" (AUR)"
        PROGRAM="\"$program\" = \"$package\""
    fi
}
ask_line() { # the question; fails for q
    forget_typed
    printf '  %s ' "$1" > /dev/tty
    read_answer || return 1
    [ "$answer" != q ]
}
# A name that a piece had once would turn the new one on or off by old choices
names_before() {
    git -C "$CHECKOUT" log --no-color --no-ext-diff --no-textconv --text --format= -p -G '^\[piece\.' "$BASE" -- home/.chezmoidata > "$WORK/pieces-log" && sed -n 's/^[-+]\[piece\.\([a-z0-9-]*\)\]$/\1/p' "$WORK/pieces-log" | sort -u
}

# A commit on BASE with the files, named as chezmoi names them, and with the piece in a file of its
# own beside pieces.toml, so that two new ones never touch the same lines. Into COMMIT. Its files
# are put together once: with another title, it is the same tree.
make_piece() { # its title
    local index=$WORK/share-index file source mode blob
    if [ -f "$WORK/piece-made" ]; then commit_index "$index" "$1"; return; fi
    rm -rf -- "${WORK:?}/new-source" "$index" && mkdir -p "$WORK/new-source" "$WORK/new-chezmoi" || return 1
    # With a record and settings of its own, so that this machine's know nothing of it. chezmoi
    # adds nothing from the folder that those are in
    tr '\n' '\0' < "$WORK/new-files" | (cd "$WORK/new-home" && HOME=$WORK/new-home xargs -0r chezmoi --source "$WORK/new-source" --destination "$WORK/new-home" --config "$WORK/new-chezmoi/none.toml" --config-format toml --persistent-state "$WORK/new-chezmoi/record.db" --cache "$WORK/new-chezmoi" --no-tty add --secrets ignore --) || return 1
    GIT_INDEX_FILE=$index git -C "$CHECKOUT" read-tree "$BASE" || return 1
    empty shared-files shared-sources
    {
        printf '# Made with dots add. What each line means is in pieces.toml.\n[piece.%s]\nabout = "%s"\nsuits = [%s]\nfiles = ["%s"]\n' "$NAME" "$PURPOSE" "$(printf '"%s", ' $MACHINES | sed 's/, $//')" "$PIECE_PATH"
        [ -z "$PROGRAM" ] || printf 'programs = { %s }\n' "$PROGRAM"
        printf 'advised = "keep"\nchosen = "keep"\n'
    } > "$WORK/new-source/piece" || return 1
    (cd "$WORK/new-source" && find . ! -type d ! -path ./piece -printf '%P\n' | LC_ALL=C sort) > "$WORK/new-sources" && [ "$(count new-sources)" = "$(count new-files)" ] || return 1
    echo piece >> "$WORK/new-sources"
    while IFS= read -r file; do
        source=home/$file
        [ "$file" != piece ] || source=home/.chezmoidata/piece-$NAME.toml
        # Nothing of ours may be written over
        [ -f "$WORK/new-source/$file" ] && ! git -C "$CHECKOUT" cat-file -e "$BASE:$source" 2>/dev/null || return 1
        mode=100644
        [[ ${file##*/} != *executable_* ]] || mode=100755
        blob=$(git -C "$CHECKOUT" hash-object -w --no-filters --stdin < "$WORK/new-source/$file") && GIT_INDEX_FILE=$index git -C "$CHECKOUT" update-index --add --cacheinfo "$mode,$blob,$source" || return 1
        note shared-files "$source"
        note shared-sources "$source"
    done < "$WORK/new-sources"
    commit_index "$index" "$1" && reads_as_meant && : > "$WORK/piece-made"
}
# Whether chezmoi makes the new files of it under their own names, beside all that there was. A
# name can mean something to it, and a folder can be in the setup under another name already.
reads_as_meant() {
    local tree=$WORK/new-tree
    mkdir "$tree" && git -C "$CHECKOUT" archive "$COMMIT" .chezmoiroot home | tar -x -C "$tree" && mkdir "$WORK/old-tree" && git -C "$CHECKOUT" archive "$BASE" .chezmoiroot home | tar -x -C "$WORK/old-tree" || return 1
    { names_in "$WORK/old-tree" && cat "$WORK/new-files"; } | LC_ALL=C sort > "$WORK/names-meant" && names_in "$tree" | LC_ALL=C sort > "$WORK/names-made" && cmp -s "$WORK/names-meant" "$WORK/names-made" || return 1
    # The files come out as they went in
    while IFS= read -r tree; do
        chezmoi_of "$WORK/new-tree" cat "$HOME/$tree" | cmp -s - "$WORK/new-home/$tree" || return 1
    done < "$WORK/new-files"
}
names_in() { chezmoi_of "$1" managed --include files,symlinks; }
chezmoi_of() { chezmoi --source "$1" --destination "$HOME" --config /dev/null --config-format toml --persistent-state "$WORK/new-state.db" --cache "$WORK/cache" --no-pager --no-tty "${@:2}" < /dev/null; }
