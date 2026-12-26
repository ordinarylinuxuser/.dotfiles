# Looking without changing: dots status and dots diff, local settings, and links. Read by cases.sh.
# shellcheck shell=bash

# DOT-01.5
case_nothing_differs() { set_up; says "$(dots status)" "Nothing differs"; }

# DOT-01.1, DOT-01.2: each kind is named, and the change can be seen
case_each_kind() {
    publish /new one; git clone -q $UP "$DOTFILES"
    write "$HOME/.config/dotfiles/chezmoi.toml" '[data]'; mkdir -p "$HOME/.local/state/dotfiles"
    write ~/.config/zsh/pieces/history.zsh 'mine from before'
    apply ~/.zshrc ~/.config/zsh/pieces/aliases.zsh ~/.bash_profile
    echo 'alias mine=1' >> ~/.zshrc; rm ~/.config/zsh/pieces/aliases.zsh
    echo '# newer' >> $WORK/home/dot_bash_profile; commit two; git -C "$DOTFILES" pull -q
    out=$(dots status)
    says "$out" $'Changed here:\n  .zshrc\n'
    says "$out" $'Deleted here:\n  .config/zsh/pieces/aliases.zsh\n'
    says "$out" $'Waiting from an update:\n  .bash_profile\n'
    says "$out" $'Here before set-up, and different:\n  .config/zsh/pieces/history.zsh\n'
    says "$out" $'Missing:\n'; says "$out" '  .config/tmux/tmux.conf'
    out=$(dots diff .zshrc); says "$out" '- alias mine=1'; says_not "$out" 'newer'
    says "$(dots diff "$HOME/.config/zsh/pieces/history.zsh")" '- mine from before'
    says "$(dots diff)" '- alias mine=1'
    out=$(dots diff .nothing 2>&1) && die "an unknown file was accepted"; says "$out" 'not a file of the shared setup'
}

# DOT-06.3: + is what the shared one would bring, as git and chezmoi have it, in colour too
case_odd_names_in_a_difference() {
    new_machine server; ln -s $'x\n+ export EVIL=1\n── .bashrc' ~/.zshrc; mkfifo ~/.bash_profile; mkdir -p ~/scripts; touch ~/scripts/$'n\n+ fake'
    out=$(dots diff .zshrc; dots diff scripts; timeout 9 "$DOTFILES/bin/dots" diff .bash_profile); says "$out" '- yours is a link to x?+ export EVIL=1?── .bashrc'; says "$out" '-   n?+ fake'; says "$out" '- yours is a pipe'
}
case_a_difference_reads_well() {
    new_machine server; printf 'one\nmine\n--- three\n' > ~/.zshrc; printf 'a\0b' > ~/.bash_profile; printf 'one\nshared\n--- three\n' > $WORK/home/dot_zshrc; commit short; git -C "$DOTFILES" pull -q
    out=$(dots diff .zshrc); says "$out" $'── .zshrc\n  Lines that would come: 1. Lines that would go: 1.\n\n  from line 1:\n  one\n- mine\n+ shared\n  --- three'; says_not "$out" $'\e'
    says "$(dots diff .bash_profile)" 'It is not text'
    choose '"shell"'; asks w apply; answer w '.bash_profile was here' k; answer w '.zshrc was here' d; until_shows w '+ shared'; out=$(driver capture-pane -p -e -t w); [[ $out == *$'\e[32m+ shared'* && $out == *$'\e[31m- mine'* ]] || die "no colour: $out"
    printf 'say \e[2Jhidden \xc2\x9b2J\n' > ~/.zshrc; says "$(dots diff .zshrc)" 'hidden ?2J'; driver kill-server; sleep 0.3; asks w apply; answer w '.bash_profile was here' k; answer w '.zshrc was here' d; until_shows w 'say ?[2Jhidden'
}

# DOT-01.4: behind is told apart from a change made here
case_behind() {
    set_up; echo '# newer' >> $WORK/home/dot_zshrc; commit two
    out=$(dots status); says "$out" 'behind the shared setup by 1 change'; says_not "$out" 'Changed here'
    echo mine >> ~/.config/zsh/pieces/aliases.zsh
    out=$(dots status); says "$out" 'behind the shared setup by 1 change'; says "$out" $'Changed here:\n  .config/zsh/pieces/aliases.zsh'; says_not "$out" '  .zshrc'
    echo 'a note' >> $WORK/README.md; commit three; says "$(dots status)" 'by 1 change'
    rm -rf $UP; out=$(dots status); says "$out" 'Could not reach'; says "$out" '  .config/zsh/pieces/aliases.zsh'
}

# DOT-01.2: a change that is not in the text can be seen too
case_diff_shows_modes_and_links() {
    set_up; chmod 700 ~/.config/tmux/tmux.conf; cp ~/.zshrc ~/copy; ln -sf copy ~/.zshrc; ln -sf /nowhere ~/.bash_profile; rm ~/.config/nvim/init.lua
    out=$(dots diff); says "$out" $'── .config/tmux/tmux.conf\n- yours has mode 700'; says "$out" $'── .zshrc\n- yours is a link to copy'; says "$out" $'── .bash_profile\n- yours is a link to /nowhere'; says "$out" $'── .config/nvim/init.lua\n  It is not on this machine'
    for _ in 1 2 3; do [ -z "$(dots diff 2>&1 >/dev/null)" ] || die "diff has something else to say: $(dots diff 2>&1 >/dev/null | head -3)"; sleep 0.3; done
    set -- "$(umask 022; dots status)" "$(umask 077; dots status)" "$(umask 002; dots status)"; [ "$1" = "$2" ] && [ "$1" = "$3" ] || die "status depends on the umask of the shell"
}

# One file that cannot be compared does not hide the others
case_in_the_way() {
    set_up; rm -r ~/.config/superfile/theme; echo x > ~/.config/superfile/theme; echo mine >> ~/.zshrc
    out=$(dots status 2>&1) || die "status failed: $out"; says "$out" $'In the way of a folder of the shared setup:\n  .config/superfile/theme\n'; says "$out" $'Changed here:\n  .zshrc'; says_not "$out" 'Cannot be read'
    says "$(dots diff)" '- mine'
    chmod 000 ~/.config/zsh/pieces/aliases.zsh; out=$(dots status 2>&1) || die "status failed: $out"; says "$out" $'Cannot be read, so not compared:\n  .config/zsh/pieces/aliases.zsh\n'; says "$out" $'Changed here:\n  .zshrc'
}

# The data model: losing chezmoi's record is safe
case_record_lost() {
    set_up; record=~/.local/state/dotfiles/chezmoi.db; : > $record; says "$(dots status)" 'Nothing differs'
    head -c 9000 /dev/urandom > $record; out=$(dots status 2>&1) && die "a damaged record was accepted"; says "$out" 'moved away safely'
    write ~/.config/dotfiles/chezmoi.toml '[data' ; rm $record; out=$(dots status 2>&1) && die "a broken config was accepted"; says "$out" 'chezmoi.toml'
}

# Work in the repo that is not shared yet is not mistaken for an update
case_unshared_work() { set_up; echo '# wip' >> "$DOTFILES/home/dot_zshrc"; says "$(dots status)" 'not shared yet'; git -C "$DOTFILES" commit -qam wip; says "$(dots status)" 'not shared yet'; }

# DOT-01.6
case_looking_changes_nothing() {
    set_up; echo mine >> ~/.zshrc; before=$(picture); dots status >/dev/null; dots diff >/dev/null; [ "$before" = "$(picture)" ] || die "status or diff changed a file"
    rm -rf ~/.local/state/dotfiles ~/.config/dotfiles; before=$(picture); dots status >/dev/null; dots diff >/dev/null; [ "$before" = "$(picture)" ] || die "it changed a file on a machine that is not set up"
}

# DOT-01.3, DOT-02.2, DOT-02.3, DOT-02.6
case_local_settings_are_kept() {
    set_up
    write "$LOCAL/tmux.conf" '# The outer session has the usual key' 'set -g prefix C-b'
    out=$(dots status); says "$out" $'on purpose, in ~/.config/dotfiles/local:\n  tmux.conf\n      The outer session has the usual key\n'
    says "$out" 'Nothing differs'; clean
    echo '# newer' >> $WORK/home/dot_config/tmux/tmux.conf; commit two; git -C "$DOTFILES" pull -q; apply
    # Notes are shown, values never are: not even an old one behind a #
    write "$LOCAL/zsh.zsh" '# Only this machine has it' 'export TOKEN=hunter1' '# export TOKEN=hunter2' '#TOKEN = hunter3'; write "$LOCAL/nvim.lua" '-- Bigger text' 'vim.g.x = 1'; head -c 2000 /dev/urandom > "$LOCAL/odd" # gitleaks:allow
    mkdir ~/private; write ~/private/env '# Kept elsewhere' 'A=1'; ln -s ~/private/env "$LOCAL/environment.conf"
    out=$(dots status); says "$out" 'Only this machine has it'; says "$out" 'Bigger text'; says "$out" 'Kept elsewhere'; says_not "$out" hunter; printf '%s' "$out" | grep -q $'[\001-\010\033]' && die "raw bytes were printed"
    grep -q 'prefix C-b' "$LOCAL/tmux.conf" || die "an update changed a local setting"; clean
}

# DOT-02.5: a shared file can be left out here
case_leave_out() {
    publish /new one; git clone -q $UP "$DOTFILES"; mkdir -p ~/.local/state/dotfiles; write ~/.config/dotfiles/chezmoi.toml '[data]'
    write "$LOCAL/leave-out" '# No screen here, so no password window' '.config/environment.d/*_askpass.conf'
    apply; [ ! -e ~/.config/environment.d/ssh_askpass.conf ] || die "the file was not left out"
    out=$(dots status); says "$out" 'No screen here'; says "$out" 'Nothing differs'
}

# The data model: local settings are the owner's alone
case_private_folder() {
    set_up; [ "$(stat -c %a ~/.config/dotfiles)" = 700 ] || die "others can read the folder of local settings"
    [ "$(stat -c %a "$LOCAL/sesh.toml")" = 600 ] || die "others can read a local settings file"; says_not "$(dots status)" Careful
    chmod 755 ~/.config/dotfiles; says "$(dots status)" 'chmod 700 ~/.config/dotfiles'
}

# The threat model: nothing in home/ may run by itself when the setup is put in place
case_nothing_runs() {
    find /new/home \( -name 'run_*' -o -name 'modify_*' -o -name '.chezmoiscripts' -o -name '.chezmoiexternal*' -o -name '.chezmoi.*' \) -print > /tmp/runs
    find /new/home \( -name '*.tmpl' -o -name '.chezmoi*' -o -path '*/.chezmoitemplates/*' \) -type f -exec grep -lwE 'output|outputList|hooks' {} + >> /tmp/runs; [ ! -s /tmp/runs ] || die "would run on every machine: $(cat /tmp/runs)"
}

# A link that leads to the same place is the same, and one that does not is shown
case_links() {
    set_up; ln -sfn .dotfiles/scripts ~/scripts; says "$(dots status)" 'Nothing differs'
    ln -sfn /tmp ~/scripts; says "$(dots status)" '  scripts'; says "$(dots diff scripts)" $'- yours is a link to /tmp\n+ the shared one is a link to '
}
case_no_function_twice() { # the parts of dots share their names, and the last one read would win without a word
    twice=$(grep -hoE '^[a-z_]+\(\)' /new/lib/dots/*.sh /new/bin/dots | sort | uniq -d); [ -z "$twice" ] || die "defined twice: $twice"; twice=$(grep -hoE '^[a-z_]+\(\)' /tests/cases.sh /tests/cases/*.sh | sort | uniq -d); [ -z "$twice" ] || die "defined twice in the tests: $twice"
}
