# The jobs of this machine, which are its timers, services, cron jobs, and the programs that start
# with the session: those that use a file which is about to go, and the scripts of the clone that
# they name, for dots check. Read by bin/dots.
# shellcheck shell=bash

# Every job here that can be read, into JOBS. The list job-links has where a job that is a link
# leads, and closed-jobs what cannot be read.
JOBS=()
USER_UNITS=("$HOME/.config/systemd/user" "$HOME/.local/share/systemd/user")
list_jobs() { # nothing, or a list of files that the setup takes out itself
    local answer path job target number real=() places=("${USER_UNITS[@]}" "$HOME/.config/autostart"
        "$SYSTEM/etc/systemd/system" "$SYSTEM/etc/crontab" "$SYSTEM/etc/cron.d" "$SYSTEM/etc/cron.hourly" "$SYSTEM/etc/cron.daily" "$SYSTEM/etc/cron.weekly" "$SYSTEM/etc/cron.monthly")
    empty job-files crontab job-links closed-jobs
    JOBS=()
    if command -v crontab >/dev/null; then
        if answer=$(LC_ALL=C crontab -l 2>&1 > "$WORK/crontab"); then JOBS=("$WORK/crontab")
        elif [[ $answer != *"no crontab for"* ]]; then note closed-jobs "your crontab"; fi
    fi
    # Where a link leads by its own words, and where a file really is
    leads() { [ ! -L "$1" ] || { target=$(readlink -- "$1"); [[ $target == /* ]] || target=${1%/*}/$target; note job-links "$(realpath -ms -- "$target")"$'\t'"$2"; }; }
    for path in "${places[@]}"; do [ ! -e "$path" ] || find -L "$path" -type f -readable -print0 2>/dev/null; done > "$WORK/job-files"
    for path in "${places[@]}"; do [ ! -e "$path" ] || find -L "$path" \( -type f -o -type d \) ! -readable -print 2>/dev/null; done >> "$WORK/closed-jobs"
    # A job that is a link to nowhere is not started at all
    empty dead-jobs
    for path in "${places[@]}"; do [ ! -e "$path" ] || find -L "$path" -type l -print0 2>/dev/null; done > "$WORK/dead-found"
    while IFS= read -rd '' job; do note dead-jobs "$job"; done < "$WORK/dead-found"
    while IFS= read -rd '' job; do
        # One that the setup itself takes out is no job of the owner's
        [ $# = 0 ] || ! listed "${job#"$HOME"/}" "$1" || continue
        JOBS+=("$job")
    done < "$WORK/job-files"
    # Where they lead matters only for a file that goes
    [ $# -gt 0 ] && [ ${#JOBS[@]} -gt 0 ] || return 0
    printf '%s\0' "${JOBS[@]}" | xargs -0r readlink -m -- > "$WORK/job-real" && mapfile -t real < "$WORK/job-real" || no_room
    for number in "${!JOBS[@]}"; do
        job=${JOBS[number]}
        note job-links "${real[number]-}"$'\t'"$job"
        leads "$job" "$job"
        for path in "${places[@]}"; do [ ! -L "$path" ] || [[ $job != "$path"/* ]] || leads "$path" "$job"; done
    done
}

# Which files of a list a job here uses: a timer, a service, a cron job, or a program that starts
# with the session. Into used-names, and into used with the job. With an update, also the files
# that the clone will not have any more, into used-scripts. A job that names a file in a way of
# its own is not found, so the scripts that go are named at the last question.
find_used() { # the list
    local path job where
    empty used used-names used-scripts going-scripts closed-jobs
    [ -f "$WORK/leaving" ] || empty leaving
    [ -s "$WORK/$1" ] || [ -s "$WORK/leaving" ] || return 0
    list_jobs "$1"
    if [ ${#JOBS[@]} -gt 0 ]; then
        { while IFS= read -r path; do printf 'home\t%s\n' "$path"; done < "$WORK/$1"; while IFS= read -r path; do printf 'clone\t%s\n' "$path"; done < "$WORK/leaving"; } > "$WORK/may-be-used" || no_room
        used_by "$WORK/may-be-used" "$WORK/job-links" "${JOBS[@]}" > "$WORK/used-by" || fail "could not tell which files a job here uses, so nothing was changed"
        while IFS=$'\t' read -r where path job; do
            [ "$job" != "$WORK/crontab" ] || job="your crontab"
            note used-names "$path"
            note used "$path, in ${job/#"$HOME"/\~}"
            [ $where = home ] || note used-scripts "$path"
        done < "$WORK/used-by"
    fi
    while IFS= read -r path; do
        [[ $path != scripts/* && $path != bin/* ]] || listed "$path" used-scripts || note going-scripts "$path"
    done < "$WORK/leaving"
}
# For awk: a line of a job, with every way of naming the home folder written out
AWK_PLAIN='
    function plain(line,    text, safe) {
        safe = ENVIRON["HOME_IS"]; gsub(/[\\&]/, "\\\\&", safe)
        text = " " line; gsub(/%h/, safe, text); gsub(/\$HOME|\$\{HOME\}/, safe, text)
        while (match(text, /[^A-Za-z0-9_.\/~-]~\//)) text = substr(text, 1, RSTART) ENVIRON["HOME_IS"] substr(text, RSTART + 2)
        return text
    }'
# Reads the jobs once. A path counts where it stands as one: with the home folder or the clone
# before it, and its end after it. So do its folder and its name in the same job, as in a cd.
used_by() {
    HOME_IS=$HOME CLONE_IS=/${CHECKOUT##*/} CLONE_AT=$CHECKOUT awk -F '\t' "$AWK_PLAIN"'
        function stands(text, needle, folder,    at, from, after) { # folder: nothing of a path may follow
            from = 1
            while ((at = index(substr(text, from), needle)) > 0) {
                after = substr(text, from + at - 1 + length(needle), 2)
                if (folder) { if (after !~ /^\/?[A-Za-z0-9_.-]/) return 1 }
                else if (after !~ /^([A-Za-z0-9_-]|\.[A-Za-z0-9])/) return 1
                from += at
            }
            return 0
        }
        function word(text, name,    at, from, before, after) {
            from = 1
            while ((at = index(substr(text, from), name)) > 0) {
                before = from + at > 2 ? substr(text, from + at - 2, 1) : ""; after = substr(text, from + at - 1 + length(name), 2)
                if (before !~ /[A-Za-z0-9_.-]/ && after !~ /^([A-Za-z0-9_-]|\.[A-Za-z0-9])/) return 1
                from += at
            }
            return 0
        }
        function found(i, job) { if (!(i in told)) { told[i]; print kind[i] "\t" path[i] "\t" job } }
        BEGIN { home = ENVIRON["HOME_IS"]; clone = ENVIRON["CLONE_IS"]; at_clone = ENVIRON["CLONE_AT"] }
        FILENAME == ARGV[1] {
            n++; kind[n] = $1; path[n] = $2; name[n] = $2; sub(/.*\//, "", name[n]); folder[n] = ""
            if ($2 ~ /\//) { folder[n] = $2; sub(/\/[^\/]*$/, "", folder[n]) }
            next
        }
        FILENAME == ARGV[2] {
            for (i = 1; i <= n; i++) {
                whole = home "/" path[i]
                if ($1 == whole || index($1, whole "/") == 1 || (kind[i] == "clone" && $1 == at_clone "/" path[i])) found(i, $2)
            }
            next
        }
        FILENAME != last { last = FILENAME; split("", in_folder); split("", has_name) }
        /^[ \t]*[#;]/ { next }
        {
            text = plain($0)
            for (i = 1; i <= n; i++) {
                if (i in told) continue
                if (stands(text, home "/" path[i], 0) || (kind[i] == "clone" && stands(text, clone "/" path[i], 0))) { found(i, FILENAME); continue }
                if (folder[i] == "") continue
                if (stands(text, home "/" folder[i], 1) || (kind[i] == "clone" && stands(text, clone "/" folder[i], 1))) in_folder[i]
                if (word(text, name[i])) has_name[i]
                if ((i in in_folder) && (i in has_name)) found(i, FILENAME)
            }
        }' "$@"
}

# The files of the clone that the jobs here name, into the list job-scripts: how it is named, the
# path, and the job. run is what the job starts, names is any other path into the clone, which can
# be a folder, and word is a word that can be a file in such a folder. Left out is what is only
# written to, what need not be there, and a name that is made when the job runs.
name_job_scripts() {
    list_jobs
    empty job-scripts
    [ ${#JOBS[@]} -gt 0 ] || return 0
    HOME_IS=$HOME CLONE_IS=$CHECKOUT CLONE_NAME=${CHECKOUT##*/} awk "$AWK_PLAIN"'
        function say(kind, word) { if (!((kind, word, FILENAME) in told)) { told[kind, word, FILENAME]; print kind "\t" word "\t" FILENAME } }
        function ours(word) { return index(word, clone "/") == 1 || index(word, home "/" name "/") == 1 || index(word, home "/scripts/") == 1 || word == home "/scripts" }
        BEGIN { home = ENVIRON["HOME_IS"]; clone = ENVIRON["CLONE_IS"]; name = ENVIRON["CLONE_NAME"] }
        /^[ \t]*[#;]/ || /^(Condition|Assert|Standard|Documentation|Description|Path(Exists|Changed|Modified)|After|Before|Name|Comment|Icon)/ || /^EnvironmentFile=-/ { next }
        {
            text = plain($0)
            gsub(/[0-9&]*>>?[ \t]*[^ \t;&|)"\047]+/, " ", text)
            starts = (text ~ /^ (Exec[A-Za-z]*|TryExec)=/)
            count = split(text, words, /[ \t"\047=;:&|<()]+/)
            seen = 0
            for (i = 1; i <= count; i++) {
                word = words[i]; if (word == "") continue
                seen++; first = starts && seen == 2
                sub(/^[-+@:!]+/, "", word); sub(/[,:]+$/, "", word); sub(/\/$/, "", word)
                if (word == "" || word ~ /[%$*?`{}\[\]]/) continue
                if (ours(word)) say(first ? "run" : "names", word)
                else if (word ~ /^\.\/[^\/]/ || word ~ /^[A-Za-z0-9_][A-Za-z0-9_.\/-]*\.(sh|bash|zsh|py|pl|rb|js)$/) say("word", word)
            }
        }' "${JOBS[@]}" > "$WORK/job-scripts"
}

# Whether nothing starts a unit of the user: it is not enabled and does not run, and neither does
# anything that would start it, such as its timer. What sets it off, such as that timer, goes into
# TRIGGERS. Where that cannot be told, it is not off. Reads JOBS.
TRIGGERS=()
is_off() { # the unit
    local unit answer key value load active state names starters found path base
    local todo=("$1") name='^[A-Za-z0-9:_.\-]+$'
    local -A seen=(["$1"]=1)
    TRIGGERS=()
    command -v systemctl >/dev/null || return 1
    while [ ${#todo[@]} -gt 0 ]; do
        unit=${todo[0]} todo=("${todo[@]:1}")
        # Of a template, any copy can be on
        [[ $unit =~ $name ]] || return 1
        answer=$(timeout 5 systemctl --user show --property=Names,LoadState,ActiveState,UnitFileState,BusName,TriggeredBy,WantedBy,RequiredBy,UpheldBy,BoundBy,OnFailureOf,OnSuccessOf -- "$unit" 2>/dev/null < /dev/null 8<&-) || return 1
        load='' active='' state='' names=$unit starters=()
        while IFS='=' read -r key value; do
            case $key in
                Names) names+=" $value" ;;
                LoadState) load=$value ;;
                ActiveState) active=$value ;;
                UnitFileState) state=$value ;;
                BusName) [ -z "$value" ] || return 1 ;; # D-Bus can start it
                *) read -ra found <<< "$value"; starters+=("${found[@]}") ;;
            esac
        done <<< "$answer"
        case $load in loaded | masked) ;; *) return 1 ;; esac
        case $active in inactive | failed) ;; *) return 1 ;; esac
        case $state in disabled | static | linked | masked | masked-runtime) ;; *) return 1 ;; esac
        # systemd only says what it has read, so the files are asked too
        named_in "$names" > "$WORK/named-in" || return 1
        while IFS= read -r path; do
            [ "$path" != on ] || return 1
            starters+=("$(unit_of "$path")")
        done < "$WORK/named-in"
        for base in "${USER_UNITS[@]}"; do
            for path in "$base/${unit%.*}".{timer,path,socket}; do
                [ ! -e "$path" ] || grep -qE '^[[:space:]]*(Unit|Service)[[:space:]]*=' "$path" || starters+=("${path##*/}")
            done
        done
        for found in "${starters[@]}"; do
            [ -z "${seen[$found]-}" ] || continue
            seen[$found]=1
            todo+=("$found")
            [ "$unit" != "$1" ] || case $found in *.timer | *.path | *.socket) TRIGGERS+=("$found") ;; esac
        done
    done
}
# The units of the user that name one of these in a way that can start it. It is the word on when
# another job does so with systemctl, or when a link in a folder such as default.target.wants does.
named_in() { # the names, with spaces between them
    NAMES=$1 UNITS_A=${USER_UNITS[0]}/ UNITS_B=${USER_UNITS[1]}/ awk '
        function has(text, name,    at, from, before, after) {
            from = 1
            while ((at = index(substr(text, from), name)) > 0) {
                before = from + at > 2 ? substr(text, from + at - 2, 1) : ""; after = substr(text, from + at - 1 + length(name), 1)
                if (before !~ /[A-Za-z0-9_.@:\\-]/ && after !~ /[A-Za-z0-9_.@:\\-]/) return 1
                from += at
            }
            return 0
        }
        BEGIN { count = split(ENVIRON["NAMES"], names, " ") }
        FNR == 1 {
            ours = index(FILENAME, ENVIRON["UNITS_A"]) == 1 || index(FILENAME, ENVIRON["UNITS_B"]) == 1
            file = FILENAME; sub(/.*\//, "", file)
            if (ours && FILENAME ~ /\.(wants|requires|upholds)\/[^\/]*$/) for (i = 1; i <= count; i++) if (file == names[i]) { print "on"; exit }
        }
        /^[ \t]*[#;]/ || (ours && /^[ \t]*(After|Before|Conflicts|PartOf|Also|Alias|WantedBy|RequiredBy|UpheldBy|Description|Documentation)[ \t]*=/) { next }
        !ours && !/systemctl/ { next }
        {
            for (i = 1; i <= count; i++) {
                short = names[i]; sub(/\.service$/, "", short)
                if (has($0, names[i]) || (/systemctl/ && has($0, short))) { print ours ? FILENAME : "on"; nextfile }
            }
        }' "${JOBS[@]}"
}
