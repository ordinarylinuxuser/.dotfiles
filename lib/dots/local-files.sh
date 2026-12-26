# dots local: opens the settings of this machine only, says what goes in a new file, and tries the
# program with it afterwards (DOT-02). git never sees these files. Read by bin/dots, and by list.sh
# when fzf runs it.
#
# Each file has one of the same name in lib/dots/local: what it is for, how to see a change, and
# then what goes in it. A new file shows that while it is open, as lines that dots takes out again.
# shellcheck shell=bash

HINTS=${BASH_SOURCE[0]%/*}/local

local_files() { # which one, or none for the list
    local file='' piece number=''
    read_on
    list_local
    if [ -n "${1:-}" ]; then
        file=$(find_local "$1") || fail "there are no settings of this machine for '$1'. The list of them: dots local"
    fi
    if ! can_ask; then
        [ -z "$file" ] || fail "dots local opens an editor, so it needs a terminal"
        local_rows plain
        return
    fi
    if [ -z "$file" ] && pretty; then
        local_rows > "$WORK/local-rows" || no_room
        file=$(list_with_fzf local --list-label ' Settings of this machine only ' --footer " ${TURN}Enter$PLAIN open it   ${TURN}Esc$PLAIN stop" --preview 'bash "$DOTS_LIST" local-preview {1}' < "$WORK/local-rows") || { echo "Nothing was changed."; return 0; }
        file=${file%%$'\t'*}
    elif [ -z "$file" ]; then
        { local_rows plain; echo; } > /dev/tty
        ask_number "$(count local-list)" 'Number to open' || { echo "Nothing was changed."; return 0; }
        file=$(sed -n "${number}s/|.*//p" "$WORK/local-list")
    fi
    piece=$(sed -n "s/^${file//./\\.}|//p" "$WORK/local-list")
    edit_local "$file" "$piece"
}
# One row of a plain list, into number. Fails when the owner stops.
ask_number() { # how many rows there are, and the question
    local answer
    while true; do
        printf '%s, Enter to stop: ' "$2" > /dev/tty
        read_answer && [ -n "${answer//[[:space:]]/}" ] || return 1
        answer=${answer//[[:space:]]/ }
        if [[ $answer =~ ^\ *0*([1-9][0-9]{0,4})\ *$ ]] && [ "${BASH_REMATCH[1]}" -le "$1" ]; then number=${BASH_REMATCH[1]}; return 0; fi
        echo "That is not one number from 1 to $1." > /dev/tty
    done
}
# The files that a piece which is on here reads, as the list local-list: the file, and its piece
list_local() {
    local piece file
    empty local-list
    while IFS='|' read -r piece file; do
        ! listed "$piece" on || note local-list "$file|$piece"
    done < "$WORK/local-files"
    note local-list "leave-out|"
}
find_local() { # as a person would call it
    local want=${1##*/}
    case $want in
        shell) want=zsh.zsh ;;
        env | environment | variables) want=environment.conf ;;
        terminal) want=alacritty.toml ;;
        sessions) want=sesh.toml ;;
        editor | neovim) want=nvim.lua ;;
    esac
    awk -F '|' -v want="$want" '{ base = $1; sub(/\.[a-z]+$/, "", base) } $1 == want || base == want { print $1; found = 1; exit } END { exit !found }' "$WORK/local-list"
}

local_rows() {
    local file number=0 sign about
    while IFS='|' read -r file _; do
        number=$((number + 1))
        read -r about < "$HINTS/$file"
        if [ "${1:-}" = plain ]; then
            [ -s "$LOCAL/$file" ] && sign='*' || sign=' '
            printf '  %s %2d %-17s %s\n' "$sign" "$number" "$file" "$about"
        else
            if [ -s "$LOCAL/$file" ]; then sign="$GOOD●$PLAIN"; else sign="$FAINT○$PLAIN"; fi
            icon 'local' "$file"
            printf '%s\t%s\t%s %s%-17s %s%s%s\n' "$file" - "$sign" "$ICON" "$file" "$FAINT" "$about" "$PLAIN"
        fi
    done < "$WORK/local-list"
    [ "${1:-}" != plain ] || printf '\n  * has something in it\n'
}
local_preview() { # the file
    printf '%s%s%s\n%s\n\n' "$BOLD" "$(head -n 1 "$HINTS/$1")" "$PLAIN" "~/.config/dotfiles/local/$1"
    if [ -s "$LOCAL/$1" ]; then
        printf '%sIn it now%s\n\n' "$TURN" "$PLAIN"
        head -c 20000 "$LOCAL/$1" | tr -d '\000-\010\013-\037\177'
        echo
    else printf '%sNothing yet: this machine has the shared settings.%s\n\n' "$FAINT" "$PLAIN"; fi
    printf '%sWhat goes in it%s\n\n' "$TURN" "$PLAIN"
    tail -n +3 "$HINTS/$1"
}

edit_local() { # the file, its piece, and a file with lines to put in it
    local path=$LOCAL/$1 before=$WORK/local-before mark='#|' editor=${EDITOR:-} add=${3:-} answer code
    local -a end=()
    [[ $1 != *.lua ]] || mark='--|'
    choose_editor "dots local $1"
    (umask 077 && mkdir -p "$LOCAL") || fail "cannot make ~/.config/dotfiles/local"
    [ ! -e "$path" ] || cp -p -- "$path" "$before" || fail "~/.config/dotfiles/local/$1 cannot be read"
    { tail -n +3 "$HINTS/$1"; echo "Lines like these go when you close this file. Write below them."; } | sed "s/^/$mark /" > "$WORK/hints" || no_room
    while true; do
        end=()
        if [ ! -s "$path" ]; then
            (umask 077 && { cat "$WORK/hints" && echo; } > "$path") || fail "cannot write ~/.config/dotfiles/local/$1"
            # Below what it says, in an editor that knows how
            case $editor in vi | vim | nvim | */vi | */vim | */nvim) end=(+) ;; esac
        fi
        if [ -n "$add" ]; then
            [ -z "$(tail -c 1 "$path")" ] || echo >> "$path"
            if [[ $1 == *.toml ]]; then put_in_tables "$path" "$add" > "$WORK/with-tables" && write_whole "$WORK/with-tables" "$path"; else cat "$add" >> "$path"; fi || fail "cannot write ~/.config/dotfiles/local/$1"
            case $editor in vi | vim | nvim | */vi | */vim | */nvim) end=(+) ;; esac
            add=
        fi
        code=0
        edit_file "$editor" "${end[@]}" "$path" || code=$?
        take_hints_out "$path" || fail "there was no room to take the examples out again. What you wrote is in ~/.config/dotfiles/local/$1, below them"
        if [ ! -s "$path" ] && [ ! -s "$before" ]; then
            # An empty one that was there stays, since a program can need it
            [ -e "$before" ] || rm -f -- "${path:?}"
            [ $code = 0 ] || fail "the editor $editor ended with an error, and nothing was written"
            echo "Nothing was written, so nothing was changed."
            return 0
        fi
        if cmp -s "$before" "$path"; then echo "Nothing was changed."; return $code; fi
        echo "Trying it..."
        trap 'echo; echo "Stopped before it was tried. What you wrote is saved."; exit 130' INT
        code=0
        try_local "$1" "$2" || code=$?
        trap - INT
        case $code in
            0) printf '\n%s✓%s Saved in ~/.config/dotfiles/local/%s, for this machine only.\n' "$GOOD" "$PLAIN" "$1" ;;
            2) printf '\n%s!%s Saved in ~/.config/dotfiles/local/%s, for this machine only, but it could not be tried: %s.\n' "$WARN" "$PLAIN" "$1" "$NOT_TRIED" ;;
            *)
                # The steps there are for a file that is broken on its own
                grep . "$WORK/check-problem" | grep -v '→'
                [ $OWN = yes ] || echo "      It does not name this file, so it may have been so before your change."
                code=0
                ask_to_keep "$1" "dots local $1" || code=$?
                [ $code != 0 ] || continue
                # Undone is fine, and what is kept does not work
                [ $code = 2 ] && return 0 || return 1
                ;;
        esac
        printf '\n  To see it: %s\n' "$(sed -n 2p "$HINTS/$1")"
        return 0
    done
}
# A file cannot have a [table] twice, so lines for one that is there go in it, and take the place of the
# same key. Those of no table go before the first one, and each [[table]] is one more at the end.
put_in_tables() { # the file, and the lines
    awk '
        function key(text) { if (text !~ /^[[:space:]]*[^#=[:space:]][^=]*=/) return ""; sub(/=.*/, "", text); gsub(/[[:space:]]/, "", text); return text }
        function put(table) { if (table in lines) printf "%s", lines[table]; delete lines[table] }
        FILENAME == ARGV[1] {
            if ($0 ~ /^[[:space:]]*\[\[/) { rest = 1 } else if ($0 ~ /^[[:space:]]*\[/) { rest = 0; at = $0; gsub(/[[:space:]]|#.*/, "", at); if (!(at in head)) { head[at] = $0; order[++n] = at }; next }
            if (rest) { last = last $0 "\n"; next }
            lines[at] = lines[at] $0 "\n"; if (key($0) != "") mine[at, key($0)]; next
        }
        /^[[:space:]]*\[/ {
            # Blank lines at the end of a table stay behind what comes to it
            put(now); printf "%s", blank; blank = ""
            now = $0; gsub(/[[:space:]]|#.*/, "", now); there[now]; print; next
        }
        /^[[:space:]]*$/ { blank = blank $0 "\n"; next }
        # Not one that goes on in the next lines
        key($0) != "" && ((now, key($0)) in mine) && !/(\[|\{|,|"""|\x27\x27\x27)[[:space:]]*$/ { next }
        { printf "%s", blank; blank = ""; print }
        END {
            put(now); printf "%s", blank
            put("")
            for (i = 1; i <= n; i++) if (!(order[i] in there)) { print head[order[i]]; put(order[i]) }
            printf "%s", last
        }' "$2" "$1"
}
# Into editor, unless EDITOR names one
choose_editor() { # the command that wants it
    local name
    for name in nvim vim vi nano; do [ -z "$editor" ] && command -v $name >/dev/null && editor=$name; done
    command -v "${editor%% *}" >/dev/null || fail "the editor ${editor:-that EDITOR names} is not here. To take another one: EDITOR=nano $1"
}
# Until it is closed again
edit_file() { # the editor, options for it, and the files
    local editor=$1 code=0 was answer
    was=$(sum_of "${@:2}")
    # shellcheck disable=SC2086 # it can be a command with options
    $editor "${@:2}" < /dev/tty > /dev/tty || code=$?
    # One with a window of its own can be back while the file is still open there
    if [ $code = 0 ] && [ "$was" = "$(sum_of "${@:2}")" ] && ! in_the_terminal "$editor"; then
        printf 'Press Enter once you have closed it in %s: ' "${editor%% *}" > /dev/tty
        read_answer || true
    fi
    return $code
}
sum_of() { cat -- "$@" 2>/dev/null | sha256sum; }
in_the_terminal() { case ${1%% *} in vi | vim | nvim | nano | micro | hx | helix | emacs | */vi | */vim | */nvim | */nano) return 0 ;; *) return 1 ;; esac; }
# Fails with 1 when it is kept as it is, and with 2 when it is undone. Else it is edited again.
ask_to_keep() { # the name of the file, and what opens it. Reads path and before
    local kept=$STATE/$1.before
    while true; do
        printf '\n%sKeep it?%s   %se%s edit again   %su%s undo this change   %sEnter%s keeps it: ' "$BOLD" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
        read_answer || answer=
        case $answer in
            e) return 0 ;;
            u)
                if [ ! -e "$before" ]; then rm -f -- "${path:?}" && { echo "It is as it was."; return 2; }
                elif write_whole "$before" "$path"; then echo "It is as it was."; return 2; fi
                # The copy goes with this run, so it needs a place that stays
                if (umask 077 && mkdir -p "$STATE" && cp -- "$before" "$kept"); then echo "It could not be put back. How it was: $(tilde "$kept")"; return 1; fi
                echo "It could not be put back, and there is no room for a copy of how it was. Make some room, and try again."
                ;;
            *) echo "Kept as it is. To open it again: $2"; return 1 ;;
        esac
    done
}
# Only the very lines that dots writes in a new file, also those of a run that was killed
take_hints_out() { # the file
    [ -f "$1" ] && grep -qxFf "$WORK/hints" "$1" || return 0
    awk 'NR == FNR { hint[$0]; next } !($0 in hint) && (/./ || some) { print; some = 1 }' "$WORK/hints" "$1" > "$WORK/local-now" && write_whole "$WORK/local-now" "$1"
}
# Fails with 1 when a program cannot start with it, with the reasons in check-problem, and with 2 when
# that could not be told, with why in NOT_TRIED. OWN is yes when it is one of these files that is wrong.
try_local() { # the file, and its piece
    printf '%s|%s|%s\n' "local/$1" "$2" "$LOCAL/$1" > "$WORK/trying" || no_room
    try_files
}
# Those of the list trying: what a program calls it, its piece, and where it is
try_files() {
    local name piece path said tool known
    local -a pieces=() ready=()
    empty check-fine check-problem check-warning count-problem count-warning differences managed
    NOT_TRIED='' OWN=yes
    while IFS='|' read -r name piece path <&4; do
        said='' tool='' known=yes
        case $name in *.zsh | .zshrc | .zprofile) tool=zsh ;; *.lua) tool=nvim ;; esac
        [ -z "$tool" ] || command -v $tool >/dev/null || { NOT_TRIED="$tool is not installed"; continue; }
        case $name in
            *.zsh | .zshrc | .zprofile) said=$(zsh -n "$path" 2>&1) || true ;;
            *.lua) said=$(DOTS_FILE=$path nvim --clean --headless -c 'lua local _, why = loadfile(vim.env.DOTS_FILE); if why then io.stderr:write(why) end' +qa 2>&1 < /dev/null) || true ;;
            *.sh | .bash_profile) said=$(bash -n "$path" 2>&1) || true ;;
            local/environment.conf | .config/environment.d/*.conf) said=$(grep -nvE '^[[:space:]]*(#.*)?$|^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*=' "$path" | sed 's/^\([0-9]*\):.*/line \1 is not NAME=value/') ;;
            .config/git/config) said=$(git config --file "$path" --list 2>&1 > /dev/null) || true ;;
            *) known=no ;;
        esac
        # Of a piece that has no way to be tried either, nobody can say that it works
        if [ $known = no ] && [ -n "$piece" ] && ! grep -q "^$piece|" "$WORK/tries" && [[ " $piece ${NEEDS[$piece]-} " != *" shell "* ]]; then : "${NOT_TRIED:=dots knows no way to try $piece}"; fi
        if [ -n "$said" ]; then
            trouble problem "${name##*/}" "it cannot be read"
            printf '%s\n' "$said" | sed "s|${path%/*}/||g" > "$WORK/said"
            some said
        fi
        [ -z "$piece" ] || [[ " ${pieces[*]} " == *" $piece "* ]] || pieces+=("$piece")
    done 4< "$WORK/trying"
    [ "$(count count-problem)" = 0 ] || return 1
    [ ${#pieces[@]} = 0 ] || find_not_ready "${pieces[@]}"
    for piece in "${pieces[@]}"; do
        if [ -z "${TROUBLE[$piece]-}" ]; then ready+=("$piece" ${NEEDS[$piece]-}); else : "${NOT_TRIED:=$piece has ${TROUBLE[$piece]}}"; fi
    done
    if [ ${#ready[@]} -gt 0 ]; then
        PIECES_ON=("${ready[@]}")
        dots=$(dots_name) check_configs
        if [ "$(count count-problem)" != 0 ]; then
            cut -d '|' -f 1 "$WORK/trying" | grep -qFf - "$WORK/check-problem" || OWN=no
            return 1
        fi
        [ "$(count count-warning)" = 0 ] || : "${NOT_TRIED:=this machine allows no throwaway copy of the home folder, or the add-ons are not here yet}"
    fi
    [ -z "$NOT_TRIED" ] || return 2
}
