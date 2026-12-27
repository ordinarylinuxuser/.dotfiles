# The list with a live preview, drawn by the real fzf. Read by cases.sh.
# shellcheck shell=bash

# D-ST-006: the list with a live preview, drawn by the real fzf
case_the_list() { # from the pieces to the end
    new_machine server; write ~/.zshrc 'source ~/.aliases.zsh' mine; write ~/.bash_profile keep-me; write ~/.aliases.zsh 'alias work=1'; in_list 130 34
    until_shows w 'What do you want on this server'; until_shows w '✓ info'; go_to 'info '; until_shows w 'A summary of the machine'; press w Space; sleep 0.4; press w Enter
    until_shows w '3 to decide'; until_shows w '- keep-me'; says "$(screen w)" "/.bash_profile "; key Space '✓ shared .bash_profile'; key Space '● mine   .bash_profile'; until_shows w '2 to decide'
    go_to '.zshrc'; until_shows w '- mine'; key Space '✓ shared .zshrc'; go_to '.aliases.zsh'; until_shows w 'Now ~/'; key Space '✗ remove .aliases.zsh'; until_shows w 'all decided'
    press w Enter; until_shows w 'Go ahead?'; out=$(screen w); says "$out" $'1 replaced by the shared one\n      .zshrc'; says "$out" $'1 old, removed\n      .aliases.zsh'; says "$out" $'1 kept as yours\n      .bash_profile'; says "$out" 'Pieces on  editor'; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ "$(cat ~/.bash_profile)" = keep-me ] && [ "$(saved .zshrc | tail -n 1)" = mine ] && [ ! -e ~/.aliases.zsh ] && [ "$(saved .aliases.zsh)" = 'alias work=1' ] && [ -f ~/.config/tmux/tmux.conf ] && [ ! -e ~/.config/fastfetch ] || die "not as it was answered"; says_not "$(grep '^pieces' ~/.config/dotfiles/chezmoi.toml)" '"info"'
}
case_the_list_for_all_at_once() {
    old_files; write ~/.zshrc 'source ~/.aliases.zsh'; write ~/.bash_profile mine; in_list 80 24 apply; until_shows w '4 to decide'; key a 'all decided'; key m '4 mine'; key a '2 remove'; press w Escape; until_shows w 'ended with 1'; [ "$(cat ~/.bash_profile)" = mine ] || die "Esc went ahead"
    # Without an answer everything stays, and an old file that a kept file reads is not removed
    again; in_list 80 24 apply; until_shows w '4 to decide'; go_to '.aliases.zsh'; key Space '✗ remove .aliases.zsh'; press w Enter; until_shows w 'Go ahead?'; out=$(said w); says "$out" '.aliases.zsh, named in ~/.zshrc'; says "$out" '2 kept as yours'; says "$out" '2 of these had no answer'; says "$out" $'1 old, and left where they are\n      .fzf.conf.zsh'; says_not "$out" 'old, removed'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -f ~/.aliases.zsh ] && [ "$(cat ~/.bash_profile)" = mine ] || die "something of the owner's changed"
}
case_the_list_with_many_files() { # it scrolls, finds by name, and folds folders
    new_machine server; for n in $(seq 120); do write "$WORK/home/dot_config/fastfetch/many/f$n" shared; mkdir -p ~/.config/fastfetch/many; echo mine > ~/.config/fastfetch/many/f$n; done; commit many; git -C "$DOTFILES" pull -q; choose '"info", "files"'; in_list 100 24 apply; until_shows w '120 to decide'
    press w /; until_shows w 'find:'; types w 'f117'; until_shows w '/many/f117'; press w Enter; sleep 0.4; key Space '✓ shared .config/fastfetch/many/f117'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/many/f117)$(cat ~/.config/fastfetch/many/f116)" = sharedmine ] || die "the wrong file was taken"
}
case_the_list_after_an_update() {
    ready_machine server '"info", "files"'; echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q; choose '"info"'; in_list 130 34 apply; until_shows w '~ update .config/fastfetch/config.jsonc '; until_shows w '+1 -0'; until_shows w '✗ gone   .config/superfile/ '; until_shows w '2 files'; says "$(screen w)" 'Nothing to decide'
    go_to '.config/fastfetch'; until_shows w '+ // newer'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; grep -q newer ~/.config/fastfetch/config.jsonc && [ ! -e ~/.config/superfile ] || die "not updated"
}
case_no_piece_is_ticked() { new_machine server; in_list 80 40; until_shows w '✓ info'; key a '16 on'; press w a; sleep 0.6; press w Enter; until_shows w 'ended with'; says "$(said w)" 'no piece was chosen'; [ ! -e ~/.config/dotfiles/chezmoi.toml ] || die "a choice was saved"; }
case_answers_are_for_what_is_shown() { # ERR-025: a and m with a filter on, and the way out of a search
    new_machine server; write ~/.zshrc mine; write ~/.bash_profile mine; mkdir -p ~/.config/tmux; echo mine > ~/.config/tmux/tmux.conf; choose '"shell", "sessions"'; in_list 130 34 apply; until_shows w '3 to decide'
    press w /; until_shows w 'Type a name'; types w tmux; until_shows w '>  ? decide .config/tmux/tmux.conf'; until_true '[[ $(screen w) != *".zshrc "* ]]'; press w Enter; until_shows w 'Only tmux shown'; key a '1 shared'; until_shows w '2 to decide'
    press w Escape; until_shows w '.zshrc '; until_shows w 'keep all'; press w /; until_shows w 'Type a name'; types w qqqq; until_true '[[ $(screen w) != *".zshrc "* ]]'; press w Enter; until_shows w '.zshrc '
    press w /; until_shows w 'Type a name'; types w bash; until_true '[[ $(screen w) != *".zshrc "* ]]'; press w Escape; until_shows w '.zshrc '; until_shows w '1 shared'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ "$(cat ~/.zshrc ~/.bash_profile)" = $'mine\nmine' ] && ! grep -qx mine ~/.config/tmux/tmux.conf || die "a file that was not shown was answered"
}
case_one_search_after_another() { # each starts empty, and Esc stops once all is shown again
    new_machine server; mkdir -p ~/.config/fastfetch/many; for n in $(seq 10 40); do write "$WORK/home/dot_config/fastfetch/many/f$n" shared; echo mine > ~/.config/fastfetch/many/f$n; done; commit many; git -C "$DOTFILES" pull -q; choose '"info"'; in_list 100 24 apply; until_shows w '31 to decide'
    press w /; until_shows w 'Type a name'; types w f32; until_true '[[ $(screen w) != *"/f31 "* ]]'; press w Enter; until_shows w 'Only f32 shown'; press w Escape; until_shows w 'take all'; until_shows w '/f31 '
    press w /; until_shows w 'Type a name'; types w f33; until_true '[[ $(screen w) != *"/f32 "* ]]'; until_shows w '/f33 '; press w Enter; until_shows w 'Only f33 shown'; key a '1 shared'; until_shows w '30 to decide'; press w Escape; until_shows w 'take all'; until_shows w '/f32 '
    press w /; until_shows w 'Type a name'; types w f34; until_true '[[ $(screen w) != *"/f33 "* ]]'; press w Escape; until_shows w 'take all'; until_shows w '/f33 '; press w Escape; until_shows w 'ended with 1'; [ -z "$(grep -rl shared ~/.config/fastfetch/many)" ] || die "something was taken"
}
case_names_that_are_easy_to_misread() {
    new_machine server; mkdir -p ~/.config/fastfetch; names=('a' 'a ' ' lead' '-dash' "it's" 'é' $'red\e[31m'); for name in "${names[@]}"; do write "$WORK/home/dot_config/fastfetch/$name" shared; echo mine > ~/.config/fastfetch/"$name"; done; commit names; git -C "$DOTFILES" pull -q; choose '"info"'; in_list 130 34 apply; until_shows w '7 to decide'; key m '7 mine'
    # Each row by itself: the one the cursor is on is the one that is answered
    key Space '1 shared'; for _ in 1 2 3 4 5 6; do press w Down; sleep 0.25; done; key Space '2 shared'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    taken=0; for name in "${names[@]}"; do [ "$(cat ~/.config/fastfetch/"$name")" = mine ] || taken=$((taken + 1)); done; [ $taken = 2 ] || die "$taken were taken: $(grep -r shared ~/.config/fastfetch)"
}
case_the_list_keeps_what_the_plan_settled() { # ERR-026: a file of dots that becomes a folder
    new_machine server; write $WORK/home/dot_config/fastfetch/thing a; commit file; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; rm $WORK/home/dot_config/fastfetch/thing; write $WORK/home/dot_config/fastfetch/thing/inner b; commit folder; git -C "$DOTFILES" pull -q
    in_list 130 34 apply; until_shows w 'becomes a folder'; press w Enter; until_shows w 'Go ahead?'; echo more >> ~/.config/fastfetch/thing; answer w 'Go ahead?' y; until_shows w 'ended with 1'; grep -q more ~/.config/fastfetch/thing || die 'the edit went'
    printf 'a\n' > ~/.config/fastfetch/thing; again; in_list 130 34 apply; until_shows w 'becomes a folder'; echo more >> ~/.config/fastfetch/thing; press w Enter; until_shows w 'ended with 1'; says "$(said w)" 'changed in the meantime'
    printf 'a\n' > ~/.config/fastfetch/thing; again; in_list 130 34 apply; until_shows w 'becomes a folder'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/thing/inner)" = b ] || die "it did not arrive"
}
case_an_edit_while_the_list_is_open() {
    old_files; write ~/.zshrc mine; in_list 130 34 apply; until_shows w '3 to decide'; key a 'all decided'; echo more >> ~/.zshrc; press w Enter; until_shows w 'ended with 1'; says "$(said w)" '.zshrc changed in the meantime'; [ "$(cat ~/.zshrc)" = $'mine\nmore' ] && [ -f ~/.aliases.zsh ] || die "it went on"
}
case_only_the_choice_changes() {
    ready_machine server '"info", "files"'; choose '"files", "info"'; in_list 100 40; until_shows w '✓ info'; press w Enter; until_shows w 'ended with 0'; says "$(said w)" 'Nothing had to change'; says "$(cat ~/.config/dotfiles/chezmoi.toml)" 'pieces = ["files", "info"]'
    choose '"info"'; again; in_list 100 40; until_shows w '✓ info'; go_to 'files '; key Space '✓ files'; press w Enter; answer w 'Only the choice of pieces changes. Go ahead?' y; says "$(said w)" 'Pieces on  files'; until_shows w 'ended with 0'; says "$(grep '^pieces' ~/.config/dotfiles/chezmoi.toml)" '"files"'
}
case_names_cannot_draw() { # in the summary, just before the yes
    old_files; mkdir ~/.zsh; echo 'source ~/.aliases.zsh' > ~/.zsh/$'evil\e]0;PWNED\a\e[2J.zsh'; in_list 100 24 apply; until_shows w '● stays'; press w Enter; until_shows w 'Go ahead?'; says "$(screen w)" 'named in ~/.zsh/evil?]0;PWNED??[2J.zsh'; says_not "$(driver display -p -t w '#{pane_title}')" PWNED; answer w 'Go ahead?' l; until_true '[[ $(said w) == *"Will be added:"* ]]'; says_not "$(said w)" '[1m'
    again; rm -r ~/.zsh; mkdir ~/.zsh; echo 'source ~/.aliases.zsh' > ~/.zsh/$'a\nb.zsh'; says "$(quietly)" 'not every folder'
}
# Names and texts cannot run a command or draw on the screen, and the owner's settings of fzf are left out
case_odd_things_in_the_list() {
    new_machine server; write "$WORK/home/dot_config/fastfetch/a'b \$(touch hacked) \`touch hacked\` {q} ; x" shared; commit odd; git -C "$DOTFILES" pull -q; write ~/.config/fastfetch/"a'b \$(touch hacked) \`touch hacked\` {q} ; x" $'mine \e[31m \e]0;title'; choose '"info"'
    echo 'echo hi from env' > /tmp/be; LIST_ENV="FZF_DEFAULT_OPTS=--bind=start:abort BASH_ENV=/tmp/be" in_list 130 34 apply; until_shows w '1 to decide'; until_shows w 'mine ?[31m'; key Space '✓ shared'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/a*)" = shared ] || die "not taken"; [ -z "$(find / -name hacked 2>/dev/null)" ] || die "a name ran as a command"
}
case_the_list_without_colour() { old_files; write ~/.bash_profile mine; LIST_ENV=NO_COLOR=1 in_list 100 24 apply; until_shows w '? decide .bash_profile'; driver capture-pane -p -e -t w > /tmp/shown; ! grep -q $'\e\[[0-9;]*3[0-7]m' /tmp/shown || die "there is colour"; press w Escape; until_shows w 'ended with 1'; }
# An fzf that is too old, or that breaks, never counts as an answer
case_an_old_fzf() { new_machine server; choose '"info"'; fake fzf 'echo "unknown option" >&2; exit 2'; open_dots w 150 40 apply; until_shows w 'Will be added'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; }
case_an_fzf_that_breaks() {
    new_machine server; choose '"info"'; write ~/.config/fastfetch/config.jsonc mine; fake fzf 'case " $* " in *" --filter "*) exec /usr/bin/fzf "$@";; esac; exit 2'; open_dots w 150 40 apply; until_shows w 'ended with 1'; [ "$(cat ~/.config/fastfetch/config.jsonc)" = mine ] && [ ! -e ~/.config/environment.d ] || die "it went on"
}
# UI-007: only a typed yes goes ahead, whatever was pressed before
only_enter() { new_machine server; choose '"info"'; in_list 80 24 apply; for _ in $(seq 60); do press w Enter; sleep "$1"; done; [ ! -e ~/.config/fastfetch ] || die "Enter alone went ahead"; }
# The same with an fzf that takes its time to start, so that every key comes before it reads any
case_only_enter_before_the_list_is_there() {
    new_machine server; choose '"info"'; write ~/.config/fastfetch/config.jsonc mine; fake fzf 'sleep 0.5; exec /usr/bin/fzf "$@"'
    open_dots w 80 24 apply
    for _ in $(seq 150); do press w Enter; sleep 0.07; done; [ "$(cat ~/.config/fastfetch/config.jsonc)" = mine ] && [ ! -e ~/.config/environment.d ] || die "Enter alone went ahead"
}
# Nor does text that is pasted, or any other key, at any moment
no_key_says_yes() { # the keys
    new_machine server; choose '"info"'; write ~/.config/fastfetch/config.jsonc mine; fake fzf 'sleep 0.4; exec /usr/bin/fzf "$@"'; printf 'echo Go\nyarn install\nG\n' > /tmp/paste
    for keys in "$@"; do for wait in 0.3 0.8 1.3; do
        again; open_dots w 80 24 apply; sleep "$wait"
        for _ in 1 2 3 4 5; do if [ "$keys" = paste ]; then driver load-buffer /tmp/paste; driver paste-buffer -t w; else for key in $keys; do press w "$key"; done; fi; sleep 0.3; done
        [ "$(cat ~/.config/fastfetch/config.jsonc)" = mine ] && [ ! -e ~/.config/environment.d ] || die "'$keys' after $wait s went ahead"
    done; done
}
case_up_or_end_is_not_a_yes() { no_key_says_yes 'Up Enter' 'G Enter' 'End Enter'; }
case_down_or_a_paste_is_not_a_yes() { no_key_says_yes 'Down Down Down Enter' paste; }
# Stopped at any moment, the terminal is as it was
case_the_terminal_stays_as_it_was() {
    new_machine server; choose '"info"'; write ~/.config/fastfetch/config.jsonc mine; fake fzf 'sleep 0.3; exec /usr/bin/fzf "$@"'
    window w env DOTS_TEST_SYSTEM=/tmp/system "PATH=/tmp/fake:/usr/bin" zsh -f -i; prompt w; press w 'stty -g > /tmp/tty1' Enter; until_true '[ -s /tmp/tty1 ]'
    for wait in 0.3 0.5 0.6 0.7 0.8 0.9 1 1.1 1.3 1.6; do
        press w "$DOTFILES/bin/dots apply" Enter; sleep "$wait"; press w C-c; sleep 0.5; press w Escape; sleep 0.2; press w C-c; sleep 0.2; rm -f /tmp/tty2; press w 'stty -g > /tmp/tty2' Enter; until_true '[ -s /tmp/tty2 ]'; cmp -s /tmp/tty1 /tmp/tty2 || die "after $wait s: $(cat /tmp/tty1 /tmp/tty2)"
    done
}
case_only_enter_slowly() { only_enter 0.15; }
case_only_enter_quickly() { only_enter 0.04; }
case_the_list_in_a_low_window() { new_machine desktop; in_list 60 15; until_shows w '✓ editor'; says "$(screen w)" 'Space tick'; says "$(screen w)" 'What do you want on this desktop?'; press w Escape; until_shows w 'ended with 1'; again; in_list 60 11; until_shows w 'Enter to go on'; }
case_why_the_list_is_plain() { # the plain list says why, and one that was installed by hand comes after that of the system
    new_machine server; fake fzf 'echo "unknown option: --style=full" >&2; echo more >&2; exit 2'; in_list 130 34; until_shows w 'q to stop'; says "$(said w)" 'The lists are plain, since /tmp/fake/fzf is too old or does not work: unknown option: --style=full.'; says_not "$(said w)" more; press w q Enter; until_shows w 'ended with 1'
    again; rm /tmp/fake/fzf; in_list 130 34; until_shows w 'What do you want on this server'; press w Escape; until_shows w 'ended with 1'; says_not "$(said w)" 'The lists are plain'
    apply; mkdir -p ~/.fzf/bin; printf '#!/bin/sh\nexit 2\n' > ~/.fzf/bin/fzf; chmod +x ~/.fzf/bin/fzf; [ "$(PATH=$HOME/.fzf/bin:/usr/bin zsh -ic 'print -r -- $commands[fzf]; print ${#${(M)path:#*/.fzf/bin}}' 2>/dev/null | tail -n 2 | tr '\n' ' ')" = '/usr/bin/fzf 1 ' ] || die "$(zsh -ic 'print $path')"
    # Without another one it is still found
    most_programs fzf; [ "$(PATH=/most zsh -ic 'print -r -- $commands[fzf]' 2>/dev/null | tail -n 1)" = ~/.fzf/bin/fzf ] || die "the one by hand is not found"
}
