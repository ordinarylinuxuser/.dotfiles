# dots check: is this machine in order (DOT-18). Read by cases.sh.
# shellcheck shell=bash

healthy() { # a machine that is set up, with the pieces named, and what they need
    local on='"shell", "sessions", "info", "node"'; new_machine server; shell_add_ons; choose "${1:-$on}"; most_programs spf az; export PATH=/tmp/fake:/most; quietly >/dev/null 2>&1 || die "not set up"; write ~/.nvm/nvm.sh 'nvm() { :; }'
}
case_check_a_healthy_machine() { # one line each, a pass, and nothing is changed
    healthy; before=$(picture | grep -v FETCH_HEAD); out=$(dots check) || die "it fails: $out"; [ "$before" = "$(picture | grep -v FETCH_HEAD)" ] || die "it changed something: $(diff <(echo "$before") <(picture | grep -v FETCH_HEAD))"
    for line in Files Programs Configs Shell Links Jobs Updates Backups; do says "$out" "✓ $line"; done; says "$out" 'All is well'; says "$out" sessions; says_not "$out" '✗'; says_not "$out" '!'; [ -z "$(ls -d /tmp/tmp.* 2>/dev/null)" ] || die "left behind"; pgrep -f dots-check >/dev/null && die "a tmux is left"; true
}
case_check_something_broken_of_each_kind() { # all of them in one run, each with a step
    healthy; rm ~/.config/zsh/pieces/history.zsh; mkdir -p ~/.local/bin; ln -s "$DOTFILES/scripts/gone.sh" ~/.local/bin/scan; ln -s /nowhere ~/.config/someones; echo 'sett x' >> ~/.config/tmux/tmux.conf; echo '{{' >> ~/.config/fastfetch/config.jsonc; write "$LOCAL/zsh.zsh" 'fi ('; write ~/.config/systemd/user/photos.service "ExecStart=$DOTFILES/scripts/backup.sh --all"; write /tmp/system/etc/cron.d/x "* * * * * root $DOTFILES/scripts/pci_groups.sh"
    echo x >> $WORK/home/dot_zshrc; commit 'a newer shell'; out=$(DOTS_TEST_SYSTEM=/tmp/system dots check) && die "it passes: $out"
    says "$out" '.config/zsh/pieces/history.zsh'; says "$out" "~/.local/bin/scan → ~/.dotfiles/scripts/gone.sh"; says "$out" 'rm ~/.local/bin/scan'; says_not "$out" someones; says "$out" 'sessions does not start'; says "$out" 'tmux.conf, line '; says "$out" 'a command that is not there'; says "$out" 'dots diff .config/tmux/tmux.conf'; says "$out" 'info does not start'; says "$out" 'shell does not start'; says "$out" '~/.config/dotfiles/local/zsh.zsh, line 1: it cannot be read from here on'; says "$out" "Mend ~/.config/dotfiles/local/zsh.zsh, which is this machine's own"
    says "$out" 'photos.service names ~/.dotfiles/scripts/backup.sh, which is not there'; says "$out" 'systemctl --user edit --full photos.service'; says_not "$out" ' x names'; says "$out" 'behind by 1 change'; says "$out" 'a newer shell'; says "$out" '→ dots update'; says "$out" '6 problems'; says "$out" '1 warning'
}
case_check_warnings_pass() { # behind, a program left out, and no network
    healthy '"shell", "files"'; echo x >> $WORK/home/dot_zshrc; commit newer; out=$(dots check) || die "it fails: $out"; says "$out" 'Nothing is broken'; says "$out" 'files: no superfile'; says "$out" '2 warnings'; mv $UP $UP.off; out=$(dots check) || die "it fails without a network: $out"; says "$out" 'could not be checked'; says "$out" '✓ Shell'; says "$out" '✓ Jobs'
}
case_check_says_no_private_setting() { # a broken file of this machine is named, and what is in it is not
    healthy '"shell", "sessions"'; command -v sesh >/dev/null || skip "sesh is not installed"; write "$LOCAL/sesh.toml" '[[session]]' 'name = "secret-server"' 'startup_command = "ssh me@secret-host"' 'x = ['; out=$(dots check) && die "it passes"; says "$out" 'sessions does not start'; says_not "$out" secret # gitleaks:allow
}
case_check_a_shell_that_hangs() { healthy '"shell"'; write "$LOCAL/zsh.zsh" 'sleep 99'; start=$SECONDS; out=$(dots check) && die "it passes: $out"; says "$out" 'never gets to its prompt'; says "$out" 'which only this machine has'; [ $((SECONDS - start)) -lt 20 ] || die "it hangs too"; mkdir -p ~/.local/state/dotfiles/shell-starts; touch ~/.local/state/dotfiles/shell-starts/{99998,99999}; : > "$LOCAL/zsh.zsh"; echo 'exit 3' > "$LOCAL/zsh.zsh"; out=$(dots check) && die "a plain shell hides the crash: $out"; true; }
case_check_a_stopped_run_and_no_set_up() {
    new_machine server; out=$(dots check) && die "it passes"; says "$out" 'no pieces were chosen'; choose '"info"'; quietly >/dev/null; touch ~/.local/state/dotfiles/unfinished-setup; out=$(dots check) && die "it passes"; says "$out" 'was stopped before it was done'; echo 'pieces = [' > ~/.config/dotfiles/chezmoi.toml; out=$(dots check) && die "it passes"; says "$out" '~/.config/dotfiles/chezmoi.toml cannot be read'; says "$out" '✓ Jobs'; choose '"info"'; echo 'x = [' >> "$DOTFILES/home/.chezmoidata/pieces.toml"; out=$(dots check) && die "it passes"; says "$out" 'the list of pieces in the clone cannot be read'
}
case_check_where_no_copy_can_be_made() { healthy '"shell", "info"'; fake unshare 'exit 1'; out=$(dots check) || die "it fails: $out"; says "$out" 'they could not be tried'; says "$out" '1 warning'; }
case_check_at_the_end_of_a_run() { # one line when all is well, and what is wrong when not
    healthy '"info", "shell"'; rm ~/.zshrc; export LIST_ENV='DOTS_PLAIN=yes DOTS_CHECK=yes PATH=/most'; open_dots w 150 50 apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'Checked: all is well'; again; write "$LOCAL/zsh.zsh" 'fi ('; open_dots w 150 50 apply; until_shows w 'ended with 0'; says "$(said w)" 'shell does not start'; says_not "$(said w)" '✓ Jobs'; rm "$LOCAL/zsh.zsh"; mv $UP $UP.off; again; open_dots w 150 50 apply; until_shows w 'ended with 0'; says "$(said w)" 'could not be checked'; says_not "$(said w)" 'git cannot read'
}
case_check_add_ons_that_are_not_there() { # a warning with the way to get them, and a broken config is still seen
    healthy; export DOTS_ADDONS=yes; out=$(dots check) || die "it fails: $out"; says "$out" 'are not here at the version'; says "$out" 'tmux-yank, for sessions'; says_not "$out" oh-my-zsh; says "$out" 'dots apply'; echo 'sett x' >> ~/.config/tmux/tmux.conf; out=$(dots check) && die "it passes"; says "$out" 'a command that is not there'
}
# A job in each usual form: those that are fine, and those that are not
case_check_jobs() {
    ready_machine server '"info", "helpers"'; units=$HOME/.config/systemd/user; mkdir -p "$units"; clone='%h/.dotfiles'; touch "$DOTFILES/scripts/plain.sh"; export DOTS_TEST_SYSTEM=/tmp/system
    try() { rm -rf "${units:?}"; write "$units/j.service" "$1"; [ -z "${3:-}" ] || eval "$3"; out=$(dots check | grep -A3 Jobs); case $2 in fine) says "$out" '✓ Jobs' ;; *) says "$out" '✗ Jobs'; says "$out" "$2" ;; esac; }
    try "ExecStart=$clone/scripts/pci_groups.sh -x" fine; try "ExecStart=-$clone/scripts/gone.sh" 'j.service names ~/.dotfiles/scripts/gone.sh, which is not there'; try "ExecStart=$clone/scripts/plain.sh" 'may not be run'; try "ExecStart=/bin/bash $clone/scripts/plain.sh" fine; try 'ExecStart=/bin/bash %h/scripts/gone.sh' '~/scripts/gone.sh'
    try "WorkingDirectory=$clone/scripts"$'\n''ExecStart=/bin/bash gone.sh' 'for gone.sh, which is not there'; try "WorkingDirectory=$clone/scripts"$'\n''ExecStart=/bin/bash pci_groups.sh' fine; try "ExecStart=/bin/sh -c 'cd $clone/scripts && ./gone.sh'" 'for gone.sh'
    try "EnvironmentFile=-$clone/scripts/pci.env"$'\n'"ConditionPathExists=!$clone/scripts/paused"$'\n'"ExecStart=$clone/scripts/%i.sh"$'\n'"ExecStart=/bin/sh -c 'for f in $clone/scripts/*.sh; do :; done >> $clone/scripts/new.log'" fine; try 'ExecStart=/opt/x/run.sh' fine; try "Environment=PATH=$clone/scripts:/usr/bin"$'\n''ExecStart=/bin/sh -c pci_groups.sh' fine; try "# ExecStart=$clone/scripts/gone.sh" fine
    try "ExecStart=$clone/scripts/gone.sh" '1 cannot do its work' 'mkdir "$units/default.target.wants"; ln -s ../j.service "$units/default.target.wants/"'; try 'A=1' 'systemctl --user edit k.service' 'write "$units/k.service.d/override.conf" "ExecStart=$clone/scripts/gone.sh"'
    rm -rf "${units:?}"; mkdir -p /tmp/system/etc/cron.daily; ln -s "$DOTFILES/scripts/gone.sh" /tmp/system/etc/cron.daily/backup; out=$(dots check); says "$out" 'backup is a link to'; says "$out" 'sudo rm /tmp/system/etc/cron.daily/backup'
}
# A job whose script is gone does no harm while nothing starts it. What would start it is asked of systemd,
# which the fake plays with a file for each unit, and looked for in the files.
case_check_jobs_switched_off() {
    ready_machine server '"info"'; units=$HOME/.config/systemd/user; aside=$HOME/.config/systemd/switched-off; export DOTS_TEST_SYSTEM=/tmp/system; system=/tmp/system/etc
    fake systemctl 'for unit; do :; done; cat "/tmp/units/$unit" 2>/dev/null'; gone='ExecStart=%h/.dotfiles/scripts/gone.sh'
    is() { write "/tmp/units/$1" "Names=$1" LoadState=loaded "ActiveState=$2" "UnitFileState=$3" "${@:4}"; } # how systemd has a unit
    begin() { rm -rf "$units" "$aside" /tmp/units $system; write "$units/j.service" "$gone"; is j.service inactive static; }
    off() { eval "$1"; out=$(dots check) || die "'$1' fails: $out"; says "$out" '! Jobs        1 is switched off, and its script is gone'; says "$out" 'j.service names ~/.dotfiles/scripts/gone.sh, which is not there'; says "$out" '1 warning'; says_not "$out" 'edit --full'; }
    on() { begin; eval "$1"; out=$(dots check) && die "'$1' passes: $out"; says "$out" '✗ Jobs        1 cannot do its work'; says "$out" 'systemctl --user edit --full j.service'; says_not "$out" 'switched off'; }
    # Off, also with what would start it. The step moves all of its files, keeps what was moved before, and settles it.
    begin; off :; begin; off 'is j.service failed disabled'
    begin; off 'write "$units/j.timer" "[Timer]"; write "$units/late.timer" "Unit=j.service"; write "$units/j.timer.d/x.conf" "[Timer]"; write "$units/k.timer" "Unit=k.service"; is j.timer inactive disabled; is late.timer inactive disabled; write "$aside/j.timer" before'
    step=$(grep -o 'mkdir -p .*' <<< "$out"); bash -c "$step" || die "'$step' fails"; [ "$(ls "$units")" = k.timer ] || die "left or taken: $(ls "$units")"; [ "$(find "$aside" -type f | wc -l)" = 5 ] || die "lost: $(find "$aside")"; out=$(dots check); says "$out" '✓ Jobs'; says "$out" 'All is well'
    begin; off 'write "$units/k.service" "After=j.service"'; begin; off 'rm "$units/j.service"; write "$units/j.service.d/override.conf" "$gone"'; says "$out" 'switched-off ~/.config/systemd/user/j.service.d'
    # On: it, its timer, or something else that starts it
    on 'is j.service inactive enabled'; on 'is j.service active static'; on 'is j.service activating static'; on 'is j.service inactive static BusName=org.x'
    on 'write "$units/j.timer" "[Timer]"; is j.timer active enabled'; on 'write "$units/j.timer" "[Timer]"; is j.timer inactive enabled'; on 'write "$units/j.timer" "[Timer]"; is j.timer active disabled'; on 'write "$units/late.path" "Unit=j.service"; is late.path active enabled'
    on 'is j.service inactive static TriggeredBy=far.socket; is far.socket active enabled'; on 'is j.service inactive static "WantedBy=a.service b.target"; is a.service inactive static; is b.target active static'
    on 'write "$units/k.service" "OnFailure=j.service"; is k.service inactive enabled'; on 'write "$units/k.service" "Wants=j.service"; is k.service inactive static; write "$units/k.timer" "[Timer]"; is k.timer active enabled'
    on 'mkdir "$units/x.target.wants"; ln -s ../j.service "$units/x.target.wants/"'; on 'write $system/cron.d/x "* * * * * me systemctl --user start j"'
    # It cannot be told
    on 'rm -r /tmp/units'; on 'write /tmp/units/j.service LoadState=not-found ActiveState=inactive UnitFileState='; on 'write "$units/j.timer" "[Timer]"'; on 'fake systemctl "echo no bus >&2; exit 1"'
}
case_check_shows_nothing_private() { # what stands beside a mistake
    healthy '"shell", "sessions", "editor"'; for row in 'zsh.zsh=export PASS=ab&hunter2' 'zsh.zsh=curl https://me:hunter2@host/x?y=1' 'tmux.conf=hunter2 x' 'zsh.zsh=export P=ab)hunter2' 'zsh-early.zsh=hunter2 --x' 'zsh.zsh=source ~/hunter2' 'zsh.zsh=setopt hunter2' 'zsh.zsh=printf "token hunter2 "; exit 3' 'zsh.zsh=print -n "for hunter2: "; sleep 99'; do rm -f "$LOCAL/zsh.zsh" "$LOCAL/zsh-early.zsh" "$LOCAL/tmux.conf"; write "$LOCAL/${row%%=*}" "${row#*=}"; out=$(dots check 2>&1) && die "it passes: $row"; says_not "$out" hunter2; says "$out" "~/.config/dotfiles/local/${row%%=*}"; done; rm -f "$LOCAL/zsh.zsh"; cp ~/.bashrc /tmp/rc 2>/dev/null; echo 'if [ hunter2' > ~/.bashrc; out=$(dots check) && die "a broken bashrc passes"; says "$out" '~/.bashrc, line'; says_not "$out" hunter2; rm ~/.bashrc # gitleaks:allow
    rm -f "$LOCAL/zsh.zsh" "$LOCAL/zsh-early.zsh" "$LOCAL/tmux.conf"; write "$LOCAL/zsh.zsh" 'echo "http://localhost:8080: up"; echo "Backup error at 12:00: none"'; write ~/.bashrc "bind '\"\e[A\": history-search-backward'"; out=$(dots check) || die "a word at the start is no mistake: $out"
}
case_check_and_folders_elsewhere() { # links to another place, and a drive in the home folder: nothing is written there
    healthy '"shell", "info"'; mkdir -p /drive ~/.cache; mv ~/.local /drive/local; ln -s /drive/local ~/.local; write "$LOCAL/zsh.zsh" 'echo x >> ~/.local/was-here; echo x >> ~/.cache/was-here; echo x >> ~/was-here'; before=$(find /drive ~ -path "$DOTFILES" -prune -o -printf '%p %T@ %s\n' | sort); out=$(dots check) || die "$out"; says "$out" 'of shell, info'; [ "$before" = "$(find /drive ~ -path "$DOTFILES" -prune -o -printf '%p %T@ %s\n' | sort)" ] || die "it wrote"
    write "$LOCAL/zsh.zsh" 'exit 3'; mkdir ~/nas; unshare -Urm bash -c "mount -t tmpfs tmpfs ~/nas; $DOTFILES/bin/dots check" > /tmp/o; says "$(cat /tmp/o)" 'shell does not start'
}
case_check_a_sign_in() { # zsh and bash as they sign you in, and the first prompt
    healthy '"shell"'; for row in '.zprofile=exit 1' '.zlogin=exit 1' '.config/dotfiles/local/zsh.zsh=precmd() { exit 1 }' '.bashrc=exit 1'; do file=$HOME/${row%%=*}; cp -a "$file" /tmp/was 2>/dev/null || : > /tmp/was; echo "${row#*=}" >> "$file"; out=$(dots check) && die "it passes: $row"; says "$out" 'never gets to its prompt when it signs you in'; cp -a /tmp/was "$file"; rm -f /tmp/was; done
}
case_check_stopped() { # Ctrl-C while it runs: nothing goes on, and the lock is free
    healthy '"shell"'; write "$LOCAL/zsh.zsh" 'sleep 77'; export LIST_ENV='DOTS_PLAIN=yes DOTS_CHECK=yes PATH=/most'; open_dots w 150 50 apply; until_shows w 'Done'; sleep 1; press w C-c; sleep 1.5; pgrep -f 'sleep 77' >/dev/null && die "it goes on"; quietly >/dev/null || die "the lock is held"
}
# Every state of the files and the clone that stands in the way of a run, in one table
case_check_states() {
    healthy '"shell", "info", "helpers"'; backups=~/.local/share/dotfiles/backups; mkdir -p $backups; file=.config/zsh/pieces/history.zsh
    try() { # what is done, passes or fails, what it says, and how it is undone
        eval "$1"; out=$(dots check) && code=passes || code=fails; eval "$4"; [ $code = "$2" ] || die "'$1' $code: $out"; says "$out" "$3"; says_not "$out" 'All is well'
    }
    try 'chmod 000 ~/$file' fails '1 cannot be read' 'chmod 644 ~/$file'; cp -p ~/$file /tmp/was; try 'rm ~/$file; touch ~/.local/state/dotfiles/unfinished-setup' fails 'was stopped before it was done' ':'; says "$out" 'is missing'; try : fails 'is missing' 'rm ~/.local/state/dotfiles/unfinished-setup; cp -p /tmp/was ~/$file'
    try 'touch ~/.local/state/dotfiles/unfinished-remove' fails 'dots remove was stopped' 'rm ~/.local/state/dotfiles/unfinished-remove'; try 'touch ~/.local/state/dotfiles/unfinished-restore' fails 'dots restore was stopped' 'rm ~/.local/state/dotfiles/unfinished-restore'
    try 'mv ~/.config/fastfetch /tmp/ff; echo x > ~/.config/fastfetch' fails 'in the way of a folder' 'rm ~/.config/fastfetch; mv /tmp/ff ~/.config/fastfetch'
    try 'git -C "$DOTFILES" switch -qc other' fails 'not master' 'git -C "$DOTFILES" switch -q master'; try 'echo "# x" >> "$DOTFILES/lib/dots/tree.sh"' fails 'changes that are not shared' 'git -C "$DOTFILES" checkout -q -- lib'; try 'ln -s /nowhere "$LOCAL/leave-out"' fails 'leads nowhere' 'rm "$LOCAL/leave-out"'
    try 'chmod 755 ~/.config/dotfiles' fails 'chmod 700 ~/.config/dotfiles' 'chmod 700 ~/.config/dotfiles'; try 'chmod 000 $backups' fails 'nothing can be saved' 'chmod 700 $backups'; try 'mkdir -m 000 ~/.config/closed' passes '~/.config/closed' 'rmdir ~/.config/closed'
    # New files that are not in place yet, also without a network
    try 'echo x >> $WORK/home/dot_zshrc; commit newer; git -C "$DOTFILES" pull -q; mv $UP $UP.off' passes '1 waits to be put in place' 'mv $UP.off $UP'; says_not "$out" 'as the shared setup has them'
    # Names that a shell would read in another way
    mkdir -p ~/.config/systemd/user; write '/tmp/unit' "ExecStart=$DOTFILES/scripts/gone.sh"; cp /tmp/unit ~/.config/systemd/user/'a\x2db.service'; ln -s "$DOTFILES/gone" ~/.config/'a → b'; out=$(dots check); says "$out" 'edit --full a\\x2db.service'; step=$(grep -o 'rm ~/.*' <<< "$out"); bash -c "$step"; [ ! -L ~/.config/'a → b' ] || die "'$step' does not take it away"
}
case_check_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; for _ in 1 2; do out=$(dots check); says "$out" 'on the old layout'; says_not "$out" 'dots apply'; says_not "$out" 'no pieces were chosen'; choose '"shell", "info"'; done; }
case_check_reaches_no_live_service() { # a socket of the session, and one of an agent
    healthy '"shell"'; mkdir -p /run/user/1000; python3 -c 'import socket,time; s=[socket.socket(socket.AF_UNIX) for _ in range(2)]; s[0].bind("/run/user/1000/bus"); s[1].bind("/drive.sock"); [x.listen() for x in s]; time.sleep(60)' & sleep 0.5; export DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/1000/bus SSH_AUTH_SOCK=/drive.sock
    write "$LOCAL/zsh.zsh" '[[ -z $DBUS_SESSION_BUS_ADDRESS$SSH_AUTH_SOCK && ! -e /run/user/1000/bus ]] || exit 3'; out=$(dots check) || die "it reaches one: $out"; kill %1
}
