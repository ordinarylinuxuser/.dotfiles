# dots restore and dots remove (DOT-09). Read by cases.sh.
# shellcheck shell=bash

# Three runs: one that replaced files of the owner's, one of an update, and an edit since
with_copies() {
    new_machine server; write ~/.zshrc 'my own'; write ~/.config/fastfetch/config.jsonc 'my look'; mkdir -p ~/scripts; write ~/scripts/tool 'my tool'; chmod 700 ~/scripts/tool; choose '"info", "shell", "helpers"'
    LIST_ENV=DOTS_PLAIN=yes open_dots w 150 60 apply; answer w 'q stop' T; answer w 'Go ahead?' y; until_shows w 'ended with 0'; again
}
copy_name() { basename "$(backups | tail -n 1)" .tar; }
case_restore_by_name() { # one file comes back, and what is there now is saved
    with_copies; shared=$(cat ~/.zshrc); asks w restore .zshrc; until_shows w 'Go ahead?'; says "$(said w)" '.zshrc'; [ "$(cat ~/.zshrc)" = "$shared" ] || die "before the yes"; answer w 'Go ahead?' '' ; until_shows w 'ended with 1'; [ "$(cat ~/.zshrc)" = "$shared" ] && [ "$(backups | wc -l)" = 1 ] || die "without a yes"
    says "$(dots restore --from "$(copy_name)" .bash_profile 2>&1)" 'no saved copy has'; again; sleep 0.7; asks w restore ~/.zshrc; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.zshrc)" = 'my own' ] && [ "$(saved .zshrc)" = "$shared" ] || die "not back"; says "$(dots status)" $'Changed here:\n  .zshrc'
    # An edit since is the owner's, so it is said, and saved
    echo newer > ~/.zshrc; driver kill-server; sleep 1; asks w restore --from "$(basename "$(backups | head -n 1)")" .zshrc; until_shows w 'yours there now'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.zshrc)" = 'my own' ] && [ "$(saved .zshrc)" = newer ] || die "the edit is lost"; [ "$(tar -tf "$(backups | tail -n 1)")" = .zshrc ] || die "more was saved"
}
case_restore_in_the_list() {
    with_copies; in_list 130 34 restore; until_shows w 'Which files do you want back?'; until_shows w '~ differs'; go_to 'config.jsonc'; until_shows w 'Yours, from before that run'; until_shows w 'Lines that would come: 1'; key Space '✓ 1 to bring back'; press w Enter; until_shows w 'Go ahead?'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/config.jsonc)" = 'my look' ] && [ "$(cat ~/.zshrc)" != 'my own' ] || die "the wrong files"
    # A whole copy at once, and Esc
    again; in_list 80 30 restore; until_shows w 'nothing ticked'; press w Space; until_shows w '✓ 1 to bring back'; press w Escape; until_shows w 'ended with 1'; press w Escape; [ "$(cat ~/.config/fastfetch/config.jsonc)" = 'my look' ] || die "Esc went ahead"
}
case_restore_in_plain_questions() {
    with_copies; asks w restore; until_shows w 'q to stop'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) [├└] \.zshrc .*/\1/p'); answer w 'q to stop' "$n 99"; until_shows w 'No file has the number 99'; until_true '[[ $(screen w) =~ \[x\] ]]'; answer w 'q to stop' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.zshrc)" = 'my own' ] || die "not back"
}
case_restore_a_folder() { # one that was replaced by a link of the setup, and never through that link
    with_copies; [ -L ~/scripts ] || die "no link"; before=$(ls "$DOTFILES/scripts"); asks w restore scripts; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ ! -L ~/scripts ] && [ "$(cat ~/scripts/tool)" = 'my tool' ] && [ "$(stat -c %a ~/scripts/tool)" = 700 ] && [ "$(ls "$DOTFILES/scripts")" = "$before" ] || die "not as it was"; clean
    # A file whose folder is now a link into the clone is not put there
    rm -r ~/scripts; ln -s "$DOTFILES/scripts" ~/scripts; mkdir -p /tmp/h/scripts; echo x > /tmp/h/scripts/one; tar -cf ~/.local/share/dotfiles/backups/2099-01-01-000000-1.tar -C /tmp/h scripts/one; says "$(dots restore | cat)" 'not here'; again; asks w restore scripts/one; until_shows w 'ended with 1'; says "$(said w)" 'is a link into the shared setup now'; clean
}
case_restore_lists() { # without a terminal it lists, and with nothing saved it says so
    new_machine server; choose '"info"'; quietly >/dev/null; says "$(dots restore)" 'no saved copies yet'; driver kill-server 2>/dev/null; rm -rf ~/.dotfiles ~/.config ~/.local $UP $WORK /tmp/system; with_copies; out=$(dots restore </dev/null); says "$out" 'saved'; says "$out" '.zshrc'; out=$(dots restore .zshrc 2>&1 </dev/null) && die "it went on"; says "$out" 'needs a terminal'; out=$(dots restore nothing 2>&1) && die "no such file"; says "$out" 'no saved copy has'; out=$(dots restore --from x 2>&1) && die "no such copy"; says "$out" 'no copy x'
    : > ~/.local/share/dotfiles/backups/2000-01-01-000000-1.tar; echo junk > ~/.local/share/dotfiles/backups/2000-01-01-000001-1.tar; says "$(dots restore)" 'cannot be read'
}
case_restore_odd_names() {
    new_machine server; mkdir -p ~/.local/share/dotfiles/backups /tmp/h; names=('a b' 'x[1]' "it's" 'back\slash' '$(id)' 'é' '--force' ' lead'); for n in "${names[@]}"; do echo "in $n" > "/tmp/h/$n"; done; (cd /tmp/h && printf '%s\n' "${names[@]}" > /tmp/names && tar -cf ~/.local/share/dotfiles/backups/2020-01-01-000000-1.tar --verbatim-files-from -T /tmp/names); choose '"info"'
    in_list 100 30 restore; until_shows w '8 saved'; press w Space; until_shows w '✓ 8 to bring back'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; for n in "${names[@]}"; do [ "$(cat ~/"$n")" = "in $n" ] || die "$n: $(ls -a ~)"; done
}
case_hint_after_a_piece_goes() { # the command that is named brings the owner's file back
    with_copies; choose '"shell", "helpers"'; out=$(quietly); how=$(grep -o 'restore --from .*' <<< "$out"); says "$how" .config/fastfetch/config.jsonc; eval "set -- $how"; asks w "$@"; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/config.jsonc)" = 'my look' ] || die "not the owner's"
}
dead_links() { find ~ -path "$DOTFILES" -prune -o -xtype l -print; }
case_remove() { # DOT-09.5
    with_copies; write "$LOCAL/zsh.zsh" 'alias here=1'; echo '# mine' >> ~/.bash_profile; echo 'note = "keep"' >> ~/.config/dotfiles/chezmoi.toml; mkdir -p ~/own; ln -s ~/own ~/link; echo x > ~/own/file; own=$(cd ~ && find own .config/dotfiles/local .bash_profile -type f -exec sha256sum {} + | sort)
    asks w remove; until_shows w 'Go ahead?'; says "$(said w)" '.bash_profile'; press w '' Enter; until_shows w 'ended with 1'; [ -f ~/.zshrc ] || die "without a yes"
    again; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'; out=$(said w); says "$out" $'because you changed it:\n  .bash_profile'; says "$out" '~/.dotfiles/bin/dots restore'; says "$out" 'saved copies are in'
    [ ! -e ~/.zshrc ] && [ ! -e ~/.config/zsh ] && [ ! -e ~/.config/fastfetch ] && [ ! -L ~/scripts ] && [ ! -L ~/.local/bin/dots ] && [ ! -e ~/.local/state/dotfiles ] || die "left behind: $(find ~ -path "$DOTFILES" -prune -o -type f -print)"
    [ "$(tail -n 1 ~/.bash_profile)" = '# mine' ] && [ "$(cat "$LOCAL/zsh.zsh")" = 'alias here=1' ] && [ -d ~/link ] && [ "$own" = "$(cd ~ && find own .config/dotfiles/local .bash_profile -type f -exec sha256sum {} + | sort)" ] && grep -q keep ~/.config/dotfiles/chezmoi.toml || die "it took what is the owner's"; ! grep -q pieces ~/.config/dotfiles/chezmoi.toml || die "the choice is left"; [ -z "$(dead_links)" ] || die "dead links: $(dead_links)"; clean
    # And back again
    again; asks w remove; until_shows w 'ended with 0'; says "$(said w)" 'nothing to take out'; again; asks w restore .zshrc; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -f ~/.zshrc ] || die "no way back"; choose '"info"'; quietly >/dev/null || die "it cannot be set up again"
}
case_remove_stopped() { # killed while it removes: the next one finishes, and says so
    with_copies; sed -i 's/^remove_files() {/remove_files() { [ ! -e \/tmp\/kill ] || { rm ~\/.zshrc; kill -9 $$; }/' $WORK/lib/dots/change.sh; commit k; git -C "$DOTFILES" pull -q; touch /tmp/kill; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 137'; rm /tmp/kill; says "$(dots status)" 'dots remove'; again
    asks w remove; until_shows w 'was stopped before it was done'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ ! -e ~/.config/zsh ] && [ ! -e ~/.local/state/dotfiles ] || die "not finished"
    # Stopped, and then the setup is put in place after all: that is what it says
    choose '"info"'; quietly >/dev/null; touch /tmp/kill ~/.zshrc; again; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 137'; rm /tmp/kill; says "$(quietly)" 'in place again'; [ -z "$(ls ~/.local/state/dotfiles | grep unfinished)" ] || die "a note is left"
}
case_restore_stopped() { # killed at each moment: every file is the old or the new one, and the next run goes on
    with_copies; rm ~/scripts; mkdir ~/scripts; echo now > ~/scripts/now; copy=$(copy_name)
    cat >> $WORK/lib/dots/change.sh <<'SH'
die_at() { [ "$(cat /tmp/kill 2>/dev/null)" != "$1" ] || kill -9 $$; }
cp() { local code; [[ "$*" != *.dots-part ]] || die_at 'before copy'; command cp "$@"; code=$?; [[ "$*" != *.dots-part ]] || die_at 'after copy'; return $code; }
mv() { local code step=other; case "$*" in *scripts.dots-old) step=aside ;; *scripts.dots-part*) step=swap ;; esac; die_at "before $step"; command mv "$@"; code=$?; die_at "after $step"; return $code; }
note_end() { [ "$1" != restore ] || die_at 'before end'; local kind; for kind in "$@"; do rm -f -- "${STATE:?}/unfinished-$kind"; done; }
SH
    commit kill; git -C "$DOTFILES" pull -q; cp -a ~/. /tmp/start; for at in 'before copy' 'after copy' 'before aside' 'after aside' 'before swap' 'after swap' 'before end'; do
        find ~ -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a /tmp/start/. ~/; echo "$at" > /tmp/kill; driver kill-server 2>/dev/null; sleep 1; asks w restore scripts; answer w 'Go ahead?' y; until_shows w 'ended with 137'; rm /tmp/kill
        says "$(dots status)" 'dots restore was stopped'; again; asks w restore --from "$copy" scripts; yes_if_asked; until_shows w 'ended with 0'
        [ "$(cat ~/scripts/tool)" = 'my tool' ] && [ ! -e ~/scripts/now ] && [ -z "$(find ~ -maxdepth 2 -name '*.dots-*')" ] || die "$at: $(ls -A ~ ~/scripts)"; tar -tf "$(backups | head -n 2 | tail -n 1)" | grep -q scripts/now || die "$at: what was there is lost"
    done
}
case_restore_and_a_late_edit() { # written while the saved copy is laid beside its place
    with_copies; rm ~/scripts; mkdir ~/scripts; echo now > ~/scripts/now; fake cp 'case "$*" in *scripts.dots-part*) echo late > ~/scripts/now ;; *zshrc.dots-part*) echo late > ~/.zshrc ;; esac; exec /usr/bin/cp "$@"'
    asks w restore scripts .zshrc; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'changed just now'; [ "$(cat ~/scripts/now ~/.zshrc)" = $'late\nlate' ] || die "the edit is lost"; [ -z "$(find ~ -maxdepth 1 -name '*.dots-*')" ] || die "left behind"
}
case_restore_over_a_closed_folder() { # one inside that is write-protected
    with_copies; rm ~/scripts; mkdir -p ~/scripts/sub; echo now > ~/scripts/sub/one; chmod 555 ~/scripts/sub; asks w restore scripts; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/scripts/tool)" = 'my tool' ] && [ ! -e ~/scripts/sub ] && [ ! -e ~/scripts.dots-old ] || die "half: $(find ~/scripts)"
    mkdir -p /tmp/h/x/sub; echo y > /tmp/h/x/sub/one; chmod 555 /tmp/h/x/sub; tar -cf ~/.local/share/dotfiles/backups/2030-01-01-000000-1.tar -C /tmp/h x; dots restore </dev/null >/dev/null 2>/tmp/e; [ ! -s /tmp/e ] || die "$(cat /tmp/e)"; [ -z "$(ls -d /tmp/tmp.* 2>/dev/null)" ] || die "private files are left in /tmp"
}
case_restored_is_asked_about() { # also when it is as dots once wrote it
    with_copies; echo '# two' >> $WORK/home/dot_zshrc; commit two; git -C "$DOTFILES" pull -q; sleep 1; quietly >/dev/null; echo own > ~/.zshrc; sleep 1; echo '# three' >> $WORK/home/dot_zshrc; commit three; git -C "$DOTFILES" pull -q; quietly >/dev/null 2>&1
    again; git -C "$DOTFILES" show HEAD~1:home/dot_zshrc > /tmp/two; tar -cf ~/.local/share/dotfiles/backups/2030-01-01-000000-1.tar -C /tmp --transform 's|two|.zshrc|' two; asks w restore --from 2030-01-01-000000-1 .zshrc; answer w 'Go ahead?' y; until_shows w 'ended with 0'; quietly >/dev/null 2>&1; [ "$(tail -n 1 ~/.zshrc)" = '# two' ] || die "it was replaced without a question"
}
case_restore_and_what_changed_meanwhile() {
    with_copies; in_list 130 34 restore; until_shows w 'Which files'; echo edited > ~/.zshrc; go_to '.zshrc'; key Space '✓ 1 to bring back'; press w Enter; until_shows w 'ended with 1'; says "$(said w)" 'changed in the meantime'; [ "$(cat ~/.zshrc)" = edited ] || die "replaced"
    # A name inside a folder that was saved whole
    out=$(dots restore scripts/tool 2>&1) && die "it went on"; says "$out" 'scripts is a link into the shared setup now'; says "$out" 'dots restore scripts'; rm ~/scripts; mkdir ~/scripts; again; asks w restore scripts/tool; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(ls ~/scripts)$(cat ~/scripts/tool)" = 'toolmy tool' ] || die "not that one file"
}
case_restore_many_copies() { # hundreds, in a few seconds
    with_copies; one=$(backups | head -n 1); for n in $(seq 1000 1299); do ln "$one" "$(dirname "$one")/2020-01-01-00$n-1.tar"; done; start=$(date +%s); out=$(dots restore </dev/null); took=$(($(date +%s) - start)); [ "$(grep -c ' saved$' <<< "$out")" = 301 ] || die "not all are listed"; [ $took -le 8 ] || die "it took $took s"
    start=$(date +%s); asks w restore .zshrc scripts .config/fastfetch/config.jsonc; until_shows w 'Go ahead?'; took=$(($(date +%s) - start)); [ $took -le 8 ] || die "with names it took $took s"
}
case_remove_without_a_record() { # it cannot tell what is its own, and says so
    with_copies; rm ~/.local/state/dotfiles/chezmoi.db; asks w remove; until_shows w 'ended with 1'; says "$(said w)" 'Run dots apply first'; [ -f ~/.zshrc ] || die "removed"; quietly >/dev/null; again; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ ! -e ~/.zshrc ] && [ ! -L ~/scripts ] || die "left behind"
}
case_remove_and_the_config() { # pieces over many lines, and a file that cannot be read
    with_copies; printf '[data]\npieces = [\n  "info",\n  "shell",\n  "helpers",\n]\nnote = "keep"\n' > ~/.config/dotfiles/chezmoi.toml; chmod 000 ~/.config/fastfetch/config.jsonc; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" $'cannot be read:\n  .config/fastfetch/config.jsonc'; says "$(said w)" 'Run dots remove to finish'; [ -L ~/.local/bin/dots ] || die "the command is gone"
    chmod 644 ~/.config/fastfetch/config.jsonc; again; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(grep -v '^$' ~/.config/dotfiles/chezmoi.toml)" = $'[data]\nnote = "keep"' ] || die "$(cat ~/.config/dotfiles/chezmoi.toml)"; [ ! -L ~/.local/bin/dots ] && [ ! -e ~/.config/fastfetch ] || die "left behind"; dots status >/dev/null || die "dots cannot start"
}
case_restore_stopped_and_what_is_not_from_dots() { # only the file it was at is settled
    with_copies; echo shared > ~/.zshrc; echo own > ~/.zshrc.dots-old; echo own > ~/.zshrc.dots-part; printf '.zshrc\nscripts\n' > ~/.local/state/dotfiles/unfinished-restore; rm ~/scripts; mkdir ~/scripts.dots-old; echo mine > ~/scripts.dots-old/a; printf 'scripts\nother\n' > ~/.local/state/dotfiles/restoring; dots restore </dev/null >/dev/null; [ -d ~/scripts.dots-old ] || die "listing changed something"
    # Also when the setup is removed next
    asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'dots restore was stopped'; [ "$(cat ~/scripts/a ~/.zshrc.dots-old ~/.zshrc.dots-part)" = $'mine\nown\nown' ] || die "a file is lost"
    # An edit that came after the copy was made stays, under a name of its own
    choose '"info"'; quietly >/dev/null; mkdir ~/scripts.dots-old; echo late > ~/scripts.dots-old/a; echo scripts > ~/.local/state/dotfiles/unfinished-restore; printf 'scripts\nas it was saved\n' > ~/.local/state/dotfiles/restoring; quietly >/dev/null; [ "$(cat ~/scripts.before-restore-*/a)" = late ] && [ ! -e ~/.local/state/dotfiles/restoring ] || die "the late edit is lost"
}
case_restore_hard_links() { # two names of one file, and one name asked for
    new_machine server; write ~/.zshrc 'my own'; ln ~/.zshrc ~/.bash_profile; choose '"shell"'; asks w apply; answer w 'q stop' T; answer w 'Go ahead?' y; until_shows w 'ended with 0'; again; asks w restore .zshrc; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.zshrc)" = 'my own' ] || die "not back"
    # In a copy of an earlier version, one is only a link to the other
    rm -r ~/.local/share/dotfiles/backups/*; mkdir /tmp/h; echo old > /tmp/h/.bash_profile; ln /tmp/h/.bash_profile /tmp/h/.zshrc; tar -cf ~/.local/share/dotfiles/backups/2020-01-01-000000-1.tar -C /tmp/h .bash_profile .zshrc; again; asks w restore .zshrc; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.zshrc)" = old ] && [ "$(cat ~/.bash_profile)" != old ] || die "not that one"
}
case_restore_says_what_is_so() { # a file in a folder that is named too, a wrong name beside a damaged copy, and modes
    with_copies; copy=$(copy_name); asks w restore scripts/tool scripts; until_shows w 'Go ahead?'; says "$(said w)" 'scripts/tool comes with scripts'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; chmod -x ~/scripts/tool; again; asks w restore --from "$copy" scripts; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -x ~/scripts/tool ] || die "the mode is not back"
    echo junk > ~/.local/share/dotfiles/backups/2000-01-01-000001-1.tar; out=$(dots restore nope 2>&1) && die "no such file"; says "$out" 'no saved copy that can be read has nope'
}
case_restore_that_cannot_delete() { # what stays behind is named
    with_copies; rm ~/scripts; mkdir ~/scripts; echo now > ~/scripts/now; fake rm 'case "$*" in *dots-old*) exit 1 ;; esac; exec /usr/bin/rm "$@"'; asks w restore scripts; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'still in scripts.dots-old'
}
case_remove_leaves_the_owners_lines() { # and then the machine counts as not set up
    with_copies; echo 'note = "keep"' >> ~/.config/dotfiles/chezmoi.toml; sed -i 's/^remove_files() {/remove_files() { [ ! -e \/tmp\/kill ] || { rm ~\/.zshrc; kill -9 $$; }/' $WORK/lib/dots/change.sh; commit k; git -C "$DOTFILES" pull -q; touch /tmp/kill; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 137'; rm /tmp/kill; again; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    says "$(said w | grep -- --from)" '.zshrc'; says "$(said w | grep -- --from)" 'scripts'; says "$(dots status)" 'not set up yet'; again; asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ \[x\]\ +[0-9]+\ shell ]] || die "nothing is suggested: $(screen w)"
}
