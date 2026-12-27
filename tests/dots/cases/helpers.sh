# dots run: the helper scripts (DOT-15). What each one does is tested in tests/scripts.test.sh. Read by cases.sh.
# shellcheck shell=bash

# With one of its own beside them, which says what it got
with_helpers() {
    ready_machine server '"helpers", "shell"'; printf '%s\n' '#!/bin/bash' '# about: Say hello to somebody' '#' '# hello.sh <name>' '#' '# It ends with 7.' 'case ${1-} in --help) sed -n "4p" "$0"; exit ;; esac' 'echo "hello $1 and $2"; exit 7' > "$DOTFILES/scripts/hello.sh"; chmod +x "$DOTFILES/scripts/hello.sh"
}
case_run_lists_every_helper() { # DOT-15.1 and 2: each with a line, and why one cannot work here
    with_helpers; most_programs virsh virt-viewer; mkdir -p ~/.dotfiles-private; out=$(PATH=/most dots run </dev/null) || die "it fails: $out"; says "$out" 'Say hello to somebody'; says "$out" 'no virsh, from the package libvirt'; says "$out" 'no WORK_VM_HOST in ~/.dotfiles-private/.connect_vm.env'; says_not "$out" common
    for file in /new/scripts/*.sh; do [ "${file##*/}" = helper-base.sh ] || { grep -q '^# about: ..' "$file" && [ -x "$file" ] && says "$out" " $(basename "$file" .sh) "; } || die "$file says nothing of itself"; done
    # Those that can work come first
    [[ ${out#*hello} == *virsh* ]] || die "$out"; out=$(PATH=/most dots run connect_vm 2>&1) && die "it ran"; says "$out" 'connect_vm cannot work here: no virsh'
    echo 'WORK_VM_HOST=' > ~/.dotfiles-private/.connect_vm.env; says "$(dots run </dev/null)" 'no WORK_VM_HOST'; echo 'WORK_VM_HOST=me@box' > ~/.dotfiles-private/.connect_vm.env; says_not "$(dots run </dev/null)" 'no WORK_VM_HOST' # gitleaks:allow
}
case_run_by_its_name() { # DOT-15.4: what it gets, how it ends, and a wrong name
    with_helpers; out=$(dots run hello 'a  b' --c); code=$?; [ "$code $out" = '7 hello a  b and --c' ] || die "$code $out"; [ "$(dots run hel x y)" = 'hello x and y' ] || die "a part of its name"; [ "$(dots run hello.sh x y)" = 'hello x and y' ] || die "with its ending"; [ "$(dots run hello --help)" = '# hello.sh <name>' ] || die "its own help"
    out=$(dots run nope 2>&1) && die "a wrong name passes"; says "$out" "no helper 'nope'"; says "$out" hello; out=$(dots run _vm 2>&1; dots run toggle 2>&1) && die "two names pass"; says "$out" 'more than one'; says "$out" 'toggle-hdr toggle_network_connection'
    says "$(dots help run)" 'dots run [helper]'; says "$(dots run --help)" 'dots run [helper]'; [ -z "$(ls -d /tmp/tmp.* 2>/dev/null)" ] || die "it leaves something: $(ls -d /tmp/tmp.*)"
}
case_run_from_the_list() { # DOT-15.1: with what it says beside it, and as plain questions
    with_helpers; in_list 130 34 run; until_shows w 'Your helpers'; go_to 'hello '; until_shows w 'hello.sh <name>'; press w Enter; until_shows w 'ended with 7'; says "$(said w)" 'hello  and'
    again; in_list 130 34 run; until_shows w 'Your helpers'; press w Escape; until_shows w 'ended with 0'; says_not "$(said w)" 'hello  and'
    again; asks w run; until_shows w 'Number to run'; number=$(said w | sed -nE 's/^ *([0-9]+)  hello .*/\1/p'); press w "$number" Enter; until_shows w 'ended with 7'
}
case_short_commands_of_the_helpers() { # they are there only with the helpers
    with_helpers; says "$(zsh -ic 'alias vm work-vm' 2>/dev/null)" connect_vm.sh; rm ~/scripts; says_not "$(zsh -ic 'alias vm; alias lzg' 2>/dev/null)" connect_vm; says "$(zsh -ic 'alias lzg' 2>/dev/null)" lazygit
}
case_run_starts_none_to_show_it() { # one that does not know --help would do its work each time the list is drawn
    with_helpers; printf '%s\n' '#!/bin/bash' '# about: Do something at once' '#' '# What it is for.' 'touch /tmp/it-ran' > "$DOTFILES/scripts/at-once.sh"; chmod +x "$DOTFILES/scripts/at-once.sh"; in_list 130 34 run; until_shows w 'Your helpers'; go_to 'at-once '; until_shows w 'What it is for.'; press w Escape; until_shows w 'ended with 0'; dots run hello a b >/dev/null; dots run </dev/null >/dev/null; [ ! -e /tmp/it-ran ] || die "it ran"
}
