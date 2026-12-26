# The icons of the lists, and of Tab. Read by cases.sh.
# shellcheck shell=bash

case_icons_only_where_they_can_show() { # not in plain text, in the console, or when turned off
    new_machine server; choose '"shell", "files"'; quietly >/dev/null 2>&1; private() { LC_ALL=C.UTF-8 grep -qP '[\x{e000}-\x{f8ff}\x{f0000}-\x{fffff}]' <<< "$1"; }; for what in keys list local check status; do ! private "$(dots $what </dev/null 2>/dev/null)" || die "icons in the plain text of $what"; done
    for how in 'DOTS_ICONS=yes' 'DOTS_ICONS=yes TERM=linux' DOTS_ICONS=no 'DOTS_ICONS=yes LANG=C' 'DOTS_ICONS=yes LANG=nl_NL.UTF-8'; do LIST_ENV="$how" open_dots w 110 34 local; until_shows w zsh.zsh; if [ "$how" = DOTS_ICONS=yes ]; then private "$(screen w)" || die "no icons"; else ! private "$(screen w)" || die "icons with $how"; fi; says_not "$(screen w)" '\U'; again; done
}
case_icons_are_whole() { # each piece, check, and local file has one, and each line of the lists is right
    bad=$(cat /new/lib/dots/icons | grep -vE '^(#.*|(place|piece|local|check|words|ends) [^ ]+ (e[0-9a-f]{3}|f0[0-9a-f]{3}|f[0-9a-f]{4}) 3[1-7])$'; grep -vE '^(#.*|[^ ]+ (e[0-9a-f]{3}|f[0-9a-f]{4}) 3[1-7])$' /new/home/dot_config/zsh/file-icons); [ -z "$bad" ] || die "$bad"; ! grep -E "^(words|ends) [^ ]*_ " /new/lib/dots/icons || die "never matches"; ! grep -nE "(^|[ ;{])(fine|trouble (problem|warning)) ['\"]" /new/lib/dots/check.sh || die "a name of two words has no icon"; for p in $(sed -n 's/^\[piece\.\(.*\)\]$/\1/p' /new/home/.chezmoidata/*.toml); do grep -q "^piece $p " /new/lib/dots/icons || die "no icon for the piece $p"; done; for c in $(grep -ohE '(fine|trouble (problem|warning)) [A-Z][A-Za-z-]+' /new/lib/dots/check.sh | awk '{ print $NF }' | sort -u); do grep -q "^check $c " /new/lib/dots/icons || die "no icon for the check $c"; done
}
in_a_folder() { set_up; shell_add_ons; mkdir -p ~/w/inner "$HOME/w/a folder"; : > ~/w/page.md; : > ~/w/prog.py; : > "$HOME/w/it's odd.txt"; : > ~/w/Justfile; : > ~/w/a.xyz; at_the_prompt; types w 'cd ~/w'; press w Enter; sleep 0.4; }
case_icons_in_the_list_of_tab() { # they are there, and what is typed is the file and not its icon
    in_a_folder; types w 'echo '; press w Tab; until_shows w page.md; [[ $(screen w) == *$'\U000f0354'* && $(screen w) == *$'\U000f0320'* && $(screen w) == *$'\U000f024b'* ]] || die "no icons: $(screen w)"; until_shows w Justfile; says "$(screen w)" a.xyz; types w page; sleep 0.4; press w Enter; until_shows w 'echo page.md'; press w C-u; types w 'cat it'; press w Tab; sleep 1; press w C-e; types w ' #'; press w Enter; sleep 0.3; says_not "$(screen w)" 'No such file'; types w 'cd inn'; press w Tab; sleep 0.8; press w Enter; types w 'pwd > /tmp/pwd'; press w Enter; until_true '[ -s /tmp/pwd ]'; [ "$(cat /tmp/pwd)" = "$HOME/w/inner" ] || die "$(cat /tmp/pwd)"; types w 'git comm'; press w Tab; sleep 1; ! LC_ALL=C.UTF-8 grep -qP '[\x{f0000}-\x{fffff}]' <<< "$(screen w)" || die "icons for what is no file"
}
case_tab_is_quick_in_a_large_folder() { # the budget in docs/dotfiles/hot-paths.md, with 1500 files
    in_a_folder; for n in $(seq 1500); do : > ~/w/f$n.txt; done; types w 'echo f'; sleep 0.3; start=$(date +%s%N); press w Tab; until_true '[[ $(screen w) == *f1[0-9]*.txt* ]]'; took=$((($(date +%s%N) - start) / 1000000)); echo "Tab took $took ms"; [ $took -lt 1000 ] || die "Tab took $took ms"
}
case_icons_of_tab_keep_the_groups() { # < and > go from group to group, and a branch is no folder
    in_a_folder; git -C ~/w init -q; git -C ~/w add -A; git -C ~/w commit -qm one; git -C ~/w branch feat; git -C ~/w branch inner; : > ~/w/inner/x; echo z >> ~/w/page.md; types w 'git checkout '; press w Tab; until_shows w feat; for _ in 1 2 3 4 5; do press w '>'; sleep 0.5; [[ $(screen w) != *feat* ]] || break; done; says "$(screen w)" feat; says "$(screen w)" inner; says "$(screen w)" master; [[ $(screen w | grep inner) != *$'\U000f024b'* ]] || die "a branch with the icon of a folder"
}
case_icons_of_tab_without_letters_for_them() { # a language that this machine lacks: plain names
    in_a_folder; driver kill-server; window w env -u TMUX -u TMUX_PANE LANG=nl_NL.UTF-8 TERM=xterm-256color zsh -i; prompt w; types w 'cd ~/w'; press w Enter; types w 'echo '; press w Tab; until_shows w inner/; [[ $(screen w) =~ (^|[$'\n'])[^a-z]*inner/ ]] || die "$(screen w)"; says_not "$(screen w)" 'K inner'
}
case_icons_of_a_direction_only_where_it_is_one() { # not for a word in the middle of a sentence
    all_tools; LIST_ENV=DOTS_ICONS=yes open_dots w 130 34 keys; until_shows w 'What do you want'; types w 'argument before once'; until_shows w 'Type the argument'; sleep 0.4; row=$(screen w | grep -m1 'Type the argument'); arrow=$(awk '$2 == "before" { print $3 }' /new/lib/dots/icons); [ -n "$arrow" ] || die "no icon for before"; printf -v arrow '%b' "\\U$(printf '%8s' "$arrow" | tr ' ' 0)"; [[ $row != *"$arrow"* ]] || die "an arrow: $row"
}
case_icons_only_for_files() { # not for the news of an update, nor for the count of what is the same
    new_machine server; choose '"shell"'; quietly >/dev/null 2>&1; echo 'dots: brings news' > $WORK/new-file; commit 'dots: brings news'; LIST_ENV=DOTS_ICONS=yes open_dots w 130 34 update; until_shows w '★ news'; row=$(screen w | grep -m1 '★ news'); says "$row" 'What is new'; [[ $row != *$'\U000f0214'* ]] || die "the icon of a file: $row"
    driver kill-server; rm -rf "${HOME:?}"/{.config,.zshrc,.dotfiles,.local}; with_copies; write ~/.config/fastfetch/config.jsonc 'my look'; LIST_ENV=DOTS_ICONS=yes open_dots w 130 34 restore; until_shows w 'the same as now'; row=$(screen w | grep -m1 'the same as now'); [[ $row != *$'\U000f0214'* ]] || die "the icon of a file: $row"
}
