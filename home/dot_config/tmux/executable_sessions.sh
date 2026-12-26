#!/bin/bash
# The list of sessions, in a popup of tmux: those that are open, those set up in sesh.toml, and folders
# that a new one can start in. It shows its keys, and can rename, end, and make sessions. sesh says what
# is set up and which folders are used often, and opens what was picked. fzf runs this file again for
# its rows and keys, with the word for each as the first argument.
#
# In $LIST, a folder of this run, are: show, which rows are wanted, and doing, what is typed right now:
# find, rename, new, end, or empty, with the numbers of the sessions that it is about in target.
#
# An open session is known by the number that tmux gives it, never by its name: a name can change while
# the list is open, and tmux reads some signs in one as a window or a pane.
# shellcheck disable=SC2016 # much here is for the shell that fzf starts
set -uo pipefail

G=$'\e[32m' Y=$'\e[33m' B=$'\e[34m' M=$'\e[35m' C=$'\e[36m' R=$'\e[31m' BOLD=$'\e[1m' DIM=$'\e[90m' O=$'\e[0m'
SHOWS=(all open folders find)
doing() { cat "$LIST/doing"; }
show() { cat "$LIST/show"; }
target() { cat "$LIST/target"; }
# A name can hold anything but these, which tmux uses to point at a window or a pane. Where tmux is given
# a new one, each # stands twice, since it runs what is in #( ).
name_is_fine() { [[ -n ${1//[[:space:]]/} && $1 != *:* && $1 != =* && $1 != -* && $1 != *[[:cntrl:]]* ]]; }
trimmed() { local text=$1; text=${text#"${text%%[![:space:]]*}"}; printf '%s' "${text%"${text##*[![:space:]]}"}"; }
# The number that a name has, or the name of a number. As text, since 7 and 07 are one number.
id_of() { tmux list-sessions -F $'#{session_id}\t#{session_name}' 2>/dev/null | WANT=$1 awk -F '\t' '($2 "") == (ENVIRON["WANT"] "") { print $1; found = 1; exit } END { exit !found }'; }
name_of() { tmux list-sessions -F $'#{session_id}\t#{session_name}' 2>/dev/null | WANT=$1 awk -F '\t' '($1 "") == (ENVIRON["WANT"] "") { print $2; found = 1; exit } END { exit !found }'; }
# Of a folder, or of the name that a session in it has, where tmux may have changed some signs
last_of() { local name=${1##*/}; printf '%s' "${name//[.:]/_}"; }
current() { tmux display-message -p '#{session_id}'; }
# Whether only shells wait in it
is_idle() {
    local shell shells
    [ -n "$1" ] && shells=$(tmux list-panes -s -t "$1:" -F '#{pane_pid}' 2>/dev/null) || return 1
    for shell in $shells; do ~/.config/tmux/pane-is-idle.sh "$shell" || return 1; done
}
# The numbers of those that may end with all empty ones: not one that somebody looks at, nor one that
# was kept on purpose, nor those that are set up
empty_ones() {
    local id name set_up
    set_up=$'\n'$(sesh list -c 2>/dev/null)$'\n'
    while IFS=$'\t' read -r id name; do
        [[ $set_up == *$'\n'"$name"$'\n'* ]] || ! is_idle "$id" || printf '%s\n' "$id"
    done < <(tmux list-sessions -F $'#{?#{||:#{session_attached},#{@keep}},,#{session_id}\t#{session_name}}' | grep .)
}
# Each row: the number of an open session, a name, or a folder, then its kind, and what is shown
rows() {
    local id name windows clients folder now wanted where
    local -A open=() at=()
    wanted=$(show)
    now=$(current)
    if [ "$wanted" = find ]; then
        { if command -v fd > /dev/null; then fd --hidden --type d --max-depth 5 --exclude .git --exclude node_modules --exclude .cache --exclude .snapshots . ~
          else find ~ -mindepth 1 -maxdepth 4 \( -name .git -o -name node_modules -o -name .cache -o -name .snapshots \) -prune -o -type d -print; fi; } 2>/dev/null |
            sed "s|^$HOME/||; s|/\$||" | while IFS= read -r name; do printf '%s\tfolder\t%s󰉋%s  %s\n' "$HOME/$name" "$C" "$O" "$name"; done
        return
    fi
    # The one from before comes first, so that Enter goes back to it, and this one last
    while IFS=$'\t' read -r _ id name windows clients folder; do
        open[$name]=1 at["$folder $(last_of "$name")"]=1
        [ "$wanted" != folders ] || continue
        where=''
        if [ "$id" = "$now" ]; then where="${Y}you are here$O  "; elif [ "$clients" != 0 ]; then where="${M}in another window$O  "; fi
        printf '%s\topen\t%s●%s  %s%-24s%s %s%s%s%s\n' "$id" "$G" "$O" "$BOLD" "$name" "$O" "$where" "$DIM" "$windows" "$O"
    done < <(tmux list-sessions -F "#{?#{||:#{==:#{session_id},$now},#{==:#{session_last_attached},}},0,#{session_last_attached}}"$'\t#{session_id}\t#{session_name}\t#{W:#{window_name}  }\t#{session_attached}\t#{session_path}' | sort -t $'\t' -k 1,1 -rn)
    [ "$wanted" != open ] || return 0
    [ "$wanted" = folders ] || while IFS= read -r name; do
        [ -n "${open[$name]-}" ] || printf '%s\tset\t%s○%s  %-24s %snot open%s\n' "$name" "$B" "$O" "$name" "$DIM" "$O"
    done < <(sesh list -c 2>/dev/null)
    while IFS= read -r name; do
        folder=${name/#\~/$HOME}
        # One that is open already is there by its name
        [ -n "${at["$folder $(last_of "$folder")"]-}" ] && [ "$wanted" = all ] || printf '%s\tfolder\t%s󰉋%s  %s\n' "$folder" "$C" "$O" "${folder/#"$HOME"/\~}"
    done < <(sesh list -z 2>/dev/null)
}

tabs() { # what is shown, for the top
    local one line='' wanted
    wanted=$(show)
    for one in "${SHOWS[@]}"; do
        case $one in all) name="All" ;; open) name="Open" ;; folders) name="Used folders" ;; find) name="Any folder" ;; esac
        if [ "$one" = "$wanted" ]; then line+="$BOLD$C$name$O    "; else line+="$DIM$name$O    "; fi
    done
    printf '%s' "$line"
}
keys() { # for the bottom, by what is being done
    k() { printf '%s%s%s %s  ' "$C" "$1" "$O" "$2"; }
    case $(doing) in
        find) k Enter open; k Ctrl-R rename; k Ctrl-X end; echo; k Ctrl-N new; k Tab "other rows"; k Esc close; echo; k Ctrl-E "end all empty ones" ;;
        rename) k Enter "give it this name"; k Esc back ;;
        new) k Enter "open it in this folder"; k Esc back ;;
        *) k "y Enter" yes; k Esc back ;;
    esac
}
# What fzf does to go to another way of typing
go() { # what is done now, the prompt, and the text to start with
    printf '%s' "$1" > "$LIST/doing"
    printf '%s' "${3:-}" > "$LIST/query"
    [ "$1" = find ] && printf 'enable-search+' || printf 'disable-search+'
    printf 'change-prompt(%s)+transform-query(cat "$LIST/query")+transform-footer("$SESSIONS" keys)+transform-header("$SESSIONS" tabs)' "$2"
}
back() { go find '> '; printf '+refresh-preview'; }
say() { printf '+change-header(%s)' "${1//[()]/}"; }
gone() { back; printf '+reload("$SESSIONS" rows)'; say "That session is gone"; }
is_yes() { [[ $1 == [yY] || $1 == [yY][eE][sS] ]]; }

# A session in a folder. Two folders can end in the same name, so then it gets more of the path.
go_to_folder() {
    local id open folder name=${1##*/} rest=${1%/*}
    while IFS=$'\t' read -r id open folder; do
        [ ! "$folder" -ef "$1" ] || [ "$(last_of "$open")" != "$(last_of "$1")" ] || { tmux switch-client -t "$id"; return; }
    done < <(tmux list-sessions -F $'#{session_id}\t#{session_name}\t#{session_path}')
    if ! id_of "$name" > /dev/null && ! id_of "${name//[.:]/_}" > /dev/null; then sesh connect --switch "$1"; return; fi
    while name=${rest##*/}/$name rest=${rest%/*}; id_of "${name//[.:]/_}" > /dev/null && [ -n "$rest" ]; do :; done
    name=${name//[.:]/_}
    id=$(tmux new-session -d -P -F '#{session_id}' -s "${name//#/##}" -c "${1//#/##}") && tmux switch-client -t "$id"
}

# While a name is typed or a question is open, the keys of the list wait
case ${1:-} in
    tab | rename | new | end) [ "$(doing)" = find ] || { printf ignore; exit; } ;;
    empty) [ "$(doing)" = find ] || { printf end-of-line; exit; } ;;
esac
case ${1:-} in
    rows) rows ;;
    tabs) tabs ;;
    keys) keys ;;
    tab) # the next, or with a second word the one before
        for number in "${!SHOWS[@]}"; do [ "${SHOWS[number]}" != "$(show)" ] || break; done
        printf '%s' "${SHOWS[(number + ${2:-1} + ${#SHOWS[@]}) % ${#SHOWS[@]}]}" > "$LIST/show"
        printf 'reload("$SESSIONS" rows)+transform-header("$SESSIONS" tabs)+first' ;;
    rename) # the first two fields of the row
        [ "${3:-}" = open ] || { printf 'bell%s' "$(say "Only an open session has a name to change")"; exit; }
        name=$(name_of "$2") || { gone; exit; }
        printf '%s' "$2" > "$LIST/target"
        go rename "New name for ${name//[()]/}: " "$name" ;;
    new) go new 'New session: ' "${2:-}" ;;
    end)
        [ "${3:-}" = open ] || { printf 'bell%s' "$(say "Only an open session can be ended")"; exit; }
        name=$(name_of "$2") || { gone; exit; }
        printf '%s' "$2" > "$LIST/target"
        if [ "$2" = "$(current)" ]; then go end 'End it? '; say "You are in $name right now"
        elif is_idle "$2"; then
            tmux kill-session -t "$2"
            printf 'reload("$SESSIONS" rows)%s' "$(say "$name is ended")"
        else go end 'End it? '; say "Something still runs in $name"; fi ;;
    empty)
        empty_ones > "$LIST/target"
        [ -s "$LIST/target" ] || { printf 'bell%s' "$(say "No other session is empty")"; exit; }
        go empty "End $(wc -l < "$LIST/target")? "
        say "Nothing runs in the ones named beside or below"
        printf '+refresh-preview' ;;
    escape) if [ "$(doing)" = find ]; then printf abort; else back; fi ;;
    enter) # what is typed, and how many rows fit it
        typed=$(trimmed "$2")
        case $(doing) in
            find)
                if [ "$3" != 0 ]; then printf accept; elif [ -n "$typed" ]; then go new 'New session: ' "$typed"; say "Nothing has that name. Enter makes a new session"; fi ;;
            rename)
                if ! name_is_fine "$typed"; then printf 'bell%s' "$(say "A name cannot be empty, begin with = or -, or have a :")"
                elif ! name_of "$(target)" > /dev/null; then gone
                elif taken=$(id_of "$typed") && [ "$taken" != "$(target)" ]; then printf 'bell%s' "$(say "There is a session with that name already")"
                elif ! tmux rename-session -t "$(target)" -- "${typed//#/##}" 2>/dev/null; then printf 'bell%s' "$(say "tmux does not take that name, or has it already")"
                else back; printf '+reload("$SESSIONS" rows)%s' "$(say "Renamed to $typed")"; fi ;;
            new)
                if ! name_is_fine "$typed"; then printf 'bell%s' "$(say "A name cannot be empty, begin with = or -, or have a :")"
                else printf '%s' "$typed" > "$LIST/made"; printf abort; fi ;;
            end)
                if ! is_yes "$typed"; then back
                elif ! name=$(name_of "$(target)"); then gone
                else tmux kill-session -t "$(target)"; back; printf '+reload("$SESSIONS" rows)%s' "$(say "$name is ended")"; fi ;;
            empty)
                if ! is_yes "$typed"; then back; else
                    # Only those that are still empty, since the question may have been open for long
                    still=$(empty_ones) left=0
                    while IFS= read -r id; do
                        if [[ $'\n'$still$'\n' == *$'\n'"$id"$'\n'* ]]; then tmux kill-session -t "$id"; elif name_of "$id" > /dev/null; then left=$((left + 1)); fi
                    done < "$LIST/target"
                    back; printf '+reload("$SESSIONS" rows)'; [ $left = 0 ] || say "Not ended, since they are in use now: $left"
                fi ;;
        esac ;;
    preview)
        if [ "$(doing)" = empty ]; then
            printf '%sThese end%s\n\n' "$BOLD" "$O"
            while IFS= read -r id; do printf '%s●%s %s\n' "$G" "$O" "$(name_of "$id")"; done < "$LIST/target"
            exit
        fi
        case ${3:-} in
            open)
                name_of "$2" > /dev/null || exit 0
                tmux list-windows -t "$2" -F "#{?window_active,$G●$O,$DIM○$O} #{window_index} #{window_name}  $DIM#{b:pane_current_path}#{?#{>:#{window_panes},1},  #{window_panes} panes,}$O"
                printf '\n'; tmux capture-pane -ep -t "$2:" ;;
            set) printf '%sSet up in ~/.config/sesh/sesh.toml%s\n\n' "$DIM" "$O"; sesh preview "$2" 2>/dev/null ;;
            folder)
                printf '%s%s%s\n' "$BOLD" "${2/#"$HOME"/\~}" "$O"
                if branch=$(git -C "$2" -c core.fsmonitor=false symbolic-ref --short HEAD 2>/dev/null); then printf '%s %s%s\n' "$R" "$branch" "$O"; fi
                echo; if command -v eza >/dev/null; then eza --icons=always --color=always --group-directories-first -- "$2"; else ls -- "$2"; fi ;;
        esac ;;
    *)
        # Without a new enough fzf, the list that sesh has itself
        if ! command -v fzf >/dev/null || ! echo x | env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_OPTS_FILE fzf --footer x --filter x >/dev/null 2>&1; then exec sesh picker; fi
        LIST=$(mktemp -d) || exit 1
        trap 'rm -rf -- "${LIST:?}"' EXIT
        export LIST SESSIONS=$0
        printf all > "$LIST/show"; printf find > "$LIST/doing"; : > "$LIST/made"
        here=$(tmux display-message -p '#{pane_current_path}')
        picked=$(rows | env -u FZF_DEFAULT_OPTS -u FZF_DEFAULT_COMMAND SHELL=/bin/bash fzf --ansi --layout reverse --style full --height 100% --border none --delimiter $'\t' --with-nth 3.. --tiebreak index --prompt '> ' --info inline-right --pointer '>' \
            --header "$(tabs)" --footer "$(keys)" --preview '"$SESSIONS" preview {s1} {2} {q}' --preview-window 'right,50%,<45(down,45%)' \
            --bind 'tab:transform("$SESSIONS" tab),btab:transform("$SESSIONS" tab -1)' \
            --bind 'ctrl-r:transform("$SESSIONS" rename {s1} {2}),f2:transform("$SESSIONS" rename {s1} {2})' \
            --bind 'ctrl-x:transform("$SESSIONS" end {s1} {2}),ctrl-n:transform("$SESSIONS" new {q}),ctrl-e:transform("$SESSIONS" empty)' \
            --bind 'enter:transform("$SESSIONS" enter {q} "$FZF_MATCH_COUNT"),esc:transform("$SESSIONS" escape)' \
            --bind 'ctrl-d:preview-half-page-down,ctrl-u:unix-line-discard')
        if [ -s "$LIST/made" ]; then
            name=$(cat "$LIST/made")
            # tmux can write a name in another way than it was typed
            id=$(id_of "$name") || id=$(tmux new-session -d -P -F '#{session_id}' -s "${name//#/##}" -c "${here//#/##}" 2>/dev/null) ||
                { tmux display-message "tmux does not take the name ${name//#/##}, or has it already"; exit; }
            tmux switch-client -t "$id"
        elif [ -n "$picked" ]; then
            IFS=$'\t' read -r name kind _ <<< "$picked"
            case $kind in open) tmux switch-client -t "$name" ;; folder) go_to_folder "$name" ;; *) sesh connect --switch "$name" ;; esac
        fi ;;
esac
