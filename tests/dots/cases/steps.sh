# The menu and the six steps, answered in the plain questions, and what dots refuses. Read by cases.sh.
# shellcheck shell=bash

case_set_up_a_server() {
    new_machine server; mv $UP /tmp/away; asks w; until_shows w 'Enter to go on'; out=$(screen w)
    says "$out" 'This looks like a server without a screen'; says "$out" '(suits it)'; says_not "$out" terminal; says_not "$out" kde-password; says_not "$out" gaming
    says "$out" 'Could not reach the shared setup'; [ ! -e ~/.config ] || die "something changed before the yes: $(find ~ -newer /tmp/fake -not -path '*/.dotfiles/*')"
    press w '' Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    grep -q theme ~/.config/nvim/lua/plugins/catppuccin.lua && [ -f ~/.zshrc ] && [ -x ~/.config/tmux/end-idle-sessions.sh ] && [ -f "$LOCAL/sesh.toml" ] || die "not everything arrived"
    [ ! -e ~/.config/alacritty ] && [ ! -e ~/.config/environment.d/ssh_askpass.conf ] || die "a desktop piece arrived"
    # The first run's record is what later tells an update from a change made here
    echo '# newer' >> $WORK/home/dot_zshrc; mv /tmp/away $UP; commit two; git -C "$DOTFILES" pull -q; says "$(dots status)" $'Waiting from an update:\n  .zshrc'; quietly >/dev/null || die "the update did not arrive by itself"
    says "$(dots status)" 'Nothing differs'; [ "$(readlink -f ~/.local/bin/dots)" = "$DOTFILES/bin/dots" ] || die "dots is not on the path"; [ "$(tar -tf "$(backups)")" = .zshrc ] || die "not what the update replaced: $(backups)"
    [ "$(stat -c %a ~/.config/dotfiles ~/.config/dotfiles/chezmoi.toml ~/.local/share/dotfiles/backups | tr '\n' ' ')" = '700 600 700 ' ] || die "others can read what dots keeps"
}
case_guesses() {
    new_machine desktop; sed -i 's/^found = "az"/found = "no-such-program"/' $WORK/home/.chezmoidata/pieces.toml; commit guess; git -C "$DOTFILES" pull -q; fake mangohud true; ask_guess() { driver kill-server 2>/dev/null; sleep 0.3; asks w; until_shows w 'Enter to go on'; screen w; press w q Enter; }
    out=$(ask_guess); says "$out" 'like a desktop.'; says "$out" 'mangohud found'; [[ $out =~ \[x\]\ +[0-9]+\ gaming ]] || die "$out"; [[ $out =~ \[\ \]\ +[0-9]+\ (├\ |└\ )?azure ]] || die "$out"; says "$out" 'no no-such-program'
    machine laptop; says "$(ask_guess)" 'like a laptop.'; machine vm; out=$(SSH_CONNECTION=1 ask_guess); says "$out" 'like a virtual machine.'; says "$out" terminal; [[ $out =~ \[\ \]\ +[0-9]+\ helpers ]] || die "$out"
}
case_change_the_suggestion() {
    new_machine server; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) info .*/\1/p'); answer w 'q to stop' "$n 99"; until_shows w 'No piece has the number 99'; answer w 'q to stop'; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ ! -e ~/.config/fastfetch ] || die "a piece that was turned off arrived"; driver kill-server; sleep 0.3
    asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ \[\ \]\ +[0-9]+\ info ]] || die "the answer was not remembered"; press w '' Enter; until_shows w 'ended with 0'
}
# DOT-05.5, DOT-06.5: stopping at any question leaves every file as it was
case_stopping_changes_nothing() {
    new_machine server; write ~/.zshrc 'mine'; write ~/.bash_profile 'mine too'; before=$(picture | grep -v "$DOTFILES")
    same_as_before() { until_shows w 'ended with 1'; [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || die "stopping $1 changed something"; driver kill-server; sleep 0.3; }
    asks w; answer w 'Enter to go on' q; same_as_before 'at the menu'
    asks w; answer w 'Enter to go on'; answer w 'q stop' q; same_as_before 'at the first file'
    asks w; answer w 'Enter to go on'; answer w '.bash_profile was here' t; answer w '.zshrc was here' q; same_as_before 'at the second file'
    asks w; answer w 'Enter to go on'; answer w 'q stop' T; answer w 'Go ahead?' n; same_as_before 'at the yes'
    asks w; until_shows w 'Enter to go on'; press w C-c; sleep 0.5; [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || die "Ctrl-C changed something"
}
# DOT-06.1 to 06.4: whatever is in the way is shown, asked about, and saved before it goes
case_what_is_in_the_way() {
    new_machine server; write ~/.zshrc 'mine-file'; write ~/.bash_profile 'keep-me'; mkdir -p ~/.config/tmux/tmux.conf; write ~/.config/tmux/tmux.conf/inner 'mine-folder'; ln -s /nowhere ~/.config/tmux/end-idle-sessions.sh
    write ~/other 'mine-other'; mkdir -p ~/.config/sesh ~/.config/zsh; ln -s ~/other ~/.config/sesh/sesh.toml; write ~/.config/zsh/pieces 'a file for a folder'; write ~/.config/unrelated x
    choose '"shell", "sessions"'; asks w apply; answer w 'pieces is in the way' t; answer w '.bash_profile was here' d; until_shows w '- keep-me'; until_shows w 'q stop'; answer w 'q stop' k; answer w 'q stop' T; answer w 'Go ahead?' l; until_true '[[ $(said w | grep -c "Go ahead?") -ge 2 ]]'
    out=$(said w); for name in .zshrc .config/tmux/tmux.conf .config/tmux/end-idle-sessions.sh .config/sesh/sesh.toml .config/zsh/pieces; do says "$out" "  $name"; done
    press w y Enter; until_shows w 'ended with 0'; says "$(driver capture-pane -p -S - -t w)" $'Your files from before are saved in\n  ~/.local/share/dotfiles/backups/'
    grep -q mine-file ~/.zshrc && die ".zshrc was not replaced"; [ "$(cat ~/.bash_profile)" = keep-me ] || die "the kept file changed"; [ -f ~/.config/tmux/tmux.conf ] && [ -x ~/.config/tmux/end-idle-sessions.sh ] && [ ! -L ~/.config/sesh/sesh.toml ] && [ -f ~/.config/zsh/pieces/aliases.zsh ] || die "not everything arrived"
    [ "$(cat ~/other)" = mine-other ] || die "a file was written through a link"
    [ "$(saved .zshrc) $(saved .config/tmux/tmux.conf/inner) $(saved .config/zsh/pieces)" = 'mine-file mine-folder a file for a folder' ] || die "the backup is not whole"; tar -tvf "$(backups)" | grep -q 'end-idle-sessions.sh -> /nowhere' || die "the dead link was not saved"
    [ "$(stat -c %a "$(backups)")" = 600 ] || die "others can read the backup"
}
# DOT-05.6: with nobody to answer, what needs an answer is left and listed
case_unattended() {
    new_machine server; write ~/.zshrc 'mine'; quietly 2>/dev/null && die "it ran with no pieces chosen"; choose '"shell", "info"'
    out=$(quietly 2>&1) && die "it hid that a file was left"; says "$out" $'Left as it is, and different from the shared setup:\n  .zshrc'; [ "$(cat ~/.zshrc)" = mine ] || die "it replaced a file"; [ -f ~/.config/fastfetch/config.jsonc ] || die "it did not do the rest"
    [ -z "$(backups)" ] || die "it saved something for nothing"; for _ in 1 2 3; do quietly >/dev/null 2>&1; done; [ -z "$(backups)" ] || die "an idle run saved something"
    out=$("$DOTFILES/bin/dots" apply 2>&1 </dev/null) && die "it went on without a terminal"; says "$out" 'no terminal'
    mkdir -p /tmp/few; for tool in bash readlink dirname mktemp rm cat; do ln -s /usr/bin/$tool /tmp/few/; done; out=$(PATH=/tmp/few "$DOTFILES/bin/dots" 2>&1) && die "it started without chezmoi"; says "$out" 'sudo pacman -S --needed git chezmoi fzf'
}
case_twice() { new_machine server; choose '"shell", "editor", "sessions"'; quietly >/dev/null || die "failed: $(quietly 2>&1)"; before=$(picture | grep -v '/.local/state/'); quietly >/dev/null || die "the second run failed"; [ "$before" = "$(picture | grep -v '/.local/state/')" ] || die "the second run changed something"; }
# The folders that were here keep their modes, and a linked one stays a link
case_folders_are_left_alone() {
    new_machine server; mkdir -m 700 ~/.config; choose '"info"'; quietly >/dev/null; [ "$(stat -c %a ~/.config)" = 700 ] || die "a private folder was opened"
    rm -rf ~/.config ~/.local; mkdir -p ~/sync/fastfetch; ln -s ~/sync ~/.config; write ~/sync/app 'other'; write ~/sync/fastfetch/config.jsonc 'mine'; choose '"info"'; quietly >/dev/null; [ -L ~/.config ] && [ "$(cat ~/.config/app) $(cat ~/sync/fastfetch/config.jsonc)" = 'other mine' ] || die "the linked folder was replaced"
}
# A piece that is off: its files go, one changed here stays and is named, the rest is untouched
case_remove_a_piece() {
    new_machine server; write ~/.config/fastfetch/config.jsonc "$(cat /new/home/dot_config/fastfetch/config.jsonc)"; choose '"info", "sessions", "shell"'; quietly >/dev/null || die "set-up failed"
    [ "$(saved .config/fastfetch/config.jsonc | md5sum)" = "$(md5sum < ~/.config/fastfetch/config.jsonc)" ] || die "a file that was already the same was not saved"
    echo '# mine' >> ~/.config/tmux/tmux.conf; choose '"shell"'; out=$(quietly 2>&1) || die "failed: $out"
    [ ! -e ~/.config/fastfetch ] && [ ! -e ~/.config/sesh ] || die "a file of a piece that is off is still here"; grep -q '# mine' ~/.config/tmux/tmux.conf || die "a changed file was removed"
    says "$out" $'kept because you changed it:\n  .config/tmux/tmux.conf'; says "$(dots status)" $'and still here:\n  .config/tmux/tmux.conf'; [ -f ~/.zshrc ] && [ -f "$LOCAL/sesh.toml" ] || die "too much was removed"
}
# Whatever dots cannot be sure of, it refuses, and removes nothing
case_refuses() {
    new_machine server; choose '"shell", "info"'; quietly >/dev/null; config=~/.config/dotfiles/chezmoi.toml
    refuses() { before=$(picture | grep -v "$DOTFILES"); out=$(quietly 2>&1) && die "it did not refuse: $1"; says "$out" "$2"; [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || die "it refused, and changed something: $1"; }
    : > $config; refuses 'an empty config' 'choice of pieces is empty'; write $config '[data]' 'pieces = []'; refuses 'no pieces' 'choice of pieces is empty'; write $config '[data'; refuses 'a broken config' 'nothing was changed'; choose '"shel"'; refuses 'an unknown piece' 'no piece is called shel'
    choose '"shell", "info"'; echo x >> "$DOTFILES/home/dot_zshrc"; refuses 'unshared changes' 'home/dot_zshrc'; git -C "$DOTFILES" checkout -q -- .; git -C "$DOTFILES" switch -qc other; refuses 'another branch' 'is on other, not master'; git -C "$DOTFILES" switch -q master
    mv "$DOTFILES/home/.chezmoidata" /tmp/; git -C "$DOTFILES" update-index --assume-unchanged home/.chezmoidata/pieces.toml; refuses 'a list that is gone' 'cannot be read'; mv /tmp/.chezmoidata "$DOTFILES/home/"
    (flock 9; exec sleep 60) 9< ~ & sleep 0.3; refuses 'a second run' 'in another window'; kill $!; wait
    rm -r ~/.local/share/dotfiles; : > ~/.local/share/dotfiles; chmod 500 ~/.local/share; write ~/.zshrc mine; asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 1'; [ "$(cat ~/.zshrc)" = mine ] || die "it replaced a file it could not save"
}
case_refuses_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; machine server; choose '"shell"'; before=$(links; contents); out=$(quietly 2>&1) && die "it went on"; says "$out" 'old layout'; [ "$before" = "$(links; contents)" ] || die "it changed a linked machine"; }
case_a_file_changes_while_asked() {
    new_machine server; write ~/.zshrc 'mine'; choose '"shell"'; asks w apply; answer w 'q stop' t; until_shows w 'Go ahead?'; echo 'saved by an app' >> ~/.zshrc; press w y Enter; until_shows w 'ended with 1'; says "$(screen w)" 'changed in the meantime'; grep -q 'saved by an app' ~/.zshrc || die "it was lost"
}
# DOT-09.3, for later: a run stopped anywhere is finished by the next, with every original saved
stopped_at() { # one of the steps, by its name in change.sh
    new_machine server; write ~/.zshrc 'mine-file'; write ~/.config/tmux/tmux.conf 'mine-tmux'; write ~/.config/fastfetch/config.jsonc 'mine-info'; mkdir /tmp/start; cp -a ~/. /tmp/start/; script=$DOTFILES/lib/dots/change.sh
    step=$1; for when in before after; do
        find ~ -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a /tmp/start/. ~/; choose '"shell", "sessions", "info"'
        # The answers are given in place of a person, and the run dies at one step
        sed -e 's/answer=keep-all; else/answer=take-all; else/' "$script" > /tmp/change.sh
        python3 - "$step" $when <<'PY'
import re,sys
step,when=sys.argv[1:]; s=open('/tmp/change.sh').read(); m=[x for x in re.finditer(r'^( +)'+re.escape(step)+r'( [^\n]*)?$',s,re.M)][-1]
kill='kill -9 $$ $BASHPID'; line=m.group(0)
s=s[:m.start()]+(m[1]+kill+'\n'+line if when=='before' else m[1]+'{ '+line.strip()+'; } || true\n'+m[1]+kill)+s[m.end():]
open('/tmp/change.sh','w').write(s)
PY
        [ -s /tmp/change.sh ] && ! cmp -s /tmp/change.sh "$script" || die "the step $step was not found"
        cp "$script" /tmp/real.sh; cp /tmp/change.sh "$script"; git -C "$DOTFILES" update-index --assume-unchanged lib/dots/change.sh; quietly >/dev/null 2>&1; [ $? = 137 ] || die "the run did not stop $when $step"; cp /tmp/real.sh "$script"
        sed -i 's/answer=keep-all; else/answer=take-all; else/' "$script"; quietly > /tmp/out 2>&1; cp /tmp/real.sh "$script"
        says "$(dots status)" 'Nothing differs'; for want in .zshrc:mine-file .config/tmux/tmux.conf:mine-tmux .config/fastfetch/config.jsonc:mine-info; do for tar in $(backups); do tar -xOf "$tar" "${want%%:*}" 2>/dev/null; done | grep -q "${want#*:}" || die "stopped $when $step: ${want%%:*} was lost"; done
    done
}
case_stopped_at_the_backup() { stopped_at back_up; }
case_stopped_at_the_writing() { stopped_at write_files; }
case_stopped_in_the_writing() { stopped_at 'apply_files careful'; }
case_stopped_at_the_removal() { stopped_at remove_files; }
case_stopped_at_the_end() { stopped_at show_missing_programs; }
# Edits made while dots runs are never taken for its own, nor lost
case_edits_during_a_run() {
    new_machine server; mkdir -p ~/.config/fastfetch; cp /new/home/dot_config/fastfetch/config.jsonc ~/.config/fastfetch/; write ~/.bash_profile 'mine'; choose '"shell", "info"'; asks w apply; answer w 'q stop' T; until_shows w 'Go ahead?'
    echo '// an edit just now' >> ~/.config/fastfetch/config.jsonc; press w y Enter; until_shows w 'ended with'; says "$(dots status)" $'Changed here:\n  .config/fastfetch/config.jsonc'
    echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit two; git -C "$DOTFILES" pull -q; quietly >/dev/null 2>&1; grep -q 'an edit just now' ~/.config/fastfetch/config.jsonc || die "an update took the edit"
    # One that comes after the archive was made
    driver kill-server; sleep 0.3; write ~/.zshrc 'mine too'; fake tar '/usr/bin/tar "$@"; code=$?; case "$*" in *.part*-T*) echo "after the archive" >> ~/.zshrc;; esac; exit $code'
    choose '"shell"'; asks w apply; answer w 'q stop' T; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(screen w)" 'changed in the meantime'; grep -q 'after the archive' ~/.zshrc || die "it was lost"
}
# A change that was shared from here is not taken for a change made here afterwards
case_shared_from_here() {
    new_machine server; choose '"info"'; quietly >/dev/null; echo '// mine' >> ~/.config/fastfetch/config.jsonc; echo '// mine' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit shared; git -C "$DOTFILES" pull -q; quietly >/dev/null || die "$(quietly 2>&1)"
    echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q; quietly >/dev/null || die "it asks about a file nobody changed: $(quietly 2>&1)"; grep -q newer ~/.config/fastfetch/config.jsonc || die "the update did not arrive"
}
# A full disk ends the run, and never counts as an answer
case_no_room() {
    new_machine server; write ~/.zshrc mine; choose '"shell", "info"'; before=$(picture | grep -v "$DOTFILES")
    for room in 0 4 8 12 16 20 24 28 32 40 48 64; do
        mkdir -p /tmp/small; out=$(unshare -rm sh -c 'mount -t tmpfs -o size="$1"k none /tmp/small && TMPDIR=/tmp/small DOTS_TEST_SYSTEM=/tmp/system "$2" apply --unattended' _ $((room + 4)) "$DOTFILES/bin/dots" 2>&1); code=$?
        [[ $out != *"Operation not permitted"* && $out != *"permission denied"* ]] || skip "this sandbox cannot mount"
        [ $code != 0 ] || die "with $room KB it said all is well: $out"; [ "$(cat ~/.zshrc)" = mine ] || die "with $room KB it replaced a file"; grep -q '"shell", "info"' ~/.config/dotfiles/chezmoi.toml || die "with $room KB the choices are gone"
        [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || { [ -f ~/.config/fastfetch/config.jsonc ] || die "with $room KB it did half: $out"; break; }
    done
}
case_the_config_is_the_owners() {
    new_machine server; mkdir -p ~/elsewhere ~/.config/dotfiles; write ~/elsewhere/c.toml '# my note' '[data]' 'pieces = ["info"]' 'privateRepo = "somewhere"'; ln -s ~/elsewhere/c.toml ~/.config/dotfiles/chezmoi.toml
    asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) helpers .*/\1/p'); answer w 'q to stop' "$n"; sleep 0.3; press w '' Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ -L ~/.config/dotfiles/chezmoi.toml ] && [ "$(grep -v '^asked = ' ~/elsewhere/c.toml)" = $'# my note\n[data]\npieces = ["helpers", "info"]\nprivateRepo = "somewhere"' ] || die "$(cat ~/elsewhere/c.toml)"; [ "$(stat -c %a ~/.config/dotfiles)" = 700 ] || die "the folder is open to others"
}
# An answer of the owner counts for more than a guess
case_chosen_before() { new_machine desktop; choose '"terminal"'; quietly >/dev/null; machine server; asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ \[x\]\ +[0-9]+\ terminal ]] || die "$(screen w)"; press w '' Enter; until_shows w 'ended with 0'; [ -f ~/.config/alacritty/shared.toml ] || die "it was removed"; }
case_an_update_makes_a_folder() {
    new_machine server; write $WORK/home/dot_config/fastfetch/thing a; commit file; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; rm $WORK/home/dot_config/fastfetch/thing; write $WORK/home/dot_config/fastfetch/thing/inner b; commit folder; git -C "$DOTFILES" pull -q
    quietly >/dev/null || die "$(quietly 2>&1)"; [ "$(cat ~/.config/fastfetch/thing/inner)" = b ] || die "it did not arrive"
    write $WORK/home/dot_config/fastfetch/other a; commit file; git -C "$DOTFILES" pull -q; quietly >/dev/null; echo mine > ~/.config/fastfetch/other; rm $WORK/home/dot_config/fastfetch/other; write $WORK/home/dot_config/fastfetch/other/inner b; commit folder; git -C "$DOTFILES" pull -q
    quietly >/dev/null && die "it did not say that a file was left"; [ "$(cat ~/.config/fastfetch/other)" = mine ] || die "a changed file went"
}
# A folder in the way is shown with what is in it, and old names are named
case_folders_and_old_names_are_shown() {
    new_machine desktop; write ~/scripts/myown.sh 'mine'; write ~/.aliases.zsh 'alias work=1'; cp /old/.hist.conf.zsh ~/; cp /new/home/dot_config/zsh/pieces/fzf.zsh ~/.fzf.conf.zsh; choose '"shell", "helpers"'; asks w apply; answer w 'scripts was here' d; until_shows w 'myown.sh'
    out=$(driver capture-pane -p -S - -t w); answer w 'scripts was here' t; until_shows w 'These old files'; out=$(said w); says "$out" '.aliases.zsh, which differs from'; says "$out" '.fzf.conf.zsh, the same as'; answer w 'These old files' k; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(saved scripts/myown.sh)" = mine ] || die "the folder was not saved"; [ "$(cat ~/.aliases.zsh)" = 'alias work=1' ] || die "an old name was touched"
}
# SEC-026: when nobody can tell whether a drive is mounted there, nothing is replaced
case_no_list_of_mounts() {
    new_machine server; mkdir -p ~/scripts; echo mine > ~/scripts/own; choose '"helpers"'; fake cat 'case "$*" in /proc/self/mountinfo) exit 1;; esac; exec /usr/bin/cat "$@"'
    asks w apply; answer w 'scripts was here' t; until_shows w 'ended with 1'; says "$(screen w)" 'cannot tell whether something is mounted'; [ -f ~/scripts/own ] || die "it was replaced"
}
case_backups_on_another_drive() { # SEC-024: what a stopped run left goes there too
    new_machine server; mkdir -p ~/drive ~/.local/share/dotfiles; ln -s ~/drive ~/.local/share/dotfiles/backups; touch ~/drive/old.tar.part; choose '"info"'; quietly >/dev/null || die "$(quietly 2>&1)"; [ ! -e ~/drive/old.tar.part ] || die "a partial archive stayed"
}
case_a_space_at_the_end_of_a_name() { # ERR-028: of a file that is the same already
    new_machine server; write "$WORK/home/dot_config/fastfetch/a " same; commit name; git -C "$DOTFILES" pull -q; write ~/.config/fastfetch/'a ' same; choose '"info"'; quietly >/dev/null || die "$(quietly 2>&1)"; says "$(quietly)" 'Nothing had to change'
}
case_names_cannot_draw_without_the_list() { # SEC-025: in the plain questions, and in status and diff
    new_machine server; for name in one two; do write "$WORK/home/dot_config/fastfetch/$name"$'\e[2J\e]0;PWNED\a' shared; done; commit names; git -C "$DOTFILES" pull -q; choose '"info"'; write ~/.config/fastfetch/one$'\e[2J\e]0;PWNED\a' mine
    for out in "$(dots status)" "$(dots diff)"; do says "$out" 'one?[2J?]0;PWNED?'; says_not "$out" $'\e'; done
    asks w apply; until_shows w 'q stop'; out=$(said w); says "$out" 'two?[2J?]0;PWNED?'; answer w 'one?[2J?]0;PWNED? was here' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says_not "$(driver display -p -t w '#{pane_title}')" PWNED
}

case_enter_is_not_a_yes() { new_machine server; choose '"info"'; asks w apply; answer w 'Go ahead?' ''; until_shows w 'ended with 1'; [ ! -e ~/.config/fastfetch ] || die "Enter alone went ahead"; }
# ERR-022: a slow cat once made the last question be skipped
case_always_asks_before_a_change() {
    new_machine server; choose '"info"'; quietly >/dev/null; choose '"helpers", "shell"'
    fake cat 'for file in "$@"; do /usr/bin/cat "$file" || exit 141; sleep 0.2; done; [ $# -gt 0 ] || /usr/bin/cat'
    asks w apply; answer w 'Go ahead?' n; until_shows w 'ended with 1'; [ -f ~/.config/fastfetch/config.jsonc ] && [ ! -e ~/.zshrc ] || die "it changed files without a yes"
}
case_menu_fits() { # the plain menu as it is printed, with each reason, and with no program there at all
    python3 - > /tmp/tree <<'PY'
import tomllib
for name, p in {n: p for f in __import__('glob').glob('/new/home/.chezmoidata/*.toml') for n, p in tomllib.load(open(f, 'rb')).get('piece', {}).items()}.items():
    found = p.get('found', '').rsplit('/', 1)[-1]
    lacks = ', '.join('no ' + text.split()[0] for text in p.get('programs', {}).values())
    for reason in ['suits it', 'not usual here', 'chosen before'] + ([found + ' found', 'no ' + found] if found else []):
        print(name, p.get('needs_piece', ''), 'yes', lacks, p['about'], reason, '', sep='|')
PY
    WARN='' GOOD='' FAINT='' TURN='' PLAIN='' WORK=/tmp bash -c 'source /new/lib/dots/tree.sh; tree_rows plain' > /tmp/rows; [ "$(wc -l < /tmp/rows)" -gt 40 ] || die "too few rows"
    awk 'length > 80 { print; wide = 1 } END { exit wide }' /tmp/rows || die "too wide for a window of 80"
}
# One linked folder is enough to tell the old layout, also when all its files are the same
case_refuses_one_linked_folder() {
    mkdir -p ~/.config/environment.d ~/.local/share; old_machine; publish /new new; sync; machine server; choose '"info"'; [ -L ~/.config/fastfetch ] || die "the folder is not linked"; cp /new/home/dot_config/fastfetch/config.jsonc "$DOTFILES/.config/fastfetch/" ; out=$(quietly 2>&1) && die "it went on"; says "$out" 'old layout'
}

# Found by a second attack: a drive in the way, odd configs, and links of pieces that are off
case_a_mounted_drive() {
    new_machine server; mkdir -p ~/scripts/"my drive" /tmp/drive; write /tmp/drive/precious x; write ~/scripts/own y; choose '"helpers"'
    out=$(unshare -rm sh -c 'mount --bind /tmp/drive "$HOME/scripts/my drive" && sed -i "s/answer=keep-all; else/answer=take-all; else/" "$1/lib/dots/change.sh" && git -C "$1" update-index --assume-unchanged lib/dots/change.sh && DOTS_TEST_SYSTEM=/tmp/system "$1/bin/dots" apply --unattended' _ "$DOTFILES" 2>&1) && die "it went on: $out"
    says "$out" 'something is mounted in scripts'; [ -f /tmp/drive/precious ] && [ -f ~/scripts/own ] || die "the drive was emptied"
}
case_odd_configs() {
    new_machine server; config=~/.config/dotfiles/chezmoi.toml; put() { mkdir -p ~/.config/dotfiles; printf '%s\n' "$@" > $config; }
    turn_on_helpers() { driver kill-server 2>/dev/null; sleep 0.3; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) helpers .*/\1/p'); answer w 'q to stop' "$n"; sleep 0.3; press w '' Enter; }
    put '[data] # mine' 'pieces = ["info"]' '[data.work]' 'pieces = ["mine", "other"]' 'x = 1'; turn_on_helpers; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(grep -v '^asked = ' $config)" = $'[data] # mine\npieces = ["helpers", "info"]\n[data.work]\npieces = ["mine", "other"]\nx = 1' ] || die "$(cat $config)"
    put '[data]' 'note = """' 'pieces = none of this' '"""' 'pieces = ["info"]'; before=$(cat $config); turn_on_helpers; until_shows w 'ended with 1'; [ "$before" = "$(cat $config)" ] || die "the owner's text was changed"
}
case_a_link_of_a_piece_that_is_off() {
    new_machine server; choose '"info", "helpers"'; quietly >/dev/null || die "set-up failed"; rm -r ~/.config/fastfetch; ln -s "$DOTFILES/.config/fastfetch" ~/.config/fastfetch; choose '"helpers"'
    out=$(quietly 2>&1) && die "it went on: $out"; says "$out" 'old layout'; [ -f "$DOTFILES/.config/fastfetch/config.jsonc" ] || die "a file in the checkout was removed"
}
case_a_folder_becomes_a_file() {
    new_machine server; write $WORK/home/dot_config/fastfetch/th/in a; commit folder; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; write ~/.config/fastfetch/th/own mine; rm -r $WORK/home/dot_config/fastfetch/th; write $WORK/home/dot_config/fastfetch/th b; commit file; git -C "$DOTFILES" pull -q
    asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/th) $(saved .config/fastfetch/th/own)" = 'b mine' ] || die "not as it should be"
}
case_a_link_of_a_file_left_out() {
    new_machine server; choose '"info", "helpers"'; quietly >/dev/null || die "set-up failed"; rm -r ~/.config/fastfetch; ln -s "$DOTFILES/.config/fastfetch" ~/.config/fastfetch; write "$LOCAL/leave-out" '.config/fastfetch/**'
    out=$(quietly 2>&1) && die "it went on: $out"; says "$out" 'old layout'; [ -f "$DOTFILES/.config/fastfetch/config.jsonc" ] || die "a file in the checkout was removed"
}
case_a_folder_becomes_a_link() {
    new_machine server; write $WORK/home/dot_config/fastfetch/th/in a; commit folder; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; rm -r $WORK/home/dot_config/fastfetch/th; write $WORK/shared-th/in a; write $WORK/home/dot_config/fastfetch/symlink_th.tmpl '{{ .chezmoi.workingTree }}/shared-th'; commit link; git -C "$DOTFILES" pull -q
    asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -L ~/.config/fastfetch/th ] && [ -f "$DOTFILES/shared-th/in" ] || die "a file behind the new link was removed"
}
case_configs_that_cannot_be_compared() {
    new_machine server; config=~/.config/dotfiles/chezmoi.toml; mkdir -p ~/.config/dotfiles
    for text in $'[data]\nlimit = inf\nnote = """\npieces = of cake\n"""\npieces = ["info"]' $'[diff]\npager = """\n[data]\nmine\n"""\n[data]\npieces = ["info"]'; do
        driver kill-server 2>/dev/null; sleep 0.3; printf '%s\n' "$text" > $config; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) helpers .*/\1/p'); answer w 'q to stop' "$n"; sleep 0.3; press w '' Enter; until_shows w 'ended with 1'; [ "$(cat $config)" = "$text" ] || die "the owner's text was changed"
    done
}
# ERR-023: each program dots uses is made to fail, one call at a time. Then dots says so, or has
# done everything all the same. It never says Done over something it could not see.
what_is_here() { find ~ \( -path "$DOTFILES" -o -path ~/.local/state -o -path ~/.local/share/dotfiles \) -prune -o ! -type d -printf '%p %l ' -exec sh -c '[ -L "$1" ] && echo || md5sum < "$1"' _ {} \; | sort; }
when_it_fails() { # the programs
    new_machine server; choose '"info", "files"'; quietly >/dev/null; echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q
    mkdir -p ~/.config/sesh; cp /new/home/dot_config/sesh/sesh.toml ~/.config/sesh/; choose '"info", "sessions"'; cp -a ~ /tmp/before
    quietly >/tmp/said 2>&1 || die "it does not work with every program well: $(cat /tmp/said)"; what_is_here > /tmp/good
    for program in "$@"; do
        fake "$program" 'n=$(($(/usr/bin/cat /tmp/calls) + 1)); echo $n > /tmp/calls; [ $n != "$(/usr/bin/cat /tmp/nth)" ] || exit 1; exec /usr/bin/'"$program"' "$@"'
        # Of a program that is started very often, some 25 calls spread over the run
        PATH=/usr/bin; find ~ -mindepth 1 -delete; cp -a /tmp/before/. ~; echo 0 > /tmp/calls; echo 0 > /tmp/nth; PATH=/tmp/fake:/usr/bin quietly > /tmp/said 2>&1; calls=$(/usr/bin/cat /tmp/calls)
        for nth in $(PATH=/usr/bin seq 1 $((calls / 25 + 1)) "$calls"); do
            PATH=/usr/bin; find ~ -mindepth 1 -delete; cp -a /tmp/before/. ~; echo 0 > /tmp/calls; echo "$nth" > /tmp/nth
            if PATH=/tmp/fake:/usr/bin quietly > /tmp/said 2>&1; then PATH=/usr/bin; what_is_here | diff /tmp/good - > /tmp/differs || die "$program failed in call $nth, and dots said all is well: $(cat /tmp/differs /tmp/said)"; fi
            PATH=/usr/bin
        done
        echo "$program: $calls calls"; rm "/tmp/fake/$program"
    done
}
case_when_cat_or_cp_fails() { when_it_fails cat cp mv cmp; }
case_when_readlink_fails() { when_it_fails readlink; }
case_when_tr_or_xargs_fails() { when_it_fails tr xargs wc; }
case_when_sort_or_awk_fails() { when_it_fails sort awk cut find; }
case_when_sum_fails() { when_it_fails sha256sum; }
case_when_stat_or_tar_fails() { when_it_fails stat tar date mkdir; }
case_when_dirname_fails() { when_it_fails dirname; }
case_when_git_fails() { when_it_fails git; }
case_when_chezmoi_fails() { when_it_fails chezmoi; }
case_what_git_hides() { new_machine server; choose '"info"'; git config --global status.showUntrackedFiles no; write "$DOTFILES/home/dot_newthing" x; out=$(quietly 2>&1) && die "it went on"; says "$out" dot_newthing; rm "$DOTFILES/home/dot_newthing"; mkdir -p "$LOCAL"; ln -s /gone "$LOCAL/leave-out"; out=$(quietly 2>&1) && die "it went on"; says "$out" 'leads nowhere'; }
case_a_piece_that_is_gone() { new_machine server; choose '"info", "oldpiece"'; asks w; until_shows w 'Enter to go on'; says "$(said w)" 'oldpiece is not a piece any more'; }
case_the_config_changes_meanwhile() { # a line of the owner's, written while dots asks
    new_machine server; choose '"info"'; asks w; answer w 'Enter to go on'; until_shows w 'Go ahead?'; echo 'mine = "precious"' >> ~/.config/dotfiles/chezmoi.toml; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'nothing was changed'; grep -q precious ~/.config/dotfiles/chezmoi.toml || die "the line is lost"; [ ! -e ~/.config/fastfetch ] || die "files were written"
}
case_a_file_in_the_way_changes_at_the_last_moment() { # after it was saved, and before its place is freed
    new_machine server; write ~/.config/zsh/pieces mine; choose '"shell"'; sed -i 's/answer=keep-all; else/answer=take-all; else/' $WORK/lib/dots/change.sh; commit take; git -C "$DOTFILES" pull -q
    fake cmp 'case "$*" in *chezmoi.toml*) echo precious > ~/.config/zsh/pieces ;; esac; exec /usr/bin/cmp "$@"'; out=$(quietly 2>&1) && die "it said all was done"; says "$out" 'changed just now'; [ "$(cat ~/.config/zsh/pieces)" = precious ] || die "the new content is lost"
}
case_arrow_keys_in_an_answer() { # they are no part of it, and by themselves they are no yes
    new_machine server; choose '"info"'; asks w apply; until_shows w 'Go ahead?'; sleep 0.3; press w Down Up Left; press w Enter; until_shows w 'ended with 1'; [ ! -e ~/.config/fastfetch ] || die "arrows are a yes"; again; asks w apply; until_shows w 'Go ahead?'; sleep 0.3; press w Down Up; press w Home y F5; press w Enter; until_shows w 'ended with 0'; [ -e ~/.config/fastfetch ] || die "it was no yes"
}
