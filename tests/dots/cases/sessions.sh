# Keys, copying, and sessions, pressed by a person at a terminal. Read by cases.sh.
# shellcheck shell=bash

# DOT-21.2, DOT-21.3
search_history() { # with the config in place
    fake wl-copy 'cat > /tmp/copied'; write ~/.zsh_history ': 1700000000:0;echo first command' ': 1700000001:0;echo "it'"'"'s second" | cat'
    zsh -i -c true >/dev/null 2>&1; says "$(zsh -i -c 'bindkey "^R"; bindkey "^I"' 2>/dev/null)" $'"^R" fzf-history-widget\n"^I" fzf-tab-complete'
    window w env WAYLAND_DISPLAY=x TERM=tmux-256color zsh -i; prompt w
    press w C-r; until_shows w 'Press CTRL-Y to copy'; types w second; sleep 0.3; press w C-y
    until_true '[ -s /tmp/copied ]'; [ "$(cat /tmp/copied)" = "echo \"it's second\" | cat" ] || die "copied: $(cat /tmp/copied)"
    prompt w; press w C-r; until_shows w 'Press CTRL-Y to copy'; types w first; sleep 0.3; press w Enter; until_shows w 'echo first command'
}
case_search_history() { set_up; shell_add_ons; search_history; }
case_search_history_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; old_shell_add_ons; search_history; }

# DOT-21.3
case_copy_in_tmux() {
    set_up; window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf new-session -s inside 'echo copythisword; exec sleep 99'
    until_shows w copythisword; tmux copy-mode -t inside; tmux send-keys -t inside -X history-top; tmux send-keys -t inside -X select-word; tmux send-keys -t inside -X copy-selection-and-cancel
    until_true '[ "$(driver show-buffer 2>/dev/null)" = copythisword ]'
    driver set-buffer nothing; tmux set-option -g default-terminal tmux-256color; printf 'from a pipe' | tmux load-buffer -w -; until_true '[ "$(driver show-buffer 2>/dev/null)" = "from a pipe" ]'
}
case_tmux_add_ons_start() { # the real ones, without a plugin manager
    set_up; real_add_ons tmux; tmux -L a -f ~/.config/tmux/tmux.conf new-session -d 2>/tmp/err; [ ! -s /tmp/err ] || die "$(cat /tmp/err)"; sleep 1.5; out=$(tmux -L a show-messages; tmux -L a list-keys; tmux -L a show -g; tmux -L a show -gw); tmux -L a kill-server; says "$out" resurrect; says "$out" 'status-right'; says "$out" continuum; [[ $out =~ 'bind-key '.*' R '.*'source-file' ]] || die "the prefix and R does not reload"; says "$out" 'popup-style'; says_not "$out" 'did not start'
}
case_tmux_add_on_that_fails() { # ERR-055: named in the first window, and the next one still starts
    set_up; for n in bad good; do mkdir -p ~/.tmux/plugins/$n; printf '#!/bin/sh\necho %s >> /tmp/started\n%s\n' $n "$([ $n = good ] || echo exit 1)" > ~/.tmux/plugins/$n/$n.tmux; chmod +x ~/.tmux/plugins/$n/$n.tmux; done; write "$LOCAL/tmux.conf" "set -g @plugin 'me/bad'" "set -g @plugin 'me/good'"; window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf new-session -s inside; until_shows w 'did not start: bad'; [ "$(tail -n 1 /tmp/started)" = good ] || die "the next one did not start"
}
case_copy_in_the_editor() {
    set_up; real_add_ons nvim; fake wl-copy 'cat > /tmp/copied'; fake wl-paste 'cat /tmp/copied'; write /tmp/text 'copy this line'
    WAYLAND_DISPLAY=x nvim --headless /tmp/text '+doautocmd UIEnter' '+sleep 200m' '+normal yy' '+sleep 200m' +qa >/dev/null 2>&1; says "$(cat /tmp/copied)" 'copy this line'
}

# DOT-21.1: a tmux inside a tmux, each with its own key
case_tmux_inside_tmux() {
    set_up; start='tmux -f ~/.config/tmux/tmux.conf -L'
    window w sh -c "unset TMUX TMUX_PANE; TERM=tmux-256color exec $start here new-session -s here \"env -u TMUX -u TMUX_PANE SSH_CONNECTION=1.2.3.4 $start far new-session -s far\""
    until_true 'tmux -L far has-session 2>/dev/null'; sleep 0.5
    far_look() { echo "$(tmux -L far show -Av -t far prefix) $(tmux -L far show -Av -t far status-position)"; }
    [ "$(far_look)" = 'C-b bottom' ] || die "the far tmux has the same key or bar: $(far_look)"
    count() { tmux -L "$1" list-windows | wc -l; }
    press w C-b; press w c; until_true '[ "$(count far)" = 2 ]'; [ "$(count here)" = 1 ] || die "the far key reached this tmux"
    press w 'M-`'; press w c; until_true '[ "$(count here)" = 2 ]'; [ "$(count far)" = 2 ] || die "this tmux's key reached the far one"
    # Two with the same key: pressed twice, it goes to the inner one
    tmux -L far set -t far prefix 'M-`'; press w 'M-`'; press w p; sleep 0.3; press w 'M-`'; press w 'M-`'; press w c; until_true '[ "$(count far)" = 3 ]'; [ "$(count here)" = 2 ] || die "the key pressed twice stayed here"
}

case_prefix_follows_how_you_come() {
    set_up; tmux -f ~/.config/tmux/tmux.conf new-session -d -s Home; look() { echo "$(tmux show -Av -t Home prefix) $(tmux show -Av -t Home status-position)"; }
    window far env -u TMUX -u TMUX_PANE SSH_CONNECTION=1.2.3.4 TERM=tmux-256color tmux attach; until_true '[ "$(look)" = "C-b bottom" ]'; driver kill-session -t far; until_true '[ "$(clients Home)" = 0 ]'
    window here env -u TMUX -u TMUX_PANE -u SSH_CONNECTION TERM=tmux-256color tmux attach; until_true '[ "$(look)" = "M-\` top" ]'
}

# DOT-21.4: only the highlighted session ends, and one that is not running ends nothing
case_end_a_session() {
    command -v sesh >/dev/null || skip "sesh is not installed"
    set_up; mkdir -p ~/.dotfiles-private; for name in Home dotfiles-private other; do tmux -f ~/.config/tmux/tmux.conf new-session -d -s $name; done
    window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux attach -t Home; until_shows w Home
    # Enter goes to the highlighted one
    press w 'M-`'; press w s; until_shows w 'dotfiles-private'; types w private; sleep 0.5; press w Enter; until_true '[ -n "$(tmux list-clients -t =dotfiles-private)" ]'
    press w 'M-`'; press w s; until_shows w 'dotfiles-private'; types w other; sleep 0.5; press w C-d; until_shows w 'kill this'; press w n; sleep 0.3; [ "$(sessions)" = 'Home dotfiles-private other ' ] || die "it did not ask: $(sessions)"
    press w C-d; until_shows w 'kill this'; press w y; until_true '[ "$(sessions)" = "Home dotfiles-private " ]'
}
case_end_a_session_on_the_old_layout() {
    command -v sesh >/dev/null || skip "sesh is not installed"
    mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; mkdir -p ~/.dotfiles-private
    for name in Home dotfiles-private; do tmux -f ~/.config/tmux/tmux.conf new-session -d -s $name; done
    window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux attach -t Home; until_shows w Home
    # The entry "dotfiles" is not running, and its name starts that of a session that is
    press w 'M-`'; press w s; until_shows w '^t tmux'; press w C-g; sleep 0.5; types w "dotfiles !private"; sleep 0.5; press w C-d; sleep 0.7; [ "$(sessions)" = 'Home dotfiles-private ' ] || die "the wrong session ended: $(sessions)"
    press w C-t; sleep 0.5; press w C-u; types w private; sleep 0.5; press w C-d; until_true '[ "$(sessions)" = "Home " ]'
}

# DOT-21.5: each window has its own session, or all share one
terminal() { window "$1" env -u TMUX -u TMUX_PANE TERM=alacritty "${@:2}" zsh -i; }
how_many() { tmux list-sessions 2>/dev/null | wc -l; }
clients() { tmux list-clients -t "=$1" 2>/dev/null | wc -l; }
case_a_session_for_each_window() {
    set_up; terminal one; until_true '[ "$(clients Home)" = 1 ]'; terminal two; until_true '[ "$(how_many)" = 2 ]'
    # Closed from outside, or left with exit: only its own session ends
    prompt two; driver kill-session -t two; until_true '[ "$(sessions)" = "Home " ]'
    terminal three; until_true '[ "$(how_many)" = 2 ]'; prompt three; sleep 0.5; press three 'exit' Enter
    until_true '! driver has-session -t three 2>/dev/null'; until_true '[ "$(sessions)" = "Home " ]'; [ "$(clients Home)" = 1 ] || die "the window went on to Home"
    # Gone to another session: its own ends, and the window can still close
    terminal four; until_true '[ "$(how_many)" = 2 ]'; prompt four; tmux switch-client -c "$(tmux list-clients -F '#{client_name} #{session_name}' | sed -n 's/ window-.*//p')" -t =Home; until_true '[ "$(sessions)" = "Home " ]'
    driver kill-session -t one; driver kill-session -t four; until_true '[ "$(clients Home)" = 0 ]'; terminal again; until_true '[ "$(clients Home)" = 1 ]'; [ "$(sessions)" = 'Home ' ] || die "Home was not opened again: $(sessions)"
}
case_windows_opened_at_once() { set_up; for name in a b c d; do terminal $name & done; wait; until_true '[ "$(how_many)" = 4 ]'; [ "$(clients Home)" = 1 ] || die "windows share Home"; }
# Work in a window's session outlives the window
outlives() { # what is typed, and what shows that it runs
    terminal one; until_true '[ "$(clients Home)" = 1 ]'; terminal two; until_true '[ "$(how_many)" = 2 ]'; prompt two
    press two "$1" Enter; until_true "$2"; eval "${3:-}"; driver kill-session -t two; sleep 1.2; [ "$(how_many)" = 2 ] || die "it ended with its window: $1"
}
case_a_script_outlives_its_window() { set_up; write /tmp/job '#!/bin/bash' 'touch /tmp/started' 'sleep 30; echo done'; chmod +x /tmp/job; outlives /tmp/job '[ -e /tmp/started ]'; }
case_a_background_job_outlives_its_window() { set_up; outlives 'sleep 31 &' 'pgrep -f "sleep 31" >/dev/null'; }
case_a_suspended_editor_outlives_its_window() { set_up; outlives 'nvim -u NONE /tmp/doc' 'pgrep nvim >/dev/null' 'until_shows two "0,0-1"; press two C-z; until_shows two suspended'; }
case_a_second_pane_outlives_its_window() { set_up; outlives 'tmux split-window "sleep 32"' 'pgrep -f "sleep 32" >/dev/null'; }
case_a_renamed_session_outlives_its_window() { set_up; outlives 'tmux rename-session "my work"' '[[ $(sessions) == *"my work"* ]]'; }
case_a_detached_session_outlives_its_window() { set_up; outlives true true 'press two "M-\`"; press two d; sleep 0.3'; }
case_one_session_for_all_windows() {
    set_up; write "$LOCAL/zsh-early.zsh" 'tmux_window=same'; terminal one; until_true '[ -n "$(tmux list-clients -t =Home 2>/dev/null)" ]'; terminal two; until_true '[ "$(tmux list-clients -t =Home | wc -l)" = 2 ]'; [ "$(sessions)" = 'Home ' ] || die "$(sessions)"
    write "$LOCAL/zsh-early.zsh" 'tmux_start=no'; terminal three; press three 'echo plain$((1+1))' Enter; until_shows three plain2; [ "$(sessions)" = 'Home ' ] || die "tmux started all the same"
}
case_yakuake_starts_tmux() { # known by its name, while Konsole and a shell inside a shell stay plain
    set_up; for name in yakuake konsole; do cp /usr/bin/bash /tmp/$name; done; tab() { window "$1" env -u TMUX -u TMUX_PANE TERM=xterm-256color "/tmp/$2" -c 'zsh -i; :'; }
    tab one yakuake; until_true '[ "$(clients Home)" = 1 ]'; tab two yakuake; until_true '[ "$(how_many)" = 2 ]'; tab three konsole; press three 'echo plain$((1+1))' Enter; until_shows three plain2; [ "$(how_many)" = 2 ] || die "Konsole started tmux"
    write "$LOCAL/zsh-early.zsh" 'tmux_start=no'; tab four yakuake; press four 'echo plain$((1+1)); zsh -i' Enter; until_shows four plain2; press four 'echo inner$((1+1))' Enter; until_shows four inner2; [ "$(how_many)" = 2 ] || die "it started all the same"
}
case_a_shell_when_tmux_fails() {
    set_up; fake tmux 'echo broken; exit 1'
    # shellcheck disable=SC2033 # as above
    driver() { /usr/bin/tmux -L driver -f /dev/null "$@"; }
    window one env -u TMUX -u TMUX_PANE TERM=alacritty zsh -i; press one 'echo still$((1+1))' Enter; until_shows one still2
}

# DOT-11.8, for the one key that broke it: a half-typed command is neither changed nor run
case_file_manager_key() {
    set_up; fake spf 'echo opened >> /tmp/spf'; window w env TERM=tmux-256color zsh -i; prompt w
    types w 'touch /tmp/ran'; press w C-_; until_true '[ -s /tmp/spf ]'; sleep 0.3; [ ! -e /tmp/ran ] || die "the half-typed command ran"
    types w '-later'; press w Enter; until_true '[ -e /tmp/ran-later ]'
}
