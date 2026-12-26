# dots edit: opens shared settings where they are on this machine, one or a whole folder of them, tries
# the programs with them afterwards, and asks where the change goes: to all machines, only this one, or nowhere yet (DOT-22). Read by
# bin/dots, and by list.sh when fzf runs it.
# shellcheck shell=bash

edit_shared() { # which, or none for the list
    local want=${1:-} id='' number=''
    local -a files=()
    read_on
    list_editable
    [ -s "$WORK/editable" ] || fail "nothing of the shared setup is in place here, so there is nothing to open. To put it there: dots apply"
    make_nodes
    if [ -n "$want" ]; then
        id=$(find_editable "$want") || fail "there is no shared setting '$(clean "$want")' here. The list of them: dots edit"
        # A name that several have, so the list shows those
        [ "$id" != several ] || id=''
    fi
    if ! can_ask; then
        [ -z "$want" ] || fail "dots edit opens an editor, so it needs a terminal"
        editable_rows plain ''
        return
    fi
    if [ -n "$id" ]; then :
    elif pretty; then
        empty edit-open edit-at
        editable_rows tree "$want" > "$WORK/editable-rows" || no_room
        # Not searched by fzf, since a row that fits is only half of it without the folders it is in
        # shellcheck disable=SC2016 # for the shell that fzf starts
        id=$(list_with_fzf editable --disabled --prompt 'find: ' --query "$want" --list-label ' Settings that all machines share ' \
            --footer " ${TURN}Enter$PLAIN edit it, or all that is in it   ${TURN}Esc$PLAIN stop
 ${TURN}→$PLAIN show what is in it   ${TURN}←$PLAIN hide it   $WARN●$PLAIN changed here" \
            --preview 'bash "$DOTS_LIST" editable-preview {1}' \
            --bind 'change:reload-sync(: > "$DOTS_WORK/edit-at"; bash "$DOTS_LIST" editable-rows {q})' --bind 'load:transform:cat "$DOTS_WORK/edit-pos"' \
            --bind 'right:reload-sync(bash "$DOTS_LIST" editable-fold open {1}; bash "$DOTS_LIST" editable-rows {q})' \
            --bind 'left:reload-sync(bash "$DOTS_LIST" editable-fold close {1}; bash "$DOTS_LIST" editable-rows {q})' < "$WORK/editable-rows") || { echo "Nothing was changed."; return 0; }
        id=${id%%$'\t'*}
    else
        { editable_rows plain "$want"; echo; } > /dev/tty
        ask_number "$(count edit-ids)" 'Number to open, a folder or piece opens all that is in it' || { echo "Nothing was changed."; return 0; }
        id=$(sed -n "${number}p" "$WORK/edit-ids")
    fi
    files_of "$id" > "$WORK/chosen-files" || no_room
    mapfile -t files < "$WORK/chosen-files"
    [ ${#files[@]} -gt 0 ] || { echo "Nothing was changed."; return 0; }
    edit_in_place "$id" "${files[@]}"
}
# The shared files that are here, as the list editable: the file, its piece, and whether it was changed.
# Not a link, nor one that the setup only made once, since those are not shared from here.
list_editable() {
    local name file path real
    differences > "$WORK/differences" || fail "${LOAD_SAYS:-could not compare this machine with the shared setup}"
    for name in "${PIECES[@]}"; do for file in ${FILES[$name]}; do printf '%s|%s\n' "$file" "$name"; done; done > "$WORK/places" || no_room
    empty editable own-files own-named
    while IFS= read -r path; do
        if made_once "$path" || [ ! -f "$HOME/$path" ] || [ -L "$HOME/$path" ] || [ ! -r "$HOME/$path" ]; then continue; fi
        note own-files "$path"
        note own-named "$HOME/$path"
    done < "$WORK/managed"
    real_places own-named own-real || no_room
    while IFS= read -r path && IFS= read -r real <&3; do
        # In a folder that is a link, it is a file of something else
        [ "$real" != "$REAL_HOME/$path" ] || printf '%s\n' "$path"
    done < "$WORK/own-files" 3< "$WORK/own-real" |
        awk -F '|' -v places="$WORK/places" -v differs="$WORK/differences" '
            BEGIN {
                while ((getline < places) > 0) { place[++n] = $1; piece[n] = $2 }
                FS = "\t"; while ((getline < differs) > 0) if ($1 == "changed" || $1 == "earlier") changed[$2] = 1
            }
            { for (i = 1; i <= n; i++) if ($0 == place[i] || index($0, place[i] "/") == 1) { print i "\t" $0 "|" piece[i] "|" ($0 in changed ? "changed" : ""); next } }
        ' | sort -t $'\t' -k 1,1n -k 2,2 | cut -f 2 > "$WORK/editable" || no_room
}
# The files as a tree, into the list nodes: a number for how deep, the kind, the piece, the path, the
# name to show, how many files are in it, how many of those were changed here, and a remark. A folder that has only
# one thing in it is part of the name of that, and .config, which most are in, of all names in it.
make_nodes() {
    awk -F '|' '
        function node(depth, kind, piece, path, name, files, marks) {
            print depth "\t" kind "\t" piece "\t" path "\t" name "\t" files "\t" marks "\t" (kind == "piece" ? about[piece] : kind == "folder" ? files " files" : "")
        }
        # What is right in a folder, folders first: how many, with the names in kids
        function inside(folder, kids,    i, rest, part, seen, n, round) {
            for (round = 1; round <= 2; round++) for (i = 1; i <= count; i++) if (index(path[i], folder) == 1) {
                rest = substr(path[i], length(folder) + 1); part = rest
                if (folder == "" && part ~ /^\.config\/[^\/]+\//) match(part, /^\.config\/[^\/]+\//); else if (!match(part, /^[^\/]+\//)) RLENGTH = 0
                if ((RLENGTH > 0) != (round == 1)) continue
                if (RLENGTH > 0) part = substr(part, 1, RLENGTH)
                if (!(part in seen)) { seen[part]; kids[++n] = part }
            }
            return n
        }
        function walk(folder, depth,    kids, n, i, at, one, k, files, marks) {
            n = inside(folder, kids)
            for (i = 1; i <= n; i++) {
                at = folder kids[i]
                while (at ~ /\/$/) { delete one; if (inside(at, one) != 1) break; at = at one[1] }
                if (at !~ /\/$/) { node(depth, "file", piece, at, substr(at, length(folder) + 1), 1, changed[at]); continue }
                files = marks = 0
                for (k = 1; k <= count; k++) if (index(path[k], at) == 1) { files++; marks += changed[path[k]] }
                node(depth, "folder", piece, at, substr(at, length(folder) + 1), files, marks)
                walk(at, depth + 1)
            }
        }
        function flush(    k, marks) {
            if (!count) return
            for (k = 1; k <= count; k++) marks += changed[path[k]]
            node(0, "piece", piece, "", piece, count, marks + 0)
            walk("", 1); count = 0
        }
        NR == FNR { if ($1 !~ /^\+/) about[$1] = $2; next }
        $2 != piece { flush(); piece = $2 }
        { path[++count] = $1; changed[$1] = ($3 != "") + 0 }
        END { flush() }' "$WORK/pieces" "$WORK/editable" > "$WORK/nodes" || no_room
}
# A row is known by its kind, piece, and path, with a colon between them. A folder without a piece is all
# that is in it, of every piece.
files_of() { # one of these
    ID=$1 awk -F '|' '
        BEGIN { id = ENVIRON["ID"]; kind = id; sub(/:.*/, "", kind); rest = substr(id, length(kind) + 2); piece = rest; sub(/:.*/, "", piece); path = substr(rest, length(piece) + 2) }
        (piece == "" || $2 == piece) && (kind == "piece" || (kind == "file" && $1 == path) || (kind == "folder" && index($1, path) == 1)) { print $1 }' "$WORK/editable"
}
# By its path, for a file or all of a folder. Or by a name, of a file with or without its ending, of a
# folder, or of a piece: that file when it is the only one, and else several.
find_editable() {
    local name=${1%/}
    name=${name#"$HOME"/} name=${name#\~/}
    WANT=$name HERE=$(realpath -m -s --relative-to="$HOME" -- "$1") awk -F '|' '
        BEGIN { want = ENVIRON["WANT"]; here = ENVIRON["HERE"] }
        {
            base = $1; sub(/.*\//, "", base); short = base; sub(/^\./, "", short); plain = short; sub(/\.[a-z]+$/, "", plain)
            if ($1 == want || $1 == here) { exact = "file:" $2 ":" $1; exit }
            if (index($1, want "/") == 1) folder = want; else if (index($1, here "/") == 1) folder = here
            if (base == want || short == want || plain == want || $2 == want || index("/" $1, "/" want "/")) { named = "file:" $2 ":" $1; n++ }
        }
        END { if (exact != "") print exact; else if (folder != "") print "folder::" folder "/"; else if (n) print (n > 1 ? "several" : named); else exit 1 }' "$WORK/editable"
}
# The rows to show: all that is unfolded, or with words those files that have each of them, with what
# they are in. Which row the pointer goes to is in edit-pos, and for the plain list the row of each
# number in edit-ids.
editable_rows() { # tree or plain, and the words
    local plain='' kind piece path name marks lines sign fold note number=0 width=${DOTS_WIDTH:-70} id
    [ "$1" != plain ] || plain=yes
    [ -n "$plain" ] || touch "$WORK/edit-open" "$WORK/edit-at"
    empty edit-ids
    WORDS=${2:-} awk -F '\t' -v plain="$plain" -v opened="$WORK/edit-open" -v to="$WORK/edit-at" -v pos="$WORK/edit-pos" '
        function fits(text,    i) { text = tolower(text); for (i = 1; i <= n; i++) if (!index(text, word[i])) return 0; return 1 }
        BEGIN {
            n = split(tolower(ENVIRON["WORDS"]), word, " ")
            if (!plain) { while ((getline line < opened) > 0) open[line]; getline at < to }
        }
        { depth[NR] = $1; kind[NR] = $2; id[NR] = $2 ":" $3 ":" $4; name[NR] = $5; row[NR] = $0; text[NR] = $3 " " $4; for (d = $1; d <= 20; d++) delete up[d]; up[$1] = NR; parent[NR] = $1 ? up[$1 - 1] : 0 }
        END {
            for (i = 1; i <= NR; i++) {
                if (n) { if (kind[i] == "file" && fits(text[i])) for (j = i; j; j = parent[j]) show[j] = 1 }
                else show[i] = plain || !parent[i] || (show[parent[i]] && (id[parent[i]] in open))
            }
            for (i = 1; i <= NR; i++) if (show[i]) {
                shown++; lines = ""
                for (j = i; parent[j]; j = parent[j]) {
                    more = 0
                    for (k = j + 1; k <= NR && depth[k] >= depth[j]; k++) if (show[k] && depth[k] == depth[j]) { more = 1; break }
                    lines = (j == i ? (more ? "├ " : "└ ") : (more ? "│ " : "  ")) lines
                }
                state = kind[i] == "file" ? "-" : ((n || plain || (id[i] in open)) ? "open" : "closed")
                print row[i] "\t" lines "\t" state
                if (id[i] == at) place = shown
                if (n && !best && fits(name[i])) best = shown
                if (n && !first && kind[i] == "file") first = shown
            }
            if (!plain) print "pos(" (place ? place : best ? best : first ? first : 1) ")" > pos
        }' "$WORK/nodes" > "$WORK/edit-shown" || no_room
    # A tab for each field that is empty too, which read would take for one
    while IFS=$'\x1f' read -r _ kind piece path name _ marks note lines fold; do
        number=$((number + 1)) id=$kind:$piece:$path
        if [ -n "$plain" ]; then
            note edit-ids "$id"
            printf '  %s %3d %s%s%s\n' "$([ "$marks" = 0 ] && echo ' ' || echo '*')" $number "$lines" "$name" "${note:+  ($note)}"
            continue
        fi
        sign=' '
        [ "$marks" = 0 ] || sign="$WARN●$PLAIN"
        case $fold in open) fold="$FAINT▾$PLAIN " ;; closed) fold="$FAINT▸$PLAIN " ;; *) fold='  ' ;; esac
        if [ "$kind" = piece ]; then icon piece "$piece"; else file_icon "$path"; fi
        [ "$kind" != piece ] || printf -v name '%s%-14s%s' "$BOLD" "$name" "$PLAIN"
        printf '%s\t%s\t%s %s%s%s%s%s%s  %s%s%s\n' "$id" "$kind" "$sign" "$FAINT" "$lines" "$PLAIN" "$fold" "$ICON" "$name" "$FAINT" "$note" "$PLAIN"
    done < <(tr '\t' '\037' < "$WORK/edit-shown")
    [ -z "$plain" ] || printf '\n  * was changed here\n'
}
about_piece() { awk -F '|' -v name="$1" '$1 == name { print $2; exit }' "$WORK/pieces"; }
# Shows or hides what is in a row. One that shows nothing hides what it is in itself.
editable_fold() { # open or close, and the row
    local id=$2
    if [ "$1" = open ]; then
        # A piece of a few files shows all of them, without one more key for each folder
        awk -F '\t' -v id="$id" '
            { row = $2 ":" $3 ":" $4 }
            $2 != "file" && row == id { print row; small = $2 == "piece" && $6 <= 12; piece = $3 }
            small && $2 == "folder" && $3 == piece { print row }' "$WORK/nodes" >> "$WORK/edit-open"
    else
        listed "$id" edit-open || id=$(awk -F '\t' -v id="$id" '{ up[$1] = $2 ":" $3 ":" $4 } up[$1] == id { print $1 ? up[$1 - 1] : id; exit }' "$WORK/nodes")
        grep -vxF -- "$id" "$WORK/edit-open" > "$WORK/edit-open.new"
        mv -- "$WORK/edit-open.new" "$WORK/edit-open"
    fi
    printf '%s\n' "$id" > "$WORK/edit-at"
}
editable_preview() { # the row
    local id=$1 kind=${1%%:*} piece path file name changed
    piece=${id#*:} path=${piece#*:} piece=${piece%%:*}
    if [ "$kind" != file ]; then
        printf '%s%s%s\n%s\n\n' "$BOLD" "$([ "$kind" = piece ] && echo "$piece" || echo "~/$path")" "$PLAIN" "$(about_piece "$piece")"
        files_of "$id" > "$WORK/preview-files"
        printf '%sEnter opens these at once%s\n\n' "$TURN" "$PLAIN"
        while IFS= read -r name; do
            changed=$(awk -F '|' -v path="$name" '$1 == path { print $3 }' "$WORK/editable")
            if is_lock_file "$name"; then printf '  %s~/%s, only by itself%s\n' "$FAINT" "$name" "$PLAIN"
            else printf '%s ~/%s\n' "$([ -n "$changed" ] && echo "$WARN●$PLAIN" || echo ' ')" "$name"; fi
        done < "$WORK/preview-files"
        return
    fi
    changed=$(awk -F '|' -v path="$path" '$1 == path { print $3 }' "$WORK/editable")
    printf '%s~/%s%s\n%s\n' "$BOLD" "$path" "$PLAIN" "$(about_piece "$piece")"
    file=$(local_file_for "$path")
    [ -z "$file" ] || printf '%sFor this machine only: dots local %s%s\n' "$FAINT" "$file" "$PLAIN"
    [ -z "$changed" ] || printf '\n%s● Changed here, and not shared%s\n' "$WARN" "$PLAIN"
    echo
    show_text "$HOME/$path"
}
# The versions of add-ons, which dots addons writes, so they do not open along with the rest
is_lock_file() { [[ $1 == *.lock || $1 == */lazy-lock.json ]]; }

# Which file of this machine only wins over it, or nothing
local_file_for() { # the file
    case $1 in
        .config/tmux/*.conf) echo tmux.conf ;;
        .config/alacritty/*.toml) echo alacritty.toml ;;
        .config/nvim/*.lua) echo nvim.lua ;;
        # What these set is looked at before the last one is read
        .config/zsh/pieces/addons.zsh | .config/zsh/pieces/tmux.zsh) echo zsh-early.zsh ;;
        .zshrc | .config/zsh/pieces/*.zsh) echo zsh.zsh ;;
        .config/environment.d/*.conf) echo environment.conf ;;
    esac
}

edit_in_place() { # the row, and its files
    local id=$1 editor=${EDITOR:-} code number place name piece restart
    local -a files=() changed=() paths=()
    shift
    for name in "$@"; do [ $# -gt 1 ] && is_lock_file "$name" || files+=("$name"); done
    [ ${#files[@]} -gt 0 ] || files=("$@")
    choose_editor "dots edit"
    mkdir -p "$WORK/edit-before" || no_room
    for number in "${!files[@]}"; do
        paths+=("$HOME/${files[number]}")
        [ -w "${paths[number]}" ] || fail "~/${files[number]} cannot be written to"
        cp -p -- "${paths[number]}" "$WORK/edit-before/$number" || no_room
    done
    # Where all of them are, so that the editor finds its way among them
    place=${paths[0]%/*}
    for name in "${paths[@]}"; do while [[ $name != "$place"/* ]]; do place=${place%/*}; done; done
    files_in_folders "$id" > "$WORK/files-before"
    while true; do
        code=0
        (cd "$place" && edit_file "$editor" "${paths[@]}") || code=$?
        look_what_changed
        say_new_files "$id"
        if [ ${#changed[@]} = 0 ]; then echo "Nothing was changed."; return $code; fi
        echo "Trying it..."
        trap 'echo; echo "Stopped before it was tried. What you wrote is saved."; exit 130' INT
        for number in "${changed[@]}"; do printf '%s|%s|%s\n' "${files[number]}" "$(piece_with "${files[number]}")" "${paths[number]}"; done > "$WORK/trying" || no_room
        code=0
        try_files || code=$?
        trap - INT
        echo
        case $code in
            0 | 2)
                for number in "${changed[@]}"; do printf '%s Saved in ~/%s\n' "$([ $code = 0 ] && echo "$GOOD✓$PLAIN" || echo "$WARN!$PLAIN")" "${files[number]}"; done
                [ $code = 0 ] || printf '  It could not be tried: %s.\n' "$NOT_TRIED"
                ;;
            *)
                grep . "$WORK/check-problem" | grep -v '→'
                [ $OWN = yes ] || echo "      It does not name what you changed, so it may have been so before."
                code=0
                ask_about_broken || code=$?
                [ $code != 0 ] || continue
                [ $code = 2 ] && return 0 || return 1
                ;;
        esac
        while IFS= read -r piece; do
            restart=${RESTART[$piece]-}
            [ -z "$restart" ] || printf '  To see it: %s\n' "$restart"
        done < <(cut -d '|' -f 2 "$WORK/trying" | sort -u)
        code=0
        ask_where || code=$?
        [ $code = 9 ] || return $code
    done
}
piece_with() { awk -F '|' -v path="$1" '$1 == path { print $2 }' "$WORK/editable"; }
# Into changed, by their numbers. An empty file is taken away from every machine, so none stays empty.
look_what_changed() {
    changed=()
    for number in "${!files[@]}"; do
        if [ ! -s "${paths[number]}" ] && [ -s "$WORK/edit-before/$number" ]; then
            put_edit_back "$number" || fail "~/${files[number]} is empty, and it could not be put back"
            echo "~/${files[number]} was empty or gone, which would take it away from every machine, so it is as it was."
        fi
        cmp -s "$WORK/edit-before/$number" "${paths[number]}" || changed+=("$number")
    done
}
# What is in the folders that belong to a piece as a whole, where the owner can make a new file
files_in_folders() { # the row
    local piece=${1#*:} path folder
    [[ $1 != file:* ]] || return 0
    path=${piece#*:} piece=${piece%%:*}
    while IFS='|' read -r folder _; do
        [ -d "$HOME/$folder" ] && [ ! -L "$HOME/$folder" ] || continue
        if [[ -n $path && $path == "$folder"/* ]]; then find "$HOME/${path%/}" -type f
        elif [[ -z $path || $folder/ == "$path"* ]]; then find "$HOME/$folder" -type f; fi
    done < <(awk -F '|' -v piece="$piece" 'piece == "" || $2 == piece' "$WORK/places") | sort -u
}
say_new_files() { # the row
    local file
    files_in_folders "$1" > "$WORK/files-after"
    comm -13 "$WORK/files-before" "$WORK/files-after" > "$WORK/files-new"
    while IFS= read -r file; do echo "$(clean "$(tilde "$file")") is new. It stays on this machine, since dots share sends only files that are shared already."; done < "$WORK/files-new"
}
# With its mode too, which a file that is gone does not have any more
put_edit_back() { write_whole "$WORK/edit-before/$1" "${paths[$1]}" && chmod --reference="$WORK/edit-before/$1" -- "${paths[$1]}"; }
# Fails when one could not be put back, and keeps how it was
undo_edits() {
    local number failed=0
    for number in "${changed[@]}"; do
        put_edit_back "$number" && continue
        failed=1
        if (umask 077 && mkdir -p "$STATE" && cp -- "$WORK/edit-before/$number" "$STATE/${files[number]##*/}.before"); then echo "~/${files[number]} could not be put back. How it was: $(tilde "$STATE/${files[number]##*/}.before")"
        else echo "~/${files[number]} could not be put back, and there is no room for a copy of how it was."; fi
    done
    [ $failed = 0 ] && echo "It is as it was."
}
# Fails with 1 when it is kept as it is, and with 2 when it is undone. Else it is edited again.
ask_about_broken() {
    local answer
    printf '\n%sKeep it?%s   %se%s edit again   %su%s undo this change   %sEnter%s keeps it: ' "$BOLD" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
    read_answer || answer=
    case $answer in
        e) return 0 ;;
        u) if undo_edits; then return 2; else return 1; fi ;;
        *) echo "Kept as it is, on this machine. To open it again: dots edit $(printf %q "${files[changed[0]]}")"; return 1 ;;
    esac
}
# Fails with 9 to edit it again
ask_where() {
    local number file answer here=yes why=''
    local -a names=()
    list_local
    empty edit-local
    for number in "${changed[@]}"; do
        names+=("$(printf %q "${files[number]}")")
        file=$(local_file_for "${files[number]}")
        lines_added "${files[number]}" "$WORK/edit-before/$number" "${paths[number]}" > "$WORK/edit-added-$number" || no_room
        if [ -z "$file" ] || ! grep -q "^$file|" "$WORK/local-list"; then here=no
        elif { diff "$WORK/edit-before/$number" "${paths[number]}" || true; } | grep -E '^[0-9,]+d' > /dev/null; then here=no why=yes
        else note edit-local "$file|$number"; fi
    done
    while true; do
        printf '\n%sWhere does this change go?%s\n' "$BOLD" "$PLAIN" > /dev/tty
        printf '  %sa%s  all your machines, after you saw what is sent\n' "$TURN" "$PLAIN" > /dev/tty
        [ $here = no ] || printf '  %so%s  only this one, in %s of ~/.config/dotfiles/local\n' "$TURN" "$PLAIN" "$(cut -d '|' -f 1 "$WORK/edit-local" | sort -u | paste -sd ' ' | sed 's/ / and /g')" > /dev/tty
        [ -z "$why" ] || printf '     %snot only this one, since its own file can add or change, and cannot take a line out%s\n' "$FAINT" "$PLAIN" > /dev/tty
        printf '  %se%s  edit it again\n  %su%s  undo it\n  %sEnter%s  leave it here, and decide later: ' "$TURN" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
        read_answer || answer=
        case $answer in
            a)
                echo
                for number in "${!changed[@]}"; do names[number]=${paths[changed[number]]}; done
                share "${names[@]}"
                return
                ;;
            o) if [ $here = yes ]; then move_to_local; return; fi ;;
            e) return 9 ;;
            u) undo_edits; return ;;
            '') printf 'It stays as a change of this machine. dots status names it, and this sends it: dots share %s\n' "${names[*]}"; return 0 ;;
        esac
    done
}
# What is new in it, with the [table] that each line of a TOML file belongs to. Of a [[table]], which is
# one more of them each time, all of it.
lines_added() { # its name, how it was, and how it is
    diff --unchanged-line-format='' --old-line-format='' --new-line-format='%dn
' "$2" "$3" > "$WORK/edit-numbers"
    [ $? -le 1 ] || return 1
    awk -v toml="$([[ $1 == *.toml ]] && echo yes)" '
        function remark(i) { return line[i] ~ /^[[:space:]]*(#.*)?$/ }
        FILENAME == ARGV[1] { new[$1]; next }
        { line[++n] = $0; if (toml && $0 ~ /^[[:space:]]*\[/) at = n; table[n] = at }
        END {
            # A remark above a table is about that one, and changes none by itself
            for (i = n - 1; toml && i; i--) if (remark(i) && (table[i + 1] == i + 1 || (remark(i + 1) && table[i + 1] > i))) table[i] = table[i + 1]
            for (i in new) if (!remark(i)) changed[table[i]] = 1
            for (i = 1; i <= n; i++) {
                whole = table[i] && line[table[i]] ~ /^[[:space:]]*\[\[/ && changed[table[i]]
                if (!whole && !(i in new)) continue
                if (!whole && !remark(i) && table[i] && table[i] != i && !(table[i] in said)) print line[table[i]]
                if (!remark(i)) said[table[i]]
                print line[i]
            }
        }' "$WORK/edit-numbers" "$3"
}
# Each local file opens once, with the lines from all files that go in it. The shared ones go back only
# once those lines are there.
move_to_local() {
    local file piece number code answer
    while IFS= read -r file <&5; do
        : > "$WORK/edit-added" && : > "$WORK/edit-old" || no_room
        while IFS= read -r number; do
            cat "$WORK/edit-added-$number" >> "$WORK/edit-added" && { diff "$WORK/edit-before/$number" "${paths[number]}" | sed -n 's/^< //p' | grep -E '[^[:space:]]' | grep -vE '^[[:space:]]*(#|--)' >> "$WORK/edit-old"; true; } || no_room
        done < <(sed -n "s/^$file|//p" "$WORK/edit-local")
        piece=$(sed -n "s/^$file|//p" "$WORK/local-list")
        rm -f -- "$WORK/local-before"
        printf '\nIt opens ~/.config/dotfiles/local/%s with your lines in it.\n' "$file"
        code=0
        (edit_local "$file" "$piece" "$WORK/edit-added") || code=$?
        if [ $code != 0 ] || cmp -s "$WORK/local-before" "$LOCAL/$file" || [ ! -s "$LOCAL/$file" ]; then
            echo "So your change is still in the shared file on this machine. dots status names it."
            [ $code = 0 ] || return $code
            continue
        fi
        # Changed in the second editor, or taken out there
        if grep -E '[^[:space:]]' "$WORK/edit-added" | grep -vxFf "$LOCAL/$file" > "$WORK/edit-missing"; then
            say_list "These lines of yours are not in it as they were:" "$WORK/edit-missing"
            printf 'Put the shared file back all the same, without them?   %sy%s yes   %sEnter%s leaves them there: ' "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
            read_answer || answer=
            if [ "$answer" != y ]; then echo "So your change is still in the shared file on this machine too. dots status names it."; continue; fi
        fi
        while IFS= read -r number; do
            put_edit_back "$number" || fail "~/${files[number]} could not be put back, so the change is in both"
            printf '%s✓%s ~/%s is as it was before.\n' "$GOOD" "$PLAIN" "${files[number]}"
        done < <(sed -n "s/^$file|//p" "$WORK/edit-local")
        say_list "These lines are in it again, and count where yours do not win over them:" "$WORK/edit-old"
    done 5< <(cut -d '|' -f 1 "$WORK/edit-local" | sort -u)
}
