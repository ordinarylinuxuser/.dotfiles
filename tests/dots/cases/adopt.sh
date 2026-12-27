# dots adopt: a machine of the old layout moves over (DOT-10). Read by cases.sh, after old-layout.sh.
# shellcheck shell=bash

# A machine in use: linked file by file, or as whole folders when those are not there yet. With two files
# changed, a stash, a commit, files that programs left, and jobs that are links into the clone.
in_use() { # files or folders
    [ "$1" = folders ] || mkdir -p ~/.config ~/.local/share
    old_machine; (cd "$DOTFILES" && git config user.name Me && echo s >> .aliases.zsh && git stash -q && echo '# mine' >> .config/MangoHud/MangoHud.conf && git commit -qam 'never shared')
    echo 'alias mine=1' >> "$DOTFILES/.zshrc"; echo 'set -g status-position bottom' >> "$DOTFILES/.config/tmux/tmux.conf"; echo '{}' > "$DOTFILES/.config/nvim/lazy-lock.json"; echo left > "$DOTFILES/.config/superfile/by-the-app"
    mkdir -p ~/.config/systemd/user; ln -s "$DOTFILES/scripts/toggle-hdr.sh" "$DOTFILES/scripts/server_backup/backup-immich.service" ~/.config/systemd/user/
    fake systemctl 'echo "$*" >> /tmp/systemctl; case "$*" in *show*) printf "Id=backup-immich.timer\nLoadState=loaded\nActiveState=active\nNextElapseUSecRealtime=Fri\n\n" ;; esac'
    (beside_it); machine server; OLD_CLONE=$DOTFILES; contents > /tmp/c1
}
adopts() { (DOTFILES=~/.dotfiles-new; asks w adopt); }
# The usual dots after it: the pieces that suit this machine, one answer for all files, and yes
finishes() { # T to take the shared files, or K to keep those from here, and a question at the end
    local last _
    until_shows w 'Enter to go on'; press w '' Enter
    for _ in $(seq 12); do
        until_true '[[ $(screen w | grep . | tail -n 1) == *: || $(said w) == *"ended with"* ]]'; last=$(screen w | grep . | tail -n 3)
        case $last in *'Go ahead?'*) break ;; *'d see the differences'*) press w s Enter ;; *'d see the difference'*) press w "$1" Enter ;; esac
        sleep 0.5
    done
    answer w 'Go ahead?' y; [ -z "${2:-}" ] || { until_shows w "$2"; sleep 0.3; press w '' Enter; }; until_shows w 'ended with 0'
}
unchanged() { contents | grep -v ' /home/t/\.dotfiles-\(new\|adopt\)/' > /tmp/c2; grep -v ' /home/t/\.dotfiles-\(new\|adopt\)/' /tmp/c1 | diff - /tmp/c2 || die "a file changed"; }
into_the_clone() { find ~ -path ~/.dotfiles-old -prune -o -path "$OLD_CLONE" -prune -o -path ~/.dotfiles-new -prune -o -type l -lname '*.dotfiles/*' -print; }
adopted() { # what is so on each machine that moved
    [ ! -e ~/.dotfiles-new ] && [ -d ~/.dotfiles-old/.git ] && [ "$(git -C "$OLD_CLONE" rev-parse HEAD)" = "$(git -C $UP rev-parse master)" ] || die "the clones did not change places"
    [ "$(git -C ~/.dotfiles-old stash list | wc -l)" = 1 ] && [ "$(git -C ~/.dotfiles-old log -1 --format=%s)" = 'never shared' ] && grep -q 'alias mine=1' ~/.dotfiles-old/.zshrc || die "the old clone is not whole"
    [ -z "$(git -C ~/.dotfiles-old status --porcelain | grep '^ D')" ] || die "files are gone from the old clone: $(git -C ~/.dotfiles-old status --porcelain)"
    [ -z "$(into_the_clone | grep -v 'systemd/user\|/scripts$\|\.local/bin/dots$\|/app/link$')" ] || die "still links: $(into_the_clone)"; [ -e ~/.config/systemd/user/toggle-hdr.sh ] || die "the job leads nowhere"; [ "$(git -C "$OLD_CLONE" config user.name)" = Me ] || die "the name for commits is gone"
    [ "$(ls ~/.config/nvim/lua/plugins | tr '\n' ' ')" = 'editing.lua finding.lua languages.lua look.lua ' ] || die "old files of the editor stay: $(ls ~/.config/nvim/lua/plugins)"; [ ! -e ~/.config/superfile/theme/nord.toml ] || die "an old theme stays"; [ -f ~/.config/superfile/by-the-app ] || die "a file of the owner's is gone"
}
case_adopt_linked_files() { # DOT-10.1 to 6: what is only there is said first, only what was changed is asked about, and nothing is lost
    in_use files; adopts; until_shows w 'Go ahead?'; out=$(said w); for word in '  .zshrc' '  .config/tmux/tmux.conf' 'never shared' 'stash@{0}' 'by-the-app' 'What happens'; do says "$out" "$word"; done; says_not "$out" '  .config/sesh/sesh.toml'; [ ! -e ~/.dotfiles-adopt ] || die "it began before the yes"
    press w y Enter; finishes T; adopted; asked=$(said w | sed -n '/^Yours, and different/,/^$/p'); says "$asked" .zshrc; says "$asked" tmux.conf; says_not "$asked" .bash_profile; says_not "$asked" nvim; says_not "$asked" superfile
    out=$(said w); says "$out" 'Kept from before'; says "$out" '.zshrc.patch'; grep -q '^+alias mine=1' ~/.dotfiles-adopt/yours/.zshrc.patch || die "no patch"; [ "$(stat -c %a ~/.dotfiles-adopt)" = 700 ] || die "others can read it"; [ "$(dots diff)" = 'Nothing differs from the shared setup.' ] || die "$(dots diff)"; [ "$(zsh -ic 'echo ok' 2>/dev/null | tail -n 1)" = ok ] || die "the shell"
    says "$(cat /tmp/systemctl)" daemon-reload; ! grep -qE '(^| )(start|restart|enable)' /tmp/systemctl || die "it started a job"; out=$(dots check 2>&1 </dev/null); says_not "$out" 'old layout'; again; adopts; until_shows w ended
}
case_adopt_linked_folders() { # what programs wrote stays where they find it, and a link in the folder still leads to its place
    in_use folders; [ -L ~/.config ] && [ -L ~/.local ] || die "not linked as folders"; mkdir -p ~/.config/app; echo data > ~/.config/app/state; ln -s ../../elsewhere ~/.config/app/link; mkdir "$DOTFILES/elsewhere"; was=$(readlink -m ~/.config/app/link); contents > /tmp/c1; adopts; answer_yes; finishes T; adopted
    [ -d ~/.config ] && [ ! -L ~/.config ] && [ ! -L ~/.local ] || die "still a link"; [ "$(cat ~/.config/app/state)" = data ] || die "the data of an app is gone"; [ "$(readlink -m ~/.config/app/link)" = "$was" ] || die "it leads to $(readlink -m ~/.config/app/link), not $was"; [ -z "$(git -C "$OLD_CLONE" status --porcelain)" ] || die "the new clone has changes"
}
answer_yes() { until_shows w 'Go ahead?'; sleep 0.3; press w y Enter; }
case_adopt_keeps_mine() { # a file kept as it is, and what it reads
    in_use files; adopts; answer_yes; finishes K; adopted; grep -q 'alias mine=1' ~/.zshrc && [ -f ~/.aliases.zsh ] || die "mine is not kept"; says "$(dots status)" .zshrc; [ "$(zsh -ic 'alias mine' 2>/dev/null | tail -n 1)" = mine=1 ] || die "the shell"
}
case_adopt_stopped() { # after the save, halfway through the links, and between the two clones
    for kind in files folders; do
        cd /; rm -rf /home/t/{*,.[!.]*} $UP $WORK /tmp/systemctl; cd ~ || exit; in_use $kind; sed -i 's/^ *cut_loose || fail/exit 7; &/' ~/.dotfiles-new/lib/dots/adopt.sh; git -C ~/.dotfiles-new commit -qam x; adopts; answer_yes; until_shows w 'ended with 7'; unchanged; git -C ~/.dotfiles-new reset -q --hard origin/master
        # The first of them done, the rest not
        read -r name what < ~/.dotfiles-adopt/links; if [ "$what" = folder ]; then rm ~/"$name"; else cp -aL ~/"$name" /tmp/part; mv -T /tmp/part ~/"$name"; fi
        again; sed -i 's/^    mv -T -- "\$REPO" "\$old" ||/    exit 8\n    mv -T -- "$REPO" "$old" ||/' ~/.dotfiles-new/lib/dots/adopt.sh; adopts; until_shows w 'ended with 8'; [ ! -e "$OLD_CLONE" ] && [ -d ~/.dotfiles-old ] || die "not between the two"; git -C ~/.dotfiles-new checkout -q .
        again; adopts; until_shows w 'Going on where it was stopped'; finishes T; adopted; again
    done
}
case_adopt_refuses() { # on a machine that has nothing to move, without a terminal, and with something in the way
    set_up; asks w adopt; until_shows w 'ended with 1'; says "$(said w)" 'nothing to move'; again; cd /; rm -rf /home/t/{*,.[!.]*} $UP $WORK; cd ~ || exit; in_use files; says "$(~/.dotfiles-new/bin/dots check 2>&1 </dev/null)" 'files-new/bin/dots adopt'; choose '"shell"'; out=$(~/.dotfiles-new/bin/dots apply --unattended 2>&1) && die "it goes on"; says "$out" 'files-new/bin/dots adopt'; rm ~/.config/dotfiles/chezmoi.toml; out=$(~/.dotfiles-new/bin/dots adopt 2>&1 </dev/null) && die "without a terminal"; says "$out" 'needs a terminal'
    mkdir ~/.dotfiles-old; adopts; until_shows w 'ended with 1'; says "$(said w)" 'is there already'; rmdir ~/.dotfiles-old; again; adopts; until_shows w 'Go ahead?'; press w '' Enter; until_shows w 'Nothing was changed'; [ ! -e ~/.dotfiles-adopt ] || die "something is left"
}
case_adopt_in_use() { # a program that has a file of the clone open, and a job with a script of its own version
    in_use files; echo '# mine' >> "$DOTFILES/scripts/toggle-hdr.sh"; write ~/.config/systemd/user/mine.service '[Service]' 'ExecStart=%h/.dotfiles/scripts/toggle-hdr.sh'; sleep 99 < "$DOTFILES/.config/sesh/sesh.toml" & adopts; until_shows w 'Go ahead?'; says "$(said w)" 'mine.service uses scripts/toggle-hdr.sh, which is another version now'; says "$(said w)" 'backup-immich.service, which the setup has no more'; press w y Enter; until_shows w 'could lose what they write'; says "$(said w)" 'sleep ('; kill %1; sleep 0.2; press w '' Enter; finishes T; adopted
}
case_adopt_and_back() { # what the README says for that: the clones get their old names, and each file what it held
    in_use folders; adopts; answer_yes; finishes T; adopted; echo new > ~/.config/since; echo newer > ~/.config/superfile/by-the-app; again; open_dots w 150 40 remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    sed -n '/^dots remove$/,/^```/p' /new/README.md | grep '^mv\|^tar' > /tmp/back; [ "$(wc -l < /tmp/back)" = 3 ] && bash -e /tmp/back || die "the way back"; [ "$(cat ~/.config/superfile/by-the-app)" = newer ] || die "a newer file is lost"; grep -q 'alias mine=1' ~/.zshrc && grep -q 'status-position bottom' ~/.config/tmux/tmux.conf && [ -f ~/.config/nvim/lua/plugins/lsp.lua ] && [ "$(cat ~/.config/since)" = new ] || die "not as before"; [ "$(zsh -ic 'alias mine' 2>/dev/null | tail -n 1)" = mine=1 ] || die "the shell"
}
case_adopt_an_old_clone_that_cannot_pull() { # its address is parked, and it has files of its own under names that the setup took since, a worktree, and a branch of its own
    in_use files; git -C "$DOTFILES" remote set-url origin parked; git -C "$DOTFILES" stash -q; git -C "$DOTFILES" switch -qc own; mkdir -p "$DOTFILES/home"; echo x > "$DOTFILES/home/dot_zshrc"; git -C "$DOTFILES" worktree add -q ~/tree -b side; git -C "$DOTFILES" worktree add -q .cache/inside -b inside; adopts; until_shows w 'Go ahead?'; says "$(said w)" 'home/dot_zshrc'; press w y Enter; finishes T
    [ "$(cat ~/.dotfiles-old/home/dot_zshrc)" = x ] && [ "$(git -C ~/.dotfiles-old symbolic-ref --short HEAD)" = own ] || die "the old clone changed"; git -C ~/tree status > /dev/null && git -C ~/.dotfiles-old/.cache/inside status > /dev/null || die "a worktree lost its clone"; [ "$(git -C "$DOTFILES" remote get-url origin)" = $UP ] || die "the new clone is parked too"
}
case_adopt_edited_meanwhile() { # while the question is open: asked about, and never taken for untouched
    in_use files; adopts; until_shows w 'Go ahead?'; echo '# late' >> "$DOTFILES/.config/sesh/sesh.toml"; press w y Enter; finishes K; grep -q '# late' ~/.config/sesh/sesh.toml || die "an edit was taken for none"; grep -q '# late' ~/.dotfiles-adopt/yours/.config/sesh/sesh.toml.patch || die "no patch of it"
}
case_adopt_edited_after_a_stop() {
    in_use files; sed -i 's/^ *cut_loose || fail/exit 7; &/' ~/.dotfiles-new/lib/dots/adopt.sh; git -C ~/.dotfiles-new commit -qam x; adopts; answer_yes; until_shows w 'ended with 7'; git -C ~/.dotfiles-new reset -q --hard origin/master; echo '# late' >> "$DOTFILES/.config/sesh/sesh.toml"; again; adopts; finishes K; grep -q '# late' ~/.config/sesh/sesh.toml || die "an edit was taken for none"
}
case_adopt_what_a_kept_file_reads() { # an old file stays while the one that reads it does
    in_use files; echo '-- mine' >> "$DOTFILES/.config/nvim/init.lua"; adopts; answer_yes; finishes K; [ -f ~/.config/tmux/sesh-list.sh ] && [ -f ~/.config/nvim/lua/core/init.lua ] && [ -f ~/.config/nvim/lua/plugins/noice.lua ] || die "a file that is still read went"
}
case_adopt_the_old_editor() { # its files go once the shared one is there, and those with changes of the owner's after a question
    in_use files; echo '-- mine' >> "$DOTFILES/.config/nvim/init.lua"; echo '-- mine' >> "$DOTFILES/.config/nvim/lua/plugins/lsp.lua"; adopts; answer_yes; finishes T 'would load them too'; says "$(said w)" 'Kept from before'; again; asks w; until_shows w 'Enter to go on'; press w '' Enter; until_shows w 'ended with 0'; says_not "$(said w)" 'Kept from before'; grep -q mine ~/.dotfiles-adopt/away/.config/nvim/lua/plugins/lsp.lua || die "not kept"; adopted
}
case_adopt_a_folder_with_other_clones() { # such as add-ons of the editor, which no save can hold, and a name with a letter of its own
    in_use folders; one=~/.local/share/nvim/lazy/one; git init -q $one; echo x > $one/file; git -C $one add -A; git -C $one commit -qm x; echo hi > "$DOTFILES/.config/superfile/é b"; adopts; answer_yes; finishes T; adopted; [ -z "$(git -C $one status --porcelain)" ] && [ -f $one/file ] || die "the other clone is gone"; [ -f ~/.config/superfile/'é b' ] || die "the name"
}
case_adopt_a_dead_link() { # to a file that was deleted in the old clone and that the new one has
    in_use files; mv "$DOTFILES/.bash_profile" /tmp/gone; adopts; until_shows w 'Go ahead?'; says "$(said w)" 'deleted there'; press w y Enter; finishes T; [ -f ~/.bash_profile ] && [ ! -L ~/.bash_profile ] || die "no file"
}
case_adopt_again_after_the_swap() { # the line of the README once more, after the window was closed at the questions
    in_use folders; adopts; answer_yes; until_shows w 'Enter to go on'; again; git clone -q $UP ~/.dotfiles-new; adopts; until_shows w 'ended with 0'; says "$(said w)" 'changed places already'; [ -z "$(git -C ~/.dotfiles status --porcelain)" ] || die "something came into the new clone"
}
case_adopt_finished_later() { # stopped at the questions after the swap: a later run of dots does what was left
    in_use files; echo '-- mine' >> "$DOTFILES/.config/nvim/init.lua"; echo '-- mine' >> "$DOTFILES/.config/nvim/lua/plugins/lsp.lua"; adopts; answer_yes; until_shows w 'Enter to go on'; press w q Enter; until_shows w 'was not finished'; [ -f ~/.config/nvim/lua/plugins/lsp.lua ] || die "it went too early"; again; asks w; finishes T 'would load them too'; adopted; [ ! -e ~/.config/nvim/lua/core ] || die "old files stay"
}
case_adopt_hidden_from_git() { # a change that git was told to leave alone is still one of the owner's
    in_use files; echo '# hidden' >> "$DOTFILES/.config/sesh/sesh.toml"; git -C "$DOTFILES" update-index --skip-worktree .config/sesh/sesh.toml; adopts; until_shows w 'Go ahead?'; says "$(said w)" sesh.toml; press w y Enter; finishes K; grep -q '# hidden' ~/.config/sesh/sesh.toml || die "it was taken for untouched"; grep -q '^+# hidden' ~/.dotfiles-adopt/yours/.config/sesh/sesh.toml.patch || die "no patch of it"
}
case_adopt_from_a_strangers_folder() { # SEC-053: the settings of that folder can name a program for the address of the old clone
    in_use files; git -C "$DOTFILES" remote set-url origin https://github.com/who/dots; unpacked; adopts; answer_yes; until_shows w 'Enter to go on'; not_sprung "dots adopt"
}
case_adopt_refuses_before_it_begins() { # links into two clones, a fresh clone that was changed, and one on another disk
    in_use files; git clone -q "$DOTFILES" ~/second; ln -sfn ~/second/.bash_profile ~/.bash_profile; no() { again; adopts; until_shows w 'ended with 1'; says "$(said w)" "$1"; [ ! -e ~/.dotfiles-adopt ] || die "it began: $1"; }; no 'more than one clone'; ln -sfn "$DOTFILES/.bash_profile" ~/.bash_profile; echo x >> ~/.dotfiles-new/README.md; no 'not as it was cloned'; git -C ~/.dotfiles-new checkout -q .; git clone -q $UP /tmp/elsewhere; again; (DOTFILES=/tmp/elsewhere; asks w adopt); until_shows w 'ended with 1'; says "$(said w)" 'not on one disk'
}
case_adopt_refuses_before_the_swap() { # a script that runs, a link that still leads into the old clone, and a second name that fails
    in_use files; new=~/.dotfiles-new/lib/dots/adopt.sh; printf '#!/bin/sh\nexec sleep 60\n' > "$DOTFILES/scripts/mine.sh"; sed -i 's|^ *nobody_uses "$old/scripts"|( exec -a "$old/scripts/mine.sh" sleep 60 8<\&- \& ); sleep 0.3; &|; s|^ *mv -T -- "$REPO" "$old" .*{|false \|\| {|' $new; git -C ~/.dotfiles-new commit -qam x; adopts; answer_yes; until_shows w 'use a file of it'; says "$(said w)" 'sleep ('; press w g Enter; until_shows w 'is back where it was'; until_shows w 'ended with 1'; [ -d "$DOTFILES/.git" ] && [ ! -e ~/.dotfiles-old ] || die "the old clone is not back"; pkill -f scripts/mine.sh
    git -C ~/.dotfiles-new reset -q --hard origin/master; mv ~/.config/sesh /tmp/sesh; ln -s "$DOTFILES/.config/sesh" ~/.config/sesh; sed -i '/config\/sesh/d' ~/.dotfiles-adopt/links; again; adopts; until_shows w 'still leads to'; until_shows w 'ended with 1'; [ -d "$DOTFILES/.git" ] || die "it swapped"
}
case_adopt_timers() { # one that is not as before is named, also with a sign in its name, and one that is as before is not
    in_use files; fake systemctl 'case "$*" in *daemon-reload*) touch /tmp/reloaded ;; *show*) printf "Id=a\\\\x2db.timer\nLoadState=loaded\nActiveState=active\nNextElapseUSecRealtime=Fri\n\nId=gone.timer\nLoadState=loaded\nActiveState=%s\n\n" "$([ -e /tmp/reloaded ] && echo inactive || echo active)" ;; esac'; adopts; answer_yes; until_shows w 'Enter to go on'; out=$(said w); says "$out" 'gone.timer was loaded and active, and is loaded and inactive'; says_not "$out" 'x2db.timer was'; says "$out" 'x2db.timer, next Fri'
}
case_adopt_cannot_put_away() { # an old file that could not be moved is named, and the next run tries again
    in_use files; echo '# mine' >> "$DOTFILES/.config/tmux/tmux.conf"; adopts; answer_yes; until_shows w 'Enter to go on'; [ -s ~/.dotfiles-adopt/later ] || die "nothing to put away"; : > ~/.dotfiles-adopt/away; finishes T; says "$(said w)" '~/.config/tmux/sesh-list.sh is still there'; says "$(said w)" 'To try that again: dots'; [ ! -e ~/.dotfiles-adopt/done ] || die "it says that nothing is left"
    rm ~/.dotfiles-adopt/away; again; asks w; until_shows w 'Enter to go on'; press w '' Enter; until_shows w 'ended with 0'; [ -e ~/.dotfiles-adopt/done ] && [ -f ~/.dotfiles-adopt/away/.config/tmux/sesh-list.sh ] || die "not moved: $(said w)"
}
case_adopt_once_it_is_done() { # another clone changes nothing any more, also when the old one was thrown away
    in_use files; echo keep > ~/.zshrc.part; git -C "$DOTFILES" remote set-url origin "$UP/"; adopts; answer_yes; finishes T; adopted; says "$(said w)" "Updates come from the address of the old clone: $UP/"; [ "$(cat ~/.zshrc.part)" = keep ] || die "a file with that name is gone"
    again; rm -rf ~/.dotfiles-old; git clone -q $UP ~/.dotfiles-new; was=$(stat -c %i ~/.dotfiles); adopts; until_shows w 'ended with 0'; says "$(said w)" 'moved over already'; [ "$(stat -c %i ~/.dotfiles)" = "$was" ] && [ -d ~/.dotfiles-new ] || die "it swapped"
}
