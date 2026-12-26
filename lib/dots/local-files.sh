# dots local: opens the settings of this machine only, says what goes in a new file, and tries the
# program with it afterwards (DOT-02). git never sees these files. Read by bin/dots, and by list.sh
# when fzf runs it.
#
# Each file has one of the same name in lib/dots/local: what it is for, how to see a change, and
# then what goes in it. A new file shows that while it is open, as lines that dots takes out again.
# shellcheck shell=bash

HINTS=${BASH_SOURCE[0]%/*}/local

local_files() { # which one, or none for the list
    local file='' piece number answer
    [ -n "$(saved_pieces)" ] || fail "no pieces were chosen on this machine yet. Run dots first"
    load_pieces
    pieces_on > "$WORK/on" || fail "chezmoi cannot read the choice of pieces"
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
        { local_rows plain; printf '\nNumber to open, Enter to stop: '; } > /dev/tty
        read_answer || answer=
        number=${answer//[!0-9]/}
        [ -n "$number" ] && file=$(sed -n "$((10#$number))s/|.*//p" "$WORK/local-list") && [ -n "$file" ] || { echo "Nothing was changed."; return 0; }
    fi
    piece=$(sed -n "s/^${file//./\\.}|//p" "$WORK/local-list")
    edit_local "$file" "$piece"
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

edit_local() { # the file, and its piece
    local path=$LOCAL/$1 before=$WORK/local-before mark='#|' editor=${EDITOR:-} answer code began
    local -a end=()
    [[ $1 != *.lua ]] || mark='--|'
    for answer in nvim vim vi nano; do [ -z "$editor" ] && command -v $answer >/dev/null && editor=$answer; done
    command -v "${editor%% *}" >/dev/null || fail "the editor ${editor:-that EDITOR names} is not here. To take another one: EDITOR=nano dots local $1"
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
        cp -- "$path" "$WORK/local-open" || no_room
        code=0 began=$SECONDS
        # shellcheck disable=SC2086 # it can be a command with options
        $editor "${end[@]}" "$path" < /dev/tty > /dev/tty || code=$?
        # One with a window of its own can be back at once, and the file is still open there
        if [ $code = 0 ] && [ $((SECONDS - began)) -lt 2 ] && cmp -s "$WORK/local-open" "$path" && ! in_the_terminal "$editor"; then
            printf 'Press Enter once you have closed the file in %s: ' "${editor%% *}" > /dev/tty
            read_answer || true
        fi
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
                ask_to_keep "$1" || code=$?
                [ $code != 0 ] || continue
                # Undone is fine, and what is kept does not work
                [ $code = 2 ] && return 0 || return 1
                ;;
        esac
        printf '\n  To see it: %s\n' "$(sed -n 2p "$HINTS/$1")"
        return 0
    done
}
in_the_terminal() { case ${1%% *} in vi | vim | nvim | nano | micro | hx | helix | emacs | */vi | */vim | */nvim | */nano) return 0 ;; *) return 1 ;; esac; }
# Fails with 1 when it is kept as it is, and with 2 when it is undone. Else it is edited again.
ask_to_keep() { # the file. Reads path and before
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
            *) echo "Kept as it is. To open it again: dots local $1"; return 1 ;;
        esac
    done
}
# In one move, so that a disk that is full leaves the file as it is. A link stays a link.
write_whole() { # from which file, and to which
    local file
    file=$(readlink -f -- "$2") || return 1
    cp -p -- "$file" "$file.part" && cat -- "$1" > "$file.part" && mv -- "$file.part" "$file" || { rm -f -- "${file:?}.part"; return 1; }
}
# Only the very lines that dots writes in a new file, also those of a run that was killed
take_hints_out() { # the file
    [ -f "$1" ] && grep -qxFf "$WORK/hints" "$1" || return 0
    awk 'NR == FNR { hint[$0]; next } !($0 in hint) && (/./ || some) { print; some = 1 }' "$WORK/hints" "$1" > "$WORK/local-now" && write_whole "$WORK/local-now" "$1"
}
# Fails with 1 when a program cannot start with it, with the reasons in check-problem, and with 2 when
# that could not be told, with why in NOT_TRIED. OWN is yes when it is this file that is wrong.
try_local() { # the file, and its piece
    local path=$LOCAL/$1 said='' tool=''
    empty check-fine check-problem check-warning count-problem count-warning differences managed
    case $1 in *.zsh) tool=zsh ;; *.lua) tool=nvim ;; esac
    NOT_TRIED="$tool is not installed" OWN=yes
    [ -z "$tool" ] || command -v $tool >/dev/null || return 2
    case $1 in
        *.zsh) said=$(zsh -n "$path" 2>&1) || true ;;
        *.lua) said=$(DOTS_FILE=$path nvim --clean --headless -c 'lua local _, why = loadfile(vim.env.DOTS_FILE); if why then io.stderr:write(why) end' +qa 2>&1 < /dev/null) || true ;;
        environment.conf) said=$(grep -nvE '^[[:space:]]*(#.*)?$|^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*=' "$path" | sed 's/^\([0-9]*\):.*/line \1 is not NAME=value/') ;;
    esac
    if [ -n "$said" ]; then
        trouble problem "$1" "it cannot be read"
        printf '%s\n' "$said" | sed "s|$LOCAL/||g" > "$WORK/said"
        some said
        return 1
    fi
    [ -n "$2" ] || return 0
    find_not_ready "$2"
    NOT_TRIED="$2 has ${TROUBLE[$2]-}"
    [ -z "${TROUBLE[$2]-}" ] || return 2
    PIECES_ON=("$2")
    dots=$(dots_name) check_configs
    if [ "$(count count-problem)" != 0 ]; then
        grep -qF "local/$1" "$WORK/check-problem" || OWN=no
        return 1
    fi
    [ "$(count count-warning)" != 0 ] || return 0
    NOT_TRIED="this machine allows no throwaway copy of the home folder, or the add-ons are not here yet"
    return 2
}
