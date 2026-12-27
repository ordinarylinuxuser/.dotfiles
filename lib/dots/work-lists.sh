# The working lists under $WORK, which the parts of dots hand to each other. Read by bin/dots.
# shellcheck shell=bash

# A program that fails must never look like an answer, such as no files or no difference. So what
# a program prints goes to a file under $WORK or into a variable, with its exit code checked, and
# never straight into a loop, where the exit code is lost (ERR-023).

no_room() {
    [ "$CHANGING" = no ] || fail "no room to write in $WORK. Files were changed already; run ${FINISH_WITH:-dots apply} to finish"
    fail "no room to write in $WORK, so nothing was changed"
}

# Adds a line to a list. A list that is not whole would be read as an answer, so a full disk
# ends the run here.
note() { printf '%s\n' "$2" >> "$WORK/$1" || no_room; }
empty() {
    local name
    for name in "$@"; do : > "$WORK/$name" || no_room; done
}

listed() { # whether a line is in a list under $WORK
    local line
    while IFS= read -r line; do [ "$line" != "$1" ] || return 0; done < "$WORK/$2"
    return 1
}
count() {
    local lines
    mapfile -t lines < "$WORK/$1" && echo "${#lines[@]}"
}

# In one move, so that a program never reads half of it, and a disk that is full leaves the file as it
# is. A link stays a link, a file keeps its mode, and a new one is for the owner alone.
write_whole() { # from which file, and to which
    local file
    file=$(readlink -f -- "$2") || return 1
    { [ ! -e "$file" ] || cp -p -- "$file" "$file.part"; } && (umask 077 && cat -- "$1" > "$file.part") && mv -T -- "$file.part" "$file" || { rm -f -- "${file:?}.part"; return 1; }
}
