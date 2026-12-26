# Brings back files from the copies that dots saved before each run (DOT-09): the list to choose
# from, and the writing. Read by bin/dots, and by list.sh when fzf runs it.
# shellcheck shell=bash

# The list saved has a line for each copy, kind copy, with its files under it: the kind, the
# number of the copy, yes or no for ticked, how it compares with now, and the path. The kinds:
# file, folder for one that was saved whole, and same for the count of those that are the same.
# How it compares: differs, gone, edited when what is here now is the owner's, and inside when it
# would land in the clone. What each copy held is in the folder copies.

saved_rows() {
    local kind copy on now path next number=0 branch sign
    local -a lines=()
    mapfile -t lines < "$WORK/saved"
    for kind in "${lines[@]}"; do
        number=$((number + 1))
        IFS=$'\t' read -r _ copy on now path <<< "$kind"
        kind=${kind%%$'\t'*} path=${path//$UNSAFE/?}
        if [ "$kind" = copy ]; then
            [ "${1:-}" = plain ] && printf '\n  %s  %s\n' "$path" "$now" || printf '%s\tcopy\t  %s%s%s  %s%s%s\n' "$number" "$BOLD" "$path" "$PLAIN" "$FAINT" "$now" "$PLAIN"
            continue
        fi
        next=${lines[number]-}
        if [ -n "$next" ] && [ "${next%%$'\t'*}" != copy ]; then branch=├; else branch=└; fi
        [ "$kind" != folder ] || path+=/
        case $now in
            gone) next="${GOOD}+ gone now$PLAIN" ;;
            edited) next="$WARN! you edited it since$PLAIN" ;;
            inside) next="$WARN! not here$PLAIN" ;;
            same) next='' ;;
            *) next="$TURN~ differs$PLAIN" ;;
        esac
        if [ "${1:-}" = plain ]; then
            [ "$on" = yes ] && sign=x || sign=' '
            if [ "$kind" = same ]; then printf '           %s %s\n' "$branch" "$path"; else printf '  [%s] %3d %s %-34s %s\n' "$sign" "$number" "$branch" "$path" "$next"; fi
        else
            [ "$on" = yes ] && sign="$GOOD✓$PLAIN" || sign=' '
            # The count of those that are the same is no file
            if [ "$kind" = same ]; then icon none; else file_icon "$path"; fi
            [ "$kind" != same ] || path=$FAINT$path$PLAIN
            printf '%s\t%s\t%s %s%s%s %s%-34s %s\n' "$number" "$kind" "$sign" "$FAINT" "$branch" "$PLAIN" "$ICON" "$path" "$next"
        fi
    done
}

# Ticks the file with this number or takes the tick away, and for a copy all its files. A path
# can come back from one copy only, so its tick in another goes.
saved_turn() {
    local number=0 kind copy on now path chosen from to=yes line
    local -A from_here=()
    local -a lines=()
    mapfile -t lines < "$WORK/saved" && [ -n "${lines[$1 - 1]-}" ] || return 1
    IFS=$'\t' read -r chosen from on _ <<< "${lines[$1 - 1]}"
    [ "$on" != yes ] || to=no
    can_come() { [[ $kind == file || $kind == folder ]] && [ "$now" != inside ]; }
    if [ "$chosen" = copy ]; then
        to=no
        for line in "${lines[@]}"; do
            IFS=$'\t' read -r kind copy on now path <<< "$line"
            if can_come && [ "$copy" = "$from" ] && [ "$on" != yes ]; then to=yes; fi
        done
    fi
    for line in "${lines[@]}"; do
        number=$((number + 1))
        IFS=$'\t' read -r kind copy on now path <<< "$line"
        can_come || continue
        if [ $number = "$1" ] || { [ "$chosen" = copy ] && [ "$copy" = "$from" ]; }; then from_here[$path]=1; fi
    done
    for line in "${lines[@]}"; do
        IFS=$'\t' read -r kind copy on now path <<< "$line"
        if [ -n "${from_here[$path]-}" ] && can_come; then
            if [ "$copy" = "$from" ]; then on=$to; elif [ $to = yes ]; then on=no; fi
        fi
        printf '%s\t%s\t%s\t%s\t%s\n' "$kind" "$copy" "$on" "$now" "$path" || return 1
    done > "$WORK/saved.new" && mv -- "$WORK/saved.new" "$WORK/saved"
}

saved_keys() {
    local on ticked=0
    while IFS=$'\t' read -r _ _ on _; do [ "$on" != yes ] || ticked=$((ticked + 1)); done < "$WORK/saved"
    if [ $ticked = 0 ]; then printf ' nothing ticked yet\n'; else printf ' %s✓ %s to bring back%s\n' "$GOOD" "$ticked" "$PLAIN"; fi
    printf '%s' " ${TURN}Space$PLAIN tick   ${TURN}Enter$PLAIN next   ${TURN}Esc$PLAIN stop"
}

saved_preview() {
    local kind copy now path line from
    line=$(sed -n "$1p" "$WORK/saved") && IFS=$'\t' read -r kind copy _ now path <<< "$line" || return 0
    from=$WORK/copies/$copy/$path
    case $kind in
        copy) echo "$BOLD$path$PLAIN"; echo; echo "What was here before that run changed it."; echo "Space ticks all of it."; return ;;
        same) echo "Nothing to bring back for these."; return ;;
    esac
    echo "$BOLD~/${path//$UNSAFE/?}$PLAIN"
    if [ ! -f "$WORK/whose-$copy" ]; then echo "What was here before that run"
    elif listed "$path" "whose-$copy"; then echo "Yours, from before that run"
    else echo "What dots had put here before that run"; fi
    case $now in
        inside) echo; echo "Its folder is a link into the shared setup now, so it cannot be put back there."; return ;;
        edited) echo "${WARN}What is there now is yours too, and is saved first$PLAIN" ;;
    esac
    echo
    {
        if [ -L "$from" ]; then echo "+ a link to $(leads_to "$from")"
        elif [ -d "$from" ]; then (cd "$from" && find . -mindepth 1 ! -type d -printf '+ %P\0' | sort -z | tr '\n\0' '?\n')
        elif [ -f "$HOME/$path" ] && [ ! -L "$HOME/$path" ]; then say_changes "$HOME/$path" "$from"
        else
            [ ! -L "$HOME/$path" ] || echo "- a link to $(leads_to "$HOME/$path")"
            [ ! -d "$HOME/$path" ] || [ -L "$HOME/$path" ] || echo "- a folder"
            sed 's/^/+ /' "$from"
        fi
    } 2>&1 | readable | in_colour
}

# The copies, newest first, into the list saved. With names, only what they are about is looked at.
# The parts below share these: the archives, their titles, and what each side has for a path.
COPIES=() TITLES=()
declare -A SUMS MODES TYPES LINKS_TO HERE REAL_FOLDERS
read_copies() { # the name of one copy, or nothing for all, then the names
    local archive title
    empty saved archives broken same-names units
    if [ -n "$1" ]; then
        [ ! -f "$BACKUPS/$1.tar" ] || note archives "$BACKUPS/$1.tar"
    elif [ -d "$BACKUPS" ]; then
        find -H "$BACKUPS" -maxdepth 1 -name '*.tar' -type f > "$WORK/archives" && sort -r -o "$WORK/archives" "$WORK/archives" || fail "cannot read $BACKUPS"
    fi
    shift
    mapfile -t COPIES < "$WORK/archives"
    [ ${#COPIES[@]} -gt 0 ] || return 0
    [ ${#COPIES[@]} -lt 20 ] || echo "Reading ${#COPIES[@]} saved copies..."
    for archive in "${COPIES[@]}"; do title=${archive##*/}; echo "${title:0:10} ${title:11:2}:${title:13:2}"; done > "$WORK/dates"
    date -f "$WORK/dates" '+%a %-d %b %Y, %H:%M' > "$WORK/titles" 2>/dev/null ||
        for archive in "${COPIES[@]}"; do title=${archive##*/}; echo "${title%.tar}"; done > "$WORK/titles"
    mapfile -t TITLES < "$WORK/titles"
    unpack_copies "$@"
    read_both_sides
    list_copies
}
# Each copy in a folder with its number. The list units has what was named when it was made: its
# files, and the folders that were saved whole. A folder has a line of its own before what is in
# it, and tar writes odd names with a backslash.
unpack_copies() {
    local archive number=0 line whole name
    local -a here=()
    (umask 077 && mkdir "$WORK/copies") || no_room
    for archive in "${COPIES[@]}"; do
        number=$((number + 1)) whole='' here=()
        if [ ! -s "$archive" ] || ! tar -tf "$archive" --quoting-style=escape > "$WORK/held" 2>/dev/null; then note broken "$archive"; continue; fi
        if [ $# -gt 0 ]; then
            for name in "$@"; do ! holds_name "$name" || here+=("$name"); done
            [ ${#here[@]} -gt 0 ] || continue
        fi
        mkdir "$WORK/copies/$number" || no_room
        # A named file can be stored as a link to another one, and then only the whole copy will do
        if ! tar --quoting-style=escape --no-unquote -xvpf "$archive" -C "$WORK/copies/$number" -- "${here[@]}" > "$WORK/held" 2>/dev/null &&
            { [ ${#here[@]} = 0 ] || ! tar --quoting-style=escape -xvpf "$archive" -C "$WORK/copies/$number" > "$WORK/held" 2>/dev/null; }; then
            [ "$(df --output=avail "$WORK" | tail -n 1)" -gt 1024 ] ||
                fail "no room in $WORK to unpack the saved copies. Name the files you want, take one copy with --from, or give it more room: TMPDIR=/a/larger/folder dots restore"
            note broken "$archive"
            continue
        fi
        while IFS= read -r line; do
            [ -z "$whole" ] || [[ $line != "$whole"* ]] || continue
            [[ $line != */ ]] || whole=$line
            line=${line%/}
            [[ $line != *\\* ]] || printf -v line '%b' "$line"
            # An archive of another origin could hold one of these
            [[ $line != /* && /$line/ != */../* && $line != *[$'\t\n']* ]] || continue
            if [ $# -gt 0 ]; then
                for name in "$@" ''; do [ "$name" != "$line" ] || break; done
                [ -n "$name" ] || continue
            fi
            note units "$number"$'\t'"$line"
        done < "$WORK/held"
        [ ! -f "$archive.yours" ] || cp -- "$archive.yours" "$WORK/whose-$number" || no_room
    done
}
holds_name() {
    local line
    while IFS= read -r line; do
        [[ $line != *\\* ]] || printf -v line '%b' "$line"
        [ "${line%/}" != "$1" ] || return 0
    done < "$WORK/held"
    return 1
}
# All files at once, since starting programs for each takes long with hundreds of copies. What is
# here now is only looked at where a copy has something for it.
read_both_sides() {
    local line rest path leads
    (cd "$WORK/copies" && find . -type f -print0 | xargs -0r sha256sum -z --) > "$WORK/sums" && (cd "$WORK/copies" && find . -mindepth 2 -printf '%y %m %P\0%l\0') > "$WORK/kinds" || fail "could not read the saved copies"
    while IFS= read -rd '' line; do SUMS[${line#*  ./}]=${line%% *}; done < "$WORK/sums"
    while IFS= read -rd '' line && IFS= read -rd '' leads; do rest=${line#* }; path=${rest#* }; TYPES[$path]=${line%% *} MODES[$path]=${rest%% *} LINKS_TO[$path]=$leads; done < "$WORK/kinds"
    cut -f 2 "$WORK/units" | sort -u > "$WORK/unit-names" || no_room
    while IFS= read -r path; do
        remember "$path"
        if [ -L "$HOME/$path" ]; then HERE[$path]=l; elif [ -d "$HOME/$path" ]; then HERE[$path]=d; elif [ -f "$HOME/$path" ]; then HERE[$path]=f; elif [ -e "$HOME/$path" ]; then HERE[$path]=other; else HERE[$path]=none; fi
        [ "${HERE[$path]}" != f ] || printf '%s\0' "$HOME/$path"
    done < "$WORK/unit-names" > "$WORK/here-files"
    xargs -0r sha256sum -z -- < "$WORK/here-files" > "$WORK/here-sums" 2>/dev/null
    xargs -0r stat --printf '%a %n\0' -- < "$WORK/here-files" > "$WORK/here-modes" 2>/dev/null
    # Those of this machine are under their whole path, with a bar more than a copy has
    while IFS= read -rd '' line; do SUMS[/${line#*  }]=${line%% *}; done < "$WORK/here-sums"
    while IFS= read -rd '' line; do MODES[/${line#* }]=${line%% *}; done < "$WORK/here-modes"
    RECORDED=()
    if record > "$WORK/recorded" 2>/dev/null; then while IFS='|' read -r line path; do RECORDED[$path]=$line; done < "$WORK/recorded"; fi
}
# How the version of a copy compares with what is here now, into now
compare_unit() { # the number of the copy, and the path
    local saved=$1/$2 path=$2 at=/$HOME/$2 folder=.
    [[ $path != */* ]] || folder=${path%/*}
    [ -n "${REAL_FOLDERS[$folder]-}" ] || REAL_FOLDERS[$folder]=$(readlink -m -- "$HOME/$folder")
    now=edited
    if [[ ${REAL_FOLDERS[$folder]}/ == "$CHECKOUT"/* ]]; then now=inside; return; fi
    case ${TYPES[$saved]-}-${HERE[$path]} in
        *-none) now=gone; return ;;
        l-l) [ "${LINKS_TO[$saved]}" != "$(readlink -- "$HOME/$path")" ] || now=same ;;
        f-f) if [ "${SUMS[$saved]-none}" = "${SUMS[$at]-}" ] && [ "${MODES[$saved]}" = "${MODES[$at]-}" ]; then now=same; fi ;;
        d-d)
            ! diff -rq --no-dereference -- "$WORK/copies/$saved" "$HOME/$path" >/dev/null 2>&1 ||
                [ "$(modes_in "$WORK/copies/$saved")" != "$(modes_in "$HOME/$path")" ] || now=same
            ;;
    esac
    [ $now = edited ] || return 0
    # What dots wrote is not an edit
    case ${HERE[$path]} in
        l) [ "$(checksum "$HOME/$path")" != "${RECORDED[$HOME/$path]-}" ] || now=differs ;;
        f) [ -z "${SUMS[$at]-}" ] || [ "${SUMS[$at]}" != "${RECORDED[$HOME/$path]-}" ] || now=differs ;;
    esac
}
modes_in() { (cd "$1" && find . ! -type l -printf '%P %m\0' | sort -z | sha256sum); }
list_copies() {
    local number path now shown last=0 same=0
    local -A count=()
    while IFS=$'\t' read -r number _; do count[$number]=$((${count[$number]-0} + 1)); done < "$WORK/units"
    end_copy() { [ $last = 0 ] || [ $same = 0 ] || note saved "same"$'\t'"$last"$'\tno\tsame\t'"$same the same as now"; }
    while IFS=$'\t' read -r number path; do
        if [ "$number" != $last ]; then
            end_copy
            last=$number same=0
            note saved "copy"$'\t'"$number"$'\tno\t'"${count[$number]} saved"$'\t'"${TITLES[number - 1]}"
        fi
        compare_unit "$number" "$path"
        if [ $now = same ]; then same=$((same + 1)); note same-names "$path"; continue; fi
        shown=file
        [ "${TYPES[$number/$path]-}" != d ] || shown=folder
        note saved "$shown"$'\t'"$number"$'\tno\t'"$now"$'\t'"$path"
    done < "$WORK/units"
    end_copy
}

restore() {
    local from='' name number kind copy on now path answer again found named=no
    local -a names=()
    STEPS=('Saved files' Check)
    if [ "${1:-}" = --from ]; then
        [ -n "${2:-}" ] || misused "--from needs the name of a copy"
        from=$(basename "$2" .tar)
        shift 2
    fi
    [[ ${1:-} != -* ]] || misused "dots restore does not take: $1"
    ! can_ask || lock_home
    ! can_ask || settle_stopped_restore
    for name in "$@"; do
        case ${name%/} in "$HOME"/*) name=${name#"$HOME"/} ;; /*) fail "$name is not in your home folder" ;; esac
        names+=("${name%/}")
    done
    # One inside another that is named comes with that one
    for number in "${!names[@]}"; do
        for path in "${names[@]}"; do
            [[ ${names[number]} == "$path"/* ]] || continue
            echo "$(clean "${names[number]}") comes with $(clean "$path")."
            unset "names[$number]"
            break
        done
    done
    read_copies "$from" "${names[@]}"
    say_list "These copies cannot be read:" "$WORK/broken"
    if [ ! -s "$WORK/saved" ]; then
        [ ${#names[@]} = 0 ] || [ ! -s "$WORK/broken" ] || [ "$(count broken)" = "${#COPIES[@]}" ] || fail "no saved copy that can be read has ${names[*]}"
        [ ! -s "$WORK/broken" ] || fail "there is no other copy to bring back from"
        [ ${#names[@]} = 0 ] || fail "no saved copy has ${names[*]}"
        [ -z "$from" ] || fail "there is no copy $from. To see which there are: dots restore"
        echo "There are no saved copies yet. dots makes one before each run that replaces or removes a file."
        return 0
    fi
    for name in "${names[@]}"; do
        named=yes found=no number=0
        while IFS=$'\t' read -r kind copy on now path; do
            number=$((number + 1))
            if [[ $kind == file || $kind == folder ]] && [ "$path" = "$name" ]; then found=$number; break; fi
        done < "$WORK/saved"
        if [ $found = no ] && listed "$name" same-names; then echo "$(clean "$name") is the same as that copy already."; continue; fi
        [ $found != no ] || fail "no copy has another version of $name than the one here, so nothing was changed"
        if [ "$now" = inside ]; then
            path=$name
            while [[ $path == */* ]] && [ ! -L "$HOME/$path" ]; do path=${path%/*}; done
            fail "$name cannot come back by itself, since ~/$path is a link into the shared setup now. To bring back that folder as it was, if it was saved: dots restore $(printf %q "$path")"
        fi
        [ "$on" = yes ] || saved_turn "$found" || no_room
    done
    if ! can_ask; then
        [ $named = no ] || fail "bringing back a file asks first, so it needs a terminal"
        saved_rows plain
        return 0
    fi
    if [ $named = no ]; then
        if pretty; then
            saved_rows > "$WORK/saved-rows" || no_room
            # shellcheck disable=SC2016 # for the shell that fzf starts
            again='transform-footer(bash "$DOTS_LIST" saved-keys)+reload-sync(bash "$DOTS_LIST" saved-rows)'
            # shellcheck disable=SC2016
            list_with_fzf saved --track --id-nth 1 --header "$(list_steps 1)" --list-label ' Which files do you want back? ' --footer "$(saved_keys)" --preview 'bash "$DOTS_LIST" saved-preview {1}' \
                --bind "space:execute-silent(bash \"\$DOTS_LIST\" saved-turn {1})+$again" < "$WORK/saved-rows" > /dev/null || { echo "Stopped. Nothing was changed."; return 1; }
        else
            while true; do
                { saved_rows plain; printf '\nNumbers to tick, Enter to go on, q to stop: '; } > /dev/tty
                read_answer || answer=q
                case $answer in '') break ;; q) echo "Stopped. Nothing was changed."; return 1 ;; esac
                for number in ${answer//[!0-9 ]/ }; do saved_turn $((10#$number)) 2>/dev/null || echo "No file has the number $number." > /dev/tty; done
            done
        fi
    fi
    bring_back
}

# The last question, then what is here now is saved, and each file is put back
bring_back() {
    local on copy now path failed=0 shown folder
    empty take tidy remove update same settled chosen
    while IFS=$'\t' read -r _ copy on now path; do
        [ "$on" = yes ] || continue
        note take "$path"
        note chosen "$copy"
        # What dots had put there is not the owner's own
        [ "$now" != differs ] || note settled "$path"
    done < "$WORK/saved"
    [ -s "$WORK/take" ] || { echo "Nothing to bring back, so nothing was changed."; return 0; }
    note_fingerprints
    typed_yes "$(count take) to bring back." say_back say_every_back || { echo "Stopped. Nothing was changed."; return 1; }
    echo
    still_as_shown
    (umask 077 && mkdir -p "$STATE" "$BACKUPS") || fail "cannot make the folders dots needs, so nothing was changed"
    back_up || fail "could not save what is here now in $BACKUPS, so nothing was changed"
    still_as_shown
    note_start restore "$(cat "$WORK/take")" || fail "no room to write in $STATE, so nothing was changed"
    CHANGING=yes
    while IFS= read -r path <&5 && IFS= read -r copy <&6; do
        shown=$(clean "$path")
        if ! is_as_shown "$path"; then echo "  $WARN!$PLAIN $shown changed just now, so it was left as it is."; failed=1
        # Its folder can have become a link into the clone by the file before it
        elif folder=$(real_folder "$path") && [[ $folder/ == "$CHECKOUT"/* ]]; then echo "  $GOES✗$PLAIN $shown was left out, since its folder is a link into the shared setup."; failed=1
        elif put_back "$WORK/copies/$copy/$path" "$path"; then rm -f -- "${STATE:?}/restoring"; echo "  $GOOD✓$PLAIN $shown"
        else echo "  $GOES✗$PLAIN $shown was not put back: $WHY."; rm -f -- "${STATE:?}/restoring"; failed=1; fi
    done 5< "$WORK/take" 6< "$WORK/chosen"
    echo
    [ -z "$SAVED" ] || printf '%sWhat was there until now is saved in%s\n  %s\n\n' "$BOLD" "$PLAIN" "${SAVED/#"$HOME"/\~}"
    note_end restore
    rm -rf -- "${STATE:?}/shell-starts"
    [ $failed = 0 ] || fail "not every file could be put back; the lines above say which"
    echo "$GOOD✓$PLAIN Done. Where one differs from the shared setup, dots asks about it at the next run."
}
# Beside its place first, and looked at once more, so that the file is always whole: the one from
# before or this one. WHY says what went wrong.
put_back() { # the saved one, and its path
    local to=$HOME/$2 part=$HOME/$2.dots-part old=$HOME/$2.dots-old
    WHY="its folder cannot be made or written"
    mkdir -p -- "${to%/*}" 2>/dev/null || return 1
    WHY="${2##*/}.dots-part or ${2##*/}.dots-old is in the way, beside it"
    [ ! -e "$part" ] && [ ! -L "$part" ] && [ ! -e "$old" ] && [ ! -L "$old" ] || return 1
    WHY="it could not be written, and what was there is as it was"
    printf '%s\n%s\n' "$2" "${FINGERPRINTS[$2]}" > "$STATE/restoring" || return 1
    if ! cp -a -- "$1" "$part" 2>/dev/null; then take_away "$part"; return 1; fi
    if ! is_as_shown "$2"; then WHY="it changed just now, and is as it was"; take_away "$part"; return 1; fi
    if { [ ! -d "$part" ] || [ -L "$part" ]; } && { [ ! -d "$to" ] || [ -L "$to" ]; }; then
        mv -T -- "$part" "$to" 2>/dev/null || { take_away "$part"; return 1; }
    else
        # A folder cannot be swapped in one step, so the old one steps aside
        if [ -e "$to" ] || [ -L "$to" ]; then mv -T -- "$to" "$old" 2>/dev/null || { take_away "$part"; return 1; }; fi
        if ! mv -T -- "$part" "$to" 2>/dev/null; then
            [ ! -e "$old" ] && [ ! -L "$old" ] || mv -T -- "$old" "$to"
            take_away "$part"
            return 1
        fi
        if [ -e "$old" ] || [ -L "$old" ]; then
            if [ "$(fingerprint "$old")" = "${FINGERPRINTS[$2]}" ]; then
                # From here on a stopped run only has to go on deleting
                echo saved >> "$STATE/restoring"
                take_old_away "$old"
            else keep_aside "$old" "$to"; fi
        fi
    fi
    # One that is as dots once wrote it would be replaced at the next run without a question
    if [ -n "${RECORDED[$to]-}" ] && [ "$(checksum "$to")" = "${RECORDED[$to]}" ]; then cm state delete --bucket entryState --key "$to"; fi
    return 0
}
take_old_away() {
    take_away "$1"
    [ ! -e "$1" ] || echo "  $WARN!$PLAIN What was there before could not all be deleted, and is still in $(clean "${1#"$HOME"/}"). It is in the saved copy too."
}
take_away() { [ ! -d "$1" ] || [ -L "$1" ] || chmod -R u+rwX -- "$1" 2>/dev/null; rm -rf -- "${1:?}" 2>/dev/null; }
# An edit that came after everything was saved is in no archive, so it stays under a name of its own
keep_aside() { # where it is, and whose it was
    local name
    name=$2.before-restore-$(date +%H%M%S)
    mv -T -- "$1" "$name" && echo "  $WARN!$PLAIN $(clean "${2#"$HOME"/}") changed at the last moment. That version is in $(clean "${name#"$HOME"/}")"
}
# After a restore that was stopped, the file it was at is made whole again: the old one steps back
# when the new one had not come yet. Only that one, since what stands beside another file is not
# from dots.
settle_stopped_restore() {
    local path was to checked=''
    was_stopped restore || return 0
    if { IFS= read -r path && IFS= read -r was && { IFS= read -r checked || true; }; } 2>/dev/null < "$STATE/restoring" && [ -n "$path" ]; then
        to=$HOME/$path
        take_away "$to.dots-part"
        if [ -e "$to.dots-old" ] || [ -L "$to.dots-old" ]; then
            if [ ! -e "$to" ] && [ ! -L "$to" ]; then mv -T -- "$to.dots-old" "$to"
            elif [ "$checked" = saved ] || [ "$(fingerprint "$to.dots-old")" = "$was" ]; then take_old_away "$to.dots-old"
            else keep_aside "$to.dots-old" "$to"; fi
        fi
    fi
    echo "The last dots restore was stopped, so not every file may be back. It was about:"
    sed 's/^/  /' "$STATE/unfinished-restore" | readable
    echo
    rm -f -- "${STATE:?}/restoring"
    note_end restore
}
say_back() {
    local on copy now path
    printf '\n%s\n\n' "$(list_steps 2)"
    say_stopped
    while IFS=$'\t' read -r _ copy on now path; do
        [ "$on" = yes ] || continue
        printf '  %s●%s %-36s from %s\n' "$TURN" "$PLAIN" "${path//$UNSAFE/?}" "${TITLES[copy - 1]}"
        [ "$now" != edited ] || printf '    %s! replaces what is yours there now%s\n' "$WARN" "$PLAIN"
    done < "$WORK/saved"
    printf '\n  What is there now is saved first, in %s\n\n' "${BACKUPS/#"$HOME"/\~}"
}
say_every_back() {
    local copy path
    while IFS= read -r path && IFS= read -r copy <&3; do
        echo "${path//$UNSAFE/?}, from ${COPIES[copy - 1]/#"$HOME"/\~}"
        [ ! -d "$WORK/copies/$copy/$path" ] || [ -L "$WORK/copies/$copy/$path" ] || (cd "$WORK/copies/$copy/$path" && find . -mindepth 1 ! -type d -printf '    %P\0' | tr '\n\0' '?\n')
    done < "$WORK/take" 3< "$WORK/chosen" | readable
}
