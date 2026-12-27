# dots check: whether this machine is in order (DOT-18). It changes nothing: what has to be started
# runs in a throwaway copy of the home folder. Read by bin/dots.
# shellcheck shell=bash

# A thing that is fine is one line. One that is not has a title, and under it each problem with
# its next step. A problem fails the check, and a warning does not.
fine() {
    icon check "$1"
    note check-fine "$(printf '  %s✓%s %s%-11s %s%s%s' "$GOOD" "$PLAIN" "$ICON" "$1" "$FAINT" "$2" "$PLAIN")"
}
trouble() { # problem or warning, what it is about, and a title. The details come through detail.
    local sign="$GOES✗$PLAIN"
    [ "$1" = problem ] || sign="$WARN!$PLAIN"
    KIND=$1
    icon check "$2"
    note "check-$1" "$(printf '\n  %s %s%s%-11s%s %s' "$sign" "$ICON" "$BOLD" "$2" "$PLAIN" "$3")"
    note "count-$1" x
}
detail() { # what, and the next step, each when there is one
    [ -z "$1" ] || note "check-$KIND" "      ${1//$UNSAFE/?}"
    [ -z "${2:-}" ] || note "check-$KIND" "      $TURN→ ${2//$UNSAFE/?}$PLAIN"
}
some() { # a list, a step for them all: up to five, and how many more
    local line number=0
    while IFS= read -r line; do number=$((number + 1)); [ $number -gt 5 ] || detail "$line"; done < "$WORK/$1"
    [ $number -le 5 ] || detail "and $((number - 5)) more"
    [ -z "${2:-}" ] || detail '' "$2"
}

check() {
    local dots chosen
    dots=$(dots_name)
    empty check-fine check-problem check-warning count-problem count-warning waiting-files differences
    if ! CONFIG=/dev/null read_pieces 2>/dev/null; then
        trouble problem Set-up "the list of pieces in the clone cannot be read"
        detail '' "git -C $(printf %q "$CHECKOUT") status"
    elif ! chosen=$(saved_pieces 2> "$WORK/why"); then
        trouble problem Set-up "~/.config/dotfiles/chezmoi.toml cannot be read"
        detail '' "Mend it$(grep -oE 'line [0-9]+|:[0-9]+:' "$WORK/why" | tail -n 1 | sed 's/^:\(.*\):$/line \1/; s/^/, /')"
    elif [ -z "$chosen" ] && load 2>/dev/null && [ ${#CHECKOUTS[@]} -gt 0 ]; then
        old_layout
    elif [ -z "$chosen" ]; then
        trouble problem Set-up "no pieces were chosen on this machine yet"
        detail '' "$dots"
    elif ! pieces_on > "$WORK/on"; then
        trouble problem Set-up "it cannot be told which pieces are on"
        detail '' "$dots status"
    else
        mapfile -t PIECES_ON < "$WORK/on"
        # On the old layout, nothing of this would lead anywhere yet
        if check_files; then
            check_programs
            check_addons
            check_desktop_keys
            check_look
            check_configs
        fi
    fi
    check_clone
    check_private
    check_sharing
    check_links
    check_jobs
    check_updates
    check_backups
}
old_layout() {
    trouble warning Files "this machine is on the old layout, with links into ${CHECKOUTS[0]/#"$HOME"/\~}"
    detail "dots changes nothing here before it is moved over" "$(how_to_adopt)"
}
# What stops dots apply and dots update
check_clone() {
    local line
    cannot_change 2>/dev/null || return 0
    trouble problem Clone "nothing can be changed here now"
    detail "$REASON"
    [ -z "$DETAILS" ] || while IFS= read -r line; do detail "  $line"; done <<< "$(head -n 3 <<< "$DETAILS")"
    detail '' "${STEP:-git -C $(printf %q "$CHECKOUT") status}"
}
# Whether a private detail would be stopped here, and changes that were not sent yet
check_sharing() {
    local line where guarded=yes
    if not_guarded; then
        guarded=no
        trouble warning Sharing "private details would not be stopped here"
        detail "$REASON" "$STEP"
    fi
    still_unsent > "$WORK/still-unsent" || no_room
    if [ -s "$WORK/still-unsent" ]; then
        trouble warning Sharing "$(plural "$(count still-unsent)" 'change is' 'changes are') not in a pull request yet"
        while IFS=$'\t' read -r line _ where; do
            [ "$where" = sent ] && where="$line, which is on GitHub" || where=$line
            detail "$where" "$dots share --send $(printf %q "$line")"
        done < "$WORK/still-unsent"
    elif [ $guarded = yes ]; then fine Sharing "each commit is checked for private details"; fi
}
check_private() {
    ! is_open || { trouble problem Private "other users of this computer can read ~/.config/dotfiles"; detail '' "chmod 700 ~/.config/dotfiles"; }
}
say_checked() {
    local problems warnings
    problems=$(count count-problem) warnings=$(count count-warning)
    echo
    cat "$WORK/check-fine" "$WORK/check-problem" "$WORK/check-warning"
    echo
    if [ "$problems" -gt 0 ]; then
        printf '  %s✗ %s%s%s\n' "$GOES" "$(plural "$problems" problem)" "$PLAIN" "$([ "$warnings" = 0 ] || echo ", $WARN$(plural "$warnings" warning)$PLAIN")"
        return 1
    fi
    if [ "$warnings" -gt 0 ]; then printf '  %s✓ Nothing is broken%s, %s%s%s\n' "$GOOD" "$PLAIN" "$WARN" "$(plural "$warnings" warning)" "$PLAIN"
    else printf '  %s✓ All is well%s\n' "$GOOD" "$PLAIN"; fi
}
# At the end of a run that changed something: one line when all is well. The run is done, so the
# lock goes first.
check_after() {
    exec 8<&-
    [ "$UNATTENDED" = no ] && [ "${DOTS_CHECK:-}" != no ] || return 0
    ASKED_ALREADY=yes
    check
    if [ -s "$WORK/count-problem" ] || [ -s "$WORK/count-warning" ]; then empty check-fine; say_checked; else echo "$GOOD✓$PLAIN Checked: all is well."; fi
    return 0
}

# The files of the setup, and a run that was stopped. Each kind of trouble is told, not only the
# first. Fails on the old layout, where there is no more to say.
check_files() {
    local kind path what step before changed=0
    empty missing-files in-the-way closed-files
    before=$(count count-problem)
    while IFS=$'\t' read -r what step; do [ -z "$what" ] || { trouble problem Files "$what"; detail '' "$step"; }; done <<< "$(stopped_runs)"
    if ! differences > "$WORK/differences" 2>/dev/null; then
        trouble problem Files "they cannot be compared with the shared setup"
        detail "${LOAD_SAYS:-}" "$dots status"
        return 0
    fi
    if [ ${#CHECKOUTS[@]} -gt 0 ]; then
        old_layout
        return 1
    fi
    while IFS=$'\t' read -r kind path; do
        case $kind in
            deleted) note missing-files "$path" ;;
            # One that was never here comes with an update that is not in place yet
            missing | waiting) note waiting-files "$path" ;;
            blocking) note in-the-way "$path, in the way of a folder" ;;
            unread) note closed-files "$path" ;;
            *) changed=$((changed + 1)) ;;
        esac
    done < "$WORK/differences"
    if [ -s "$WORK/missing-files" ]; then
        trouble problem Files "$(plural "$(count missing-files)" 'is missing' 'are missing')"
        some missing-files
        detail "To do without it, name it in ~/.config/dotfiles/local/leave-out. To have it back:" "$dots apply"
    fi
    if [ -s "$WORK/closed-files" ]; then
        trouble problem Files "$(count closed-files) cannot be read"
        some closed-files
        path="~/$(printf %q "$(head -n 1 "$WORK/closed-files")")"
        detail '' "sudo chown $(id -un) $path && chmod u+r $path"
    fi
    if [ -s "$WORK/in-the-way" ]; then
        trouble problem Files "$(count in-the-way) cannot be put in place"
        some in-the-way "$dots apply"
    fi
    if [ -s "$WORK/waiting-files" ]; then
        trouble warning Files "$(plural "$(count waiting-files)" 'waits to be put in place' 'wait to be put in place')"
        some waiting-files "$dots apply"
    fi
    if [ "$(count count-problem)" = "$before" ] && [ ! -s "$WORK/waiting-files" ]; then
        fine Files "as the shared setup has them$([ $changed = 0 ] || echo ", and $changed changed here")"
    fi
    return 0
}

# Programs and private values. What is not there is a warning, since it can be left out on purpose.
check_programs() {
    if ! find_not_ready "${PIECES_ON[@]}"; then
        trouble problem Programs "it cannot be told which are here"
        return
    fi
    if [ -s "$WORK/not-ready" ]; then
        trouble warning Programs "$(plural "$(count not-ready)" 'piece is' 'pieces are') on, but not ready"
        some not-ready "$dots apply"
    else
        fine Programs "each piece has what it needs"
    fi
    [ ! -s "$WORK/private-missing" ] || { trouble warning Private "values that are still needed"; some private-missing; }
}

# Whether the desktop takes the key that all those of tmux begin with
check_desktop_keys() {
    local prefix taken
    [[ " ${PIECES_ON[*]} " == *" sessions "* ]] || return 0
    prefix=$(prefix_in_files)
    taken=$(desktop_keys | awk -F '\t' -v key="${prefix,,}" '$1 == key { print $2; exit }')
    [ -n "$taken" ] || return 0
    trouble warning Keys "the desktop takes $prefix, which every key of tmux begins with"
    detail "It is the shortcut for: $taken" "System Settings, Shortcuts: search for that name, and take the key away"
}
check_addons() { # each kind of trouble is told, not only the first
    read_addons "${PIECES_ON[@]}"
    if [ -s "$WORK/addons-off" ]; then
        trouble warning Add-ons "$(plural "$(count addons-off)" 'is' 'are') not here at the version of the setup"
        some addons-off "$dots apply"
    fi
    if [ -s "$WORK/addons-bad" ]; then
        trouble warning Add-ons "$(plural "$(count addons-bad)" line) in a lock file that name no add-on, so they were left out"
        some addons-bad "$dots restore"
    fi
    if [ -s "$WORK/addons-yours" ]; then
        trouble warning Add-ons "$(plural "$(count addons-yours)" 'stays' 'stay') at another version, since you changed something in there"
        some addons-yours "delete the folder, and then: $dots apply"
    fi
    [ -s "$WORK/addons-off" ] || [ -s "$WORK/addons-bad" ] || [ -s "$WORK/addons-yours" ] || [ ! -s "$WORK/addons" ] || fine Add-ons "each has the version of the setup"
}

# Runs a command in a throwaway copy of the home folder: what it writes goes to memory and is gone
# after it, and all else can only be read. It has no network, its own processes, which end with
# it, and a /tmp and a /run of its own, so that it reaches no service of the live session.
in_a_copy() { # how many seconds it may take, then the command
    local seconds=$1 copy=$WORK/copy-$BASHPID code=0
    shift
    mkdir "$copy" || return 1
    # shellcheck disable=SC2016 # for the shell inside
    timeout --kill-after=0.5 "$seconds" unshare -Urmnp --fork --kill-child --mount-proc bash -c '
        at=$1 user=$2 group=$3
        shift 3
        mount -o remount,bind,ro=recursive none / && mount -t proc proc /proc && mount -t tmpfs tmpfs "$at" || exit 99
        number=0
        cover() { # a folder, so that it can be written to
            number=$((number + 1))
            mkdir "$at/up$number" "$at/work$number" &&
                mount -t overlay overlay -o "lowerdir=${1//[,:\\]/\\&},upperdir=$at/up$number,workdir=$at/work$number,userxattr" "$1" 2>/dev/null
        }
        # With a drive mounted somewhere in it, the home folder has no copy as a whole, and then
        # those of its folders have one that programs write to. One of them can also be a link to
        # another place. What has no copy can only be read.
        whole=yes
        cover "$HOME" || whole=no
        for folder in .config .local .local/share .local/state .cache .nvm; do
            real=$(readlink -f "$HOME/$folder") && [ -d "$real" ] || continue
            [ $whole = yes ] && [[ $real/ == "$HOME"/* ]] || cover "$real"
        done
        { [ ! -d /run ] || mount -t tmpfs tmpfs /run; } && mount -t tmpfs tmpfs /tmp && mkdir -m 700 /tmp/run || exit 99
        cd "$HOME" && exec unshare -U --map-user="$user" --map-group="$group" "$@"' _ "$copy" "$(id -u)" "$(id -g)" \
        env -u DBUS_SESSION_BUS_ADDRESS -u SSH_AUTH_SOCK -u GPG_AGENT_INFO -u DISPLAY -u WAYLAND_DISPLAY -u TMUX -u TMUX_PANE -u TMPDIR -u TMUX_TMPDIR -u DOTS_WORK DOTS_NO_MARKS=yes XDG_RUNTIME_DIR=/tmp/run "$@" 8<&- < /dev/null || code=$?
    rmdir "$copy" 2>/dev/null
    return $code
}

# Whether the look of this machine can be used, and every program has it
check_look() {
    without_the_look "${PIECES_ON[@]}" > "$WORK/look-missing" || no_room
    if [ $LOOK_FAILS = yes ]; then
        trouble warning Look "$(clean "$(look_in_use)") cannot be used, so this machine has the shared one"
        some look-wrong "$dots theme"
    elif [ -s "$WORK/look-missing" ]; then
        trouble warning Look "not everything has $(look_in_use) yet"
        some look-missing "$dots theme $(look_in_use)"
    else fine Look "$(look_in_use)"; fi
}
# Whether each program starts with the config that is here, and how fast a shell is
check_configs() {
    local name command code tried='' best=''
    local -a names=()
    CHECKS=()
    if ! command -v unshare script >/dev/null || ! in_a_copy 5 true > "$WORK/why" 2>&1; then
        trouble warning Configs "they could not be tried, since this machine allows no throwaway copy of the home folder"
        return
    fi
    if [[ " ${PIECES_ON[*]} " == *" shell "* ]] && command -v zsh >/dev/null; then
        names+=(shell)
        # Without the lock, 8, which a run that is stopped here would leave with them
        try_shell > "$WORK/try-shell" 2>&1 8<&- &
        CHECKS+=($!)
    fi
    while IFS='|' read -r name command; do
        # A piece that lacks a program has been named already
        [[ " ${PIECES_ON[*]} " == *" $name "* ]] && [ -z "${TROUBLE[$name]-}" ] || continue
        names+=("$name")
        in_a_copy 20 bash -c "$command" > "$WORK/try-$name" 2>&1 8<&- &
        CHECKS+=($!)
    done < "$WORK/tries"
    for name in "${!names[@]}"; do
        code=0
        wait "${CHECKS[name]}" || code=$?
        name=${names[name]}
        case $code in
            0) tried+="${tried:+, }$name"; continue ;;
            77)
                trouble warning Configs "$name has not all its add-ons yet"
                detail "$(tail -n 2 "$WORK/try-$name" | head -n 1 | readable)" "$(tail -n 1 "$WORK/try-$name" | readable)"
                continue
                ;;
            124 | 137) trouble problem Configs "$name hangs with its config" ;;
            *) trouble problem Configs "$name does not start with its config" ;;
        esac
        says_wrong "$name" > "$WORK/wrong-$name"
        some "wrong-$name" "$(step_for "$name")"
    done
    CHECKS=()
    [ -z "$tried" ] || fine Configs "of $tried: each starts with what is here"
    if [ -s "$WORK/shell-took" ]; then
        best=$(sort -n "$WORK/shell-took" | head -n 1)
        if [ "$best" -le 200 ]; then fine Shell "ready in $best ms, of 200"
        else trouble problem Shell "a new one takes $best ms, and 200 is the most"; detail '' "zsh -ic 'zmodload zsh/zprof; source ~/.zshrc; zprof' | head"; fi
    fi
}
# Five shells that are given a command, for how fast they are, and then one of zsh and one of bash
# as they sign you in, each with a prompt and a line typed at it. All of them on a terminal, or
# zsh complains of having none.
try_shell() {
    local code=0
    # shellcheck disable=SC2016 # for the shell inside
    in_a_copy 40 bash -c '
        export TMUX=none
        failed=0
        for number in 1 2 3 4 5; do
            began=${EPOCHREALTIME/[.,]/}
            timeout 10 script -qec "zsh -ic \"print reached the end\"" /dev/null > /tmp/said < /dev/null
            echo "took $(((${EPOCHREALTIME/[.,]/} - began) / 1000))"
            grep -q "reached the end" /tmp/said || { cat /tmp/said; printf "\n%s\n" "zsh never gets to its prompt"; exit 1; }
        done
        cat /tmp/said
        for shell in zsh bash; do
            said=/tmp/said-$shell
            : > "$said"
            { for number in {1..50}; do sleep 0.1; [ $((number % 5)) != 1 ] || echo "echo reached\$((40+2))"; grep -q reached42 "$said" && break; done; echo exit; } |
                timeout 6 script -qec "$shell -il" /dev/null > "$said" 2>&1 &
        done
        wait
        for shell in zsh bash; do
            cat "/tmp/said-$shell"
            grep -q reached42 "/tmp/said-$shell" || { printf "\n%s\n" "$shell never gets to its prompt when it signs you in"; failed=1; }
        done
        exit $failed' || code=$?
    sed -n 's/^took //p' "$WORK/try-shell" > "$WORK/shell-took"
    # A mistake that does not stop a shell is one all the same
    [ $code != 0 ] || ! says_wrong shell | grep -q . || code=1
    return $code
}
# Where a program says that something is wrong, and of what kind. The rest of its words can hold a
# part of the file, which can be a password, so that is left out.
says_wrong() {
    readable < "$WORK/try-$1" | tr -d '\r?' | HOME_IS=$HOME awk '
        function kind(text) {
            if (text ~ /[Pp]arse error|syntax error|unmatched|unexpected|unfinished|expected|unclosed|bad (pattern|substitution|math)/) return "it cannot be read from here on"
            if (text ~ /command not found|[Uu]nknown command/) return "a command that is not there"
            if (text ~ /no matches found/) return "a pattern that fits no file"
            if (text ~ /[Nn]o such file|not found/) return "a file or a part that is not there"
            if (text ~ /[Uu]nknown|[Ii]nvalid|ambiguous|bad option|no such option/) return "a setting that is not known"
            if (text ~ /[Pp]ermission denied|not permitted/) return "it may not do that"
            return "something is wrong"
        }
        function place(file, line, text) {
            if (text ~ /warning:|[Rr]ead-only file system/ || file !~ /^\//) return
            if ((getline ignored < file) < 0) return
            close(file)
            if (index(file, ENVIRON["HOME_IS"] "/") == 1) file = "~" substr(file, length(ENVIRON["HOME_IS"]) + 1)
            text = file ", line " line ": " kind(text)
            if (!(text in told)) { told[text]; print text }
        }
        /^(zsh|bash) never gets to its prompt( when it signs you in)?$/ { if (!($0 in told)) { told[$0]; print }; next }
        # A builtin of zsh puts its name between the file and the line, and bash its own before both
        { sub(/^-?bash: /, "") }
        match($0, /\/[^ :"]+(:[A-Za-z_.-]+)?:[0-9]+:/) {
            found = substr($0, RSTART, RLENGTH - 1); rest = substr($0, RSTART + RLENGTH); line = found; sub(/.*:/, "", line); sub(/:.*/, "", found); place(found, line, rest); next
        }
        match($0, /^\/[^:]+: line [0-9]+: /) { found = substr($0, 1, RLENGTH - 2); line = found; sub(/.* /, "", line); sub(/: line [0-9]+$/, "", found); place(found, line, substr($0, RLENGTH)); next }
        match($0, /"\/[^"]+": TOML pars.* line [0-9]+/) { found = $0; sub(/^[^"]*"/, "", found); sub(/".*/, "", found); line = $0; sub(/.* line /, "", line); sub(/[^0-9].*/, "", line); toml = toml found; if (!(found in told)) { told[found]; print "one of its files cannot be read, at line " line } }
        match($0, /`\/[^`]+` at \([0-9]+/) { found = $0; sub(/^[^`]*`/, "", found); sub(/`.*/, "", found); line = $0; sub(/.*at \(/, "", line); sub(/[^0-9].*/, "", line); place(found, line, "parse error") }
    '
}
# Where to look: the file that was named, and whose it is. One of this machine alone comes first,
# since the shared ones are the same everywhere.
step_for() {
    local file path piece mine=''
    file=$(grep -oE '~/\.config/dotfiles/local/[^ ,:]+' "$WORK/wrong-$1" | head -n 1)
    [ -n "$file" ] || file=$(readable < "$WORK/try-$1" | grep -oE "$LOCAL/[^ :\"']+" | head -n 1)
    if [ -n "$file" ]; then
        echo "Mend ${file/#"$HOME"/\~}, which is this machine's own"
        return
    fi
    file=$(grep -oE '^~/[^ ,:]+' "$WORK/wrong-$1" | head -n 1)
    path=${file#'~/'}
    if [ -n "$path" ] && grep -qF "changed"$'\t'"$path" "$WORK/differences"; then echo "$dots diff $(printf %q "$path")"; return; fi
    while IFS='|' read -r piece file; do
        [ "$piece" != "$1" ] || [ ! -s "$LOCAL/$file" ] || mine+="${mine:+ and }~/.config/dotfiles/local/$file"
    done < "$WORK/local-files"
    if [ -n "$path" ] && ! listed "$path" managed; then echo "Mend ~/$path, which is no file of the setup"
    elif [ -n "$mine" ]; then echo "Look at $mine first, which only this machine has"
    else echo "$dots update"; fi
}

# Links that lead nowhere: those of the setup, and any into the clone
check_links() {
    local path target shown step
    local places=("$HOME/.config" "$HOME/.local/bin" "$HOME/bin" "$HOME/.local/share/systemd")
    empty dead closed-folders
    { find "$HOME" -maxdepth 1 -xtype l -print0; find "${places[@]}" -maxdepth 4 -xtype l -print0; } 2>/dev/null > "$WORK/dead-links"
    find "${places[@]}" -maxdepth 3 -type d ! \( -readable -executable \) -prune -print 2>/dev/null | sed "s|^$HOME/|~/|" > "$WORK/closed-folders"
    while IFS= read -rd '' path; do
        target=$(readlink -- "$path")
        [[ $target == /* ]] || target=${path%/*}/$target
        target=$(realpath -ms -- "$target")
        path=${path#"$HOME"/}
        # A local file that is not there is one that this machine does without
        [[ $target != "$LOCAL"/* ]] || continue
        if [ -n "${RECORDED[$HOME/$path]-}" ]; then step="$dots apply"
        elif [[ $target == "$CHECKOUT"/* || $(readlink -m -- "$target") == "$CHECKOUT"/* ]]; then step="rm ~/$(printf %q "$path")"
        else continue; fi
        shown="$HOME_SIGN$path → ${target/#"$HOME"/\~}"
        # A line for each, with what can be in a name made safe first
        note dead "${shown//$UNSAFE/?}"$'\t'"$step"
    done < "$WORK/dead-links"
    if [ -s "$WORK/dead" ]; then
        trouble problem Links "$(plural "$(count dead)" 'link leads' 'links lead') nowhere"
        while IFS=$'\t' read -r shown step; do detail "$shown" "$step"; done < "$WORK/dead"
    else
        fine Links "none leads nowhere"
    fi
    [ ! -s "$WORK/closed-folders" ] || { trouble warning Links "some folders cannot be read, so not checked"; some closed-folders; }
}
HOME_SIGN='~/'

# Jobs that run a script of the clone, or through ~/scripts
check_jobs() {
    local kind word job folder real good=0 target unit key
    local -A told=() folders=() steps=() off=()
    name_job_scripts || { trouble problem Jobs "they cannot be read"; return; }
    empty found-jobs lost-jobs off-jobs
    lost() { # the job, and what is wrong with it. A job that is enabled is there twice.
        real=$(readlink -m -- "$1")
        [ -z "${told[$real $2]-}" ] || return 0
        told[$real $2]=1
        note found-jobs "$1"$'\t'"$2"
    }
    while IFS=$'\t' read -r kind word job; do
        [ $kind != word ] || continue
        if [ -d "$word" ]; then folders[$job]+="$word"$'\n'
        elif [ -e "$word" ]; then
            if [ $kind = run ] && [ ! -x "$word" ]; then lost "$job" "runs ${word/#"$HOME"/\~}, which may not be run: chmod +x"; else good=$((good + 1)); fi
        else lost "$job" "names ${word/#"$HOME"/\~}, which is not there"; fi
    done < "$WORK/job-scripts"
    # What a job runs after going to a folder of the clone
    while IFS=$'\t' read -r kind word job; do
        [ $kind = word ] && [ -n "${folders[$job]-}" ] || continue
        target=
        while IFS= read -r folder; do [ -z "$folder" ] || [ ! -e "$folder/$word" ] || target=$folder; done <<< "${folders[$job]}"
        if [ -n "$target" ]; then good=$((good + 1))
        elif ! command -v "$word" >/dev/null; then lost "$job" "goes to a folder of the setup for ${word#./}, which is not there"; fi
    done < "$WORK/job-scripts"
    while IFS= read -r job; do
        target=$(readlink -m -- "$job")
        [[ $target != "$CHECKOUT"/* ]] || lost "$job" "is a link to ${target/#"$HOME"/\~}, which is not there"
    done < "$WORK/dead-jobs"
    # One that nothing starts does no harm, so it is no problem
    while IFS=$'\t' read -r job kind; do
        folder=$(units_folder "$job") unit=$(unit_of "$job") key=$folder/$unit
        if [ -n "$folder" ] && [ -e "$job" ] && [[ $kind == *'which is not there' ]]; then
            if [ -z "${steps[$key]-}" ]; then
                if is_off "$unit"; then steps[$key]=$(how_to_put_away "$folder" "$unit" "${TRIGGERS[@]}"); else steps[$key]=on; fi
                [ "${steps[$key]}" = on ] || note off-jobs "$key"
            fi
            [ "${steps[$key]}" = on ] || { off[$key]+="$unit $kind"$'\n'; continue; }
        fi
        note lost-jobs "$job"$'\t'"$kind"
    done < "$WORK/found-jobs"
    if [ -s "$WORK/lost-jobs" ]; then
        trouble problem Jobs "$(plural "$(count lost-jobs)" 'cannot do its work' 'cannot do their work')"
        while IFS=$'\t' read -r job kind; do
            detail "$([ "$job" = "$WORK/crontab" ] && echo "your crontab" || echo "$(unit_of "$job")") $kind" "$(edit_job "$job")"
        done < "$WORK/lost-jobs"
    else
        fine Jobs "$(case $good in 0) echo "none runs a script of the setup" ;; 1) echo "one uses a script of the setup, and it is there" ;; *) echo "they use $good scripts of the setup, and those are there" ;; esac)"
    fi
    if [ -s "$WORK/off-jobs" ]; then
        trouble warning Jobs "$(plural "$(count off-jobs)" 'is switched off, and its script is gone' 'are switched off, and their scripts are gone')"
        while IFS= read -r key; do
            while IFS= read -r kind; do detail "$kind"; done <<< "${off[$key]%$'\n'}"
            detail '' "${steps[$key]}"
        done < "$WORK/off-jobs"
    fi
    [ ! -s "$WORK/closed-jobs" ] || { trouble warning Jobs "some cannot be read, so not checked"; some closed-jobs; }
}
unit_of() { # what systemctl edit makes is in a folder with the name of the unit
    case $1 in *.d/*.conf) local folder=${1%/*}; folder=${folder##*/}; echo "${folder%.d}" ;; *) echo "${1##*/}" ;; esac
}
units_folder() { # the folder with the units of the user that a job is in, or nothing
    local folder
    for folder in "${USER_UNITS[@]}"; do [[ $1 != "$folder"/* ]] || echo "$folder"; done
}
# What to type to move a unit and what sets it off to a folder beside theirs, which systemd does not read
how_to_put_away() { # the folder, and the units
    local unit path to files=''
    to="~/$(printf %q "${1#"$HOME"/}")"; to=${to%/user}/switched-off
    for unit in "${@:2}"; do
        for path in "$1/$unit" "$1/$unit.d"; do [ ! -e "$path" ] || files+=" ~/$(printf %q "${path#"$HOME"/}")"; done
    done
    echo "mkdir -p $to && mv --backup=numbered -t $to$files"
}
edit_job() {
    if [ -L "$1" ] && [ ! -e "$1" ]; then
        case $1 in "$HOME"/*) echo "rm ~/$(printf %q "${1#"$HOME"/}")" ;; *) echo "sudo rm $(printf %q "$1")" ;; esac
        return
    fi
    case $1 in
        "$WORK/crontab") echo "crontab -e" ;;
        # What systemctl edit makes, which it opens again without --full
        "$HOME"/*systemd/user/*.d/override.conf) echo "systemctl --user edit $(printf %q "$(unit_of "$1")")" ;;
        */systemd/system/*.d/override.conf) echo "sudo systemctl edit $(printf %q "$(unit_of "$1")")" ;;
        "$HOME"/*.d/*.conf) echo "Mend ${1/#"$HOME"/\~}, and then: systemctl --user daemon-reload" ;;
        */systemd/system/*.d/*.conf) echo "sudoedit $(printf %q "$1")" ;;
        "$HOME"/*systemd/user/*) echo "systemctl --user edit --full $(printf %q "$(unit_of "$1")")" ;;
        "$HOME"/*) echo "Mend ${1/#"$HOME"/\~}" ;;
        */systemd/system/*) echo "sudo systemctl edit --full $(printf %q "$(unit_of "$1")")" ;;
        *) echo "sudoedit $(printf %q "$1")" ;;
    esac
}

check_updates() {
    local behind title code=0
    find_behind 15 || code=$?
    case $code in
        1) trouble warning Updates "it could not be checked whether there are any, without the network"; return ;;
        2) trouble problem Updates "git cannot read $CHECKOUT"; return ;;
    esac
    behind=$(count behind)
    if [ "$behind" = 0 ]; then
        fine Updates "the clone is the newest version"
        return
    fi
    IFS= read -r title < "$WORK/behind"
    trouble warning Updates "this machine is behind by $(plural "$behind" change)"
    detail "${title:0:100}$([ "$behind" = 1 ] || echo ", and $((behind - 1)) more")" "$dots update"
}

check_backups() {
    local number size
    [ -d "$BACKUPS" ] || return 0
    if ! find -H "$BACKUPS" -maxdepth 1 -name '*.tar' -type f > "$WORK/backups" 2>/dev/null || [ ! -w "$BACKUPS" ]; then
        trouble problem Backups "their folder cannot be read or written, so nothing can be saved"
        detail '' "sudo chown -R $(id -un) ${BACKUPS/#"$HOME"/\~} && chmod 700 ${BACKUPS/#"$HOME"/\~}"
        return
    fi
    number=$(count backups) size=$(du -shD "$BACKUPS" 2>/dev/null | cut -f 1)
    fine Backups "$(plural "$number" 'saved copy' 'saved copies'), ${size:-?}"
}
