# Pieces on and off, and the list of pieces itself. Read by cases.sh.
# shellcheck shell=bash

# DOT-07: one piece on or off, in the same menu, with the choices of before in place
change_pieces() { # the numbers of the pieces named, in the plain menu
    asks w; until_shows w 'Enter to go on'; for name in "$@"; do n=$(screen w | sed -nE "s/.*\] +([0-9]+) ([├└] )?$name .*/\1/p" | tail -n 1); [ -n "$n" ] || die "no $name in the menu: $(screen w)"; answer w 'q to stop' "$n"; sleep 0.4; done; press w '' Enter
}
chosen_now() { grep '^pieces' ~/.config/dotfiles/chezmoi.toml; }
case_one_piece_off() { # DOT-07.1, .3, .4
    new_machine server; choose '"shell", "shell-addons", "search", "jump", "info"'; quietly >/dev/null; before=$(picture | grep -v "$DOTFILES\|\.local/\|chezmoi.toml\|zoxide\| d ")
    change_pieces jump; until_shows w 'Go ahead?'; out=$(said w); says "$out" 'Pieces off jump'; says "$out" $'removed\n      .config/zsh/pieces/zoxide.zsh'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" $'To see the change:\n  Open a new terminal window'
    [ ! -e ~/.config/zsh/pieces/zoxide.zsh ] || die "it is still there"; [ "$before" = "$(picture | grep -v "$DOTFILES\|\.local/\|chezmoi.toml\|zoxide\| d ")" ] || die "another piece changed"; says_not "$(chosen_now)" jump
    again; change_pieces jump; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -f ~/.config/zsh/pieces/zoxide.zsh ] || die "it did not come back"
}
case_what_was_before_comes_back() { # DOT-07.2
    new_machine desktop; mkdir -p ~/.config/alacritty; write ~/.config/alacritty/alacritty.toml '# mine from before'; choose '"terminal", "info"'; asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    again; echo '# newer' >> $WORK/home/dot_config/alacritty/alacritty.toml; commit newer; git -C "$DOTFILES" pull -q; quietly >/dev/null; sleep 1; change_pieces terminal; answer w 'Go ahead?' y; until_shows w 'ended with 0'; out=$(said w | tr -d '\n'); says "$out" 'What you had before is still saved'; [ ! -e ~/.config/alacritty ] || die "it is still there"
    command=$(grep -aoE 'dots restore --from [^ ]+ +[^ ]+toml' <<< "$out"); [ -n "$command" ] || die "no command: $out"; run_it "$command"; [ "$(cat ~/.config/alacritty/alacritty.toml)" = '# mine from before' ] || die "not what was there"
}
# The copy that is named is the owner's, whatever was saved since: off, on, an update, and off
bring_back() { grep -aoE 'dots restore --from .*' <<< "$1"; }
run_it() { local words; eval "words=(${1#dots })"; again; asks w "${words[@]}"; answer w 'Go ahead?' y; until_shows w 'ended with 0'; }
case_only_what_was_mine_is_offered() {
    new_machine desktop; mkdir -p ~/.config/alacritty ~/scripts; echo mine > ~/.config/alacritty/alacritty.toml; echo mine > ~/scripts/"my 'own' \$(touch hacked).sh"; choose '"terminal", "helpers", "info"'
    asks w apply; answer w 'q stop' T; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -L ~/scripts ] || die "not set up"; [ "$(sort "$(backups).yours")" = $'.config/alacritty/alacritty.toml\nscripts' ] || die "noted: $(cat "$(backups).yours")"
    choose '"info"'; sleep 1; out=$(quietly); says "$out" "$(bring_back "$out")"; [ -n "$(bring_back "$out")" ] || die "nothing is offered: $out"
    sleep 1; choose '"terminal", "helpers", "info"'; quietly >/dev/null; echo '# newer' >> $WORK/home/dot_config/alacritty/alacritty.toml; commit newer; git -C "$DOTFILES" pull -q; quietly >/dev/null; sleep 1; choose '"info"'; out=$(quietly); [ "$(bring_back "$out" | wc -l)" = 1 ] || die "$out"
    run_it "$(bring_back "$out")"; [ "$(cat ~/.config/alacritty/alacritty.toml)" = mine ] && [ "$(cat ~/scripts/my*)" = mine ] && [ ! -L ~/scripts ] || die "not what was mine"; [ -z "$(find / -name hacked 2>/dev/null)" ] || die "a name ran as a command"
    # Run again, it saves a file that came since
    echo newest > ~/.config/alacritty/alacritty.toml; sleep 1; run_it "$(bring_back "$out")"; [ "$(saved .config/alacritty/alacritty.toml)" = newest ] || die "a file is lost"
}
case_nothing_of_mine_nothing_offered() {
    new_machine desktop; for _ in 1 2; do choose '"terminal", "helpers", "info"'; quietly >/dev/null; sleep 1; choose '"info"'; out=$(quietly); says_not "$out" 'What you had before'; sleep 1; done
}
case_a_damaged_archive_is_named() {
    new_machine server; write ~/.config/fastfetch/config.jsonc mine; choose '"info", "editor"'; asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; archive=$(backups); head -c 700 "$archive" > /tmp/cut; cat /tmp/cut > "$archive"
    choose '"editor"'; out=$(quietly); says "$out" $'cannot be read, and may hold a newer file of yours:\n  '"$archive"; says_not "$out" 'To bring it back'
}
case_the_way_back_is_quick() { # with a hundred archives
    new_machine server; choose '"files", "editor", "info"'; quietly >/dev/null; for n in $(seq 100); do cp "$(backups | head -n 1)" ~/.local/share/dotfiles/backups/2026-01-01-000000-$n.tar 2>/dev/null || tar -cf ~/.local/share/dotfiles/backups/2026-01-01-000000-$n.tar -C ~ .config/fastfetch; echo .config/other > ~/.local/share/dotfiles/backups/2026-01-01-000000-$n.tar.yours; done
    choose '"info"'; start=$(date +%s%N); quietly >/dev/null; took=$((($(date +%s%N) - start) / 1000000)); echo "with 100 archives: $took ms"; [ $took -lt 5000 ] || die "it took $took ms"
}
case_an_edited_file_of_a_piece_stays() { # DOT-07.2, DOT-07.7
    new_machine server; choose '"sessions", "info"'; quietly >/dev/null; echo '# mine' >> ~/.config/tmux/tmux.conf; write "$LOCAL/tmux.conf" 'set -g prefix C-b'; write "$LOCAL/sesh.toml" '# mine too'
    change_pieces sessions; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" $'kept because you changed it:\n  .config/tmux/tmux.conf'; grep -q '# mine' ~/.config/tmux/tmux.conf || die "the edit went"; [ ! -e ~/.config/sesh/sesh.toml ] || die "the piece is still here"
    [ "$(cat "$LOCAL/tmux.conf" "$LOCAL/sesh.toml")" = $'set -g prefix C-b\n# mine too' ] || die "a local setting went"; says "$(said w | tr -d '\n')" 'keeps the old settings until it ends'; again; change_pieces sessions; answer w 'q stop' T; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'tmux source-file'; [ "$(cat "$LOCAL/tmux.conf" "$LOCAL/sesh.toml")" = $'set -g prefix C-b\n# mine too' ] || die "a local setting was not back"
}
case_a_piece_that_another_needs() { # DOT-07.3
    new_machine server; choose '"shell", "search", "jump"'; quietly >/dev/null; change_pieces shell; until_shows w 'Go ahead?'; says "$(said w)" 'shell is off, but needed by jump, node, search, shell-addons'; answer w 'Go ahead?' n; until_shows w 'ended with 1'; [ -f ~/.zshrc ] || die "it went ahead"
    choose '"search"'; says "$(quietly)" 'shell is off, but needed by search'
}
case_a_piece_that_came_apart() { # D-DOT-027: what was one piece stays on in all its parts
    new_machine server; choose '"shell", "info"'; says "$(dots status)" 'Missing'; out=$(quietly) || die "$out"; for piece in fzf fzf-tab fzf-keys addons node zoxide; do [ -f ~/.config/zsh/pieces/$piece.zsh ] || die "$piece is not here"; done; says "$(chosen_now)" '"search"'; says "$(dots status)" 'Nothing differs'
    # Turned off, a part stays off, also at the next update
    change_pieces search; answer w 'Go ahead?' y; until_shows w 'ended with 0'; quietly >/dev/null; [ ! -e ~/.config/zsh/pieces/fzf.zsh ] || die "it came back"; says_not "$(chosen_now)" '"search"'; says "$(dots status)" 'Nothing differs'
    # Without the piece it was in, a part is neither on nor news
    choose '"info"'; again; asks w; until_shows w 'Enter to go on'; says_not "$(said w)" '(new)'; [[ $(screen w) =~ '[ ]'\ +[0-9]+\ (├\ )?search ]] || die "$(screen w)"
}
case_a_new_piece_is_asked_about_once() { # DOT-07.6
    new_machine server; choose '"info"'; quietly >/dev/null; printf '\n[piece.extra]\nabout = "Something more"\nsuits = ["server"]\nfiles = [".config/extra"]\n' >> $WORK/home/.chezmoidata/pieces.toml; write $WORK/home/dot_config/extra/file x; commit extra; git -C "$DOTFILES" pull -q
    out=$(quietly); says "$out" $'To choose, run dots:\n  extra: Something more'; [ ! -e ~/.config/extra ] || die "it came without a question"; says "$(quietly)" 'extra: Something more'
    asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ '[ ]  1 extra'.*'(new)' ]] || die "$(screen w)"; press w '' Enter; until_shows w 'ended with 0'; says "$(said w)" 'Nothing had to change'; says_not "$(quietly)" extra; again; asks w; until_shows w 'Enter to go on'; says_not "$(said w)" '(new)'
    again; sed -i 's/, "extra"//' ~/.config/dotfiles/chezmoi.toml; in_list 100 24; until_shows w 'new  Something more'
}
case_only_what_was_offered_is_known() { # a piece that needs a screen is new once there is one
    new_machine server; asks w; until_shows w 'Enter to go on'; press w '' Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says_not "$(cat ~/.config/dotfiles/chezmoi.toml)" terminal
    machine desktop; again; asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ terminal\ +The\ Alacritty\ terminal\ \(new ]] || die "$(screen w)"
}
case_reading_the_choices_fails() { # the menu does not take it for nothing chosen
    new_machine server; choose '"info", "files"'; for nth in 1 2 3 4; do rm -f /tmp/calls; fake chezmoi 'case "$*" in *"range (get . \"pieces\""*) echo x >> /tmp/calls; [ $(wc -l < /tmp/calls) != '$nth' ] || exit 1;; esac; exec /usr/bin/chezmoi "$@"'
        again; asks w; until_true '[[ $(said w) == *"Enter to go on"* || $(said w) == *"ended with"* ]]'; [[ $(said w) != *'Enter to go on'* || $(screen w) =~ \[x\]\ +[0-9]+\ info ]] || die "in reading $nth: $(screen w)"; done
}
case_core_is_always_on() { new_machine server; choose '"core", "info"'; asks w apply; answer w 'Go ahead?' n; until_shows w 'ended with 1'; says_not "$(said w)" 'Pieces off'; }
case_a_retired_piece() { # it counts as turned off, and a name that never was one is refused
    new_machine server; choose '"info", "files"'; quietly >/dev/null; sed -i '/^\[piece.files\]/,/^$/d' $WORK/home/.chezmoidata/pieces.toml; rm -r $WORK/home/dot_config/superfile $WORK/home/dot_config/zsh/pieces/superfile.zsh; commit retired; git -C "$DOTFILES" pull -q
    out=$(quietly) || die "$out"; says "$out" 'files is not a piece any more'; [ ! -e ~/.config/superfile ] || die "it is still here"; says_not "$(chosen_now)" files
    sed -i 's/^pieces.*/pieces = ["info", "infoo"]/' ~/.config/dotfiles/chezmoi.toml; out=$(quietly 2>&1) && die "a slip was taken for a piece"; says "$out" 'no piece is called infoo'
    # When none is left, nothing goes
    sed -i 's/^pieces.*/pieces = ["files"]/' ~/.config/dotfiles/chezmoi.toml; out=$(quietly 2>&1) && die "it went on without any piece"; says "$out" 'none of the pieces chosen here is left'; [ -f ~/.config/fastfetch/config.jsonc ] || die "files went"
}

# DOT-17.2, the list itself: each file of home/ is in one piece
case_every_file_has_a_piece() {
    set_up; chezmoi --source "$DOTFILES" --config /dev/null --config-format toml --persistent-state /tmp/s.db managed --include files,symlinks > /tmp/all
    chezmoi --source "$DOTFILES" --config /dev/null --config-format toml --persistent-state /tmp/s.db execute-template '{{ range $n, $p := .piece }}{{ range $p.files }}{{ $n }}|{{ . }}{{ "\n" }}{{ end }}{{ end }}' > /tmp/owned
    while IFS= read -r file; do owners=$(while IFS='|' read -r name path; do [[ $file != "$path" && $file != "$path"/* ]] || echo "$name"; done < /tmp/owned | sort -u); [ "$(wc -w <<< "$owners")" = 1 ] || echo "$file: ${owners:-no piece}"; done < /tmp/all > /tmp/wrong
    [ ! -s /tmp/wrong ] || die "$(cat /tmp/wrong)"; while IFS='|' read -r name path; do grep -qE "^$(sed 's/[.]/\\./g' <<< "$path")(/|$)" /tmp/all || echo "$name names $path, which is not there"; done < /tmp/owned > /tmp/wrong; [ ! -s /tmp/wrong ] || die "$(cat /tmp/wrong)"
    ! grep -E $'^about = .*[|\t]' "$DOTFILES/home/.chezmoidata/pieces.toml" || die "a bar or a tab in about would part a row of the menu"
}
