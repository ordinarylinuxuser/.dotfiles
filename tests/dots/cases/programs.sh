# What a piece needs, and installing it (DOT-08). pacman, sudo, and yay are stand-ins that write
# down what they were given: the real ones are never run. Read by cases.sh.
# shellcheck shell=bash

# A shared setup whose pieces need programs that no computer has. The stand-ins install them.
made_up_needs() {
    sed -i -e '/^better_with = { bat = "bat" }$/d' -e 's/^programs = { fastfetch = .*/programs = { x-info = "x-info" }\nbetter_with = { x-extra = "x-extra" }/' -e 's/^programs = { spf = .*/programs = { x-files = "x-files (AUR)" }/' "$WORK/home/.chezmoidata/pieces.toml"
    commit needs; git -C "$DOTFILES" pull -q
    printf '%s\n' 'fzf 0.76.0-1' 'tmux 3.8-1' > /tmp/packages; : > /tmp/ran
    fake sudo 'echo "sudo $*" >> /tmp/ran; exec "$@"'
    fake pacman 'if [ "$1" = -Q ]; then cat /tmp/packages; exit; fi; echo "pacman $*" >> /tmp/ran; [ ! -e /tmp/broken ] || exit 1; shift 2; for p; do printf "#!/bin/sh\n" > /tmp/fake/$p; chmod +x /tmp/fake/$p; done'
    fake yay 'echo "yay $*" >> /tmp/ran; [ ! -e /tmp/broken ] || exit 1; shift 2; for p; do printf "#!/bin/sh\n" > /tmp/fake/$p; chmod +x /tmp/fake/$p; done'
}
with_install() { LIST_ENV="DOTS_PLAIN=yes DOTS_INSTALL=yes"; open_dots w 150 60 apply; LIST_ENV=''; }
again_with_install() { driver kill-server; sleep 0.3; with_install; }
case_installing_after_a_yes() {
    new_machine server; made_up_needs; choose '"info", "files"'; with_install; answer w 'Go ahead?' y; until_shows w 'Install?'; out=$(said w)
    says "$out" 'x-info, for info'; says "$out" 'x-files (AUR), for files'; says "$out" 'sudo pacman -S --needed x-info'; says "$out" 'yay -S --needed x-files'; says "$out" 'x-extra, for info'
    [ ! -s /tmp/ran ] || die "it ran before the yes: $(cat /tmp/ran)"
    press w y Enter; until_shows w 'ended with 0'; [ "$(cat /tmp/ran)" = $'sudo pacman -S --needed x-info\npacman -S --needed x-info\nyay -S --needed x-files' ] || die "it ran: $(cat /tmp/ran)"; says_not "$(said w)" 'not ready'
    : > /tmp/ran; again_with_install; until_shows w 'Install?'; says_not "$(said w)" 'x-info, for'; press w a Enter; until_shows w 'ended with 0'; [ "$(tail -n 1 /tmp/ran)" = 'pacman -S --needed x-extra' ] || die "all did not take the useful one: $(cat /tmp/ran)"
    again_with_install; until_shows w 'ended with 0'; says_not "$(said w)" 'Install?'
}
case_installing_needs_a_typed_yes() { # Enter, n, or a stray word installs nothing, and the pieces are in place
    new_machine server; made_up_needs; choose '"info", "files"'; with_install; answer w 'Go ahead?' y
    for typed in '' n yep 'y; x'; do
        until_shows w 'Install?'; types w "$typed"; press w Enter; until_shows w 'ended with 0'; says "$(said w)" 'Nothing was installed.'; [ ! -s /tmp/ran ] || die "'$typed' ran $(cat /tmp/ran)"
        again_with_install
    done
    [ -f ~/.config/fastfetch/config.jsonc ] || die "the piece is not in place"
}
case_an_install_that_fails() {
    new_machine server; made_up_needs; touch /tmp/broken; choose '"info", "files", "sessions"'; with_install; answer w 'Go ahead?' y; until_shows w 'Install?'; press w y Enter; until_shows w 'ended with 0'; out=$(said w)
    says "$out" 'pacman did not finish'; says "$out" 'So this was not run:  yay -S --needed x-files'; [ "$(tail -n 1 /tmp/ran)" = 'pacman -S --needed x-info' ] || die "it went on: $(cat /tmp/ran)"; says "$out" $'On, but not ready:\n'; says "$out" 'info: no x-info'; says "$out" 'files: no x-files'
    [ -f ~/.config/fastfetch/config.jsonc ] && [ -f ~/.config/tmux/tmux.conf ] || die "the rest was not done"; says "$(chosen_now)" '"info"'
    out=$(dots status); says "$out" 'On, but not ready'; says "$out" 'info: no x-info'
    # Only the AUR's fails
    rm /tmp/broken; fake yay 'exit 1'; again_with_install; until_shows w 'Install?'; press w y Enter; until_shows w 'ended with 0'; out=$(said w); says "$out" 'yay did not finish'; says "$out" 'files: no x-files'; says_not "$out" 'info: no'
}
case_no_way_to_install() { # nobody to ask, no tool for the AUR, or no pacman
    new_machine server; made_up_needs; choose '"info", "files"'; out=$(quietly 2>&1) || die "$out"; says "$out" 'x-info, for info'; says "$out" 'Nothing was installed.'; [ ! -s /tmp/ran ] || die "it ran without a yes"
    most_programs yay paru pacman vercmp
    rm /tmp/fake/yay; out=$(PATH=/tmp/fake:/tmp/most DOTS_TEST_SYSTEM=/tmp/system "$DOTFILES/bin/dots" apply --unattended 2>&1); says "$out" 'yay or paru is needed: x-files'
    rm /tmp/fake/pacman; out=$(PATH=/tmp/fake:/tmp/most DOTS_TEST_SYSTEM=/tmp/system "$DOTFILES/bin/dots" apply --unattended 2>&1) || die "without pacman: $out"; says "$out" 'x-info, for info'
}
case_a_program_that_is_too_old() {
    new_machine server; made_up_needs; fake tmux 'exit 0'; printf '%s\n' 'tmux 3.1_c-1' > /tmp/packages; choose '"sessions"'; out=$(quietly 2>&1) || die "$out"; says "$out" 'Too old'; says "$out" 'tmux, for sessions: older than 3.2'; says "$(dots status)" 'tmux older than 3.2'
    echo 'tmux 3.10-1' > /tmp/packages; says_not "$(dots status)" 'tmux older'
}
case_private_values_by_name() {
    new_machine desktop; choose '"helpers"'; out=$(quietly 2>&1); says "$out" 'helpers, in ~/.dotfiles-private/.connect_vm.env: WIN11_VM_NAME, WIN11_USER'; says "$out" 'IP_WIN11_VM'
    write ~/.dotfiles-private/.connect_vm.env 'WIN11_VM_NAME=x' 'export WIN11_USER="made-up-user"' "WIN11_PASS='made-up-pass'" 'ARCH_VM_NAME=' 'ARCH_USER=""' '# ARCH_PASS=x'; out=$(dots status 2>&1; quietly 2>&1)
    says "$out" '.connect_vm.env: ARCH_VM_NAME, ARCH_USER, ARCH_PASS'; says_not "$out" made-up; says_not "$out" WIN11_USER
}
case_the_tree() { # DOT-08: a piece stands under the one it needs, and says when that one is off
    new_machine server; made_up_needs; fake az 'exit 0'; choose '"info", "shell", "search"'; in_list 130 34; until_shows w '! info'; out=$(screen w); says "$out" 'no x-info'; says "$out" '✓ shell'; says "$out" '├ '; says "$out" '└ '; says "$out" 'not ready'
    [ "$(grep -A7 '✓ shell' <<< "$out" | grep -c '[├└] ')" = 7 ] || die "not under the shell: $out"; [[ $out =~ '  files ' ]] || die "one that is off has a mark: $out"
    go_to 'shell '; key Space '! ├ search'; says "$(screen w)" 'needs shell'; key Space '✓ ├ search'; press w Space; until_shows w 'needs shell'
    go_to 'azure '; key Space '✓ ├ azure'; says "$(screen w)" '✓ shell'; press w Escape; until_shows w 'ended with 1'
}
case_the_tree_in_plain_questions() {
    new_machine server; choose '"info"'; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) [├└] jump .*/\1/p'); answer w 'q to stop' "$n"; until_true '[[ $(screen w | tail -n 25) =~ \[x\]\ +[0-9]+\ shell ]]'
    n=$(screen w | sed -nE 's/.*\] +([0-9]+) shell .*/\1/p' | tail -n 1); answer w 'q to stop' "$n"; until_shows w '! needs shell'
}
case_a_shell_without_the_optional_programs() {
    new_machine server; most_programs eza lazygit lazydocker fzf fd bat tree zoxide az dotnet helm spf nvm tmux
    choose '"shell", "search", "jump", "node", "azure", "dotnet", "helm", "shell-addons", "sessions"'; quietly >/dev/null 2>&1; touch ~/a-file
    out=$(env PATH=/tmp/most zsh -ic 'path=(/tmp/most); ls ~; ll ~ >/dev/null && echo ll-works' 2>&1); says "$out" a-file; says "$out" ll-works; [[ $out != *'not found'* && $out != *rror* && $out != *'no such'* ]] || die "$out"
}
case_paru_and_root() { # the other tool for the AUR, and no sudo for root
    new_machine server; made_up_needs; most_programs yay paru; mv /tmp/fake/yay /tmp/fake/paru; sed -i 's/yay/paru/' /tmp/fake/paru; fake id 'echo 0'; choose '"info", "files"'
    LIST_ENV="DOTS_PLAIN=yes DOTS_INSTALL=yes PATH=/tmp/fake:/tmp/most"; open_dots w 150 60 apply; answer w 'Go ahead?' y; until_shows w 'Install?'; press w y Enter; until_shows w 'ended with 0'
    [ "$(cat /tmp/ran)" = $'pacman -S --needed x-info\nparu -S --needed x-files' ] || die "it ran: $(cat /tmp/ran)"
}
case_where_to_get_the_rest() { # what dots cannot install says where it is from
    new_machine server; choose '"shell-addons", "shell"'; out=$(quietly 2>&1); says "$out" 'oh-my-zsh (https://ohmyz.sh), for shell-addons'; says "$(dots status)" 'shell-addons: no oh-my-zsh'
}
case_ctrl_c_while_installing() { # it ends the installing, also when the program swallows it, and the run says what is left
    new_machine server; made_up_needs; for tool in sudo pacman; do
        [ $tool = sudo ] && fake sudo 'echo "sudo $*" >> /tmp/ran; trap "exit 1" INT; echo asking; sleep 20 & wait' || { fake sudo 'exec "$@"'; fake pacman 'if [ "$1" = -Q ]; then cat /tmp/packages; exit; fi; echo "pacman $*" >> /tmp/ran; trap "exit 0" INT; echo asking; sleep 20 & wait'; }
        : > /tmp/ran; choose '"info", "files"'; with_install; until_true '[[ $(said w) == *"Go ahead?"* || $(said w) == *"Install?"* ]]'; [[ $(said w) == *'Install?'* ]] || press w y Enter; until_shows w 'Install?'; press w a Enter; until_shows w asking; press w C-c; until_shows w 'ended with 0'; out=$(said w)
        [ "$(wc -l < /tmp/ran)" = 1 ] || die "it went on after Ctrl-C: $(cat /tmp/ran)"; says "$out" 'So this was not run:  yay'; says "$out" 'info: no x-info'; driver kill-server; sleep 0.3
    done
}
case_only_what_can_run_is_offered() { # no y that does nothing
    new_machine server; made_up_needs; most_programs yay paru; rm /tmp/fake/yay
    LIST_ENV="DOTS_PLAIN=yes DOTS_INSTALL=yes PATH=/tmp/fake:/tmp/most"; choose '"files"'; open_dots w 150 60 apply; answer w 'Go ahead?' y; until_shows w 'ended with 0'; out=$(said w); says "$out" 'yay or paru is needed: x-files'; says "$out" 'Nothing was installed.'; says_not "$out" 'Install?'
    driver kill-server; sleep 0.3; fake x-info :; choose '"files", "info"'; open_dots w 150 60 apply; answer w 'Go ahead?' y; until_shows w 'Install?'; until_shows w 'a all of them'; says_not "$(said w)" 'y the needed'; press w y Enter; until_shows w 'ended with 0'; says "$(said w)" 'Nothing was installed.'; [ ! -s /tmp/ran ] || die "ran: $(cat /tmp/ran)"
}
case_pacman_cannot_say_the_versions() { # ERR-023: no answer is not "new enough"
    new_machine server; made_up_needs; choose '"sessions"'; quietly >/dev/null 2>&1; fake vercmp 'exit 1'; says "$(dots status)" 'pacman could not say'; rm /tmp/fake/vercmp; says_not "$(dots status)" 'could not say'; fake pacman 'exit 1'; for out in "$(dots status)" "$(quietly 2>&1)"; do says "$out" 'pacman could not say'; says "$out" 'tmux'; done
    in_list 130 34; until_shows w 'on this server'; go_to 'sessions '; until_shows w '? tmux may be too old'; press w Escape
}
case_a_private_file_that_cannot_be_read() {
    new_machine desktop; choose '"helpers"'; quietly >/dev/null 2>&1; write ~/.dotfiles-private/.ip.env 'IP_WIN11_VM=made-up' 'IP_ARCH_VM=made-up'; chmod 000 ~/.dotfiles-private/.ip.env; out=$(dots status); says "$out" '.ip.env: the file cannot be read'; says_not "$out" IP_WIN11
}
case_not_ready_since_its_piece_is_off() { new_machine server; choose '"search"'; quietly >/dev/null 2>&1; says "$(dots status)" 'needs shell'; asks w apply; until_shows w 'Nothing had to change'; says "$(said w)" 'shell is off, but needed by search'; }
case_a_failed_step_is_said_before_installing() {
    new_machine server; made_up_needs; mkdir -p ~/.config/fastfetch; chmod 500 ~/.config/fastfetch; choose '"info"'; with_install; answer w 'Go ahead?' y; until_shows w 'ended with 1'; out=$(said w); says "$out" 'not everything could be done'; says "$out" 'x-info, for info'; says_not "$out" 'Install?'; [ ! -s /tmp/ran ] || die ran
}
case_the_numbers_in_any_order() { # one line of numbers in the plain questions
    new_machine server; choose '"info"'; asks w; until_shows w 'Enter to go on'; s=$(screen w | sed -nE 's/.*\] +([0-9]+) shell .*/\1/p'); j=$(screen w | sed -nE 's/.*\] +([0-9]+) [├└] jump .*/\1/p')
    answer w 'q to stop' "$j $s"; until_true "[[ \$(screen w | tail -n 25) =~ \\[x\\]\\ +$s\\ shell ]]"; [[ $(screen w | tail -n 25) =~ \[x\]\ +$j\ .\ jump ]] || die "$(screen w)"
}
case_the_tree_has_one_level() { # what the menu can draw: one piece needed, which needs none, and is there whenever the other is
    python3 - <<'PY' || die "pieces.toml has a piece the tree cannot show"
import tomllib
pieces = tomllib.load(open('/new/home/.chezmoidata/pieces.toml', 'rb'))['piece']
up = {n: pieces[p['needs_piece']] for n, p in pieces.items() if 'needs_piece' in p}
bad = [n for n, p in up.items() if 'needs_piece' in p or (p.get('screen') and not pieces[n].get('screen'))]
print(bad); raise SystemExit(bool(bad))
PY
}
