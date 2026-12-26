# dots local: the settings of this machine only (DOT-02). Read by cases.sh.
# shellcheck shell=bash

# An editor that does what the case wrote in /tmp/edit, with the file as $1, and notes what it saw. Its
# name is that of one in the terminal, which is done when it ends.
typist() { mkdir -p /tmp/fake; printf '#!/bin/bash\ncp "$1" /tmp/seen; echo "$1" >> /tmp/opened; . /tmp/edit\n' > /tmp/fake/nano; chmod +x /tmp/fake/nano; printf '%s\n' "$1" > /tmp/edit; }
opens() { LIST_ENV="EDITOR=nano DOTS_PLAIN=yes" open_dots w 130 45 local "$@"; }
with_local() { ready_machine server '"shell", "sessions", "editor"'; }
case_local_new_file() { # DOT-02.6: it says what goes in, that goes out again, and only this machine has it
    with_local; typist 'echo "set -g status-position top" >> "$1"'; opens tmux; until_shows w 'ended with 0'; says "$(cat /tmp/seen)" '#|   set -g status-position top'; [ "$(cat "$LOCAL/tmux.conf")" = 'set -g status-position top' ] || die "it holds: $(cat "$LOCAL/tmux.conf")"; [ "$(stat -c %a "$LOCAL/tmux.conf")" = 600 ] || die "others can read it"; says "$(said w)" 'Saved in ~/.config/dotfiles/local/tmux.conf'; says "$(said w)" 'tmux source-file'; clean; says "$(dots status)" tmux.conf
    again; typist 'echo "# more" >> "$1"'; opens tmux.conf; until_shows w 'ended with 0'; says_not "$(cat /tmp/seen)" '#|'; [ "$(cat "$LOCAL/tmux.conf")" = $'set -g status-position top\n# more' ] || die "it holds: $(cat "$LOCAL/tmux.conf")"
}
case_local_nothing_written() { # a file that stays empty is not there, or stays as empty as it was
    with_local; typist ':'; opens zsh; until_shows w 'Nothing was written'; [ ! -e "$LOCAL/zsh.zsh" ] || die "it left a file"; again; [ -e "$LOCAL/sesh.toml" ] && [ ! -s "$LOCAL/sesh.toml" ] || die "sesh has no empty file"; opens sesh; until_shows w 'Nothing was written'; [ -e "$LOCAL/sesh.toml" ] && [ ! -s "$LOCAL/sesh.toml" ] || die "sesh lacks its file"; again; echo 'alias a=b' > "$LOCAL/zsh.zsh"; opens zsh; until_shows w 'Nothing was changed'
}
case_local_that_does_not_work() { # tried before it is called good, and what was there can come back
    with_local; echo 'set -g status-position top' > "$LOCAL/tmux.conf"; typist 'echo "sett x" >> "$1"'; opens tmux; until_shows w 'Keep it?'; says "$(said w)" 'a command that is not there'; press w u Enter; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/tmux.conf")" = 'set -g status-position top' ] || die "not back: $(cat "$LOCAL/tmux.conf")"
    again; typist 'grep -q alias "$1" && echo "alias a=b" > "$1" || echo "if then alias" > "$1"'; opens zsh-early; until_shows w 'Keep it?'; press w e Enter; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/zsh-early.zsh")" = 'alias a=b' ] || die "not edited again"
    again; typist 'echo "export A=1" >> "$1"; echo "no value" >> "$1"'; opens env; until_shows w 'Keep it?'; says "$(said w)" 'is not NAME=value'; press w Enter; until_shows w 'ended with 1'; says "$(cat "$LOCAL/environment.conf")" 'no value'
    again; typist 'echo "vim.opt.number = = 1" > "$1"'; opens nvim; until_shows w 'Keep it?'; press w u Enter; until_shows w 'ended with 0'; [ ! -e "$LOCAL/nvim.lua" ] || die "a new file that does not work stays"
}
case_local_list() { # plain and with fzf: what is on here, and what has something in it
    with_local; echo 'alias a=b' > "$LOCAL/zsh.zsh"; out=$(dots local </dev/null); [[ $out =~ '* '\ *[0-9]+' zsh.zsh' ]] || die "not marked: $out"; says "$out" leave-out; says_not "$out" alacritty; typist 'echo "A=d" >> "$1"'; opens; until_shows w 'Number to open'; press w '1 2' Enter; until_shows w 'not one number'; press w 0 Enter; sleep 0.3; press w 6 Enter; until_shows w 'ended with 0'; says "$(cat /tmp/opened)" "$LOCAL/"
    again; command -v fzf >/dev/null || skip "fzf is not installed"; LIST_ENV='EDITOR=nano' open_dots w 132 34 local; until_shows w 'leave-out'; go_to 'tmux.conf'; until_shows w 'What goes in it'; press w Escape; until_shows w 'Nothing was changed'; until_shows w 'ended with 0'; again; LIST_ENV='EDITOR=nano' open_dots w 132 34 local; until_shows w 'leave-out'; go_to 'tmux.conf'; typist 'echo "set -g mouse off" >> "$1"'; press w Enter; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/tmux.conf")" = 'set -g mouse off' ] || die "not opened"
}
case_local_names() { # and what it refuses
    with_local; out=$(dots local alacritty 2>&1 </dev/null) && die "it passes"; says "$out" 'no settings of this machine'; out=$(dots local ../../x 2>&1 </dev/null) && die "it passes"; out=$(dots local tmux 2>&1 </dev/null) && die "it passes"; says "$out" 'needs a terminal'; out=$(dots local a b 2>&1 </dev/null) && die "it passes"; says "$out" 'one name'
}
case_local_each_file_is_explained() { # with what the program can read, once the examples are taken over
    set_up; for f in $(sed -nE 's/^local = \[(.*)\]$/\1/p' /new/home/.chezmoidata/*.toml | tr -d '",') leave-out; do [ -r "/new/lib/dots/local/$f" ] || die "$f is not explained"; [ "$(head -n 2 "/new/lib/dots/local/$f" | grep -c .)" = 2 ] || die "$f"; tail -n +5 "/new/lib/dots/local/$f" | sed 's/^  //' > "$LOCAL/$f"; done; rm "$LOCAL/leave-out"; zsh -n "$LOCAL/zsh.zsh" "$LOCAL/zsh-early.zsh" || die zsh; out=$(tmux -L x -f /dev/null new-session -d \; source-file ~/.config/tmux/tmux.conf 2>&1; tmux -L x kill-server); [ -z "$out" ] || die "tmux: $out"; sesh list -c >/dev/null 2>/tmp/err || die "sesh: $(cat /tmp/err)"; for f in nvim nvim-early; do out=$(DOTS_FILE=$LOCAL/$f.lua nvim --clean --headless -c 'lua local f, why = loadfile(vim.env.DOTS_FILE); io.stderr:write(why or "")' +qa 2>&1); [ -z "$out" ] || die "$f: $out"; done; out=$(alacritty migrate --dry-run --silent 2>&1) || die "alacritty: $out"
}
case_local_editor_that_fails_later() { # a setting that can be read, and fails once the editor runs
    new_machine server; real_add_ons nvim; choose '"editor"'; quietly >/dev/null 2>&1; typist 'echo "nosuch.thing = 1" > "$1"'; opens nvim; until_shows w 'Keep it?'; press w u Enter; until_shows w 'ended with 0'; again; typist 'echo "vim.opt.relativenumber = true" > "$1"'; opens nvim; until_shows w 'ended with 0'; says "$(said w)" Saved
}
case_local_keeps_what_you_wrote() { # notes that look like the hints, a disk that is full, and an undo that fails
    with_local; printf '#|----|\n#| my own |\nalias a=b\n' > "$LOCAL/zsh.zsh"; typist ':'; opens zsh; until_shows w 'Nothing was changed'; [ "$(head -n 1 "$LOCAL/zsh.zsh")" = '#|----|' ] || die "the notes are gone"; again; before=$(cat "$LOCAL/zsh.zsh"); typist 'echo "if then" > "$1"; mkdir "$1.part"'; opens zsh; until_shows w 'Keep it?'; press w u Enter; until_shows w 'ended with'; says "$(said w)" 'It could not be put back'; [ "$(cat ~/.local/state/dotfiles/zsh.zsh.before)" = "$before" ] || die "the old one is lost"; rm -r "$LOCAL/zsh.zsh.part"
    again; typist 'echo "set -g mouse on" >> "$1"; mkdir "$1.part"'; opens tmux; until_shows w 'ended with 1'; says "$(said w)" 'What you wrote is in'; says "$(cat "$LOCAL/tmux.conf")" 'mouse on'; rm -r "$LOCAL/tmux.conf.part"; again; typist ':'; opens tmux; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/tmux.conf")" = 'set -g mouse on' ] || die "the hints stay: $(cat "$LOCAL/tmux.conf")"
}
case_local_not_tried() { # it says so, and never calls a file good that nobody looked at
    with_local; most_programs sesh; rm -f /most/unshare; ln -s /usr/bin/false /most/unshare; typist 'echo "sett x" >> "$1"'; driver new-session -d -s w -x 130 -y 45 env PATH=/tmp/fake:/most EDITOR=nano DOTS_PLAIN=yes DOTS_ADDONS=no bash -c '"$@"; echo "ended with $?"; exec sleep 99' _ "$DOTFILES/bin/dots" local tmux; until_shows w 'ended with 0'; says "$(said w)" 'but it could not be tried: sessions has no sesh'; says_not "$(said w)" ✓
    again; typist 'echo "  ONLY=1" >> "$1"'; opens env; until_shows w 'ended with 0'; says "$(said w)" Saved
}
case_local_editors() { # one that is not there, and one with a window of its own that is back at once
    with_local; LIST_ENV='EDITOR=nosuch DOTS_PLAIN=yes' open_dots w 130 45 local zsh; until_shows w 'ended with 1'; says "$(said w)" 'the editor nosuch is not here'; [ ! -e "$LOCAL/zsh.zsh" ] || die "it left a file"; again; typist '(sleep 3; echo "alias a=b" >> "$1") > /dev/null 2>&1 & sleep 2.2'; cp /tmp/fake/nano /tmp/fake/window; LIST_ENV='EDITOR=window DOTS_PLAIN=yes' open_dots w 130 45 local zsh; until_shows w 'Press Enter once you have closed'; until_true '[ -s "$LOCAL/zsh.zsh" ] && grep -qx "alias a=b" "$LOCAL/zsh.zsh"'; press w Enter; until_shows w 'ended with 0'; [ "$(cat "$LOCAL/zsh.zsh")" = 'alias a=b' ] || die "it holds: $(cat "$LOCAL/zsh.zsh")"
}
