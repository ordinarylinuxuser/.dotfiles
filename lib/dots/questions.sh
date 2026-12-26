# What dots asks and shows before it changes anything: about one file, and the last question.
# Read by bin/dots.
# shellcheck shell=bash

# Asks about one file that is in the way or was changed here. Prints take, keep, take-all,
# keep-all, or stop.
ask_about() {
    local path=$1 why=$2 answer
    while true; do
        forget_typed
        printf '%s %s\n  d see the difference, t take the shared one and save mine, k keep mine,\n  T take for all left, K keep for all left, q stop: ' "$BOLD$(clean "$path")$PLAIN" "$why" > /dev/tty
        read_answer || answer=q
        case $answer in
            d) show_diffs "$path" 2>&1 | readable | in_colour | in_pages ;;
            t) echo take; return ;;
            k) echo keep; return ;;
            T) echo take-all; return ;;
            K) echo keep-all; return ;;
            q) echo stop; return ;;
        esac
    done
}

# The last question. Only a typed y or yes goes ahead, so that no key pressed too early, and no
# text pasted by accident, can say it. That is also why it is not a list to choose from.
typed_yes() { # the question, what shows it all in short, and what lists every file
    local answer
    while true; do
        "$2"
        forget_typed
        printf '%s%s Go ahead?%s   %sy%s yes   %sl%s list all   %sEnter%s stops: ' "$BOLD" "$1" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" "$TURN" "$PLAIN" > /dev/tty
        read_answer || return 1
        case $answer in
            l) "$3" | in_pages ;;
            [yY] | [yY][eE][sS]) return 0 ;;
            *) return 1 ;;
        esac
    done
}
ask_to_go_ahead() {
    local total question
    total=$(($(count add) + $(count update) + $(count take) + $(count remove) + $(count tidy) + $(count both)))
    case $total in
        0) if [ -s "$WORK/changing-scripts" ] || [ -s "$WORK/going-scripts" ]; then question="Only scripts in the clone change."
            elif [ -s "$WORK/addons-off" ]; then question="$(plural "$(count addons-off)" add-on) to fetch."
            elif [ -n "$NEWEST" ]; then question="No file here changes, only the setup itself."; else question="Only the choice of pieces changes."; fi ;;
        1) question="1 file to change." ;;
        *) question="$total files to change." ;;
    esac
    typed_yes "$question" say_check say_every_file
}
say_every_file() {
    say_list "Will be added:" "$WORK/add"
    say_list "Will be updated:" "$WORK/update"
    say_list "Will be replaced, with yours saved first:" "$WORK/take"
    say_list "Will get what is new in it, and keep your own changes:" "$WORK/both"
    say_list "Will be removed:" "$WORK/remove"
    say_list "Will be removed, with yours saved first:" "$WORK/tidy"
    [ ! -f "$WORK/changing-scripts" ] || say_list "Will change in the clone:" "$WORK/changing-scripts"
    say_list "Will be gone from the clone:" "$WORK/going-scripts"
    say_list "Stays as it is:" "$WORK/leave"
    say_list "Add-ons to fetch, each at its version:" "$WORK/addons-off"
}

# What the yes is for. The files that are the owner's now are named, as far as they fit.
say_check() {
    printf '\n%s\n\n' "$(list_steps ${#STEPS[@]})"
    say_stopped
    [ -z "$NEWEST" ] || printf '  %s★ %s%s new in the shared setup\n\n' "$TURN" "$(count news)" "$PLAIN"
    [ -z "$TURNED_ON" ] || printf '  %sPieces on %s%s\n' "$BOLD" "$PLAIN" "$TURNED_ON"
    [ -z "$TURNED_OFF" ] || printf '  %sPieces off%s%s\n' "$BOLD" "$PLAIN" "$TURNED_OFF"
    [ -z "$TURNED_ON$TURNED_OFF" ] || echo
    say_list "$WARN!$PLAIN$BOLD Pieces that need another one:" "$WORK/unmet"
    say_part "$GOOD+" add "new"
    say_part "$PLACE~" update "updated"
    say_part "$WARN!" take "replaced by the shared one" names
    say_part "$GOES✗" remove "not part of your setup any more, removed" names
    say_part "$GOES✗" tidy "old, removed" names
    say_part "$TURN●" leave "kept as yours" names
    say_part "$TURN●" both "with what is new in it, and your own changes too" names
    say_part "$TURN●" lost "raised here and on another machine, so the shared version counts" names
    say_part "$TURN●" used "taken out of the setup, but a job here uses it, so kept" names
    [ ! -f "$WORK/changing-scripts" ] || say_part "$PLACE~" changing-scripts "changed in the clone, where ~/scripts and jobs find them" names
    say_part "$GOES✗" going-scripts "not in the new version, and no job here was found that uses it" names
    say_closed_jobs
    say_part "$TURN●" old-left "old, and left where they are" names
    [ ! -s "$WORK/addons-off" ] || printf '  %s⇣%s %s to fetch from the web, each at the version of the shared setup\n\n' "$TURN" "$PLAIN" "$(plural "$(count addons-off)" add-on)"
    ! grep -q '^nvim|.*|\(missing\|other\)$' "$WORK/addons" || printf '    With those of the editor comes what it needs to show colours, which is built here\n\n'
    [ ! -s "$WORK/unanswered" ] || printf '  %s?%s %s of these had no answer\n\n' "$WARN" "$PLAIN" "$(count unanswered)"
    ! pretty || say_list "Old files that stay, since they may still be read:" "$WORK/old-read"
    [ ! -s "$WORK/take" ] && [ ! -s "$WORK/remove" ] && [ ! -s "$WORK/tidy" ] && [ ! -s "$WORK/update" ] || printf '  What is there now is saved first, in %s\n\n' "${BACKUPS/#"$HOME"/\~}"
}
# Only when a file goes, since a job in there could use it
say_closed_jobs() {
    [ ! -s "$WORK/remove" ] && [ ! -s "$WORK/going-scripts" ] || say_part "$WARN!" closed-jobs "could not be read, and a job in there could use a file that goes" names
}
say_part() { # a sign, a list, what happens to it, and whether to name the files
    local path number=0
    [ -s "$WORK/$2" ] || return 0
    printf '  %s %s%s %s\n' "$1" "$(count "$2")" "$PLAIN" "$3"
    if [ "${4:-}" = names ]; then
        while IFS= read -r path; do
            number=$((number + 1))
            [ $number -le 8 ] || continue
            printf '      %s\n' "${path//$UNSAFE/?}"
        done < "$WORK/$2"
        [ $number -le 8 ] || printf '      and %s more, which l lists\n' $((number - 8))
    fi
    echo
}

# A list for the preview: a folder with many files is one line, and l shows them all
say_short() {
    [ -s "$2" ] || return 0
    echo "$1"
    awk -F / '
        { line[NR] = $0; group[NR] = NF > 2 ? $1 "/" $2 : $0; size[group[NR]]++ }
        END {
            for (i = 1; i <= NR; i++) {
                if (size[group[i]] <= 6) print "  " line[i]
                else if (!(group[i] in told)) { told[group[i]]; print "  " group[i] "/ (" size[group[i]] " files)" }
            }
        }' "$2" | readable || fail "cannot show what would change, so nothing was changed"
    echo
}
