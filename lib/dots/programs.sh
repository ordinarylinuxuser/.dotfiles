# The programs the pieces need: what is there, missing, or too old, and installing after a yes.
# Read by bin/dots.
# shellcheck shell=bash

# For each piece that cannot work as it is: why, in a few words
declare -A TROUBLE

# Whether a program is there. A name with a / is a file, and commas part the places it can be in.
is_there() {
    local place places
    IFS=, read -ra places <<< "$1"
    for place in "${places[@]}"; do
        case $place in
            '~'/*) [ ! -e "$HOME/${place#'~/'}" ] || return 0 ;;
            "\$NVM_DIR"/*) [ -z "${NVM_DIR:-}" ] || [ ! -e "$NVM_DIR/${place#*/}" ] || return 0 ;;
            /*) [ ! -e "$SYSTEM$place" ] || return 0 ;;
            *) ! command -v "$place" >/dev/null || return 0 ;;
        esac
    done
    return 1
}

# Every program of every piece, as lines of the list programs: the piece, needed or useful, the
# package, where it comes from, and there, missing, old, or unsure. The version is that of the
# package, so a program that came another way counts as new enough, and unsure is one whose
# version matters while pacman cannot say it.
load_programs() {
    local name kind what text package least from state order version list='' asked=no
    local -A versions=()
    # Each line once: a machine has far more packages than the setup has files
    if command -v pacman >/dev/null; then
        asked=yes
        list=$(pacman -Q 2>/dev/null) || list=''
        while read -r package version; do [ -z "$package" ] || versions[$package]=$version; done <<< "$list"
    fi
    empty programs
    TROUBLE=()
    while IFS='|' read -r name kind what text; do
        # A package, then the oldest version that works, then where it is from: sesh-bin >= 2.0 (AUR)
        [[ $text =~ ^([a-zA-Z0-9][a-zA-Z0-9@._+-]*)(\ \>=\ ([^ ]+))?(\ \((.+)\))?$ ]] || fail "$text is no package, in the list of pieces"
        package=${BASH_REMATCH[1]} least=${BASH_REMATCH[3]} from=${BASH_REMATCH[5]:-Arch} state=there
        if ! is_there "$what"; then
            state=missing
        elif [ -n "$least" ] && [ $asked = yes ] && { [ ${#versions[@]} = 0 ] || [ -n "${versions[$package]-}" ]; }; then
            order=$(vercmp "${versions[$package]-}" "$least" 2>/dev/null) || order=
            [ ${#versions[@]} -gt 0 ] || order=
            case $order in '' | *[!0-9-]*) state=unsure ;; -*) state=old ;; esac
        fi
        note programs "$name|$kind|$package|$from|$state|$least"
        [ $kind = needed ] || continue
        case $state in
            missing) TROUBLE[$name]+="${TROUBLE[$name]:+, }no $package" ;;
            old) TROUBLE[$name]+="${TROUBLE[$name]:+, }$package older than $least" ;;
        esac
    done < "$WORK/all-programs"
}

# Whether a file of ~/.dotfiles-private gives this name a value, which is not read
has_private() { grep -qE "^[[:space:]]*(export[[:space:]]+)?$2=[\"']?[^\"'[:space:]]" "$HOME/.dotfiles-private/$1" 2>/dev/null; }

# The private values a piece reads and this machine has not, by name. A value is never read into
# dots, let alone shown.
private_missing() { # the pieces
    local name file values value lacks chosen=" $* "
    while IFS='|' read -r name file values; do
        [[ $chosen == *" $name "* ]] || continue
        lacks=
        if [ -e "$HOME/.dotfiles-private/$file" ] && [ ! -r "$HOME/.dotfiles-private/$file" ]; then
            echo "$name, in ~/.dotfiles-private/$file: the file cannot be read" || return 1
            continue
        fi
        for value in $values; do
            has_private "$file" "$value" || lacks+="${lacks:+, }$value"
        done
        [ -z "$lacks" ] || echo "$name, in ~/.dotfiles-private/$file: $lacks" || return 1
    done < "$WORK/private"
}

# The pieces named that cannot work as they are, one line each: a program they lack, or the
# piece they need, which is off
not_ready() {
    local name why
    for name in "$@"; do
        why=${TROUBLE[$name]-}
        ! lacks_piece "$name" "$@" || why+="${why:+, }needs ${NEEDS[$name]}"
        [ -z "$why" ] || echo "$name: $why" || return 1
    done
}

# Programs whose version matters while pacman cannot say it, for the pieces named
say_unsure() {
    local name package state chosen=" $* " unsure=''
    while IFS='|' read -r name _ package _ state _; do
        [[ $state != unsure || $chosen != *" $name "* || ", $unsure, " == *", $package, "* ]] || unsure+="${unsure:+, }$package"
    done < "$WORK/programs"
    [ -z "$unsure" ] || printf 'pacman could not say which versions are here, so these may be too old: %s\n\n' "$unsure"
}

# What the chosen pieces lack, and the offer to install it. Nothing is installed without a yes,
# and each command is shown before it runs.
show_missing_programs() { # the pieces, and core
    local name kind package from state least line answer chosen=" $* "
    local -A whose=() seen=()
    local -a needed_repo=() needed_aur=() useful_repo=() useful_aur=() for_needed=() for_useful=()
    if ! load_programs; then echo "Could not tell which programs are missing."; return 0; fi
    empty needed useful old
    while IFS='|' read -r name kind package from state _; do
        [[ $chosen == *" $name "* && ($state = missing || $state = old) ]] || continue
        whose[$kind$package]+="${whose[$kind$package]:+ and }$name"
    done < "$WORK/programs"
    while IFS='|' read -r name kind package from state least; do
        [[ $chosen == *" $name "* && ($state = missing || $state = old) && -z ${seen[$package]-} ]] || continue
        [ "$kind" = needed ] || [ -z "${whose[needed$package]-}" ] || continue
        seen[$package]=1
        if [ "$state" = old ]; then note old "$package, for ${whose[$kind$package]}: older than $least"; continue; fi
        [ "$from" = Arch ] && line=$package || line="$package ($from)"
        note "$kind" "$line, for ${whose[$kind$package]}"
        case $kind-$from in
            needed-Arch) needed_repo+=("$package") ;;
            needed-AUR) needed_aur+=("$package") ;;
            useful-Arch) useful_repo+=("$package") ;;
            useful-AUR) useful_aur+=("$package") ;;
        esac
    done < "$WORK/programs"
    say_unsure "$@"
    say_list "Too old. To update everything: sudo pacman -Syu" "$WORK/old"
    commands for_needed needed_repo needed_aur
    commands for_useful useful_repo useful_aur
    say_list "Missing, and needed:" "$WORK/needed"
    say_commands needed_aur "${for_needed[@]}"
    say_list "Missing, and useful to have:" "$WORK/useful"
    say_commands useful_aur "${for_useful[@]}"
    [ -s "$WORK/needed" ] || [ -s "$WORK/useful" ] || return 0
    if [ "$UNATTENDED" = yes ] || [ "${DOTS_INSTALL:-}" = no ] || [ $((${#for_needed[@]} + ${#for_useful[@]})) = 0 ]; then
        printf 'Nothing was installed.\n\n'
        return 0
    fi
    forget_typed
    {
        printf '%sInstall?%s   ' "$BOLD" "$PLAIN"
        [ ${#for_needed[@]} = 0 ] || printf '%sy%s the needed ones   ' "$TURN" "$PLAIN"
        [ ${#for_useful[@]} = 0 ] || printf '%sa%s all of them   ' "$TURN" "$PLAIN"
        printf '%sEnter%s nothing: ' "$TURN" "$PLAIN"
    } > /dev/tty
    read_answer || answer=
    case $answer in
        [yY] | [yY][eE][sS]) for_useful=() ;;
        [aA] | [aA][lL][lL]) ;;
        *) for_needed=() for_useful=() ;;
    esac
    if [ $((${#for_needed[@]} + ${#for_useful[@]})) = 0 ]; then printf 'Nothing was installed.\n\n'; return 0; fi
    install "${for_needed[@]}" "${for_useful[@]}"
    if ! load_programs; then echo "Could not tell which pieces are ready now."; return 0; fi
    not_ready "$@" > "$WORK/not-ready" || no_room
    echo
    say_list "On, but not ready:" "$WORK/not-ready"
}

# The commands that install two lists of packages, those of Arch and those of the AUR
commands() { # the list to fill, then the two
    local -n into=$1 repo=$2 aur=$3
    local tool root='sudo '
    [ "$(id -u)" != 0 ] || root=
    if [ ${#repo[@]} -gt 0 ] && command -v pacman >/dev/null; then into+=("${root}pacman -S --needed ${repo[*]}"); fi
    tool=$(command -v yay || command -v paru) || return 0
    [ ${#aur[@]} = 0 ] || into+=("${tool##*/} -S --needed ${aur[*]}")
}
say_commands() { # the packages from the AUR, then the commands
    local -n strangers=$1
    shift
    [ $# = 0 ] || printf "  $FAINT%s$PLAIN\n" "$@"
    if [ ${#strangers[@]} -gt 0 ] && ! command -v yay >/dev/null && ! command -v paru >/dev/null; then
        echo "  From the AUR, for which yay or paru is needed: ${strangers[*]}"
    elif [ $# = 0 ]; then
        return 0
    fi
    echo
}

# Runs the commands one after another, up to the first that fails: Ctrl-C and a no to pacman
# look like any other failure from here, and neither may start the next one.
install() {
    local command stopped=no
    local -a words left=()
    trap 'stopped=yes' INT
    for command in "$@"; do
        if [ $stopped = yes ]; then left+=("$command"); continue; fi
        printf '\n%s%s%s\n' "$BOLD" "$command" "$PLAIN"
        read -ra words <<< "$command"
        "${words[@]}" < /dev/tty && [ $stopped = no ] && continue
        stopped=yes
        printf '\n%s did not finish. If it could not find a file, update first: sudo pacman -Syu\n' "${words[0]/sudo/pacman}"
    done
    trap - INT
    [ ${#left[@]} = 0 ] || printf 'So this was not run:  %s\n' "${left[@]}"
}
