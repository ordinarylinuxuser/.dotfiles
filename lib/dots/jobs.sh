# Finds the jobs of this machine that use a file which is about to go: a timer, a service, a cron
# job, or a program that starts with the session. Read by bin/dots.
# shellcheck shell=bash

# Which files of a list a job here uses: a timer, a service, a cron job, or a program that starts
# with the session. Into used-names, and into used with the job. With an update, also the files
# that the clone will not have any more, into used-scripts. A job that names a file in a way of
# its own is not found, so the scripts that go are named at the last question.
find_used() { # the list
    local path job where target
    local answer jobs=() places=("$HOME/.config/systemd/user" "$HOME/.local/share/systemd/user" "$HOME/.config/autostart"
        "$SYSTEM/etc/systemd/system" "$SYSTEM/etc/crontab" "$SYSTEM/etc/cron.d" "$SYSTEM/etc/cron.hourly" "$SYSTEM/etc/cron.daily" "$SYSTEM/etc/cron.weekly" "$SYSTEM/etc/cron.monthly")
    empty used used-names used-scripts job-files crontab job-links going-scripts closed-jobs
    [ -f "$WORK/leaving" ] || empty leaving
    [ -s "$WORK/$1" ] || [ -s "$WORK/leaving" ] || return 0
    if command -v crontab >/dev/null; then
        if answer=$(LC_ALL=C crontab -l 2>&1 > "$WORK/crontab"); then jobs=("$WORK/crontab")
        elif [[ $answer != *"no crontab for"* ]]; then note closed-jobs "your crontab"; fi
    fi
    # Where a link leads by its own words, and where a file really is
    leads() { [ ! -L "$1" ] || { target=$(readlink -- "$1"); [[ $target == /* ]] || target=${1%/*}/$target; note job-links "$(realpath -ms -- "$target")"$'\t'"$2"; }; }
    for path in "${places[@]}"; do [ ! -e "$path" ] || find -L "$path" -type f -readable -print0 2>/dev/null; done > "$WORK/job-files"
    for path in "${places[@]}"; do [ ! -e "$path" ] || find -L "$path" \( -type f -o -type d \) ! -readable -print 2>/dev/null; done >> "$WORK/closed-jobs"
    while IFS= read -rd '' job; do
        # One that the setup itself takes out is no job of the owner's
        ! listed "${job#"$HOME"/}" "$1" || continue
        jobs+=("$job")
        leads "$job" "$job"
        for path in "${places[@]}"; do [[ $job != "$path"/* ]] || leads "$path" "$job"; done
        note job-links "$(readlink -f -- "$job")"$'\t'"$job"
    done < "$WORK/job-files"
    if [ ${#jobs[@]} -gt 0 ]; then
        { while IFS= read -r path; do printf 'home\t%s\n' "$path"; done < "$WORK/$1"; while IFS= read -r path; do printf 'clone\t%s\n' "$path"; done < "$WORK/leaving"; } > "$WORK/may-be-used" || no_room
        used_by "$WORK/may-be-used" "$WORK/job-links" "${jobs[@]}" > "$WORK/used-by" || fail "could not tell which files a job here uses, so nothing was changed"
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
# Reads the jobs once. A path counts where it stands as one: with the home folder or the clone
# before it, and its end after it. So do its folder and its name in the same job, as in a cd.
used_by() {
    HOME_IS=$HOME CLONE_IS=/${CHECKOUT##*/} CLONE_AT=$CHECKOUT awk -F '\t' '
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
        BEGIN { home = ENVIRON["HOME_IS"]; clone = ENVIRON["CLONE_IS"]; at_clone = ENVIRON["CLONE_AT"]; safe = home; gsub(/[\\&]/, "\\\\&", safe) }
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
            text = " " $0; gsub(/%h/, safe, text); gsub(/\$HOME|\$\{HOME\}/, safe, text)
            while (match(text, /[^A-Za-z0-9_.\/~-]~\//)) text = substr(text, 1, RSTART) home substr(text, RSTART + 2)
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
