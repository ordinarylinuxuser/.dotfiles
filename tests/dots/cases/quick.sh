# The budgets in docs/dotfiles/hot-paths.md. Read by cases.sh.
# shellcheck shell=bash

# The budget in docs/dotfiles/hot-paths.md: 1 s, network aside, when every file differs
quick() { local start took; alone; start=$(date +%s%N); dots status > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "$1: $took ms"; [ $took -lt 1000 ] || die "$1 took $took ms"; }
case_status_is_quick() {
    set_up; choose '"shell", "sessions", "editor", "helpers"'; seq -f 'package-%.0f 1.0-1' 2000 > /tmp/packages; echo 'tmux 3.8-1' >> /tmp/packages; fake pacman 'cat /tmp/packages'; quick "nothing differs"
    find $WORK/home -type f ! -path '*/.chezmoi*' ! -name '.*' ! -name '*.json' ! -name '*empty*' ! -name 'symlink_*' -exec sh -c 'echo "# newer" >> "$1"' _ {} \;
    commit two; git -C "$DOTFILES" pull -q; quick "every file waits"; [ "$(grep -c '^  ' /tmp/out)" -gt 50 ] || die "too few files waited"
}
case_status_is_quick_on_another_drive() { # PERF-010: ~/.config is a link to a folder elsewhere
    set_up; mkdir /tmp/drive; mv ~/.config /tmp/drive/config; ln -s /tmp/drive/config ~/.config; for n in $(seq 400); do write "$WORK/home/dot_config/fastfetch/d$((n % 40))/f$n" x; done; commit many; git -C "$DOTFILES" pull -q; apply; quick "400 files on another drive"
}
case_the_list_is_quick() { # STD-009: 500 files, all of the owner's and different
    new_machine server; for n in $(seq 500); do write "$WORK/home/dot_config/fastfetch/d$((n % 40))/f$n" x; write ~/.config/fastfetch/d$((n % 40))/f$n y; done; commit many; git -C "$DOTFILES" pull -q; choose '"info"'
    alone; start=$(date +%s%N); in_list 100 24 apply; until_shows w '500 to decide'; took=$((($(date +%s%N) - start) / 1000000)); echo "the list took $took ms"; [ $took -lt 3000 ] || die "the list took $took ms"
}
case_status_is_quick_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; quick "every file is linked"; [ "$(grep -c '^  ' /tmp/out)" -gt 5 ] || die "too few files were linked"; }
case_a_new_shell_is_quick() { # with the add-ons, and a nvm that takes its time
    set_up; shell_add_ons; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' ~/.config/zsh/pieces/node.sh; nodes 24.2.0; echo 'sleep 0.3' >> /tmp/nvm/nvm.sh; zsh -ic true >/dev/null 2>&1
    alone; best=9999; for _ in 1 2 3 4 5; do start=$(date +%s%N); zsh -ic true >/dev/null 2>&1; took=$((($(date +%s%N) - start) / 1000000)); [ $took -ge $best ] || best=$took; done; echo "a new shell took $best ms"; [ $best -lt 200 ] || die "a new shell took $best ms"
}
case_the_check_is_quick() { # with 500 files and the add-ons
    new_machine server; shell_add_ons; for n in $(seq 500); do write "$WORK/home/dot_config/fastfetch/d$((n % 40))/f$n" x; done; commit many; git -C "$DOTFILES" pull -q; choose '"info", "shell", "sessions"'; quietly >/dev/null 2>&1; alone; start=$(date +%s%N); dots check > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "the check took $took ms"; grep -q '✓ Shell' /tmp/out || die "$(cat /tmp/out)"; [ $took -lt 8000 ] || die "the check took $took ms"
}
case_sharing_is_quick() { # 500 files that differ, one of them in 200 places
    have_gitleaks; new_machine server; for n in $(seq 500); do write "$WORK/home/dot_config/fastfetch/d$((n % 40))/f$n" x; done; seq 800 > "$WORK/home/dot_config/fastfetch/long"; commit many; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null 2>&1; for n in $(seq 500); do echo y >> ~/.config/fastfetch/d$((n % 40))/f$n; done; sed -i 's/[05]$/& mine/' ~/.config/fastfetch/long
    alone; start=$(date +%s%N); in_list 100 24 share; until_shows w 'nothing ticked yet'; took=$((($(date +%s%N) - start) / 1000000)); echo "the parts took $took ms"; [ $took -lt 6000 ] || die "the parts took $took ms"
}
case_the_catalogue_is_quick() { # with 1000 names in ~/.config
    ready_machine server '"info"'; mkdir -p ~/.config; for n in $(seq 1000); do : > ~/.config/app$n; done; alone; start=$(date +%s%N); dots list > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "the catalogue took $took ms"; grep -q '100[0-9] more' /tmp/out || die "$(tail -n 5 /tmp/out)"; [ $took -lt 2000 ] || die "the catalogue took $took ms"
}
case_status_is_quick_with_the_add_ons() { # PERF-039: all of them, each looked at
    set_up; real_add_ons nvim; real_add_ons zsh; real_add_ons tmux; export DOTS_ADDONS=yes; choose '"shell", "shell-addons", "sessions", "editor"'; seq -f 'package-%.0f 1.0-1' 2000 > /tmp/packages; echo 'tmux 3.8-1' >> /tmp/packages; fake pacman 'cat /tmp/packages'; quick "every add-on is here"; grep -q Add-ons /tmp/out && die "$(cat /tmp/out)"; return 0
}
case_the_keys_are_quick() { all_tools; alone; start=$(date +%s%N); dots keys </dev/null > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "the keys took $took ms" | tee /dev/stderr; [ "$(wc -l < /tmp/out)" -gt 500 ] || die "too few keys"; [ $took -lt 2000 ] || die "the keys took $took ms"; }
case_the_drawn_keys_are_quick() { # STD-018: with the icons, and over the file manager, which is watched for typing
    all_tools; alone; start=$(date +%s%N); LIST_ENV=DOTS_ICONS=yes open_dots w 130 34 keys; until_true '[[ $(screen w) =~ Shell\ +(Ctrl|Alt)- ]]'; took=$((($(date +%s%N) - start) / 1000000)); echo "drawn in $took ms" | tee /dev/stderr; [ $took -lt 2000 ] || die "drawn in $took ms"
    command -v spf >/dev/null || return 0; again; mkdir ~/w; over 'spf ~/w'; welcomed; start=$(date +%s%N); press w M-/; until_shows w 'press it in the file manager'; took=$((($(date +%s%N) - start) / 1000000)); echo "over the file manager in $took ms" | tee /dev/stderr; [ $took -lt 2000 ] || die "over the file manager in $took ms"
}
case_the_looks_are_quick() { # STD-020: 600 in the collection, and one drawn at each move
    with_looks; collection; for n in $(seq 600); do cp /tmp/schemes/base16/frost.yaml /tmp/schemes/base16/look$n.yaml; done; git -C /tmp/schemes add -A; git -C /tmp/schemes commit -qm many; alone; start=$(date +%s%N); LIST_ENV='DOTS_TEST_SCHEMES=/tmp/schemes' open_dots w 130 34 theme --add; until_shows w 'What each day has'; took=$((($(date +%s%N) - start) / 1000000)); echo "the looks took $took ms" | tee /dev/stderr; says "$(screen w)" '603 looks'; [ $took -lt 2000 ] || die "the looks took $took ms"
    types w dusk; until_true '[[ $(screen w) == *"The dusk"*What* ]]'; types w "$(printf '\025')"; types w look600; start=$(date +%s%N); until_true '[[ $(screen w | grep -c look600) = 2 && $(screen w) == *"What each day has"* ]]'; took=$((($(date +%s%N) - start) / 1000000)); echo "drawn in $took ms" | tee /dev/stderr
    mkdir -p /tmp/l/schemes; cp -r /tmp/schemes/base16 /tmp/l/schemes/; echo 'frost|Frost|collection|-' > /tmp/l/looks; start=$(date +%s%N); for _ in 1 2 3 4 5; do DOTS_WORK=/tmp/l DOTS_LIST=x TERM=xterm-256color FZF_PREVIEW_COLUMNS=60 bash "$DOTFILES/lib/dots/list.sh" look-preview frost > /tmp/drawn; done; took=$((($(date +%s%N) - start) / 5000000)); grep -q 'each day' /tmp/drawn || die "nothing drawn: $(cat /tmp/drawn)"; echo "one look is drawn in $took ms" | tee /dev/stderr; [ $took -lt 300 ] || die "one look is drawn in $took ms"
}
