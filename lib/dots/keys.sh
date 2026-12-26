# dots keys: every key and short command of the shell, tmux, the editor, and the file manager, to
# search by what it does (DOT-11). Each program is asked itself, so keys of this machine only are
# in it too. Read by bin/dots, and by list.sh when fzf runs it.
#
# The list all-keys has a line for each: where, the key, what it does, yes when the setup or the owner
# set it, what the program calls it, what the key did before that, what the desktop does with it, and
# for tmux what the desktop does with the first key, and yes when the list may press it. A tab stands
# between them.
# shellcheck shell=bash

KEY_WORDS=${BASH_SOURCE[0]%/*}/keys
# One way to write a key, whatever its program calls it: C-b, ctrl+b, and <C-B> are Ctrl-B, and M-S and
# Alt+Shift+S are Alt-Shift-S. For awk, which gets this before its own part.
KEY_NAME='
    function key_name(key, ctrl, alt, shift, low) {
        while (length(key) > 2) {
            if (key ~ /^([Cc]|[Cc]trl)[-+]/) ctrl = 1
            else if (key ~ /^([MmAa]|[Aa]lt)[-+]/) alt = 1
            else if (key ~ /^([Ss]|[Ss]hift)[-+]/) shift = 1
            else break
            sub(/^[A-Za-z]+[-+]/, "", key)
        }
        low = tolower(key)
        if (low == "btab") { shift = 1; low = "tab" }
        if (low in key_names) key = key_names[low]
        else if (length(key) == 1 && ctrl) key = toupper(key)
        else if (length(key) == 1 && alt && key ~ /[A-Z]/) shift = 1
        else if (length(key) == 1 && alt && shift) key = toupper(key)
        return (ctrl ? "Ctrl-" : "") (alt ? "Alt-" : "") (shift ? "Shift-" : "") key
    }
    BEGIN {
        split("enter Enter cr Enter return Enter esc Escape escape Escape pgup PageUp ppage PageUp pageup PageUp pgdown PageDown npage PageDown pagedown PageDown bs Backspace bspace Backspace backspace Backspace dc Delete del Delete delete Delete ic Insert insert Insert home Home end End up Up down Down left Left right Right tab Tab space Space lt < bar | bslash \\", pairs, " ")
        for (i = 1; i in pairs; i += 2) key_names[pairs[i]] = pairs[i + 1]
    }'

# At the prompt a picked command is typed, by way of the file named. Over a program in tmux, its own
# keys come first, and Enter presses one there.
show_keys() { # the file, or none, and yes when it opens over a program
    local number place key what does press taken line rows said enter=close OVER='' PANE=''
    local -a header=() below=(--preview-window 'down,6,wrap,<1(down,6,wrap)')
    [ "${2:-}" != yes ] || find_what_is_open
    collect_keys
    # Of the key that nearly all those of tmux begin with, once and not in every row
    taken=$(awk -F '\t' '$8 != "" { sub(/ .*/, "", $2); print "The desktop takes " $2 ", and uses it for: " $8; exit }' "$WORK/all-keys")
    [ -z "$taken" ] || printf '%s\n' "$taken" >> "$WORK/keys/notes"
    if ! can_ask; then
        key_rows plain
        echo
        cat "$WORK/keys/notes"
        return
    fi
    if ! pretty; then { cat "$WORK/keys/notes"; key_rows plain; } | in_pages; return; fi
    key_rows > "$WORK/key-rows" || no_room
    line=$(cat "$WORK/keys/notes")
    [ -z "$line" ] || header=(--header "$WARN$line$PLAIN")
    # In a small window the rows matter more
    read -r rows _ < <(stty size < /dev/tty)
    [ "$rows" -ge 26 ] || below=(--preview-window 'down,3,wrap,border-top,<1(down,3,wrap,border-top)')
    [ -z "${1:-}" ] || enter='type the command, or close'
    [ -z "$OVER" ] || enter="press it in the $([ "$OVER" = files ] && echo 'file manager' || echo editor), or close"
    # Unlike the other lists, this one is there to type in
    number=$(DOTS_OVER=$OVER list_with_fzf keys "${header[@]}" "${below[@]}" --input-label ' What do you want to do? ' --prompt '> ' --info inline-right --exact --tiebreak index --bind 'ctrl-u:unix-line-discard' \
        --footer " Type a word or two   ${TURN}Enter$PLAIN $enter" --preview 'bash "$DOTS_LIST" key-preview {1}' < "$WORK/key-rows") || return 0
    [ -n "${1:-}$OVER" ] || return 0
    IFS=$'\x1f' read -r place key what _ does _ _ _ press < <(sed -n "${number%%$'\t'*}{s/\t/\x1f/g; p}" "$WORK/all-keys")
    if [ -n "${1:-}" ]; then [ "$place" != command ] || (umask 077 && printf '%s' "$key" > "$1"); return; fi
    [ "$place" = "$OVER" ] && [ "$press" = yes ] || return 0
    said=busy
    if [ "$OVER" = editor ]; then said=$(press_in_editor "$does")
    elif [ ! -e "$WORK/keys/typing" ]; then press_in_files "$key" && said=pressed; fi
    [ "$said" != pressed ] || return 0
    case $said in
        missing) line="That key does nothing in this file, so it was not pressed:" ;;
        unasked) line="The editor could not be asked whether it is ready, so press it yourself:" ;;
        *) line="$([ "$OVER" = files ] && echo 'The file manager' || echo 'The editor') is in the middle of something, so press it yourself:" ;;
    esac
    printf '\n  %s\n\n      %s   %s\n\n  Any key closes this. ' "$line" "$TURN$key$PLAIN" "$what"
    read -rsn 1 < /dev/tty
}
# The program behind the list, into OVER, and its pane. The last part of TMUX is the session that the
# list opened in. Another window can be in another one.
find_what_is_open() {
    local program
    IFS=' ' read -r PANE program < <(tmux display-message -p -t "\$${TMUX##*,}:" '#{pane_id} #{pane_current_command}' 2>/dev/null)
    [[ $PANE =~ ^%[0-9]+$ ]] || return 0
    case $program in
        nvim) OVER=editor ;;
        spf)
            # An editor can be open inside it. Neovim gets its own keys then, and any other gets none.
            look_in_the_pane
            if [ ${#EDITORS[@]} != 0 ]; then OVER=editor; elif [ $INSIDE_FILES = no ]; then OVER=files; fi
            ;;
    esac
}
# What runs in the pane. Each editor by its number into EDITORS, and with the parts of it that have no
# window into EDITOR_PARTS, but none that was put aside with Ctrl-Z. INSIDE_FILES is yes when the file manager gave the terminal to a program.
look_in_the_pane() {
    local pid kind input
    EDITORS=() EDITOR_PARTS=() INSIDE_FILES=no
    while read -r pid kind; do
        case $kind in
            editor) EDITORS+=("$pid") EDITOR_PARTS+=("$pid") ;;
            part) EDITOR_PARTS+=("$pid") ;;
            # What works for it unseen, such as for a preview, does not read from the terminal
            inside) input=$(readlink "/proc/$pid/fd/0") && [[ $input == /dev/pts/* || $input == /dev/tty* ]] && INSIDE_FILES=yes ;;
        esac
    done < <(ps -eo pid=,ppid=,stat=,comm= | awk -v top="$(tmux display-message -p -t "$PANE" '#{pane_pid}')" '
        { parent[$1] = $2; aside[$1] = $3 ~ /^T/; name[$1] = $4 }
        END {
            for (pid in parent) {
                files = 0; put_aside = aside[pid]
                for (up = pid; up != top && up in parent && up > 1; up = parent[up]) if (up != pid) { if (name[up] == "spf") files = 1; if (aside[up]) put_aside = 1 }
                if (up != top || put_aside) continue
                if (name[pid] == "nvim") print pid, name[parent[pid]] == "nvim" ? "part" : "editor"
                else if (files || pid != top && name[top] == "spf") print pid, "inside"
            }
        }')
}
# superfile cannot be asked whether a name or a word is being typed, but it draws the cursor then, as a
# letter with its colours turned round, which blinks. That is a 7 among the single numbers that tmux
# writes first, and not one in a colour. Looked at while the list is made.
watch_for_typing() {
    local round
    for round in 1 2 3 4 5 6 7; do
        [ $round = 1 ] || sleep 0.12
        ! tmux capture-pane -e -p -t "$PANE" | grep -qE $'\e''\[([0-9];)*7(;[0-9;]*)?m' || { : > "$WORK/keys/typing"; return; }
    done
}
# The editor is asked itself, since only it knows whether a key would be typed into a text. Says
# pressed, missing, busy, or unasked when it cannot be reached or does not answer.
press_in_editor() { # the key, as Neovim writes it
    local socket pid quoted said=''
    local -a sockets=()
    look_in_the_pane
    # With one inside the other, it cannot be told which of them is in use
    [ ${#EDITORS[@]} = 1 ] || { echo unasked; return; }
    while IFS= read -r socket; do
        pid=${socket##*/nvim.} pid=${pid%%.*}
        [[ " ${EDITOR_PARTS[*]} " != *" $pid "* ]] || sockets+=("$socket")
    done < <(find "${XDG_RUNTIME_DIR:-/none}" "${TMPDIR:-/tmp}"/nvim.*/ -maxdepth 2 -type s -user "$UID" -name 'nvim.*' 2>/dev/null)
    [ ${#sockets[@]} = 1 ] || { echo unasked; return; }
    quoted=${KEY_WORDS//"'"/"''"}/press.lua
    said=$(timeout 3 nvim --headless --server "${sockets[0]}" --remote-expr "luaeval('dofile(_A[1])(_A[2])', ['$quoted', '${1//"'"/"''"}'])" 2>/dev/null)
    echo "${said:-unasked}"
}
press_in_files() { # the key, as the list has it
    local key=${1%%, *} name=''
    # As tmux writes it
    while [[ $key =~ ^(Ctrl|Alt|Shift)-(.+)$ ]]; do
        case ${BASH_REMATCH[1]} in Ctrl) name+=C- ;; Alt) name+=M- ;; Shift) name+=S- ;; esac
        key=${BASH_REMATCH[2]}
    done
    case $key in PageUp) key=PPage ;; PageDown) key=NPage ;; Backspace) key=BSpace ;; Delete) key=DC ;; esac
    if [ -n "$name" ]; then [ ${#key} != 1 ] || key=${key,,}; tmux send-keys -t "$PANE" "$name$key"
    elif [ ${#key} = 1 ]; then tmux send-keys -t "$PANE" -H "$(printf %x "'$key")"
    else tmux send-keys -t "$PANE" "$key"; fi
}
collect_keys() {
    local place
    mkdir -p "$WORK/keys" && : > "$WORK/keys/tmux-was" && : > "$WORK/keys/shell-was" && : > "$WORK/keys/editor-icons" && : > "$WORK/keys/notes" || no_room
    ask_the_shell > "$WORK/keys/from-zsh" 2>/dev/null 8<&- &
    KEY_JOBS=($!)
    for place in tmux editor files; do
        "keys_of_$place" > "$WORK/keys/$place" 2>/dev/null 8<&- &
        KEY_JOBS+=($!)
    done
    if [ "$OVER" = files ]; then
        watch_for_typing 8<&- &
        KEY_JOBS+=($!)
    fi
    wait
    KEY_JOBS=()
    for place in shell commands; do "keys_of_$place" > "$WORK/keys/$place" 2>/dev/null; done
    for place in zsh:shell tmux:tmux nvim:editor; do
        [ -s "$WORK/keys/${place#*:}" ] || ! command -v "${place%:*}" >/dev/null || { [ "$place" = nvim:editor ] && ! has_the_editor; } || echo "${place%:*} did not answer, so its keys are not here" >> "$WORK/keys/notes"
    done
    # Those of the program that is open come first, and then the owner's own
    cat "$WORK/keys"/{shell,commands,tmux,editor,files} | readable | awk -F '\t' -v over="$OVER" '{ print (over != "" && $1 == over ? 0 : 1) "\t" ($4 == "no" ? 1 : 0) "\t" $0 }' |
        sort -s -t $'\t' -k 1,1 -k 2,2 | cut -f 3- > "$WORK/keys/all"
    desktop_keys | readable > "$WORK/keys/desktop"
    what_else_it_did "$WORK/keys/desktop" "$KEY_WORDS/words" "$WORK/keys/tmux-was" "$WORK/keys/shell-was" "$KEY_WORDS/press" "$WORK/keys/all" > "$WORK/all-keys"
}
# When it is stopped halfway. The tmux that was started for its keys is out of sight, and would stay.
KEY_JOBS=()
# A process and all that it started, asked before any of it ends, since what is left is nobody's then
family_of() {
    local child
    echo "$1"
    for child in $(pgrep -P "$1"); do family_of "$child"; done
}
stop_keys() {
    local job socket
    # shellcheck disable=SC2046 # numbers
    for job in "${KEY_JOBS[@]}"; do kill $(family_of "$job"); done 2>/dev/null
    [ ${#KEY_JOBS[@]} = 0 ] || wait "${KEY_JOBS[@]}" 2>/dev/null
    for socket in "$WORK"/keys/*.sock; do [ ! -S "$socket" ] || tmux -S "$socket" kill-server; done 2>/dev/null
}
# Adds what a key did before the setup or the owner gave it something else, and what the desktop does
what_else_it_did() {
    awk -F '\t' '
        FILENAME == ARGV[1] { desktop[$1] = $2; next }
        FILENAME == ARGV[2] { if ($1 == "taken") was[$2] = $3; next }
        FILENAME == ARGV[3] { was["tmux " $1] = $2; next }
        FILENAME == ARGV[5] { line = $0; if (line !~ /^#/) pressed[line] = 1; next }
        FILENAME == ARGV[4] { n = split($1, each, ", "); for (i = 1; i <= n; i++) was["shell " each[i]] = $2; next }
        {
            taken = first = before = ""
            n = split($2, each, ", ")
            for (i = 1; i <= n && $1 != "command" && $1 != "files"; i++) {
                parts = split(tolower(each[i]), chord, " ")
                if ($1 == "tmux" && parts > 1 && chord[2] !~ /^\(/) { if (chord[1] in desktop) first = desktop[chord[1]]; chord[1] = chord[2] }
                if (chord[1] in desktop) taken = desktop[chord[1]]
                if (($4 == "yes" || $1 == "editor") && $1 " " each[i] in was && was[$1 " " each[i]] != $3) before = was[$1 " " each[i]]
            }
            # None that is for typing or marking, or that this machine gave something else to do
            press = ($1 " " $5) in pressed && $2 !~ /\((selection|typing|terminal)\)$/ && $4 != "here" ? "yes" : "no"
            # Said by the editor for a key of this machine only, and from here on it is yes like the others
            if ($4 == "here") sub(/\there\t/, "\tyes\t")
            print $0 "\t" before "\t" taken "\t" first "\t" press
        }' "$@"
}
# The shortcuts of KDE, which gets each key before a terminal does. Only for the machine with the
# screen. A program that KDE starts has its keys in a file of its own, until the owner changes them.
desktop_keys() {
    local file=${XDG_CONFIG_HOME:-$HOME/.config}/kglobalshortcutsrc
    [ -r "$file" ] && [ -z "${SSH_CONNECTION:-}" ] || return 0
    # The files of those programs come after it, and none twice
    # shellcheck disable=SC2046 # none of them has a space
    awk "$KEY_NAME"'
        FNR == 1 { own = FILENAME == ARGV[1]; name = FILENAME; sub(/.*\//, "", name); if (!own) { service = 1; group = name; skip = name in seen } }
        /^\[/ { if (own) { service = /^\[services\]/; group = $0; sub(/^\[services\]\[/, "", group); sub(/\]$/, "", group); if (service) seen[group] = 1 } next }
        !own && (skip || !/^X-KDE-Shortcuts=/) { next }
        own && (/^_k_/ || !/=/) { next }
        {
            name = $0; sub(/=.*/, "", name)
            keys = substr($0, length(name) + 2)
            if (!own) gsub(/,/, "\\t", keys)
            if (service) { words = group; sub(/\.desktop$/, "", words); sub(/^org\.kde\./, "", words) }
            else {
                words = keys; sub(/^([^,\\]|\\.)*,([^,\\]|\\.)*,/, "", words); if (words == "") words = name
                if (keys ~ /^,/) next
                if (match(keys, /[^\\],/)) keys = substr(keys, 1, RSTART)
            }
            n = split(keys, each, /\\t/)
            for (i = 1; i <= n; i++) if (each[i] ~ /^(Alt|Ctrl|F[0-9])/) print tolower(key_name(tolower(each[i]))) "\t" words # KDE writes each letter as a capital
        }' "$file" $([ ! -d "${SYSTEM:-}/usr/share/kglobalaccel" ] || find "${SYSTEM:-}/usr/share/kglobalaccel" -name '*.desktop')
}

# The shell is asked once, for its keys and its short commands. The empty line is for a config that
# prints something without a line end.
ask_the_shell() {
    command -v zsh >/dev/null || return 0
    # shellcheck disable=SC2016 # for zsh
    TMUX=none DOTS_NO_MARKS=yes setsid --wait timeout 5 zsh -ic 'print; print +keys; bindkey; print +plain; zsh -f -c "bindkey -e; bindkey"; print +aliases; for name in ${(ko)aliases}; do print -r -- "$name"$'"'\t'"'"${aliases[$name]//[$'"'\n\t'"']/ }"; done; print +end' < /dev/null
}
# zsh says each key as it is sent, such as ^[c for Alt-c. A key that does something else in a zsh
# without any settings is one of the setup or the owner.
keys_of_shell() {
    awk -v words="$KEY_WORDS/words" "$KEY_NAME"'
        function nice(key, one) {
            if (key in named) return named[key]
            if (key ~ /^\^\[./) { one = nice(substr(key, 3)); return one == "" ? "" : key_name("Alt-" one) }
            if (key ~ /^\^X./) { one = nice(substr(key, 3)); return one == "" ? "" : "Ctrl-X " one }
            if (key ~ /^\^.$/) return "Ctrl-" substr(key, 2)
            return length(key) == 1 ? (key == " " ? "Space" : key) : ""
        }
        BEGIN {
            while ((getline line < words) > 0) { split(line, w, "\t"); if (w[1] == "shell") says[w[2]] = w[3] }
            n = split("^[ Escape ^[[A Up ^[OA Up ^[[B Down ^[OB Down ^[[C Right ^[OC Right ^[[D Left ^[OD Left ^[[H Home ^[OH Home ^[[1~ Home ^[[F End ^[OF End ^[[4~ End ^[[3~ Delete ^[[5~ PageUp ^[[6~ PageDown ^[[1;5C Ctrl-Right ^[[1;5D Ctrl-Left ^[[3;5~ Ctrl-Delete ^[[Z Shift-Tab ^I Tab ^_ Ctrl-/ ^@ Ctrl-Space ^? Backspace ^H Backspace ^M Enter ^J Ctrl-J", part, " ")
            for (i = 1; i < n; i += 2) named[part[i]] = part[i + 1]
        }
        /^\+/ { part_of = $0; next }
        part_of != "+keys" && part_of != "+plain" { next }
        {
            if (!match($0, /^"([^"\\]|\\.)*"/)) next
            sent = substr($0, 1, RLENGTH); what = substr($0, RLENGTH + 2)
            if (what ~ /^-|^"[^"]*"-/) next
            if (part_of == "+plain") { plain[sent] = what; next }
            if (what ~ /^_/ || what in says && says[what] == "-") next
            # Its quotes and backslashes are how zsh writes it, and no part of the key
            key = substr(sent, 2, length(sent) - 2); gsub(/\\\\/, "\001", key); gsub(/\\/, "", key); gsub(/\001/, "\\", key)
            key = nice(key); if (key == "" || length(key) == 1) next
            if (!(what in count)) order[++all] = what
            keys[what, ++count[what]] = key; as_sent[what, count[what]] = sent; has[what, key] = 1
        }
        END {
            for (i = 1; i <= all; i++) {
                what = order[i]; list = mine = was = ""; split("", listed)
                for (k = 1; k <= count[what]; k++) {
                    key = keys[what, k]
                    # The capital is a key of its own only when it does something else
                    small = key; sub(/Alt-Shift-/, "Alt-", small)
                    if (small != key && (what, "Alt-" tolower(substr(small, 5))) in has || key ~ /^Ctrl-X [A-Z]$/ && (what, "Ctrl-X " tolower(substr(key, 8))) in has) continue
                    before = plain[as_sent[what, k]]
                    if (before != what) { mine = "yes"; if (was == "" && before in says && says[before] != "-") was = says[before] }
                    if (key in listed) continue
                    listed[key] = 1; list = list (list == "" ? "" : ", ") key
                }
                if (list == "") continue
                text = what in says ? says[what] : what
                if (what ~ /^"/) { text = what; gsub(/^"|"$/, "", text); run = text ~ /\^[JM]$/; gsub(/\^[A-Z]/, "", text); gsub(/^ +| +$/, "", text); text = "Types " text (run ? ", and runs it" : "") }
                print "shell\t" list "\t" text "\t" (mine == "" ? "no" : mine) "\t" what
                if (was != "" && was != text) print list "\t" was > was_file
            }
        }' was_file="$WORK/keys/shell-was" "$WORK/keys/from-zsh"
}
# Aliases, and the commands of dots and git. Words for an alias stand behind it, after a #. The files
# are read in the order of the shell, since a later alias of the same name is another one.
keys_of_commands() {
    local -A aliases=()
    local line name
    local -a files=()
    for name in ~/.config/dotfiles/local/zsh-early.zsh ~/.config/zsh/pieces/*.zsh ~/.config/dotfiles/local/zsh.zsh; do [ ! -r "$name" ] || files+=("$name"); done
    [ ${#files[@]} = 0 ] || awk '
        !/^[ \t]*alias [^ =]+=/ { next }
        {
            name = $0; sub(/^[ \t]*alias /, "", name); sub(/=.*/, "", name)
            quote = ""; at = 0
            for (i = 1; i <= length($0); i++) {
                sign = substr($0, i, 1)
                if (quote == "" && sign == "\\") i++
                else if (quote == "\"" && sign == "\\") i++
                else if (quote != "") { if (sign == quote) quote = "" }
                else if (sign == "\"" || sign == "\x27") quote = sign
                else if (sign == ";" ) break
                else if (sign == "#" && substr($0, i - 1, 1) ~ /[ \t]/) { at = i; break }
            }
            text = at ? substr($0, at + 1) : ""; gsub(/^[ \t]+|[ \t]+$/, "", text); gsub(/\t/, " ", text)
            says[name] = text
        }
        END { for (name in says) print name "\t" says[name] }' "${files[@]}" > "$WORK/keys/alias-words"
    [ -e "$WORK/keys/alias-words" ] || : > "$WORK/keys/alias-words"
    sed -n '/^+aliases$/,/^+end$/{/^+/!p}' "$WORK/keys/from-zsh" |
        awk -F '\t' 'FILENAME == ARGV[1] { says[$1] = $2; ours[$1] = 1; next }
            $1 ~ /^[0-9]$/ || length($2) > 200 { next }
            { print "command\t" $1 "\t" (says[$1] != "" ? says[$1] : "Runs " $2) "\t" ($1 in ours ? "yes" : "no") "\t" $2 }' "$WORK/keys/alias-words" -
    # A folder can bring its own, so one with a line break in it, or a name that git does not allow, is
    # not to pass for another
    while IFS= read -rd '' line; do
        [[ $line == *$'\n'* ]] || continue
        name=${line%%$'\n'*} line=${line#*$'\n'}
        # alias.co, or alias.co.command as newer versions of git write it
        name=${name#alias.} name=${name%.command} line=${line//[$'\n\t']/ }
        [[ $name =~ ^[A-Za-z0-9][A-Za-z0-9-]*$ ]] || continue
        [[ $line == !* ]] && line=${line#!} || line="git $line"
        # The last one is the one that git runs
        aliases[$name]=$line
    done < <(git config -z --get-regexp '^alias\.')
    while IFS= read -r name; do
        [ -z "$name" ] || printf 'command\tgit %s\tRuns %s\tyes\t%s\n' "$name" "${aliases[$name]}" "${aliases[$name]}"
    done < <(printf '%s\n' "${!aliases[@]}" | sort)
    # What dots says of itself
    awk '/^  [a-z]/ { if (name) print out(); name = $1; rest = substr($0, 17) ; next } /^                / { rest = rest " " substr($0, 17); next } /^[^ ]/ { if (name) print out(); name = "" }
        function out() { sub(/[.:] .*/, "", rest); return "command\tdots " name "\t" rest "\tyes\tdots " name }' < <(usage)
}
# The key that all those of tmux begin with, as the files say it, for dots check, which starts none
prefix_in_files() {
    cat ~/.config/tmux/tmux.conf "$LOCAL/tmux.conf" 2>/dev/null | sed -nE 's/^[[:space:]]*set(-option)?[[:space:]]+-g[[:space:]]+prefix[[:space:]]+([^[:space:]]+).*/\2/p' |
        tail -n 1 | tr -d "\"'" | awk "$KEY_NAME"'{ sub(/^\\/, ""); print key_name($0) }'
}
# The tmux that runs already knows the most. Without one, a server that ends right away, on a socket
# of its own. It gets the add-ons too, but never the one that brings back saved sessions.
keys_of_tmux() {
    # None of it may keep the list waiting, such as an add-on that hangs. A shell in the hidden ones
    # would start for nothing, and count as one that failed when it is ended halfway.
    local -a tmux=(timeout 3 tmux) plain=(timeout 3 tmux -S "$WORK/keys/plain.sock" -f /dev/null)
    local prefix table mode server family running=yes
    command -v tmux >/dev/null || return 0
    if ! "${tmux[@]}" has-session 2>/dev/null; then
        running=no tmux=(timeout 3 tmux -S "$WORK/keys/own.sock" -f /dev/null)
        DOTS_KEYS=yes "${tmux[@]}" new-session -d 'exec sleep 60'
        "${tmux[@]}" source-file ~/.config/tmux/tmux.conf || [ $? != 124 ] || echo "An add-on of tmux takes too long to start, so some keys of tmux are not here" >> "$WORK/keys/notes"
    fi
    # Over SSH a session has another first key than the rest
    if [ $running = yes ] && [ -n "${TMUX:-}" ]; then prefix=$("${tmux[@]}" show -Av prefix)
    else
        [ -z "${SSH_CONNECTION:-}" ] || prefix=$("${tmux[@]}" show -gqv @ssh_prefix)
        [ -n "${prefix:-}" ] || prefix=$("${tmux[@]}" show -gv prefix)
    fi
    mode=copy-mode; [ "$("${tmux[@]}" show -gwv mode-keys)" != vi ] || mode=copy-mode-vi
    "${plain[@]}" new-session -d 'exec sleep 60'
    for table in prefix root $mode; do
        "${tmux[@]}" list-keys -T $table | sed 's/^/here\t/'
        "${plain[@]}" list-keys -T $table | sed 's/^/plain\t/'
        "${tmux[@]}" list-keys -N -P '' -T $table | sed "s/^ */note\t$table\t/"
        "${plain[@]}" list-keys -N -P '' -T $table | sed "s/^ */plain-note\t$table\t/"
    done > "$WORK/keys/tmux-said"
    "${plain[@]}" kill-server
    # By its number too, since it waits for an add-on that hangs
    if [ $running = no ]; then
        server=$("${tmux[@]}" display-message -p '#{pid}')
        [[ ! $server =~ ^[0-9]+$ ]] || family=$(family_of "$server")
        "${tmux[@]}" kill-server
        # shellcheck disable=SC2046 # numbers
        [[ ! $server =~ ^[0-9]+$ ]] || kill -KILL $family
    fi
    awk -F '\t' -v prefix="$prefix" -v words="$KEY_WORDS/words" -v was="$WORK/keys/tmux-was" "$KEY_NAME"'
        function nice(key) { gsub(/^\\/, "", key); if (key ~ /^".*"$/) key = substr(key, 2, length(key) - 2); return key_name(key) }
        function shown(table, key) { return table == "prefix" ? nice(prefix) " " nice(key) : nice(key) (table == "root" ? "" : " (copying)") }
        BEGIN { while ((getline line < words) > 0) { split(line, w, "\t"); if (w[1] == "tmux") says[w[2]] = w[3]; if (w[1] == "tmux-note") better[w[2]] = w[3] } }
        $1 ~ /note/ {
            text = $3; key = text; sub(/ .*/, "", key); sub(/^[^ ]+ +/, "", text); if (text in better) text = better[text]
            if ($1 == "note") note[$2, key] = text; else print shown($2, key) "\t" text > was
            next
        }
        {
            line = $2; for (i = 3; i <= NF; i++) line = line " " $i
            sub(/^bind-key +(-r +)?-T +/, "", line); table = line; sub(/ .*/, "", table); sub(/^[^ ]+ +/, "", line)
            key = line; sub(/ .*/, "", key); sub(/^[^ ]+ +/, "", line)
            if (key ~ /Mouse|Wheel|Click|Drag/) next
            if ($1 == "plain") plain[table, key] = line; else { at[++n] = table; which[n] = key; does[n] = line }
        }
        END {
            for (i = 1; i <= n; i++) {
                bare = which[i]; gsub(/^\\/, "", bare)
                text = (at[i], bare) in note ? note[at[i], bare] : ((at[i], which[i]) in note ? note[at[i], which[i]] : "")
                mine = plain[at[i], which[i]] != does[i]
                if (text == "") { long = 0; for (part in says) if (index(does[i], part) && length(part) > long) { long = length(part); text = says[part] } }
                # Of the many keys for copying, the ones with words
                if (text == "") { if (!mine && at[i] != "prefix") continue; text = "Runs " does[i] }
                print "tmux\t" shown(at[i], which[i]) "\t" text "\t" (mine ? "yes" : "no") "\t" does[i]
            }
        }' "$WORK/keys/tmux-said"
}
has_the_editor() { [ -r ~/.config/nvim/lua/config/menu.lua ]; }
keys_of_editor() {
    command -v nvim >/dev/null && has_the_editor || return 0
    # In an empty folder, since a program looks around where it is started
    (cd "$WORK/keys" && setsid --wait timeout 10 nvim --headless -c "luafile $KEY_WORDS/editor.lua" -c "qa!" < /dev/null) > "$WORK/keys/from-nvim"
    ! grep -qx '+note' "$WORK/keys/from-nvim" || echo "Some keys of the editor are missing. To see why: dots check" >> "$WORK/keys/notes"
    sed -n 's/^+icon\t//p' "$WORK/keys/from-nvim" > "$WORK/keys/editor-icons"
    sed -n 's/^+key\t//p' "$WORK/keys/from-nvim" | awk -F '\t' "$KEY_NAME"'
        function nice(key, out, part) {
            while (match(key, /<[^<> ]+>|./)) {
                part = substr(key, 1, RLENGTH); key = substr(key, RLENGTH + 1)
                if (part ~ /^<.*>$/) { sub(/^</, "", part); sub(/>$/, "", part); part = key_name(part) }
                out = out (out == "" ? "" : " ") part
            }
            return out
        }
        { print "editor\t" nice($2) ($1 == "" ? "" : " (" $1 ")") "\t" $3 "\t" $4 "\t" $2 }'
}
keys_of_files() {
    [ -r ~/.config/superfile/hotkeys.toml ] || return 0
    awk -v words="$KEY_WORDS/words" "$KEY_NAME"'
        BEGIN { while ((getline line < words) > 0) { split(line, w, "\t"); if (w[1] == "files") says[w[2]] = w[3] } }
        /^[a-z_]+ *=/ {
            name = $1; if (name in says && says[name] == "-") next
            line = $0; keys = ""
            while (match(line, /\x27[^\x27]+\x27/)) { key = substr(line, RSTART + 1, RLENGTH - 2); line = substr(line, RSTART + RLENGTH); keys = keys (keys == "" ? "" : ", ") key_name(key) }
            if (keys != "") { what = name in says ? says[name] : name; gsub(/_/, " ", what); print "files\t" keys "\t" what "\tno\t" name }
        }' ~/.config/superfile/hotkeys.toml
}

key_rows() {
    local kind name
    # In the order of the list, since the first words that fit count
    : > "$WORK/keys/icons"
    [ ${#ICON_OF[@]} = 0 ] || while read -r kind name _; do printf '%s\t%s\t%s\n' "$kind" "$name" "${ICON_OF[$kind $name]}"; done < <(grep -E '^(words|ends) ' "${BASH_SOURCE[0]%/*}/icons") > "$WORK/keys/icons"
    for name in shell command tmux editor files; do icon place $name; printf 'place\t%s\t%s\n' "$name" "$ICON"; done >> "$WORK/keys/icons"
    awk -F '\t' -v plain="${1:-}" -v on="$TURN" -v bold="$BOLD" -v faint="$FAINT" -v warn="$WARN" -v off="$PLAIN" '
        BEGIN { split("shell Shell command Command tmux tmux editor Editor files Files", part, " "); for (i = 1; i < 10; i += 2) name[part[i]] = part[i + 1] }
        # An icon for what a key does: the one of the editor'"'"'s own menu, or the one that its words ask for
        function by_words(text, i) {
            text = " " tolower(text) " "; gsub(/[^a-z-]+/, " ", text)
            for (i = 1; i <= n; i++) if (ends[i] ? index(text, " " look[i] " ") == 1 || substr(text, length(text) - length(look[i]) - 1) == " " look[i] " " : index(text, " " look[i] " ") || index(text, " " look[i] "s ") || index(text, " " look[i] "es ")) return sign[i]
            return " "
        }
        FILENAME == ARGV[1] { if ($1 == "place") of_place[$2] = $3; else { look[++n] = $2; gsub(/_/, " ", look[n]); gsub(/,/, "", look[n]); sign[n] = $3; ends[n] = $1 == "ends" } next }
        FILENAME == ARGV[2] { of_key[$1] = $2; next }
        plain != "" { printf "%-8s %-24s %s\n", name[$1], $2, $3; next }
        {
            icon = n ? ($1 == "editor" && $5 in of_key ? "\033[36m" of_key[$5] off : by_words($3)) " " : ""
            printf "%d\t-\t%s%s%-8s%s\t%s%-22s%s\t%s%s%s%s\n", FNR, of_place[$1], faint, name[$1], off, $4 == "yes" ? on : "", $2, off, icon, $4 == "yes" ? bold : "", $3 ($7 == "" ? "" : off warn "   the desktop takes this key"), off
        }' "$WORK/keys/icons" "$WORK/keys/editor-icons" "$WORK/all-keys"
}
key_preview() { # its number
    local place key what ours does before taken first press
    # A tab is white space, of which read takes several as one
    IFS=$'\x1f' read -r place key what ours does before taken first press < <(sed -n "$1{s/\t/\x1f/g; p}" "$WORK/all-keys")
    printf '%s%s%s   %s\n\n' "$TURN$BOLD" "$key" "$PLAIN" "$what"
    case $place in shell) echo "At the prompt of the shell." ;; command) echo "Typed at the prompt." ;; tmux)
            case $key in
                *' (copying)') echo "In tmux while copying, which begins with its first key and then [." ;;
                *' '*) echo "Anywhere in tmux: the first key, let go, then the second." ;;
                *) echo "Anywhere in tmux, by itself." ;;
            esac
            ;; editor) echo "In the editor." ;; files) echo "In the file manager." ;; esac
    if [ -n "${DOTS_OVER:-}" ] && [ "$place" = "$DOTS_OVER" ]; then
        if [ "$press" = yes ]; then echo "Enter presses it for you."; else echo "To press yourself. The list only presses keys that show something or go somewhere."; fi
    fi
    [ -n "$taken" ] || taken=$first
    [ -z "$taken" ] || printf '%sThe desktop takes this key for: %s%s\n  To free it: System Settings, Shortcuts, and search for that name\n' "$WARN" "$taken" "$PLAIN"
    [ -z "$before" ] || printf 'In place of: %s\n' "$before"
    printf '%s%s%s\n' "$FAINT" "$does" "$PLAIN"
}
