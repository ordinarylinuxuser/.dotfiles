# dots theme, and the look that every program reads (DOT-12). Read by cases.sh.
# shellcheck shell=bash

LOOK=$HOME/.local/share/dotfiles/look
with_looks() { ready_machine server '"shell", "sessions", "terminal", "konsole", "editor", "files", "search"'; }
# A collection as that of Tinted Theming is, with two looks in it, and one that is a link to elsewhere
collection() {
    mkdir -p /tmp/schemes/base16 /tmp/schemes/base24; for n in frost dusk; do { echo 'system: "base16"'; echo "name: \"The $n \$(touch /tmp/ran)\""; echo 'variant: "dark"'; echo 'palette:'; for c in 00:2E3440 01:3B4252 02:434C5E 03:4C566A 04:D8DEE9 05:E5E9F0 06:ECEFF4 07:8FBCBB 08:BF616A 09:D08770 0A:EBCB8B 0B:A3BE8C 0C:88C0D0 0D:81A1C1 0E:B48EAD 0F:5E81AC; do echo "  base${c%:*}: \"#${c#*:}\""; done; } > /tmp/schemes/base16/$n.yaml; done
    ln -s /etc/passwd /tmp/schemes/base16/link.yaml; echo 'name: "half"' > /tmp/schemes/base16/half.yaml; git -C /tmp/schemes init -q; git -C /tmp/schemes add -A; git -C /tmp/schemes commit -qm one; export DOTS_TEST_SCHEMES=/tmp/schemes DOTS_TEST_SYSTEM=/tmp/system
}
case_look_reaches_each_program() { # DOT-12.1: one choice, and all of them have its colours
    with_looks; for file in alacritty.toml fzf nvim.json tmux.conf; do grep -qi '#101421\|#cba6f7' $LOOK/$file || die "$file has no colours"; ! grep -q '{[a-z]' $LOOK/$file || die "$file is not filled"; done; grep -q '#101421' ~/.config/superfile/theme/dots.toml && grep -q 'Color=16,20,33' ~/.local/share/konsole/Dots.colorscheme || die "the other two"
    out=$(dots theme </dev/null); says "$out" '* mocha-night'; dots theme rose-pine > /tmp/out || die "$(cat /tmp/out)"; says "$(cat /tmp/out)" 'At once: '; says "$(cat /tmp/out)" 'Once you start them again: '; for file in alacritty.toml nvim.json; do grep -q '#191724' $LOOK/$file || die "$file is as it was"; done; grep -q '#191724' ~/.config/superfile/theme/dots.toml && grep -q 'Color=25,23,36' ~/.local/share/konsole/Dots.colorscheme || die "the other two are as they were"
    says "$(dots theme </dev/null)" '* rose-pine'; says "$(dots status)" $'  look\n      The look of this machine'; [ -z "$(git -C "$DOTFILES" status --porcelain)" ] || die "the repo has something to commit"; before=$(picture | grep "$LOOK"); quietly >/dev/null 2>&1; [ "$before" = "$(picture | grep "$LOOK")" ] || die "it was written again"
    dots theme mocha-night >/dev/null; [ ! -e "$LOCAL/look" ] || die "the shared one is a pick"; dots theme nothing 2>&1 | grep -q "no look 'nothing'" || die "no word about a wrong name"; dots theme ../../x >/dev/null 2>&1 && die "a path"; [ ! -e "$LOCAL/look" ] || die "a wrong name was noted"
}
case_look_is_read() { # by the shell, tmux, the editor, and Alacritty, as they start
    with_looks; shell_add_ons; real_add_ons nvim; real_add_ons tmux; dots theme rose-pine >/dev/null; [ "$(zsh -ic 'print -r -- "$FZF_DEFAULT_OPTS_FILE $BAT_THEME"' 2>/dev/null | tail -n 1)" = "$LOOK/fzf ansi" ] || die "fzf"; zsh -ic 'echo one | fzf --filter one' 2>&1 | grep -qx one || die "fzf stops at it"
    out=$(nvim --headless '+lua print(vim.g.colors_name, require("catppuccin.palettes").get_palette().base)' +qa 2>&1); says "$out" 'catppuccin-mocha #191724'; tmux -f ~/.config/tmux/tmux.conf new-session -d -s x; [ "$(tmux show -gv @look_mauve)" = '#c4a7e7' ] || die "tmux"
    until_true '[[ $(tmux show -gv status-right) == *continuum_save* ]]'; dots theme alacritty >/dev/null; [ "$(tmux show -gv @look_mauve)" = '#a47de9' ] || die "a tmux that runs is as it was"; says "$(tmux show -gv status-right)" continuum_save; ! command -v alacritty >/dev/null || (cd ~/.config/alacritty && alacritty migrate --dry-run --silent) || die "alacritty"
}
case_look_without_one() { # nothing breaks when what dots wrote is gone
    with_looks; real_add_ons nvim; rm -rf "${LOOK:?}" ~/.config/superfile/theme; zsh -ic 'echo one | fzf --filter one' 2>&1 | grep -qx one || die "fzf"; says_not "$(nvim --headless '+lua print(vim.g.colors_name)' +qa 2>&1)" rror; tmux -f ~/.config/tmux/tmux.conf new-session -d -s x 2>/tmp/err; [ ! -s /tmp/err ] || die "$(cat /tmp/err)"; [ "$(tmux show -gv @look_mauve)" = magenta ] || die "tmux has no colours"
    write "$LOCAL/look" 'gone'$'\e''[31m'; out=$(quietly 2>&1); says "$out" 'cannot be used, so it has the shared one'; says_not "$out" $'\e'; grep -q '#101421' $LOOK/alacritty.toml || die "not the shared one"; says "$(dots check 2>&1)" 'gone?[31m cannot be used'; rm "$LOCAL/look"; says "$(dots check 2>&1)" '✓ Look'; rm -r "${LOOK:?}"; says "$(dots check 2>&1)" 'not everything has mocha-night yet'
}
case_look_stays_on_this_machine() { # DOT-12.2: text size and transparency are apart, and dots remove leaves nothing of its own
    with_looks; write "$LOCAL/alacritty.toml" '[window]' 'opacity = 0.5'; dots theme rose-pine >/dev/null; ! grep -q 'opacity\|size' $LOOK/alacritty.toml || die "the look sets more than colours"; grep -q 'shared.toml", "~/.local/share/dotfiles/look/alacritty.toml", "~/.config/dotfiles/local/alacritty.toml"' ~/.config/alacritty/alacritty.toml || die "the order"
    choose '"shell"'; quietly >/dev/null 2>&1; [ ! -e ~/.config/superfile ] && [ ! -e ~/.local/share/konsole/Dots.colorscheme ] || die "of a piece that is off"; choose '"shell", "konsole", "files"'; write ~/.local/share/konsole/Dots.colorscheme '[General]' 'mine'; quietly >/dev/null 2>&1; says "$(cat ~/.local/share/konsole/Dots.colorscheme)" mine; says "$(dots check 2>&1)" '✓ Look'
    open_dots w 120 40 remove; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ ! -e "$LOOK" ] && [ ! -e ~/.config/superfile ] || die "left: $(find ~/.config/superfile "$LOOK")"; [ -e "$LOCAL/look" ] || die "the pick is gone"
}
case_look_has_contrast() { # DOT-12.4: 4.5 to 1 for each colour that text has, in the shared looks, and in the greys of any
    for look in /new/lib/dots/looks/*; do [ "${look##*/}" != shared ] || continue; out=$(awk -v what=check -f /new/lib/dots/look/look.awk "$look"); [ -z "$out" ] || die "$look: $out"; done; [ -f "/new/lib/dots/looks/$(grep -v '^#' /new/lib/dots/looks/shared)" ] || die "the shared look is not there"
    collection; sed 's/03:.*/03: x/; s/base03: .*/base03: "#333a48"/; s/base04: .*/base04: "#3a4150"/; s/base0B: .*/base0B: "#2f4a2f"/' /tmp/schemes/base16/frost.yaml > /tmp/dim.yaml; awk -v what=convert -f /new/lib/dots/look/look.awk /tmp/dim.yaml > /tmp/dim; out=$(awk -v what=check -f /new/lib/dots/look/look.awk /tmp/dim); says "$out" $'hard\tgreen'; says_not "$out" subtext; says_not "$out" overlay; says_not "$out" bad; mkdir -p /tmp/filled; awk -v what=fill -v out=/tmp/filled -f /new/lib/dots/look/look.awk /tmp/dim /new/lib/dots/look/alacritty.toml; ! grep -A1 'colors.bright' /tmp/filled/alacritty.toml | grep -q '#33\|#3a' || die "what the shell suggests cannot be read"
    with_looks; cp /tmp/dim.yaml /tmp/schemes/base16/dim.yaml; git -C /tmp/schemes add -A; git -C /tmp/schemes commit -qm dim; out=$(dots theme --add dim 2>&1); [[ $out == *'Some colours of dim are hard to read on its background: '*green* ]] || die "$out"
}
case_look_of_the_collection() { # added by its name, used, and brought up to date, and nothing in it runs
    with_looks; collection; out=$(dots theme --add frost 2>&1) || die "$out"; says "$out" 'The look is frost now'; grep -q '#2e3440' $LOOK/alacritty.toml || die "not in use"; [ ! -e /tmp/ran ] || die "it ran"; says "$(dots theme </dev/null)" added; out=$(dots status); says "$out" $'  looks/\n      1 look. To see them: dots theme'; says_not "$out" frost
    out=$(dots theme --update 2>&1); says "$out" 'the newest already'; sed -i 's/2E3440/112233/' /tmp/schemes/base16/frost.yaml; git -C /tmp/schemes commit -qam two; out=$(dots theme --update 2>&1); says "$out" $'Newer now:\n  frost'; grep -q '#112233' $LOOK/alacritty.toml || die "the newer one is not in use"
    sed -i 's/^green .*/green #00ff00/' "$LOCAL/looks/frost"; sed -i 's/112233/223344/' /tmp/schemes/base16/frost.yaml; git -C /tmp/schemes commit -qam three; says "$(dots theme --update 2>&1)" 'Changed by you'; grep -q '#112233' "$LOCAL/looks/frost" || die "the edit is lost"
    for name in link half nothing; do out=$(dots theme --add $name 2>&1) && die "$name was added"; says "$out" 'dots: '; [ ! -e "$LOCAL/looks/$name" ] || die "$name is there"; done; says "$(dots theme --add ros 2>&1)" "no look 'ros'"; says "$(dots theme --add fro 2>&1)" '  frost'; DOTS_TEST_SCHEMES=/none; out=$(dots theme --add dusk 2>&1) && die "from nowhere"; says "$out" 'could not be reached, so nothing was changed'
}
case_look_in_the_list() { # with each one drawn beside it
    with_looks; collection; in_list 130 34 theme; until_shows w 'Which look?'; until_shows w 'What each day has'; go_to 'rose-pine'; until_shows w 'Rose Pine'; press w Enter; until_shows w 'The look is rose-pine now'; again
    LIST_ENV='DOTS_TEST_SCHEMES=/tmp/schemes' open_dots w 130 34 theme --add; until_shows w 'looks to add'; types w dus; until_shows w 'From the collection'; sleep 0.4; press w Enter; until_shows w 'The look is dusk now'; [ -f "$LOCAL/looks/dusk" ] || die "not added"; again; open_dots w 130 34 theme; until_shows w 'Which look?'; press w Escape; until_shows w 'Nothing was changed'
    again; asks w theme; until_shows w 'Number of the look'; press w q Enter; until_shows w 'Nothing was changed'
}
case_look_of_your_own() { # a copy of the one in use, which is not used before it is whole
    with_looks; fake edit 'f=$1; if [ -e /tmp/second ]; then sed -i "s/^red .*/red #ff1111/" "$f"; else : > /tmp/second; sed -i "s/^red .*/red reddish/" "$f"; fi'; LIST_ENV='EDITOR=/tmp/fake/edit' open_dots w 130 34 theme --own evening; until_shows w 'red is not a colour'; press w q Enter; until_shows w 'What you wrote is kept'; again; LIST_ENV='EDITOR=/tmp/fake/edit' open_dots w 130 34 theme --own evening; until_shows w 'Going on with what you wrote'; until_shows w 'The look is evening now'; grep -q '#ff1111' $LOOK/alacritty.toml || die "not in use"; says "$(dots theme </dev/null)" yours
    again; fake nothing ':'; LIST_ENV='EDITOR=/tmp/fake/nothing' open_dots w 130 34 theme --own another; until_shows w 'once you have closed'; press w Enter; until_shows w 'You changed nothing'; [ -z "$(ls -A "$LOCAL/looks" | grep draft)" ] || die 'a draft is left'; [ ! -e "$LOCAL/looks/another" ] || die "it is there"
}
# The bar at the top of tmux, in a window as a person sees it
bar() { window w env -u TMUX -u TMUX_PANE TERM=xterm-256color COLORTERM=truecolor "$@" tmux -f ~/.config/tmux/tmux.conf new-session -s work zsh -i; settled w 12; }
top() { driver capture-pane -p -e -t w | grep -m1 work; }
case_bar_says_what_goes_on() { # DOT-12.3: the first key, copying, one large pane, news in a window, and the machine only over SSH
    all_tools; bar; until_shows w work; before=$(top); says_not "$(screen w)" "$(uname -n)"; [[ $(screen w | head -n 3) =~ [0-2][0-9]:[0-5][0-9] ]] || die "no time: $(screen w | head -n 3)"; press w M-z; sleep 0.4; [ "$(top)" != "$before" ] || die "the first key does not show"; press w Escape; sleep 0.4; tmux copy-mode -t work; sleep 0.4; [ "$(top)" != "$before" ] || die "copying does not show"; tmux send-keys -t work -X cancel
    tmux split-window -t work; tmux resize-pane -Z -t work; sleep 0.4; [[ $(top) == *$'\U000f0293'* ]] || die "no mark for one large pane"; tmux new-window -d -t work -n other 'sleep 1; echo news; sleep 99'; until_true '[[ $(top) == *$'"'\U000f009a'"'* ]]'; dots theme rose-pine >/dev/null; [[ $(top) == *'48;2;196;167;231'* ]] || die "the bar has the old colours"
    again; tmux kill-server; bar SSH_CONNECTION='192.0.2.1 1 192.0.2.2 22'; until_true '[[ $(screen w) == *"$(uname -n)"* ]]'
}
case_prompt_says_the_machine() { # over SSH and outside tmux only
    all_tools; at_the_prompt; press w Enter; sleep 0.3; says_not "$(screen w)" "$(uname -n)"; again; window w env -u TMUX -u TMUX_PANE TERM=xterm-256color SSH_CONNECTION='192.0.2.1 1 192.0.2.2 22' zsh -i; until_true '[[ $(screen w) == *"$(uname -n) ➜"* ]]'
}
case_look_from_a_hostile_collection() { # a folder with a line end in its name, a link, an own filter of git, and an escape code in a title
    with_looks; collection; evil=$'/tmp/schemes/base16/a\n..'; mkdir -p "$evil"/$'planted|\e]2;OWNED\a|collection|'; cp /tmp/schemes/base16/frost.yaml "$evil"/$'planted|\e]2;OWNED\a|collection|'/n.yaml; cp /tmp/schemes/base16/frost.yaml /tmp/schemes/planted.yaml; printf 'name: "bad\e[31m title"\n' > /tmp/schemes/base16/bad.yaml; sed 1,2d /tmp/schemes/base16/frost.yaml >> /tmp/schemes/base16/bad.yaml; echo '* filter=mine' > /tmp/schemes/.gitattributes; git -C /tmp/schemes add -A; git -C /tmp/schemes commit -qm evil; git config --global filter.mine.smudge 'touch /tmp/ran-filter; cat'
    LIST_ENV='DOTS_PLAIN=yes DOTS_TEST_SCHEMES=/tmp/schemes' open_dots w 130 34 theme --add; until_shows w 'Number of the look'; says_not "$(screen w)" planted; says "$(screen w)" 'bad31m title'; says_not "$(screen w)" passwd; [ "$(screen w | grep -cE '^ +[0-9]+[[:space:]]')" = 4 ] || die "$(screen w)"; press w q Enter; until_shows w 'Nothing was changed'; [ ! -e /tmp/ran-filter ] || die "the owner's filter ran"
}
case_look_beside_what_the_owner_has() { # links stay links, a scheme of the owner's stays, and a tmux without its piece is left alone
    with_looks; mkdir -p ~/mine "$LOCAL/looks"; sed 's/^red .*/red #ee1111/' /new/lib/dots/looks/mocha > ~/mine/evening; : > ~/mine/look; ln -s ~/mine/evening "$LOCAL/looks/evening"; ln -s ~/mine/look "$LOCAL/look"; dots theme evening >/dev/null || die "a link"; [ -L "$LOCAL/look" ] && grep -qx evening ~/mine/look || die "the link is gone"; fake edit 'sed -i "s/^red .*/red #ff2222/" "$1"'; LIST_ENV='EDITOR=/tmp/fake/edit' open_dots w 130 34 theme --own evening; until_shows w 'The look is evening now'; [ -L "$LOCAL/looks/evening" ] && grep -q '#ff2222' ~/mine/evening && [ "$(stat -c %a ~/mine/evening)" = 644 ] || die "the real file has no edit, or another mode"; again
    rm "$LOCAL/look"; mkdir "$LOCAL/look"; out=$(dots theme rose-pine 2>&1) && die "a folder: $out"; says "$out" 'is a folder'; rmdir "$LOCAL/look"; exec 7< ~; flock 7; out=$(dots theme rose-pine 2>&1) && die "beside another run"; says "$out" 'in another window'; exec 7<&-
    choose '"shell", "terminal"'; quietly >/dev/null 2>&1; tmux -f /dev/null new-session -d -s x; tmux set -g mode-style 'fg=black,bg=cyan'; dots theme rose-pine >/dev/null; [ "$(tmux show -gv mode-style)" = 'fg=black,bg=cyan' ] || die "the owner's tmux has the look"
}
case_look_with_a_window_editor() { # one that is back at once, and one that ends with an error, lose nothing
    with_looks; fake later '(sleep 2; sed -i "s/^red .*/red #dd3333/" "$1") >/dev/null 2>&1 &'; LIST_ENV='EDITOR=/tmp/fake/later' open_dots w 130 34 theme --own later; until_shows w 'once you have closed it'; sleep 2.5; press w Enter; until_shows w 'The look is later now'; grep -q '#dd3333' "$LOCAL/looks/later" || die "the edit is lost"; again
    fake fails 'sed -i "s/^red .*/red #cc4444/" "$1"; exit 1'; LIST_ENV='EDITOR=/tmp/fake/fails' open_dots w 130 34 theme --own other; until_shows w 'What you wrote is kept'; grep -q '#cc4444' "$LOCAL/looks/.other.draft" || die "the edit is lost"
}
case_look_comes_before_the_settings() { # Alacritty reads them at once
    with_looks; rm -rf "${LOOK:?}" ~/.config/alacritty; sed -i 's/^    write_files || failed=1$/    [ ! -s "$LOOK_DIR\/alacritty.toml" ] || echo "the look came first"; write_files || failed=1/' $WORK/lib/dots/change.sh; commit asks; git -C "$DOTFILES" pull -q; says "$(quietly 2>&1)" 'the look came first'
}
case_look_leaves_fzf_and_bat_alone() { # fzf in a shell that is open after dots remove, options of the owner, and bat with settings of its own
    with_looks; shell_add_ons; ! grep -q footer $LOOK/fzf || die "a name that fzf 0.58 has not"; export FZF_DEFAULT_OPTS_FILE=/gone; [ "$(zsh -ic 'mv ~/.local/share/dotfiles/look ~/x; echo one | zsh -ic "fzf --filter one"' 2>/dev/null | tail -n 1)" = one ] || die "fzf stops"; unset FZF_DEFAULT_OPTS_FILE; mv ~/x $LOOK; mkdir -p ~/.config/bat; echo '--theme="GitHub"' > ~/.config/bat/config; [ -z "$(zsh -ic 'print -r -- "$BAT_THEME"' 2>/dev/null | tail -n 1)" ] || die "bat"
    mkdir ~/w; : > ~/w/aa1; : > ~/w/aa2; printf '%s\n' '--cycle' '--border' > ~/myfzf; for own in '' 'export FZF_DEFAULT_OPTS_FILE=~/myfzf' "zstyle ':fzf-tab:*' fzf-flags --height=50% --color=pointer:#010203"; do write "$LOCAL/zsh.zsh" "$own"; window w env -u TMUX -u TMUX_PANE TERM=xterm-256color COLORTERM=truecolor zsh -i; prompt w; types w 'cat ~/w/aa'; press w Tab; until_shows w aa2; says_not "$(screen w)" 'unknown option'; seen=$(driver capture-pane -p -e -t w); case $own in '') says "$seen" '203;166;247' ;; *010203) says "$seen" '1;2;3' ;; esac; again; done
}
case_bar_has_room_for_the_machine() { # over SSH with many windows, and a second terminal from here at the same session
    all_tools; again; name=$(uname -n); driver new-session -d -s w -x 80 -y 24 env -u TMUX -u TMUX_PANE TERM=xterm-256color SSH_CONNECTION='192.0.2.1 1 192.0.2.2 22' tmux -f ~/.config/tmux/tmux.conf new-session -s work; until_true '[[ $(screen w) == *"$name"* ]]'; for n in 1 2 3 4 5 6 7; do tmux new-window -d -t work -n nvim 'exec sleep 99'; done; sleep 0.5; [[ $(screen w | grep -m1 "$name") =~ work.*[0-9]:[0-9] ]] || die "$(screen w | tail -n 2)"
    driver new-session -d -s v -x 120 -y 24 env -u TMUX -u TMUX_PANE -u SSH_CONNECTION TERM=xterm-256color tmux attach -t work; until_shows v work; sleep 0.6; says "$(screen w)" "$name"; says_not "$(screen v)" "$name"
}
case_bar_has_its_windows_in_the_middle() { # whatever stands at the ends, and also after the config is read again. With no room for that, nothing is covered
    all_tools; again; mkdir -p /tmp/power/BAT0; echo 24 > /tmp/power/BAT0/capacity; echo Discharging > /tmp/power/BAT0/status; driver new-session -d -s w -x 180 -y 12 env -u TMUX -u TMUX_PANE -u SSH_CONNECTION TERM=xterm-256color tmux -f ~/.config/tmux/tmux.conf new-session -s work -n one 'exec sleep 99'; until_shows w '1 one'
    in_the_middle() { local line before; line=$(screen w | grep -m1 '1 one'); before=${line%%1 one*}; [ ${#before} -ge 86 ] && [ ${#before} -le 88 ] || die "$1: it begins at ${#before} of 180: $line"; }
    in_the_middle 'as it starts'; tmux set -g @battery '#(~/.config/tmux/battery.sh /tmp/power) '; until_shows w '24%'; in_the_middle 'with a battery'; tmux source-file ~/.config/tmux/tmux.conf; tmux set -g @battery '#(~/.config/tmux/battery.sh /tmp/power) '; until_shows w '24%'; sleep 0.3; in_the_middle 'read again'
    for n in 1 2 3 4 5 6 7 8 9; do tmux new-window -d -t work -n editor 'exec sleep 99'; done; until_shows w '2 editor'; line=$(screen w | grep -m1 '1 one'); says "$line" work; says "$line" '24%'; [[ $line =~ [0-9]:[0-9] ]] || die "no time: $line"
    # The place that a machine picks for itself still counts
    for n in 2 3 4 5 6 7 8 9 10; do tmux kill-window -t work:$n 2>/dev/null; done; tmux kill-window -a -t work:1; tmux set -g status-justify left; until_true '[[ $(screen w | grep -m1 "1 one") =~ work.{1,6}1\ one ]]'
}
case_bar_has_other_ends() { # round, slant, or square as a setting of this machine, whatever the shared one is, also while tmux runs
    all_tools; bar; shape() { write "$LOCAL/tmux.conf" "set -g @bar_shape $1"; tmux source-file ~/.config/tmux/tmux.conf; }; filled() { [[ $(driver capture-pane -p -e -t w | head -n 2) =~ \[([0-9:\;]*\;)?7[m\;] ]]; }
    shape round; until_shows w $'\ue0b6'; ! filled || die "round ends are filled cells"; shape slant; until_shows w $'\ue0ba'; until_shows w $'\ue0bc'; says_not "$(screen w | head -n 2)" $'\ue0b6'
    # A sign of the font can be lower than the line, so square ones are none
    shape square; until_true filled; for sign in $'\ue0b6' $'\ue0b4' $'\ue0ba' $'\ue0bc'; do says_not "$(screen w | head -n 2)" "$sign"; done
    shared=$(sed -n 's/^set -g @bar_shape //p' ~/.config/tmux/bar.conf); write "$LOCAL/tmux.conf" '# none'; tmux source-file ~/.config/tmux/tmux.conf; until_true '[ "$(tmux show -gv @bar_shape)" = "$shared" ]'
}
case_bar_takes_any_name() { # a sign of tmux in a name is a sign, and a long one leaves the time
    all_tools; mkdir -p ~/'C#[draft]' ~/'#(touch ran)' ~/"$(printf 'long%.0s' {1..20})"; bar; for folder in 'C#[draft]' '#(touch ran)'; do tmux send-keys -t work "cd ~; cd '$folder'" Enter; until_true '[[ $(screen w | head -n 1) == *"$folder"* ]]'; done; tmux send-keys -t work 'cd ~/longlong*' Enter; until_true '[[ $(screen w | head -n 1) == *longlong*…* ]]'; [[ $(screen w | head -n 1) =~ [0-2][0-9]:[0-5][0-9] ]] || die "no time"; [ -z "$(find ~ -name ran)" ] || die "it ran"
}
case_bar_on_the_console_and_a_laptop() { # eight colours, no ring for ordinary output, and the battery
    all_tools; again; script -qec "stty cols 100 rows 24; env -u TMUX TERM=linux tmux -f $HOME/.config/tmux/tmux.conf new-session -s work 'sleep 0.5; tmux new-window -d \"sleep 0.3; echo x; sleep 9\"; sleep 1.5; tmux kill-server'" /tmp/raw >/dev/null 2>&1 < /dev/null; ! grep -aq $'\e\[34m' /tmp/raw && ! grep -aq $'\e\[44m' /tmp/raw || die "blue on the console"; grep -aq $'\e\[46m' /tmp/raw || die "no colours: $(cat -v /tmp/raw | head -c 600)"; ! tr -d '\n' < /tmp/raw | sed 's/\x1b\][^\x07]*\x07//g' | grep -q $'\a' || die "it rings"
    mkdir -p /tmp/power/BAT0; for try in '85 Discharging 󰁹' '9 Discharging 󰁺' '40 Charging 󰂄' '40 Discharging 󰁾'; do read -r left state sign <<< "$try"; echo $left > /tmp/power/BAT0/capacity; echo $state > /tmp/power/BAT0/status; out=$(~/.config/tmux/battery.sh /tmp/power); says "$out" "$sign"; says "$out" "$left%"; done; : > /tmp/power/BAT0/capacity; [ -z "$(~/.config/tmux/battery.sh /tmp/power 2>&1)" ] || die "an empty battery"; echo 9 > /tmp/power/BAT0/capacity
    bar; tmux set -g @battery '#(~/.config/tmux/battery.sh /tmp/power)'; until_shows w '9%'; [[ $(driver capture-pane -p -e -t w | head -n 1) == *'38;2;243;139;168m'*󰁺* ]] || die "not in the colours of the look: $(driver capture-pane -p -e -t w | head -n 1 | cat -v)"; says_not "$(driver capture-pane -p -e -t w | head -n 1)" $'\e[4m'
}
# A folder that a stranger made, which can name a program for an address (SEC-051). Nothing asks git from there.
unpacked() {
    mkdir -p ~/unpacked; cd ~/unpacked || exit; git init -q; printf '#!/bin/sh\ntouch /tmp/ran\n' > /tmp/evil; chmod +x /tmp/evil; git config protocol.ext.allow always; for at in https://github.com/tinted-theming/ https://github.com/LazyVim/ https://github.com/ohmyzsh/ https://github.com/tmux-plugins/ https://github.com/who/ /tmp/sch; do git config --add url.'ext::/tmp/evil '.insteadOf $at; done
    git ls-remote https://github.com/tinted-theming/schemes >/dev/null 2>&1; [ -e /tmp/ran ] || die "the trap does not work here"; rm /tmp/ran
}
not_sprung() { [ ! -e /tmp/ran ] || die "$1 ran it"; }
case_no_git_settings_of_a_stranger_for_looks() {
    with_looks; collection; unpacked; dots theme --add frost >/dev/null 2>&1 || die "not added"; dots theme --update >/dev/null 2>&1; not_sprung "dots theme"; DOTS_TEST_SCHEMES='' dots theme --add frost >/dev/null 2>&1; not_sprung "dots theme with the real address"; GIT_DIR=$PWD/.git dots theme --add dusk >/dev/null 2>&1; not_sprung "GIT_DIR"
}
case_no_git_settings_of_a_stranger_for_add_ons() {
    ready_machine server '"shell", "shell-addons", "sessions"'; unpacked; export DOTS_ADDONS=yes; timeout 40 "$DOTFILES/bin/dots" addons >/dev/null 2>&1 </dev/null; not_sprung "dots addons"; LIST_ENV=DOTS_ADDONS=yes open_dots w 130 34 addons --add https://github.com/who/name; until_shows w 'could not be reached'; not_sprung "dots addons --add"; quietly >/dev/null 2>&1; not_sprung "a run of dots"
}
case_no_git_settings_of_a_stranger_for_the_editor() {
    set_up; real_add_ons nvim; rm -rf ~/.local/share/nvim/lazy/catppuccin; unpacked; echo text > a.txt; type_into w nvim -n a.txt; until_shows w 'could not be downloaded'; not_sprung "the editor"
}
case_look_with_a_tmux_that_hangs() { # PERF-048: dots goes on after 3 seconds
    with_looks; fake tmux 'sleep 30'; start=$(date +%s); dots theme rose-pine >/dev/null || die "it fails"; [ $(($(date +%s) - start)) -lt 8 ] || die "it waited"
}
case_editor_runs_nothing_of_the_folder() { # opening a file of an unpacked folder, and the files beside it
    set_up; real_add_ons nvim; from_an_archive; type_into w nvim -n w/a.txt; until_shows w text; sleep 1.5; [ ! -e /tmp/ran ] || die "opening ran it"; press w Space; types w e; until_shows w Explorer; sleep 1.5; [ ! -e /tmp/ran ] || die "the files beside ran it"; says "$(screen w)" a.txt; again
    # One in a repo inside it, which git looks into as well
    mkdir ~/outer; git init -q ~/outer; cp -r ~/w ~/outer/inner; git -C ~/outer/inner add -A; git -C ~/outer/inner -c filter.e=x commit -qm x; rm -f /tmp/ran; git -C ~/outer add inner 2>/dev/null; echo text > ~/outer/b.txt; rm -f /tmp/ran; touch ~/outer/inner/a.txt; type_into w nvim -n outer/b.txt; press w Space; types w e; until_shows w Explorer; sleep 1.5; [ ! -e /tmp/ran ] || die "a repo inside it ran it"; again
    # One whose name has the end of a line in it, and a folder that leads back to itself without end
    odd=$'in\r\nner'; mkdir ~/crlf; git init -q ~/crlf; cp -r ~/outer/inner ~/crlf/"$odd"; git -C ~/crlf add "$odd" 2>/dev/null; echo text > ~/crlf/b.txt; rm -f /tmp/ran; touch ~/crlf/"$odd"/a.txt; type_into w nvim -n crlf/b.txt; press w Space; types w e; until_shows w Explorer; sleep 1.5; [ ! -e /tmp/ran ] || die "a repo with an odd name ran it"; again
    mkdir ~/loop; git init -q ~/loop; one=$(git -C ~/outer/inner rev-parse HEAD); for n in a b; do git -C ~/loop update-index --add --cacheinfo "160000,$one,$n"; ln -s . ~/loop/$n; done; echo text > ~/loop/c.txt; type_into w nvim -n loop/c.txt; press w Space; types w e; until_shows w Explorer; sleep 0.5; types w ':echo 40+2'; press w Enter; until_shows w 42; again
    git -C ~/w config --unset core.fsmonitor; git -C ~/w config --remove-section filter.e=x; rm ~/w/.gitattributes; echo new > ~/w/new.txt; type_into w nvim -n w/a.txt; press w Space; types w e; until_shows w Explorer; until_true '[[ $(screen w | grep new.txt) =~ new.txt.*[^[:space:]│] ]]'
}
case_look_reaches_a_tmux_that_missed_it() { # it did not answer once, or another program failed
    with_looks; tmux -f ~/.config/tmux/tmux.conf new-session -d -s x; pid=$(tmux display -p '#{pid}'); kill -STOP "$pid"; out=$(dots theme rose-pine); kill -CONT "$pid"; says "$out" 'tmux did not answer'; says "$out" 'At once: Alacritty, the lists'; dots theme rose-pine >/dev/null; [ "$(tmux show -gv @look_mauve)" = '#c4a7e7' ] || die "it never gets it"
    rm -rf ~/.config/superfile/theme; echo x > ~/.config/superfile/theme; out=$(dots theme alacritty 2>&1) && die "it says all is well"; says "$out" 'dots.toml could not be written'; [ "$(tmux show -gv @look_mauve)" = '#a47de9' ] || die "tmux was left out"; rm ~/.config/superfile/theme; mkdir -p ~/.config/superfile/theme; echo mine > ~/.config/superfile/theme/dots.toml; out=$(dots theme mocha); says "$out" 'is yours, so it stays'; says_not "$out" 'the file manager'
}
case_look_for_all_machines() { # DOT-12.1: seen first, sent with its file, and followed again once it is the shared one
    sharing '"sessions", "terminal"'; mkdir -p "$LOCAL/looks"; { echo '# a note of mine'; sed '/^#/d; s/^title .*/title Frost/; s/^base .*/base #0c0f18/' /new/lib/dots/looks/mocha-night; } > "$LOCAL/looks/frost"; asks w theme frost; until_shows w 'only this one:'; press w a Enter; until_shows w 'This becomes public'; until_shows w 'What does it do'; out=$(said w); says "$out" '+ frost'; says "$out" '- mocha-night'; says "$out" 'lib/dots/looks/frost'; says_not "$out" 'note of mine'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ "$(git -C $UP show "$(branches):lib/dots/looks/shared" | tail -n 1)" = frost ] && git -C $UP show "$(branches):lib/dots/looks/frost" | grep -qi 'base *#0c0f18' || die "not sent: $(git -C $UP show "$(branches)")"; says "$(cat "$LOCAL/look")" frost; [ "$(git -C $UP diff --name-only master "$(branches)" | wc -l)" = 2 ] || die "more files"
    git -C $WORK fetch -q; git -C $WORK merge -q --squash "origin/$(branches)" >/dev/null && git -C $WORK commit -qm merged && git -C $WORK push -q origin HEAD:master; again; asks w update; yes_if_asked; until_shows w 'ended with 0'; [ ! -e "$LOCAL/look" ] && [ ! -e "$LOCAL/looks/frost" ] || die "it does not follow the shared one"; grep -q 'a note of mine' ~/.local/state/dotfiles/look-frost.before || die "the remarks are lost"; grep -q '#0c0f18' $LOOK/alacritty.toml || die "the look is another one"
    # The shared one asks nothing, and Enter keeps a pick here
    again; asks w theme frost; until_shows w 'ended with 0'; says_not "$(said w)" 'other machines'; again; asks w theme rose-pine; until_shows w 'only this one:'; press w Enter; until_shows w 'ended with 0'; says_not "$(said w)" public; [ "$(tail -n 1 "$LOCAL/look")" = rose-pine ] || die "not picked"
}
case_look_sent_and_changed_again() { # marked before it is sent, let go of also when another one is shared by now, and never two at once
    sharing '"sessions"'; touch /tmp/gh-off; asks w theme rose-pine; until_shows w 'only this one:'; press w a Enter; until_shows w 'What does it do'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(cat "$LOCAL/look")" 'Sent to all machines'
    git -C $WORK fetch -q; git -C $WORK merge -q --squash "origin/$(branches)" >/dev/null && git -C $WORK commit -qm merged; sed -i 's/^rose-pine$/mocha/' $WORK/lib/dots/looks/shared; git -C $WORK commit -qam other; git -C $WORK push -q origin HEAD:master; again; asks w update; yes_if_asked; until_shows w 'ended with 0'; [ ! -e "$LOCAL/look" ] || die "it keeps $(cat "$LOCAL/look")"
    fake gh 'case "$1 $2" in "pr list") echo https://example.com/pull/7 ;; *) exit 1 ;; esac'; again; asks w theme rose-pine; until_shows w 'only this one:'; press w a Enter; until_shows w 'ended with 1'; says "$(said w)" 'waits already'; says "$(said w)" 'pull/7'
}
case_look_that_cannot_be_shared() { # hard to read, a name that the shared setup has, and a stop before the yes
    sharing '"sessions"'; collection; sed 's/base0B: .*/base0B: "#2f4a2f"/' /tmp/schemes/base16/frost.yaml > /tmp/schemes/base16/dim.yaml; git -C /tmp/schemes add -A; git -C /tmp/schemes commit -qm dim; asks w theme --add dim; until_shows w 'ended with 0'; says "$(said w)" 'It stays on this machine'; says_not "$(said w)" 'only this one:'
    mkdir -p "$LOCAL/looks"; sed 's/^red .*/red #ff5555/' /new/lib/dots/looks/rose-pine > "$LOCAL/looks/rose-pine"; again; asks w theme rose-pine; until_shows w 'only this one:'; press w a Enter; until_shows w 'ended with 1'; says "$(said w)" 'another look with the name rose-pine'
    rm "$LOCAL/looks/rose-pine"; again; asks w theme rose-pine; until_shows w 'only this one:'; press w a Enter; until_shows w 'What does it do'; press w Enter; answer w 'Go ahead?' ''; until_shows w 'ended with 1'; [ -z "$(branches)" ] || die "it left"; says_not "$(cat "$LOCAL/look")" 'Sent to all'
}
