# The add-ons at the versions in the repo (DOT-20). Read by cases.sh.
# shellcheck shell=bash

# A repo that stands for the project of an add-on, with a version for each word given
project() { # its name, and the versions
    local version; git init -q "/tmp/projects/$1"; git -C "/tmp/projects/$1" config uploadpack.allowAnySHA1InWant true
    for version in "${@:2}"; do echo "$version" > "/tmp/projects/$1/version"; printf '#!/bin/sh\necho %s >> /tmp/started\n' "$1-$version" > "/tmp/projects/$1/$1.tmux"; chmod +x "/tmp/projects/$1/$1.tmux"; echo "echo $1-$version" > "/tmp/projects/$1/$1.plugin.zsh"; git -C "/tmp/projects/$1" add .; git -C "/tmp/projects/$1" commit -qm "$version"; done
}
version_of() { git -C "/tmp/projects/$1" rev-parse "HEAD~${2:-0}"; }
lock() { printf '%s\n' '# a note' "${@:2}" > "$1"; } # a lock file, and its lines
with_addons() { # a machine whose shared setup has two add-ons of tmux, each at the version before its newest
    new_machine server; project one a b; project two a b; lock $WORK/home/dot_config/tmux/addons.lock "one /tmp/projects/one $(version_of one 1)" "two /tmp/projects/two $(version_of two 1)"; commit add-ons; git -C "$DOTFILES" pull -q; choose '"sessions"'; export DOTS_ADDONS=yes DOTS_TEST_SYSTEM=/tmp/system
}
here=$HOME/.local/share/dotfiles/addons/tmux
have() { cat "$here/$1/version" 2>/dev/null; }
case_addons_are_fetched() { # DOT-20.1: at the version of the repo and not the newest, after the yes, and never twice
    with_addons; LIST_ENV='DOTS_PLAIN=yes DOTS_ADDONS=yes' open_dots w 150 40 apply; until_shows w 'Go ahead?'; says "$(said w)" '2 add-ons to fetch'; [ ! -e "$here" ] || die "fetched before the yes"; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(have one) $(have two)" = 'a a' ] || die "versions: $(have one) $(have two): $(said w)"
    ~/.config/tmux/add-ons.sh; [ "$(tr '\n' ' ' < /tmp/started)" = 'one-a two-a ' ] || die "they do not start in order: $(cat /tmp/started)"; out=$(quietly 2>&1); says "$out" 'Nothing had to change'; says_not "$out" Fetching; says "$(dots check 2>&1 </dev/null)" 'each has the version'; says_not "$(dots status)" Add-ons
    sed -i "s/$(version_of one 1)/$(version_of one)/" $WORK/home/dot_config/tmux/addons.lock; commit raised; git -C "$DOTFILES" pull -q; says "$(dots status)" 'Waiting from an update'; quietly >/dev/null 2>&1; [ "$(have one) $(have two)" = 'b a' ] || die "an update does not bring the new version"; [ "$(ls "$here" | tr '\n' ' ')" = 'one two ' ] || die "it left $(ls "$here")"
}
case_addons_that_cannot_be_fetched() { # DOT-20.5: named, what was there stays, and the program still starts
    with_addons; mv /tmp/projects/two /tmp/away; out=$(quietly 2>&1) || die "it fails: $out"; says "$out" 'Could not be fetched'; says "$out" 'two, for sessions'; [ "$(have one)" = a ] || die "the other one is not here"; says "$(dots check 2>&1 </dev/null)" 'two, for sessions'; mv /tmp/away /tmp/projects/two; quietly >/dev/null 2>&1; [ "$(have two)" = a ] || die "not fetched later"
    echo mine >> "$here/one/version"; sed -i "s/$(version_of one 1)/$(version_of one)/" ~/.config/tmux/addons.lock; quietly >/dev/null 2>&1; [ "$(tail -n 1 "$here/one/version")" = mine ] || die "an edit of the owner's is gone"
    rm -rf "$here"; ~/.config/tmux/add-ons.sh || die "tmux would not start without them"
}
case_addons_only_from_the_web() { # DOT-20.2: a lock file cannot run a program or leave its folder
    with_addons; DOTS_ADDONS=no quietly >/dev/null 2>&1; lock ~/.config/tmux/addons.lock "../../out /tmp/projects/one $(version_of one)" "x ext::sh%20-c%20touch%20/tmp/ran $(version_of one)" "y -u/tmp/ran $(version_of one)" "z file:///tmp/projects/one $(version_of one)" "one /tmp/projects/one main"; quietly >/dev/null 2>&1; quietly >/dev/null 2>&1; [ ! -e /tmp/ran ] || die "it ran a program"; [ -z "$(ls "$here" 2>/dev/null)" ] && [ ! -e ~/.local/share/dotfiles/out ] || die "it fetched $(ls "$here")"
    mkdir -p "$here" ~/.local/share/out; printf '#!/bin/sh\ntouch /tmp/ran\n' > ~/.local/share/out/x.tmux; chmod +x ~/.local/share/out/x.tmux; lock ~/.config/tmux/addons.lock "../../../out /tmp/projects/one $(version_of one)" "x ssh://example.com/x $(version_of one)" "y http://example.com/y $(version_of one)"; ~/.config/tmux/add-ons.sh; [ ! -e /tmp/ran ] || die "tmux starts what is outside the folder"
    mkdir /tmp/fake 2>/dev/null; printf '#!/bin/sh\necho "$@" >> /tmp/ssh-ran\nexit 1\n' > /tmp/fake/ssh; chmod +x /tmp/fake/ssh; PATH=/tmp/fake:$PATH dots addons >/dev/null 2>&1 </dev/null; [ ! -e /tmp/ssh-ran ] || die "dots addons asked over ssh"; out=$(dots check 2>&1 </dev/null); says "$out" '3 lines in a lock file'; says "$(dots status)" 'Lines of a lock file that name no add-on'
}
raising() { LIST_ENV="DOTS_PLAIN=yes DOTS_ADDONS=yes" open_dots w 150 45 addons "$@"; }
case_addons_are_raised_here() { # DOT-20.2 to 4: only those ticked, shared or taken back like any change
    with_addons; quietly >/dev/null 2>&1; fake gh 'exit 1'; raising; until_shows w 'Numbers to raise'; out=$(said w); [[ $out =~ 'one '\ +newer ]] || die "it does not say what is newer: $out"; answer w 'Numbers to raise' 1; until_shows w '[x]'; answer w 'Numbers to raise' ''; until_shows w 'Go ahead?'; says "$(said w)" 'runs as you'; [ "$(have one)" = a ] || die "raised before the yes"; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ "$(have one) $(have two)" = 'b a' ] || die "versions: $(have one) $(have two)"; says "$(said w)" 'dots share'; says "$(dots status)" $'Changed here:\n  .config/tmux/addons.lock'; [ "$(diff $WORK/home/dot_config/tmux/addons.lock ~/.config/tmux/addons.lock | grep -c '^[<>]')" = 2 ] || die "more than one line changed"; quietly >/dev/null 2>&1; [ "$(have one)" = b ] || die "apply took it back"
    again; raising --back; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(have one)" = a ] && cmp $WORK/home/dot_config/tmux/addons.lock ~/.config/tmux/addons.lock || die "not back"
}
case_addons_say_how_they_are() { # DOT-20.4: archived and quiet ones are marked, and no network is said
    with_addons; quietly >/dev/null 2>&1; sed -i "s|/tmp/projects/one|https://github.com/x/one|; s|/tmp/projects/two|https://github.com/x/two|" ~/.config/tmux/addons.lock; fake gh 'for n in 0 1; do echo "$n '"$(version_of one 1)"' $([ $n = 0 ] && echo 2020-01-01 || date +%F) $([ $n = 0 ] && echo false || echo true)"; done'
    out=$(dots addons 2>&1 </dev/null); says "$out" 'no change since 2020-01-01'; says "$out" archived; fake gh 'exit 1'; out=$(dots addons 2>&1 </dev/null); [ "$(grep -c 'could not be checked' <<< "$out")" = 2 ] || die "without a network: $out"; says "$out" 'gh auth login'
}
case_addons_in_the_list() { # Space ticks only what can be raised, and a all of them
    with_addons; quietly >/dev/null 2>&1; sed -i "s/$(version_of two 1)/$(version_of two)/" ~/.config/tmux/addons.lock; quietly >/dev/null 2>&1; fake gh 'exit 1'; command -v fzf >/dev/null || skip "fzf is not installed"; LIST_ENV='DOTS_ADDONS=yes' open_dots w 132 34 addons; until_shows w 'Which add-ons go'; until_shows w '0 of 1 newer'; go_to 'two '; press w Space; sleep 0.5; until_shows w '0 of 1 newer'; key a '1 of 1 newer'; press w Enter; until_shows w '1 add-on to raise'; press w '' Enter; until_shows w 'ended with 1'; [ "$(have one)" = a ] || die "raised without a yes"
}
case_addons_go_with_the_setup() { with_addons; quietly >/dev/null 2>&1; [ -d "$here/one" ] || die "not here"; asks w remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ ! -e ~/.local/share/dotfiles/addons ] || die "they are still here"; }
case_every_lock_is_whole() { # each names a commit in full, over https, and its piece names it
    for lock in $(sed -n 's/^addons = "\(.*\)"$/\1/p' /new/home/.chezmoidata/*.toml); do file=/new/home/dot_${lock#.}; [ -r "$file" ] || die "$lock is not there"; [[ $lock != *.json ]] || continue; grep -v '^#' "$file" | grep -vE '^[A-Za-z0-9._-]+ https://github\.com/[A-Za-z0-9._/-]+ [0-9a-f]{40}$' && die "in $lock"; done; [ "$(find /new/home -name '*.lock' -o -name lazy-lock.json | wc -l)" = "$(grep -h '^addons = ' /new/home/.chezmoidata/*.toml | wc -l)" ] || die "a lock file is in no piece"
}
case_addons_with_something_of_yours() { # an edit, a file, or a commit of the owner's in an add-on is never lost
    with_addons; quietly >/dev/null 2>&1; sed -i "s/$(version_of one 1)/$(version_of one)/; s/$(version_of two 1)/$(version_of two)/" ~/.config/tmux/addons.lock; echo mine > "$here/one/mine"; echo fix >> "$here/two/version"; git -C "$here/two" commit -qam mine; out=$(quietly 2>&1); says "$out" 'since you changed something in there'; says "$out" '~/.local/share/dotfiles/addons/tmux/one'; says_not "$out" 'Could not be fetched'; [ -e "$here/one/mine" ] && [ "$(tail -n 1 "$here/two/version")" = fix ] || die "lost"; says "$(dots check 2>&1 </dev/null)" '2 stay at another version'
    asks w remove; until_shows w 'Go ahead?'; says "$(said w)" 'add-ons kept, because you changed'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -e "$here/one/mine" ] && [ -e "$here/two/version" ] || die "dots remove took them"
}
case_addons_when_git_cannot_tell() { # SEC-043: a clone of the owner's own, and one whose git is broken, count as theirs
    with_addons; quietly >/dev/null 2>&1; sed -i "s/$(version_of one 1)/$(version_of one)/; s/$(version_of two 1)/$(version_of two)/" ~/.config/tmux/addons.lock; rm -rf "$here/one"; git clone -q /tmp/projects/one "$here/one"; git -C "$here/one" commit -q --allow-empty -m mine; echo fix >> "$here/two/version"; : > "$here/two/.git/index"; echo broken > "$here/two/.git/config"; out=$(quietly 2>&1); says "$out" 'since you changed something in there'; [ "$(git -C "$here/one" log -1 --format=%s)" = mine ] && [ "$(tail -n 1 "$here/two/version")" = fix ] || die "lost: $out"
    rm -rf "$here"; git -C "$DOTFILES" show HEAD:home/dot_config/tmux/addons.lock > ~/.config/tmux/addons.lock; quietly >/dev/null 2>&1; [ "$(have one) $(have two)" = 'a a' ] || die "not here again"; sed -i "s/$(version_of one 1)/$(version_of one)/; s/$(version_of two 1)/$(version_of two)/" ~/.config/tmux/addons.lock; echo x >> "$here/one/version"; git -C "$here/one" stash -q; git -C "$here/two" switch -qc mine; git -C "$here/two" commit -q --allow-empty -m mine; git -C "$here/two" checkout -q --detach HEAD~1; out=$(quietly 2>&1); [ -n "$(git -C "$here/one" stash list)" ] && [ "$(git -C "$here/two" log -1 --format=%s mine)" = mine ] || die "a stash or a branch is lost: $out"
}
slow_git() { mkdir -p /tmp/slow; printf '#!/bin/bash\n[[ " $* " != *"/addons/"*" fetch "* ]] || { echo x >> /tmp/fetching; sleep 25; exit 1; }\nexec %s "$@"\n' "$(command -v git)" > /tmp/slow/git; chmod +x /tmp/slow/git; }
case_addons_stop_at_once() { # Ctrl-C while they are fetched: nothing goes on, nothing is left halfway, and dots is not busy
    with_addons; slow_git; LIST_ENV="PATH=/tmp/slow:$PATH DOTS_PLAIN=yes DOTS_ADDONS=yes" open_dots w 150 40 apply; answer w 'Go ahead?' y; until_true '[ -s /tmp/fetching ]'; press w C-c; until_shows w 'ended with 130'; says "$(said w)" 'Stopped. The files are in place'; ! pgrep -f 'sleep 25' >/dev/null || die "a fetch goes on"; [ -z "$(ls "$here")" ] || die "left: $(ls "$here")"; out=$(quietly 2>&1) || die "busy: $out"; [ "$(have one)" = a ] || die "not fetched after it"
}
case_editor_add_ons_stop_at_once() { # the same for those of the editor, which can take ten minutes
    with_addons; mkdir -p /tmp/slow; printf '#!/bin/sh\n[ "$1" = --headless ] || exec %s "$@"\necho x >> /tmp/fetching; sleep 26\n' "$(command -v nvim)" > /tmp/slow/nvim; chmod +x /tmp/slow/nvim; choose '"editor"'; LIST_ENV="PATH=/tmp/slow:$PATH DOTS_PLAIN=yes DOTS_ADDONS=yes" open_dots w 150 40 apply; answer w 'Go ahead?' y; until_true '[ -s /tmp/fetching ]'; press w C-c; until_shows w 'ended with 130'; ! pgrep -f 'sleep 26' >/dev/null || die "it goes on"
}
case_addons_over_https_whatever_git_says() { # DOT-20.1: a setting that sends GitHub through ssh is not followed
    with_addons; printf '[url "git@github.com:"]\n\tinsteadOf = https://github.com/\n' >> /tmp/gitconfig; mkdir /tmp/fake 2>/dev/null; printf '#!/bin/sh\necho "$@" >> /tmp/ssh-ran\nexit 1\n' > /tmp/fake/ssh; chmod +x /tmp/fake/ssh; export PATH=/tmp/fake:$PATH; git ls-remote https://github.com/x/one 2>/dev/null; [ -s /tmp/ssh-ran ] || die "the setting does not work here"; rm /tmp/ssh-ran; sed -i 's|/tmp/projects/one|https://github.com/x/one|' $WORK/home/dot_config/tmux/addons.lock; commit web; git -C "$DOTFILES" pull -q; quietly >/dev/null 2>&1; [ ! -e /tmp/ssh-ran ] || die "it went through ssh: $(cat /tmp/ssh-ran)"
}
case_addons_whose_project_is_gone() { # gh gives its raw answer then, and the others can still be raised
    with_addons; quietly >/dev/null 2>&1; sed -i "s|/tmp/projects/one|https://github.com/x/one|; s|/tmp/projects/two|https://github.com/x/two|" ~/.config/tmux/addons.lock; fake gh 'place() { grep -oE "a[0-9]: repository\(owner: \"x\", name: \"$1\"" <<< "$query" | cut -c2; }; query="$*"; two=$(place two); if [ -n "$two" ]; then echo "{\"data\":{\"a$((1 - two))\":{\"isArchived\":false},\"a$two\":null},\"errors\":[{\"type\":\"NOT_FOUND\",\"path\":[\"a$two\"]}]}"; exit 1; fi; echo "$(place one) '"$(version_of one)"' $(date +%F) false"'; out=$(dots addons 2>&1 </dev/null); [[ $out =~ 'two '\ +'its project is gone' ]] || die "which is gone: $out"; says "$out" 'newer, of'; says_not "$out" 'error'; says_not "$out" 'gh auth login'
}
case_addons_back_saves_yours() { # DOT-20.3: a line of the owner's own can be brought back
    with_addons; quietly >/dev/null 2>&1; project three a; echo "three /tmp/projects/three $(version_of three)" >> ~/.config/tmux/addons.lock; raising --back; until_shows w 'Go ahead?'; says "$(said w)" 'three, which is only in yours'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'Yours are saved in'; tar -xOf "$(ls ~/.local/share/dotfiles/backups/*.tar | tail -n 1)" .config/tmux/addons.lock | grep -q '^three' || die "not saved"
}
case_addons_in_a_lock_that_is_not_whole() { # line ends of Windows do no harm, and a line that is no add-on is a warning
    with_addons; quietly >/dev/null 2>&1; sed -i 's/$/\r/' ~/.config/tmux/addons.lock; says "$(dots check 2>&1 </dev/null)" 'each has the version'; sed -i "s/^two .*/two \/tmp\/projects\/two abc123/" ~/.config/tmux/addons.lock; out=$(dots check 2>&1 </dev/null); says "$out" 'name no add-on'; says "$out" 'addons.lock: two'
}
case_tmux_add_ons_of_your_own() { # named in the settings of this machine, as before
    set_up; mkdir -p ~/.tmux/plugins/mine; printf '#!/bin/sh\necho mine >> /tmp/started\n' > ~/.tmux/plugins/mine/mine.tmux; chmod +x ~/.tmux/plugins/mine/mine.tmux; write "$LOCAL/tmux.conf" "set -g @plugin 'me/mine'" "# set -g @plugin 'me/other'"; ~/.config/tmux/add-ons.sh; [ "$(cat /tmp/started)" = mine ] || die "it does not start"
}
case_addons_each_kind_of_trouble_is_told() { # ERR-052: one that is missing does not hide a line that is wrong
    with_addons; quietly >/dev/null 2>&1; rm -rf "$here/one"; sed -i "s/^two .*/two \/tmp\/projects\/two abc/" ~/.config/tmux/addons.lock; out=$(dots check 2>&1 </dev/null); says "$out" '1 is not here'; says "$out" '1 line in a lock file'
}
case_addons_raised_with_no_room() { # ERR-049: the lock file stays whole, and the reason is the right one
    with_addons; quietly >/dev/null 2>&1; fake gh 'exit 1'; before=$(cat ~/.config/tmux/addons.lock); mkdir ~/.config/tmux/addons.lock.part; raising; answer w 'Numbers to raise' 1; answer w 'Numbers to raise' ''; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(said w)" 'addons.lock could not be written'; [ "$(cat ~/.config/tmux/addons.lock)" = "$before" ] || die "the lock file changed"
}
case_addons_back_from_a_changed_clone() { # ERR-050: what is not shared yet does not pass for the shared version
    with_addons; quietly >/dev/null 2>&1; echo '# mine' >> "$DOTFILES/home/dot_config/tmux/addons.lock"; raising --back; until_shows w 'ended with 1'; says "$(said w)" 'has changes that are not shared'
}
# An editor that brings its add-ons as the real one does, from its lock file: one word for each run in /tmp/nvim-ran
editor_with_addons() {
    with_addons; project three a b; project four a b; for n in three four; do git clone -q /tmp/projects/$n ~/.local/share/nvim/lazy/$n; git -C ~/.local/share/nvim/lazy/$n checkout -q HEAD~1; done
    printf '{\n  "four": { "branch": "main", "commit": "%s" },\n  "three": { "branch": "main", "commit": "%s" }\n}\n' "$(version_of four 1)" "$(version_of three 1)" > $WORK/home/dot_config/nvim/lazy-lock.json; commit editor; git -C "$DOTFILES" pull -q; choose '"editor"'
    fake nvim '
        lock=~/.config/nvim/lazy-lock.json
        case "$*" in
            *behind.lua*) echo behind >> /tmp/nvim-ran; [ ! -e /tmp/offline ] && how=checked || how=failed; for n in three four; do printf "\n+addon|%s|https://example.com/%s.git|%s|%s\n" $n $n "$([ $how = failed ] || cat /tmp/new-$n)" $how; done ;;
            *restore*) echo "$2" >> /tmp/nvim-ran; [ ! -e /tmp/slow ] || sleep 27; for n in three four; do to=$(sed -n "s/.*\"$n\".*\"commit\": \"\([0-9a-f]*\)\".*/\1/p" $lock); [ $n = "$(cat /tmp/stuck 2>/dev/null)" ] || git -C ~/.local/share/nvim/lazy/$n checkout -q "$to"; done ;;
        esac'; for n in three four; do version_of $n > /tmp/new-$n; done; quietly >/dev/null 2>&1; rm -f /tmp/nvim-ran
}
editor_has() { cat ~/.local/share/nvim/lazy/"$1"/version; }
case_editor_add_ons_are_raised() { # TEST-021, SEC-046: exactly the commit of the yes, and one that does not come keeps its line
    editor_with_addons; echo four > /tmp/stuck; raising; until_shows w 'Numbers to raise'; [ "$(said w | grep -c newer)" = 2 ] || die "not two newer ones: $(said w)"; answer w 'Numbers to raise' a; until_shows w '[x]'; answer w 'Numbers to raise' ''; until_shows w 'Go ahead?'; echo c > /tmp/projects/three/version; git -C /tmp/projects/three commit -qam c; answer w 'Go ahead?' y; until_shows w 'ended with 1'; out=$(said w)
    [ "$(editor_has three) $(editor_has four)" = 'b a' ] || die "versions: $(editor_has three) $(editor_has four)"; says "$out" 'four, which the editor could not bring'; says "$out" 'Start Neovim again'; says "$(cat /tmp/nvim-ran)" '+Lazy! restore four three'; says "$(cat ~/.config/nvim/lazy-lock.json)" "$(cat /tmp/new-three)"; says "$(cat ~/.config/nvim/lazy-lock.json)" "$(version_of four 1)"; [ "$(grep -c commit ~/.config/nvim/lazy-lock.json)" = 2 ] || die "the lock file is not whole"
}
case_editor_add_ons_without_a_network() { # ERR-047: not called current when nobody could be asked
    editor_with_addons; fake gh 'exit 1'; : > /tmp/offline; out=$(dots addons 2>&1 </dev/null); [ "$(grep -c 'could not be checked' <<< "$out")" = 2 ] || die "$out"; rm /tmp/offline; version_of three 1 > /tmp/new-three; : > /tmp/new-four; out=$(dots addons 2>&1 </dev/null); [ "$(grep -c current <<< "$out")" = 2 ] || die "$out"; fake nvim 'exit 1'; out=$(dots addons 2>&1 </dev/null); [ "$(grep -c 'could not be checked' <<< "$out")" = 2 ] || die "with an editor that fails: $out"
}
case_editor_add_ons_with_an_edit() { # ERR-048: named as the owner's, since the editor leaves it
    editor_with_addons; echo mine >> ~/.local/share/nvim/lazy/three/version; sed -i "s/$(version_of three 1)/$(version_of three)/" ~/.config/nvim/lazy-lock.json; out=$(quietly 2>&1); says "$out" 'since you changed something in there'; says "$out" '~/.local/share/nvim/lazy/three'; says_not "$out" 'Could not be fetched'
}
case_check_an_editor_that_fails() { # ERR-051: no warning about add-ons, but what it said
    editor_with_addons; rm /tmp/fake/nvim; write ~/tools/nvim '#!/bin/sh' 'echo "E5113: no such thing"; exit 1'; chmod +x ~/tools/nvim; export PATH=$HOME/tools:$PATH; mv ~/.local/share/nvim/lazy/four /tmp/four; says "$(dots check 2>&1 </dev/null)" 'add-ons yet'; mv /tmp/four ~/.local/share/nvim/lazy/four; out=$(dots check 2>&1 </dev/null) && die "it passes"; says "$out" 'editor does not start with its config'; says_not "$out" 'add-ons yet'
}
case_editor_add_ons_raising_is_stopped() { # Ctrl-C sets the lines back, or the next run would go on with it
    editor_with_addons; before=$(cat ~/.config/nvim/lazy-lock.json); : > /tmp/slow; raising; answer w 'Numbers to raise' a; until_shows w '[x]'; answer w 'Numbers to raise' ''; answer w 'Go ahead?' y; until_true 'grep -q restore /tmp/nvim-ran'; press w C-c; until_shows w 'ended with 130'; says "$(said w)" Stopped.; [ "$(cat ~/.config/nvim/lazy-lock.json)" = "$before" ] || die "the lines stayed: $(cat ~/.config/nvim/lazy-lock.json)"
}
case_editor_add_on_that_cannot_be_fetched() { # with the real lazy.nvim, which leaves it out of its lock file: named each time, and nothing for dots share
    new_machine server; real_add_ons nvim; export DOTS_ADDONS=yes; choose '"editor"'; quietly >/dev/null 2>&1; says_not "$(dots status)" Add-ons; rm -rf ~/.local/share/nvim/lazy/which-key.nvim; for _ in 1 2; do says "$(quietly 2>&1)" 'which-key.nvim, for editor'; done; out=$(dots status); says "$out" 'which-key.nvim, for editor'; says_not "$out" 'Changed here'; says "$(dots check 2>&1 </dev/null)" 'editor has not all its add-ons yet'
    nvim --headless +qa >/dev/null 2>&1; cmp "$DOTFILES/home/dot_config/nvim/lazy-lock.json" ~/.config/nvim/lazy-lock.json || die "the editor wrote in the lock file"
}
