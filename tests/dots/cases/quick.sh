# The budgets in docs/dotfiles/hot-paths.md. Read by cases.sh.
# shellcheck shell=bash

# The budget in docs/dotfiles/hot-paths.md: 1 s, network aside, when every file differs
quick() { local start took; start=$(date +%s%N); dots status > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "$1: $took ms"; [ $took -lt 1000 ] || die "$1 took $took ms"; }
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
    start=$(date +%s%N); in_list 100 24 apply; until_shows w '500 to decide'; took=$((($(date +%s%N) - start) / 1000000)); echo "the list took $took ms"; [ $took -lt 3000 ] || die "the list took $took ms"
}
case_status_is_quick_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; quick "every file is linked"; [ "$(grep -c '^  ' /tmp/out)" -gt 5 ] || die "too few files were linked"; }
