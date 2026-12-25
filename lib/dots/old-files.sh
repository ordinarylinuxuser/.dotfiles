# Files under names the setup had before: which of them nothing reads any more, and the offer to
# save and remove those. Read by bin/dots.
# shellcheck shell=bash

# Files put here by hand under a name they had before. Which of them nothing reads any more
# depends on what was answered: a .zshrc that is kept goes on reading them.
find_old_files() {
    local old new reader sure=yes
    empty old-here old-files old-shown old-read tidy
    cm execute-template '{{ $on := includeTemplate "pieces-on" . | fromJson }}{{ range $name, $p := .piece }}{{ if has $name $on }}{{ range $old, $new := (get $p "moved" | default dict) }}{{ $old }}|{{ $new }}
{{ end }}{{ end }}{{ end }}' < /dev/null > "$WORK/moved" || fail "the list of pieces cannot be read, so nothing was changed"
    while IFS='|' read -r old new; do
        [ -f "$HOME/$old" ] || continue
        note old-here "$old|$new"
        remember "$old"
    done < "$WORK/moved"
    [ -s "$WORK/old-here" ] || return 0
    list_readers || sure=no
    while IFS='|' read -r old new; do
        if [ $sure = no ]; then
            note old-read "$old, since not every folder with start files can be searched"
        elif [ ! -f "$WORK/shared/$new" ] || listed "$new" leave; then
            note old-read "$old, since ~/$new is not the shared one here"
        elif reader=$(reader_of "$old"); then
            reader=${reader//$UNSAFE/?}
            note old-read "$old, named in ${reader/#"$HOME"/\~}"
        else
            note old-files "$old|$new"
            cmp -s "$HOME/$old" "$WORK/shared/$new"
            case $? in
                0) note old-shown "$old, the same as ~/$new" ;;
                1) note old-shown "$old, which differs from ~/$new" ;;
                *) note old-shown "$old, which cannot be compared with ~/$new" ;;
            esac
        fi
    done < "$WORK/old-here"
}

# The files that a shell here may read, as far as they stay. Fails when a folder cannot be
# searched, and then every old file stays. No list of such places can be complete, so an old
# file is only ever offered, and saved first.
list_readers() {
    local -A going=()
    local path places=("$HOME/.config/zsh" "$HOME/.config/bash" "$HOME/.config/shell" "$HOME/.zsh" "$HOME/.bash" "$HOME/.zshrc.d" "$HOME/.bashrc.d" "$LOCAL")
    # Copies and histories, which no shell reads as commands
    local not=(! -name '*history*' ! -name '.zcompdump*' ! -name '*.zwc' ! -name '*.pre-oh-my-zsh*' ! -name '*.bak' ! -name '*.orig' ! -name '*~' ! -name .viminfo ! -name .lesshst)
    [ -z "${ZDOTDIR:-}" ] || places+=("$ZDOTDIR")
    empty readers
    while IFS= read -r path; do note readers "$HOME/$path"; done < "$WORK/leave"
    while IFS='|' read -r path _; do note readers "$HOME/$path"; done < "$WORK/old-here"
    find "$HOME/" -maxdepth 1 -name '.*' ! -type d "${not[@]}" -print > "$WORK/start-files" || return 1
    for path in "${places[@]}"; do
        [ ! -d "$path" ] || find -L "$path/" -type f "${not[@]}" -print >> "$WORK/start-files" || return 1
    done
    path=$HOME/.oh-my-zsh/custom
    [ ! -d "$path" ] || find -L "$path/" \( -path '*/plugins' -o -path '*/themes' \) -prune -o -type f "${not[@]}" -print >> "$WORK/start-files" || return 1
    cat "$WORK/take" "$WORK/update" "$WORK/remove" > "$WORK/going" || return 1
    while IFS= read -r path; do going[$path]=yes; done < "$WORK/going"
    while IFS= read -r path; do
        path=${path//\/\//\/}
        # A name with a line break in it arrives here in parts
        [ -e "$path" ] || [ -L "$path" ] || return 1
        # Not under the home folder when ZDOTDIR is elsewhere
        [ -n "${going[${path#"$HOME"/}]-}" ] || note readers "$path"
    done < "$WORK/start-files"
}

# The first file that names this one outside a comment, is a link to it, or reads files of the
# home folder by a pattern. One that cannot be searched counts too: a wrong hit only makes a
# file stay. grep is started once for all of them.
reader_of() {
    local reader found code=0 files=() any='(~|[$]HOME|[$][{]HOME[}])/[^][:space:]/:;"'"'"']*[[*?{$]'
    while IFS= read -r reader; do
        [ "$reader" != "$HOME/$1" ] && [ -f "$reader" ] || continue
        if [ ! -r "$reader" ] || { [ "$reader" -ef "$HOME/$1" ] && [ ! -L "$HOME/$1" ]; }; then
            printf '%s\n' "$reader"
            return 0
        fi
        files+=("$reader")
    done < "$WORK/readers"
    [ ${#files[@]} -gt 0 ] || return 1
    found=$(LC_ALL=C grep -lE "^[[:space:]]*([^#[:space:]].*)?(${1//./\\.}|$any)" -- "${files[@]}" 2>/dev/null) || code=$?
    [ $code -ne 1 ] || return 1
    found=${found%%$'\n'*}
    printf '%s\n' "${found:-a start file that cannot be searched}"
}

# Offers to save and remove the old files that nothing reads. Fails when the owner stops.
offer_to_tidy() {
    local answer old new
    find_old_files
    say_list "Old files that may still be read here, so they stay:" "$WORK/old-read"
    [ -s "$WORK/old-files" ] || return 0
    if [ "$UNATTENDED" = yes ]; then
        say_list "Old files that no start file here reads any more. They stay where they are; run dots to have them saved and removed:" "$WORK/old-shown"
        return 0
    fi
    say_list "Old files that no start file here reads any more, since the shared setup has them under a new name:" "$WORK/old-shown"
    while true; do
        forget_typed
        printf 'These old files:\n  d see the differences, s save them in the backup and remove them,\n  k leave them where they are, q stop: ' > /dev/tty
        read -r answer < /dev/tty || answer=q
        case $answer in
            d) show_old_files 2>&1 | readable | in_colour | in_pages ;;
            s)
                while IFS='|' read -r old _; do note tidy "$old"; done < "$WORK/old-files"
                return 0
                ;;
            k) return 0 ;;
            q) return 1 ;;
        esac
    done
}
show_old_files() {
    local old new
    echo "Lines with + are only in the new file, lines with - only in the old one."
    while IFS='|' read -r old new; do
        printf '\n── %s, now ~/%s\n' "$old" "$new"
        if cmp -s "$HOME/$old" "$WORK/shared/$new"; then echo "  They are the same."; continue; fi
        say_changes "$HOME/$old" "$WORK/shared/$new" || echo "  They cannot be compared."
    done < "$WORK/old-files"
}

# Only once everything else is in place, since until then the old files may still be needed
remove_old_files() {
    local path failed=0
    while IFS= read -r path; do
        if ! is_as_shown "$path" || ! rm -f -- "${HOME:?}/${path:?}"; then
            note not-removed "$path"
            failed=1
        fi
    done < "$WORK/tidy"
    return $failed
}
