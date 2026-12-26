# dots edit: a shared setting, and where a change to it goes (DOT-22). Read by cases.sh, after local.sh
# and share.sh, whose editor and whose gh it has.
# shellcheck shell=bash

edits() { LIST_ENV="EDITOR=nano DOTS_PLAIN=yes" open_dots w 130 45 edit "$@"; }
goes() { until_shows w 'decide later:'; press w "$@" Enter; }
tmux_file=.config/tmux/tmux.conf
case_edit_for_all_machines() { # DOT-22.3: on to dots share, with only this file in it
    sharing '"sessions"'; echo '# not this one' >> ~/.config/tmux/bar.conf; typist 'echo "# for all" >> "$1"'; edits tmux.conf; until_shows w 'Where does this change go'; says "$(said w)" "Saved in ~/$tmux_file"; goes a
    answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; until_shows w 'What does it do'; says "$(said w)" '+ # for all'; says_not "$(said w)" 'not this one'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(git -C $UP show "$(branches):home/dot_config/tmux/tmux.conf" | tail -n 1)" = '# for all' ] || die "not sent"
}
case_edit_for_this_machine() { # DOT-22.3: into the local file, and the shared one goes back
    with_local; was=$(cat ~/$tmux_file); echo '# note' > "$LOCAL/tmux.conf"; typist '[[ $1 == */local/* ]] && : || echo "set -g status-position bottom" >> "$1"'; edits tmux.conf; goes o; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/tmux.conf")" = $'# note\nset -g status-position bottom' ] || die "it holds: $(cat "$LOCAL/tmux.conf")"; [ "$(cat ~/$tmux_file)" = "$was" ] || die "the shared one did not go back"; says_not "$(dots diff)" 'status-position'
    # Taken out again in the second editor, so it stays where it was
    again; typist '[[ $1 == */local/* ]] && echo "# note" > "$1" || echo "set -g mouse off" >> "$1"'; rm "$LOCAL/tmux.conf"; echo '# note' > "$LOCAL/tmux.conf"; edits tmux.conf; goes o; until_shows w 'your change is still in'; says "$(tail -n 1 ~/$tmux_file)" 'mouse off'; [ "$(cat "$LOCAL/tmux.conf")" = '# note' ] || die "the local one changed"
    # Without it, but with something else, it asks, and a line that comes back is named
    printf '# note' > "$LOCAL/tmux.conf"; again; edits tmux.conf; goes o; until_shows w 'Put the shared file back'; says "$(said w)" 'set -g mouse off'; press w Enter; until_shows w 'ended with 0'; says "$(tail -n 1 ~/$tmux_file)" 'mouse off'
    again; typist '[[ $1 == */local/* ]] || sed -i "s/^set-window-option -g mode-keys vi/set-window-option -g mode-keys emacs/" "$1"'; edits tmux.conf; goes o; until_shows w 'in it again'; until_shows w 'ended with 0'; says "$(tail -n 1 "$LOCAL/tmux.conf")" 'mode-keys emacs'; says "$(said w)" 'mode-keys vi'; grep -q 'mode-keys vi' ~/$tmux_file || die "the shared one did not go back"
}
case_edit_later_again_and_undo() { # DOT-22.3
    with_local; was=$(cat ~/$tmux_file); typist 'echo "# one" >> "$1"'; edits tmux.conf; goes e; until_true '[ "$(wc -l < /tmp/opened)" = 2 ]'; goes u; until_shows w 'It is as it was'; until_shows w 'ended with 0'; [ "$(cat ~/$tmux_file)" = "$was" ] || die "not undone"
    again; edits tmux.conf; goes ''; until_shows w 'ended with 0'; says "$(said w)" "dots share $tmux_file"; says "$(dots status)" "$tmux_file"; again; typist ':'; edits tmux.conf; until_shows w 'Nothing was changed'; until_shows w 'ended with 0'
    # A line that only goes is nothing for the local file, and an empty file never stays
    again; typist 'sed -i "\$d" "$1"'; edits tmux.conf; until_shows w 'decide later:'; says "$(said w)" 'cannot take a line out'; says_not "$(said w)" 'only this one, in'; press w u Enter; until_shows w 'ended with 0'; again; now=$(cat ~/$tmux_file); typist ': > "$1"'; edits tmux.conf; until_shows w 'was empty or gone'; until_shows w 'ended with 0'; [ "$(cat ~/$tmux_file)" = "$now" ] || die "it is empty"
}
case_edit_a_file_that_goes() { # it comes back as it was, and can still be started
    with_local; mode=$(stat -c %a ~/.config/tmux/battery.sh); typist 'rm ~/.config/tmux/battery.sh'; edits ~/.config/tmux; until_shows w 'was empty or gone'; until_shows w 'ended with 0'; [ "$(stat -c %a ~/.config/tmux/battery.sh)" = "$mode" ] || die "its mode is $(stat -c %a ~/.config/tmux/battery.sh)"
}
case_edit_what_nobody_can_try() { # it says so, and a git config that git cannot read is no good one
    ready_machine server '"git", "files"'; typist 'echo "[alias" >> "$1"'; edits .config/git/config; until_shows w 'Keep it?'; press w u Enter; until_shows w 'ended with 0'; again; typist 'echo "# x" >> "$1"'; edits .config/superfile/config.toml; until_shows w 'dots knows no way to try files'; says_not "$(said w)" ✓; press w u Enter; until_shows w 'ended with 0'; again; edits .config/git/config; until_shows w '✓ Saved'; press w u Enter; until_shows w 'ended with 0'
}
case_edit_that_does_not_work() { # DOT-22.2: said before it can go anywhere
    with_local; was=$(cat ~/$tmux_file); typist 'echo "sett x" >> "$1"'; edits tmux.conf; until_shows w 'Keep it?'; says_not "$(said w)" 'Where does'; press w u Enter; until_shows w 'ended with 0'; [ "$(cat ~/$tmux_file)" = "$was" ] || die "not undone"
    for file in .zshrc .config/zsh/pieces/keys.zsh; do again; typist 'echo "if then" >> "$1"'; edits $file; until_shows w 'Keep it?'; press w Enter; until_shows w 'ended with 1'; says "$(said w)" "dots edit $file"; done
}
case_edit_a_folder() { # DOT-22.1 and 3: all in it at once, tried once, and one answer for those that changed
    with_local; was=$(cat ~/$tmux_file); typist 'printf "%s\n" "$PWD" "$@" > /tmp/given; echo "set -g mouse off" >> "$1"; for f; do [[ $f != */tmux.conf ]] || echo "set -g status-position bottom" >> "$f"; done'; edits ~/.config/tmux; until_shows w 'decide later:'
    [ "$(head -n 1 /tmp/given)" = ~/.config/tmux ] || die "not in the folder: $(cat /tmp/given)"; says "$(cat /tmp/given)" sessions.sh; says_not "$(cat /tmp/given)" addons.lock; says_not "$(cat /tmp/given)" sesh; [ "$(said w | grep -c 'Saved in')" = 2 ] || die "$(said w)"; press w u Enter; until_shows w 'ended with 0'; [ "$(cat ~/$tmux_file)" = "$was" ] || die "not undone"; [ "$(dots diff)" = 'Nothing differs from the shared setup.' ] || die "$(dots diff)"
}
case_edit_a_piece_for_this_machine() { # from two files into one local file, which opens once, and a new file is named
    with_local; typist 'case $1 in */local/*) : ;; *) for f; do case $f in */bar.conf) echo "set -g @bar_shape square" >> "$f" ;; */tmux.conf) echo "set -g status-position bottom" >> "$f" ;; esac; done; echo x > ~/.config/tmux/mine.conf ;; esac'; edits; until_shows w 'Number to open'; number=$(said w | sed -nE 's/^[ *]*([0-9]+) sessions .*/\1/p'); press w "$number" Enter; until_shows w 'mine.conf is new'; goes o; until_shows w 'ended with 0'
    [ "$(sort "$LOCAL/tmux.conf")" = $'set -g @bar_shape square\nset -g status-position bottom' ] || die "it holds: $(cat "$LOCAL/tmux.conf")"; [ "$(grep -c /local/ /tmp/opened)" = 1 ] || die "opened more than once"; [ "$(dots diff)" = 'Nothing differs from the shared setup.' ] || die "$(dots diff)"
    # One that has no file of this machine keeps that answer away
    again; typist 'for f; do echo "# x" >> "$f"; done'; edits sessions.sh; until_shows w 'decide later:'; says_not "$(said w)" 'only this one'; press w u Enter; until_shows w 'ended with 0'
}
case_edit_names() { # DOT-22.1: a path, a name, or a piece, and what it refuses
    with_local; row() { dots edit </dev/null; }; says "$(row)" '.config/tmux/  ('; says_not "$(row)" 'local/'; says_not "$(row)" '.local/bin/dots'; typist ':'; for name in $tmux_file ~/$tmux_file tmux.conf; do again; edits "$name"; until_shows w 'ended with 0'; done; [ "$(sort -u /tmp/opened)" = ~/$tmux_file ] && [ "$(wc -l < /tmp/opened)" = 3 ] || die "opened: $(cat /tmp/opened)"
    for name in sessions tmux; do again; edits $name; until_shows w 'Number to open'; says "$(said w)" bar.conf; says_not "$(said w)" .zshrc; press w Enter; until_shows w 'Nothing was changed'; done; for name in nosuch ../../etc/passwd "$LOCAL/tmux.conf"; do out=$(dots edit "$name" 2>&1 </dev/null) && die "it takes $name"; says "$out" 'no shared setting'; done
    # All of a folder, also of several pieces, or with one file, and a name without its dot
    typist 'printf "%s\n" "$@" > /tmp/given'; for folder in ~/.config/zsh/pieces '~/.config/sesh/' ~/.config; do again; : > /tmp/given; edits "$folder"; until_shows w 'ended with 0'; [ "$(sort /tmp/given)" = "$(row | wc -l > /dev/null; cd ~ && find "${folder/#\~/$HOME}" -type f ! -name '*.lock' ! -name lazy-lock.json | grep -vE '/(dotfiles|environment.d/zz|superfile/theme)' | sort)" ] || die "$folder: $(cat /tmp/given)"; done; again; edits zshrc; until_shows w 'ended with 0'; [ "$(cat /tmp/given)" = ~/.zshrc ] || die "zshrc"
    # One that is a link leads to something of the owner's
    mv ~/$tmux_file /tmp/mine; ln -s /tmp/mine ~/$tmux_file; says_not "$(row)" "tmux.conf"
}
case_edit_in_the_tree() { # DOT-22.1: folded, unfolded, and searched by typing with the folders around it
    with_local; command -v fzf >/dev/null || skip "fzf is not installed"; echo '# mine' >> ~/.config/tmux/bar.conf; typist 'echo "# more" >> "$1"'; LIST_ENV='EDITOR=nano' open_dots w 132 40 edit; until_shows w 'Settings that all machines share'; until_shows w sessions; says_not "$(screen w)" bar.conf
    go_to sessions; until_shows w 'Enter opens these at once'; press w Right; until_shows w '├   bar.conf'; press w Left; until_true '[[ $(screen w) != *"├   bar.conf"* ]]'; press w Right; until_shows w '├   bar.conf'; go_to 'tmux.conf'; press w Left; until_true '[[ $(screen w) != *"├   bar.conf"* ]]'; until_shows w '.config/tmux/'
    types w 'sessions bar'; until_shows w '└   bar.conf'; until_shows w '.config/tmux/'; says_not "$(screen w)" 'pane-is-idle'; until_shows w 'Changed here, and not shared'; press w Enter; goes ''; until_shows w 'ended with 0'; [ "$(tail -n 1 ~/.config/tmux/bar.conf)" = '# more' ] || die "not opened"
    again; LIST_ENV='EDITOR=nano' open_dots w 132 40 edit tmux; until_shows w 'find: tmux'; until_shows w bar.conf; says_not "$(screen w)" .zshrc; press w C-u; types w plain; until_true '[[ $(screen w) != *bar.conf* ]]'; press w Enter; until_shows w 'Nothing was changed'; until_shows w 'ended with 0'
}
case_edit_table_of_a_line() { # a line of a TOML file goes with the table it is in, and into that table when it is there
    for part in work-lists local-files edit; do source "/new/lib/dots/$part.sh"; done; WORK=/tmp
    write /tmp/a.toml '[one]' 'a = 1' '' '[two]' 'b = 2' '[[key]]' 'at = 1' 'does = 2' '[last]' 'z = 1'; write /tmp/b.toml '[one]' 'a = 1' '' '[two]' 'b = 3' 'c = 4' '[[key]]' 'at = 3' 'does = 2' '# about three' '[three]' 'd = 5' '[last]' 'z = 1' '# the end'; out=$(lines_added x.toml /tmp/a.toml /tmp/b.toml); [ "$out" = $'[two]\nb = 3\nc = 4\n[[key]]\nat = 3\ndoes = 2\n# about three\n[three]\nd = 5\n# the end' ] || die "$out"
    write /tmp/c.toml '[[key]]' 'at = 1' '' '[last]' 'z = 1'; write /tmp/d.toml '[[key]]' 'at = 1' '' '# mine' '[mouse]' 'hide = true' '' '[last]' 'z = 1'; out=$(lines_added x.toml /tmp/c.toml /tmp/d.toml); says "$out" $'[mouse]\nhide = true'; says_not "$out" key; says_not "$out" last
    write /tmp/own.toml '# note' '[two]' 'b = 9 # mine' 'e = 1' '' '[four]' 'f = 1'; write /tmp/add.toml 'top = 1' '[two]' 'b = 3' 'c = 4' '[[key]]' 'at = 3' '[three]' 'd = 5'; out=$(put_in_tables /tmp/own.toml /tmp/add.toml); command -v python3 >/dev/null && [ "$(python3 -c 'import sys, tomllib, json; print(json.dumps(tomllib.loads(sys.stdin.read()), sort_keys=True))' <<< "$out")" = '{"four": {"f": 1}, "key": [{"at": 3}], "three": {"d": 5}, "top": 1, "two": {"b": 3, "c": 4, "e": 1}}' ] || die "$out"; says "$out" '# note'
}
case_edit_what_is_read_early() { # what the add-ons look at goes in the file that is read before them
    with_local; typist '[[ $1 == */local/* ]] || echo "tmux_window=same" >> "$1"'; edits .config/zsh/pieces/tmux.zsh; goes o; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/zsh-early.zsh")" = 'tmux_window=same' ] || die "not there: $(ls "$LOCAL")"
}
