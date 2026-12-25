# dots update: the newest version, shown first, and the clone moved only after the yes (DOT-19).
# Read by cases.sh.
# shellcheck shell=bash

# A machine that is set up, with a newer version waiting
newer() { # the pieces, then what the new version changes, run in the shared repo
    new_machine server; choose "$1"; quietly >/dev/null 2>&1; (cd $WORK && eval "$2"); commit "${3:-a newer look}"
}
head_of() { git -C "$1" rev-parse HEAD; }
notes() { ls ~/.local/state/dotfiles 2>/dev/null | grep -v "^chezmoi.db$\|^kept-for-jobs$"; }
moved() { [ "$(head_of "$DOTFILES")" = "$(head_of $WORK)" ]; }
case_update() { # it shows what is new and what changes, and moves after the yes
    newer '"info", "sessions"' 'echo "// newer" >> home/dot_config/fastfetch/config.jsonc; git rm -q home/dot_config/tmux/tmux.conf; sed -i "s|\"\\.config/tmux/tmux.conf\", ||; s|, \"\\.config/tmux/tmux.conf\"||; s|\"\\.config/tmux/tmux.conf\"||" home/.chezmoidata/pieces.toml; echo x > home/dot_config/fastfetch/more'
    before=$(picture | grep -v '\.local/state'); asks w update; until_shows w 'Go ahead?'; out=$(said w); says "$out" 'a newer look'; says "$out" '.config/fastfetch/config.jsonc'; says "$out" '.config/fastfetch/more'; moved && die "it moved before the yes"
    press w '' Enter; until_shows w 'ended with 1'; [ "$before" = "$(picture | grep -v '\.local/state')" ] || die "stopping changed something"; moved && die "it moved without a yes"
    again; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 0'; moved || die "the clone did not move"; clean; grep -q newer ~/.config/fastfetch/config.jsonc && [ -f ~/.config/fastfetch/more ] && [ ! -e ~/.config/tmux/tmux.conf ] || die "not updated: $(said w)"
    says_not "$(saved .config/fastfetch/config.jsonc)" newer; [ "$(readlink ~/.local/bin/dots)" = "$DOTFILES/bin/dots" ] || die "dots leads to $(readlink ~/.local/bin/dots)"; [ -z "$(notes)" ] || die "it says it is not done"
    again; asks w update; until_shows w 'ended with 0'; says "$(said w)" 'This is the newest version'; says "$(said w)" 'Nothing had to change'; [ -z "$(ls -d /tmp/tmp.* 2>/dev/null)" ] || die "it left $(ls -d /tmp/tmp.*)"
}
case_update_in_the_list() { # the first row says what is new
    newer '"info"' 'echo "// newer" >> home/dot_config/fastfetch/config.jsonc' 'a newer look for the summary'; in_list 130 34 update; until_shows w 'What is new'; until_shows w '★ a newer look for the summary'; says "$(screen w)" '1 changes'; says "$(screen w)" '~ update'; press w Enter; until_shows w 'Go ahead?'; says "$(said w)" '1 updated'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; moved || die "not moved"
}
case_update_of_the_setup_only() { # no file here changes, and the clone still moves
    newer '"info"' 'echo x > docs/new'; asks w update; until_shows w 'Go ahead?'; says "$(said w)" 'No file here changes'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; moved || die "not moved"
}
case_update_and_mine() { # DOT-19.2 and 3: what is the owner's survives, and is asked about when both changed
    newer '"info", "shell"' 'echo "// newer" >> home/dot_config/fastfetch/config.jsonc; echo "# newer" >> home/dot_zshrc; write home/dot_config/zsh/pieces/extra.zsh shared; sed -i "s|\"\\.zshrc\"|\".zshrc\", \".config/zsh/pieces/extra.zsh\"|" home/.chezmoidata/pieces.toml'
    echo '// mine' >> ~/.config/fastfetch/config.jsonc; write "$LOCAL/zsh.zsh" 'alias here=1'; write ~/.config/zsh/pieces/extra.zsh own
    asks w update; answer w 'fastfetch/config.jsonc was changed here' k; answer w 'extra.zsh was here before' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ "$(tail -n 1 ~/.config/fastfetch/config.jsonc)" = '// mine' ] && [ "$(cat "$LOCAL/zsh.zsh")" = 'alias here=1' ] && [ "$(cat ~/.config/zsh/pieces/extra.zsh)" = shared ] && [ "$(saved .config/zsh/pieces/extra.zsh)" = own ] && grep -q newer ~/.zshrc || die "not as answered"
    [ -z "$(grep -rlE '^(<<<<<<<|>>>>>>>)' ~/.config ~/.zshrc)" ] || die "a conflict mark"
}
case_update_without_a_network() {
    newer '"info"' 'echo x >> home/dot_config/fastfetch/config.jsonc'; mv $UP $UP.off; before=$(picture | grep -v FETCH_HEAD); asks w update; until_shows w 'ended with 1'; says "$(said w)" 'could not reach'; says "$(said w)" 'nothing was changed'; says "$(said w)" 'dots update again'; [ "$before" = "$(picture | grep -v FETCH_HEAD)" ] || die "something changed"
}
case_update_refuses() { # commits of this machine, edits in the clone, no terminal, not set up
    newer '"info"' 'echo x >> home/dot_config/fastfetch/config.jsonc'; out=$(dots update 2>&1 </dev/null) && die "without a terminal"; says "$out" 'needs a terminal'
    echo x >> "$DOTFILES/home/dot_zshrc"; asks w update; until_shows w 'ended with 1'; says "$(said w)" 'not shared'; git -C "$DOTFILES" checkout -q home; git -C "$DOTFILES" commit -q --allow-empty -m mine; again; asks w update; until_shows w 'ended with 1'; says "$(said w)" 'commits that are not shared'; git -C "$DOTFILES" reset -q --hard HEAD~1
    # A file that git would have to replace is found by git, after the yes, and nothing else happens
    write "$DOTFILES/docs/new" own; (cd $WORK && echo x > docs/new); commit more; again; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'nothing was changed'; [ "$(cat "$DOTFILES/docs/new")" = own ] && [ -z "$(notes)" ] || die "it went on"; ! grep -q '^x' ~/.config/fastfetch/config.jsonc || die "a file was written"
}
case_update_across_a_new_layout() { # DOT-19.6: many versions behind, the parts of dots elsewhere, fields renamed, files moved
    newer '"info", "shell"' 'git mv lib/dots lib/parts; sed -i "s|lib/dots|lib/parts|g" bin/dots lib/parts/*.sh; git mv home/dot_config/fastfetch home/dot_config/summary; sed -i "s|\.config/fastfetch|.config/summary|; s/^needs_piece/stands_on/" home/.chezmoidata/pieces.toml; sed -i "s/needs_piece/stands_on/g" lib/parts/*.sh'
    for n in 1 2 3; do echo "# $n" >> $WORK/home/dot_zshrc; commit "step $n"; done
    asks w update; until_shows w 'Go ahead?'; says "$(said w)" 'step 2'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; moved || die "not moved"; [ -f ~/.config/summary/config.jsonc ] && [ ! -e ~/.config/fastfetch ] && grep -q '# 3' ~/.zshrc || die "not caught up"; says "$(dots status)" 'Nothing differs'
}
case_update_and_a_job() { # DOT-19.5: what a job here uses is kept, in the clone and in the home folder
    newer '"info", "helpers"' 'git rm -q scripts/pci_groups.sh scripts/toggle-hdr.sh home/dot_config/fastfetch/config.jsonc; mkdir -p home/dot_config/fastfetch; echo x > home/dot_config/fastfetch/other'
    write ~/.config/systemd/user/mine.service '[Service]' "ExecStart=$DOTFILES/scripts/pci_groups.sh"; write ~/.config/autostart/x.desktop 'Exec=sh -c "fastfetch -c ~/.config/fastfetch/config.jsonc"'
    asks w update; until_shows w 'Go ahead?'; says "$(said w)" 'a job here uses it'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; out=$(said w); says "$out" 'scripts/pci_groups.sh, in ~/.config/systemd/user/mine.service'; says "$out" '.config/fastfetch/config.jsonc, in ~/.config/autostart/x.desktop'
    [ -x "$DOTFILES/scripts/pci_groups.sh" ] && [ ! -e "$DOTFILES/scripts/toggle-hdr.sh" ] && [ -f ~/.config/fastfetch/config.jsonc ] || die "the job lost its file"
}
case_update_stopped() { # DOT-09.3 and DOT-19.4: killed at each step, every file is old or new, and the next run finishes
    newer '"info", "shell", "sessions"' 'for f in home/dot_zshrc home/dot_config/tmux/tmux.conf; do echo "# newer" >> $f; done'; rm -rf /tmp/start; cp -a ~/. /tmp/start; for step in back_up move_checkout write_files note_the_same remove_files show_restarts; do for when in before after; do
        find ~ -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a /tmp/start/. ~/
        (cd $WORK && git checkout -q HEAD -- lib && python3 - $step $when <<'PY'
import sys, glob, re
step, when = sys.argv[1:]
for p in glob.glob('lib/dots/*.sh'):
    s = open(p).read()
    if when == 'before': s2 = re.sub(r'(?m)^%s\(\) \{.*$' % step, lambda m: m.group(0) + '\n    [ ! -e /tmp/kill ] || kill -9 $$', s)
    else: s2 = s.replace('\n%s() {' % step, '\nreal_%s() {' % step) + ('\n%s() { real_%s "$@"; [ ! -e /tmp/kill ] || kill -9 $$; }\n' % (step, step) if '\n%s() {' % step in s else '')
    open(p, 'w').write(s2)
PY
        ); commit "$step $when" 2>/dev/null; touch /tmp/kill; again; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 137'; rm /tmp/kill
        for f in .zshrc .config/tmux/tmux.conf; do cmp -s ~/$f /tmp/start/$f || [ "$(tail -n 1 ~/$f)" = '# newer' ] || die "$step $when: $f is neither"; done
        if [ -n "$(notes)" ]; then says "$(dots status)" 'stopped before it was done'; fi
        stopped=$(notes); again; asks w update; yes_if_asked; until_shows w 'ended with 0'
        [ -z "$stopped" ] || says "$(said w)" 'this one finished it'; moved || die "$step $when: not moved"; says "$(dots status)" 'Nothing differs'; [ -z "$(notes)" ] || die "$step $when: still not done"
    done; done
}
case_update_cut_off_in_git() { # the power went while git moved the clone: it says how to set that right
    newer '"info"' 'echo x >> home/dot_config/fastfetch/config.jsonc'; git -C "$DOTFILES" fetch -q; touch ~/.local/state/dotfiles/unfinished-setup; write ~/.local/state/dotfiles/moving "$(head_of "$DOTFILES") $(head_of $WORK)"; echo x >> "$DOTFILES/home/dot_config/fastfetch/config.jsonc"; touch "$DOTFILES/.git/index.lock"
    out=$("$DOTFILES/bin/dots" apply --unattended 2>&1) && die "it went on"; says "$out" 'cut off'; how=${out#*since: }; how=${how%%. Then*}; bash -c "$how" >/dev/null || die "$how"; moved || die "not set right"; out=$(quietly) || die "$out"; says "$out" 'this one finished it'
}
case_update_that_git_cannot_finish() { # a folder it may not write in: the clone goes back to how it was
    newer '"info"' 'echo x >> scripts/server_backup/backup_manager.sh; echo "# new" >> bin/dots; echo "# new" >> lib/dots/tree.sh; echo x >> home/dot_config/fastfetch/config.jsonc; echo x > aaa; mkdir -p zzz; echo x > zzz/new'; chmod a-w "$DOTFILES/scripts/server_backup"
    asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'nothing was changed'; chmod u+w "$DOTFILES/scripts/server_backup"; clean; moved && die "it moved"; [ -z "$(notes)" ] || die "a note is left: $(notes)"; again; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 0'; moved || die "no way on"
}
case_update_cut_off_and_a_part_is_missing() { # dots cannot even start, and still says how to go on
    newer '"info"' 'echo x > docs/new'; git -C "$DOTFILES" fetch -q; write ~/.local/state/dotfiles/moving "$(head_of "$DOTFILES") $(head_of $WORK)"; rm "$DOTFILES/lib/dots/tree.sh"; for command in status apply update; do out=$(dots $command 2>&1) && die "it went on"; says "$out" 'cut off'; done; how=${out#*since: }; how=${how%%. Then*}; bash -c "$how" >/dev/null || die "$how"; quietly >/dev/null || die "not set right"
    rm "$DOTFILES/lib/dots/tree.sh"; says "$(dots status 2>&1)" 'a part of dots is missing'
}
case_update_keeps_for_jobs_over_versions() { # the kept file is in nobody's way, and makes room when it comes back
    newer '"info"' 'git rm -q scripts/pci_groups.sh'; write ~/.config/systemd/user/m.service "ExecStart=$DOTFILES/scripts/pci_groups.sh"; for n in 1 2; do again; asks w update; yes_if_asked; until_shows w 'ended with 0'; [ -x "$DOTFILES/scripts/pci_groups.sh" ] || die "run $n: gone"; done
    # Killed after the clone moved, and before the file was put back
    mkdir -p ~/.local/state/dotfiles/for-jobs/scripts; mv "$DOTFILES/scripts/pci_groups.sh" ~/.local/state/dotfiles/for-jobs/scripts/; quietly >/dev/null || die "not finished"; [ -x "$DOTFILES/scripts/pci_groups.sh" ] && [ -z "$(notes)" ] || die "not put back"
    echo '# mine' >> "$DOTFILES/scripts/pci_groups.sh"; echo back > $WORK/scripts/pci_groups.sh; commit back; again; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat "$DOTFILES/scripts/pci_groups.sh")" = back ] || die "not the new one"; says "$(said w | tr -d '\n')" 'Yours is saved in'; [ "$(tail -n 1 ~/.local/share/dotfiles/backups/from-the-clone/*/scripts/pci_groups.sh)" = '# mine' ] || die "the edit is lost"
}
case_jobs_that_use_a_file() { # which ways of naming a file count, and which do not
    new_machine server; mkdir -p ~/.config/systemd/user ~/.config/autostart ~/scripts /tmp/system/etc/cron.daily; base=$(basename "$DOTFILES")
    try() { # what the job says, and yes or no
        printf '%s\n' "$1" > ~/.config/systemd/user/j.service; out=$(cd "$DOTFILES" && WORK=$(mktemp -d) CHECKOUT=$DOTFILES bash -c 'DOTS_TEST_SYSTEM=/tmp/system; SYSTEM=/tmp/system CHANGING=no; source lib/dots/terminal.sh; source lib/dots/work-lists.sh; source lib/dots/jobs.sh; echo scripts > $WORK/gone; echo .config/app/a.b >> $WORK/gone; printf "%s\n" scripts/dir/run.sh "scripts/caf\303\251.sh" > $WORK/leaving; printf "%b" "$(cat $WORK/leaving)" > /dev/null; find_used gone; tr "\n" " " < $WORK/used-names'); [ "$2" = "${out% }" ] || die "'$1' gave '$out' and not '$2'"
    }
    try "ExecStart=$DOTFILES/scripts/dir/run.sh -x" 'scripts/dir/run.sh'; try 'ExecStart=%h/.dotfiles/scripts/dir/run.sh' 'scripts/dir/run.sh'; try "ExecStart=/home/other/$base/scripts/dir/run.sh" 'scripts/dir/run.sh'; try 'ExecStart=$HOME/.config/app/a.b' '.config/app/a.b'; try 'Exec=sh -c "~/.config/app/a.b"' '.config/app/a.b'
    try "ExecStart=/bin/sh -c 'cd ~/.dotfiles/scripts/dir && ./run.sh'" 'scripts/dir/run.sh'; try "WorkingDirectory=$DOTFILES/scripts/dir"$'\n''ExecStart=bash run.sh' 'scripts/dir/run.sh'; try 'ExecStart=~/scripts/x.sh' 'scripts'
    try '# We want to allow scripts to spawn' ''; try 'Description=runs scripts' ''; try "# $DOTFILES/scripts/dir/run.sh" ''; try 'ExecStart=~/.config/app/a.bc' ''; try 'ExecStart=~/.config/app/a.b.bak' ''; try 'ExecStart=/opt/scripts/dir/run.sh' ''; try 'ExecStart=/usr/bin/run.sh' ''
    ln -s ~/scripts/pci.sh /tmp/system/etc/cron.daily/pci; echo x > ~/scripts/pci.sh; try 'x=1' scripts; rm /tmp/system/etc/cron.daily/pci
}
case_update_notes_are_true() { # nothing was changed, so nothing is unfinished
    newer '"info"' 'echo x >> home/dot_config/fastfetch/config.jsonc'; asks w update; until_shows w 'Go ahead?'; git -C "$DOTFILES" pull -q; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'moved in the meantime'; [ -z "$(notes)" ] || die "a note: $(notes)"
    # Ctrl-C at the offer to install, when everything is in place
    made_up_needs; choose '"info"'; again; LIST_ENV='DOTS_PLAIN=yes DOTS_INSTALL=yes' open_dots w 150 60 apply; answer w 'Go ahead?' y; until_shows w 'Install?'; press w C-c; sleep 0.5; [ -z "$(notes)" ] || die "a note after Ctrl-C: $(notes)"
}
case_update_of_scripts() { # they are used from the clone, so they are named, and shown
    newer '"info", "helpers"' 'echo "# newer" >> scripts/pci_groups.sh; git rm -q scripts/toggle-hdr.sh'; says "$(dots status)" 'behind the shared setup by 1'; asks w update; until_shows w 'Go ahead?'; out=$(said w); says "$out" 'Only scripts in the clone change'; says "$out" $'changed in the clone, where ~/scripts and jobs find them\n      scripts/pci_groups.sh'; says "$out" 'scripts/toggle-hdr.sh'; says_not "$out" 'No file here'
    again; in_list 130 34 update; until_shows w 'scripts/pci_groups.sh'; go_to 'pci_groups.sh'; until_shows w '# newer'; press w Escape
}
case_jobs_that_cannot_be_read() { # they may use a file that goes, so they are named
    newer '"info", "helpers"' 'git rm -q scripts/toggle-hdr.sh'; write /tmp/system/etc/cron.d/closed 'x'; chmod 000 /tmp/system/etc/cron.d/closed; fake crontab 'echo "you may not use this program" >&2; exit 1'; asks w update; until_shows w 'Go ahead?'; says "$(said w)" 'could not be read'; says "$(said w)" '/etc/cron.d/closed'; says "$(said w)" 'your crontab'
    fake crontab 'echo "no crontab for t" >&2; exit 1'; again; asks w update; until_shows w 'Go ahead?'; says_not "$(said w)" 'your crontab'
}
case_update_cut_off_early() { # git had only come to files that are not of dots, which counts all the same
    newer '"info"' 'echo x >> README.md; echo x > aaa; echo x >> home/dot_config/fastfetch/config.jsonc; git rm -q scripts/pci_groups.sh'; git -C "$DOTFILES" fetch -q; from=$(head_of "$DOTFILES"); write ~/.config/systemd/user/m.service "ExecStart=$DOTFILES/scripts/pci_groups.sh"
    write ~/.local/state/dotfiles/moving "$from $(head_of $WORK)"; quietly >/dev/null || die "git had not begun"; [ -z "$(notes)" ] || die "a note is left: $(notes)"
    for left in 'echo x >> README.md' 'echo x > aaa' 'rm scripts/pci_groups.sh' 'touch .git/index.lock'; do
        write ~/.local/state/dotfiles/moving "$from $(head_of $WORK)"; mkdir -p ~/.local/state/dotfiles/for-jobs/scripts; cp "$DOTFILES/scripts/pci_groups.sh" ~/.local/state/dotfiles/for-jobs/scripts/; (cd "$DOTFILES" && eval "$left"); out=$(quietly 2>&1) && die "$left: it went on"; says "$out" 'cut off'
        how=${out#*since: }; how=${how%%. Then*}; bash -c "$how" >/dev/null || die "$how"; quietly >/dev/null || die "$left: not set right"; [ -x "$DOTFILES/scripts/pci_groups.sh" ] || die "$left: the job lost its script"; rm -f "$DOTFILES/aaa" ~/.local/state/dotfiles/kept-for-jobs; git -C "$DOTFILES" clean -qfd; git -C "$DOTFILES" reset -q --hard "$from"
    done
}
case_update_goes_back_with_modes() { # and leaves what was in the way before
    newer '"info"' 'chmod -x scripts/pci_groups.sh; echo x >> scripts/server_backup/backup_manager.sh; echo x > zz-new'; chmod a-w "$DOTFILES/scripts/server_backup"; echo mine >> "$DOTFILES/AGENTS.md"; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'nothing was changed'; chmod u+w "$DOTFILES/scripts/server_backup"
    [ "$(git -C "$DOTFILES" status --porcelain)" = ' M AGENTS.md' ] || die "$(git -C "$DOTFILES" status --porcelain)"; again; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 0'; moved || die "no way on"
}
case_update_and_an_ignored_file() { # git counts it as nobody's, and it is the owner's
    newer '"info"' 'mkdir -p docs/research; echo shared > docs/research/a.md; git add -f docs/research/a.md'; write "$DOTFILES/docs/research/a.md" MINE; git -C "$DOTFILES" check-ignore -q docs/research/a.md || die "not ignored"; asks w update; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'nothing was changed'; [ "$(cat "$DOTFILES/docs/research/a.md")" = MINE ] || die "it is lost"
}
case_update_shows_a_mode() { newer '"info", "helpers"' 'chmod -x scripts/pci_groups.sh; printf "a\\0b" > scripts/binary; printf "new line\\n" > scripts/fresh.sh'; in_list 130 34 update; until_shows w 'scripts/pci_groups.sh'; go_to 'binary'; until_shows w 'It is not text'; go_to 'fresh.sh'; until_shows w '+new line'; says_not "$(screen w)" '+++'; go_to 'pci_groups.sh'; until_shows w '- mode 100755'; press w Escape; }
