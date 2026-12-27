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

# DOT-21.1: one leader on every machine. It goes to the server, and pressed twice it stays here
ssh_to_far() { # a tmux in a pane that looks like it runs ssh, which is one more tmux with the same setup
    write /tmp/ssh.sh '#!/bin/bash' 'unset TMUX TMUX_PANE' 'export SSH_CONNECTION=1.2.3.4' 'exec -a ssh tmux -f ~/.config/tmux/tmux.conf -L far new-session -A -s "${1:-far}" "${2:-cat -v}"'; chmod +x /tmp/ssh.sh # gitleaks:allow, ssh is only the name of a program here
    window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf -L here new-session -s here /tmp/ssh.sh
    until_true 'tmux -L far has-session 2>/dev/null'; until_shows w 'keys → server'; sleep 0.5
}
count() { tmux -L "$1" list-windows -t "$1" | wc -l; }
counts() { until_true "[ \"\$(count here) \$(count far)\" = '$1' ]"; }
case_one_leader_over_ssh() {
    set_up; ssh_to_far; press w M-z; press w c; counts '1 2'; press w M-z; press w c; counts '1 3'
    # An arrow is more than one letter, and has to get there whole
    press w M-z; press w /; until_true '[ "$(tmux -L far list-panes | wc -l)" = 2 ]'; press w M-z; press w Left; until_true '[ "$(tmux -L far display -p "#{pane_index}")" = "$(tmux -L far show -gv pane-base-index)" ]'
    # By itself it leaves nothing over there
    until_true '[ "$(tmux -L far list-clients -F "#{client_key_table}")" = root ]'; press w M-z; sleep 0.3; [ "$(tmux -L far list-clients -F '#{client_key_table}')" = root ] || die "the server waits for a key"; press w M-z; until_shows w 'keys → here'
    press w M-z; press w c; counts '2 3'; press w M-z; press w p; until_shows w 'keys → here'; press w M-z; press w M-z; until_shows w 'keys → server'; press w M-z; press w c; counts '2 4'
}
case_leader_and_the_mouse() { # a click after the leader leaves nothing on the server, wherever it is
    set_up; ssh_to_far; for click in '10;5' '3;1' '75;1' '40;1' '145;1' '120;1'; do press w M-z; types w $'\e[<0;'"$click"'M'; types w $'\e[<0;'"$click"'m'; sleep 0.3; [ "$(tmux -L far list-clients -F '#{client_key_table}')" = root ] || die "the server waits for a key after a click at $click"; done
    press w M-z; press w c; counts '1 2'
}
case_a_server_behind_a_server() { # M-x changes sides on the one in between
    set_up; ssh_to_far; printf '#!/bin/bash\nunset TMUX TMUX_PANE\nexec -a ssh tmux -f ~/.config/tmux/tmux.conf -L last new-session -s last "cat -v"\n' > /tmp/ssh2.sh; chmod +x /tmp/ssh2.sh; tmux -L far new-window -t far /tmp/ssh2.sh; until_true 'tmux -L last has-session 2>/dev/null'; sleep 0.7 # gitleaks:allow, as above
    press w M-z; press w c; until_true '[ "$(count last)" = 2 ]'; press w M-z; press w M-x; until_shows w 'keys → here'; press w M-z; press w c; counts '1 3'; [ "$(count last)" = 2 ] || die "it went on to the last one"
}
case_leader_while_copying() { # one that copying uses too, here also over SSH
    set_up; write "$LOCAL/tmux.conf" 'set -g prefix C-b'; ssh_to_far; tmux -L here copy-mode -t here; until_shows w 'keys → here'; press w C-b; press w c; counts '2 1'
}
case_each_pane_has_its_own_side() {
    set_up; ssh_to_far; press w M-z; press w M-z; until_shows w 'keys → here'
    tmux -L here new-window -t here '/tmp/ssh.sh other'; until_shows w 'keys → server'; press w M-z; press w c; until_true '[ "$(tmux -L far list-windows -t other | wc -l)" = 2 ]'; [ "$(count here)" = 2 ] || die "it stayed here"
    press w M-z; press w M-z; until_shows w 'keys → here'; press w M-z; press w M-z; until_shows w 'keys → server'; tmux -L here previous-window -t here; until_shows w 'keys → here'
}
case_leader_without_ssh() { # nothing in the bar, and pressed twice the program gets it
    set_up; window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf new-session -s here 'cat -v'; until_shows w here; says_not "$(screen w)" 'keys →'
    press w M-z; press w M-z; until_shows w '^[z'; press w M-z; press w c; until_true '[ "$(tmux list-windows | wc -l)" = 2 ]'
}
case_the_second_leader_is_gone() { # also from a tmux that runs since there was one
    set_up; window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf new-session -s here 'cat -v'; until_shows w here; press w 'M-`'; until_shows w '^[`'; press w Enter
    tmux set -g @leader_too 'M-`' \; set -g @leader_was_too 'M-`'; for table in root prefix copy-mode copy-mode-vi; do tmux bind-key -T $table 'M-`' switch-client -T prefix; done; tmux source-file ~/.config/tmux/tmux.conf; until_true '! tmux list-keys | grep -q "M-\`"'; [ -z "$(tmux show -gqv @leader_was_too)" ] || die "it is still noted"; press w M-z; press w c; until_true '[ "$(tmux list-windows | wc -l)" = 2 ]'
}
case_another_leader() { # of this machine, and changed while tmux runs
    set_up; write "$LOCAL/tmux.conf" 'set -g prefix C-a'; window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf new-session -s here 'cat -v'; until_shows w here
    press w C-a; press w c; until_true '[ "$(tmux list-windows | wc -l)" = 2 ]'; press w C-a; press w p; press w M-z; press w 'M-`'; until_shows w '^[z^[`'
    # One that an older setup gave to this session does not stay
    tmux set-option -t here prefix C-b; rm "$LOCAL/tmux.conf"; tmux source-file ~/.config/tmux/tmux.conf; until_true '[ "$(tmux show -gv @leader)" = M-z ]'; sleep 0.5; press w C-a; until_shows w '^A'; press w M-z; press w c; until_true '[ "$(tmux list-windows | wc -l)" = 3 ]'
    # The old one can get a use of its own
    write "$LOCAL/tmux.conf" 'set -g prefix C-a' 'bind-key -n M-z new-window'; tmux source-file ~/.config/tmux/tmux.conf; until_true '[ "$(tmux show -gv @leader)" = C-a ]'; sleep 0.5; press w M-z; until_true '[ "$(tmux list-windows | wc -l)" = 4 ]'
}
case_bar_follows_how_you_come() { # and the line of a pane lies between it and the program, in each window
    set_up; tmux -f ~/.config/tmux/tmux.conf new-session -d -s Home; tmux new-window -d -t Home; look() { tmux show -Av -t Home status-position; }; line() { tmux show -wAv -t Home pane-border-status; }
    window far env -u TMUX -u TMUX_PANE SSH_CONNECTION=1.2.3.4 TERM=tmux-256color tmux attach; until_true '[ "$(look) $(line)" = "bottom bottom" ]'; [[ $(screen far | tail -n 2 | head -n 1) == ──* && $(screen far | head -n 1) != ──* ]] || die "$(screen far)"
    tmux next-window -t Home; until_true '[ "$(line)" = bottom ]'; tmux new-window -t Home; until_true '[ "$(line)" = bottom ]'
    driver kill-session -t far; until_true '[ "$(clients Home)" = 0 ]'
    window here env -u TMUX -u TMUX_PANE -u SSH_CONNECTION TERM=tmux-256color tmux attach; until_true '[ "$(look) $(line)" = "top top" ]'; tmux next-window -t Home; until_true '[ "$(line)" = top ]'
    # A machine that has turned the line off keeps it so
    driver kill-session -t here; until_true '[ "$(clients Home)" = 0 ]'; tmux set -g pane-border-status off; window far env -u TMUX -u TMUX_PANE SSH_CONNECTION=1.2.3.4 TERM=tmux-256color tmux attach; until_true '[ "$(look)" = bottom ]'; sleep 0.3; [ "$(line)" = off ] || die "the line is back: $(line)"
}

# DOT-21.4 and 6: the list of sessions
list_of() { # sessions with only a shell, and one called busy where something runs, with the list open in Home
    command -v sesh >/dev/null || skip "sesh is not installed"
    set_up; tmux -f ~/.config/tmux/tmux.conf new-session -d -s Home 'env -u ENV sh'; for name; do tmux new-session -d -s "$name" 'env -u ENV sh'; done; tmux new-session -d -s busy 'sleep 99'
    window w env -u TMUX -u TMUX_PANE TERM=tmux-256color PATH="$PATH" tmux attach -t Home; until_shows w Home; sleep 0.5; open_list
}
open_list() { press w M-z; press w s; until_shows w 'Ctrl-R rename'; until_shows w 'you are here'; settled w; }
close_list() { press w Escape; until_true '[[ $(screen w) != *"Ctrl-R rename"* ]]'; sleep 0.2; }
only() { press w C-u; types w "$1"; until_shows w "> $1"; settled w; }
are() { until_true "[ \"\$(sessions)\" = '$* ' ]"; }
where_am_i() { tmux list-clients -F '#{session_name}'; }
case_go_to_a_session() {
    list_of other; only other; press w Enter; until_true '[ "$(where_am_i)" = other ]'
    # The one from before comes first, so Enter goes back
    open_list; press w Enter; until_true '[ "$(where_am_i)" = Home ]'
}
case_rename_a_session() {
    list_of "it's (one), \$x"; only one; press w C-r; until_shows w 'New name for'; press w C-u; types w busy; press w Enter; until_shows w 'with that name already'; press w C-u; types w 'a:b'; press w Enter; until_shows w 'A name cannot'; press w C-u; press w Enter; until_shows w 'A name cannot'
    types w 'my "new" #{pid} #(touch /tmp/ran2) $(touch /tmp/ran) name'; press w Enter; are 'Home busy my "new" #{pid} #(touch /tmp/ran2) $(touch /tmp/ran) name'; until_shows w 'Renamed to'; until_shows w 'Ctrl-R rename'; sleep 0.3; [ ! -e /tmp/ran ] && [ ! -e /tmp/ran2 ] || die "it ran a name"
    # Back without a change, and then out
    only busy; press w F2; until_shows w 'New name for busy'; types w x; press w Escape; until_shows w 'Ctrl-R rename'; are 'Home busy my "new" #{pid} #(touch /tmp/ran2) $(touch /tmp/ran) name'; close_list
}
case_end_a_session() { # at once when only a shell waits in it, and else after a yes
    list_of other others; only 'other !others'; press w C-x; are Home busy others
    only busy; press w C-x; until_shows w 'Something still runs in busy'; press w Enter; until_shows w 'Ctrl-R rename'; are Home busy others; press w C-x; until_shows w 'Something still runs'; types w n; press w Enter; until_shows w 'Ctrl-R rename'; are Home busy others
    press w C-x; until_shows w 'Something still runs'; types w y; press w Enter; are Home others
    # The one you are in asks too, and what is not open cannot be ended
    only 'you here'; press w C-x; until_shows w 'You are in Home'; press w Escape; until_shows w 'Ctrl-R rename'; only 'scripts not'; press w C-x; until_shows w 'Only an open session'; are Home others
}
case_end_the_right_session() { # names that are one number, a space at the end, and one that is gone meanwhile
    list_of 07 7 'work ' work; only 7; press w C-x; until_shows w 'is ended'; gone=$(sessions); [[ $gone == '07 Home busy work work  ' || $gone == '7 Home busy work work  ' ]] || die "$gone"; says "$(screen w)" "$([[ $gone == 7* ]] && echo 07 || echo 7) is ended"
    only work; press w C-x; until_true '[ "$(tmux list-sessions -F "#{session_name}" | grep -c work)" = 1 ]'
    only work; press w C-r; until_shows w 'New name for'; tmux kill-session -t "$(tmux list-sessions -F '#{session_id} #{session_name}' | sed -n 's/ work.*//p')"; types w new; press w Enter; until_shows w 'That session is gone'; [[ $(sessions) == *'Home busy '* ]] || die "it renamed another: $(sessions)"
}
case_keys_of_the_list_wait() { # while a name is typed or a question is open
    list_of one two; only one; press w C-r; until_shows w 'New name for one'; press w C-a; types w x; press w C-e; types w y; press w C-x; press w Tab; press w C-n; press w Enter; are Home busy two xoney
    only busy; press w C-x; until_shows w 'Something still runs in busy'; press w Tab; press w C-e; types w yellow; press w Enter; until_shows w 'Ctrl-R rename'; are Home busy two xoney
}
case_folders_with_one_name() { # each gets a session of its own, and is there until it has one
    list_of; mkdir -p ~/a/docs ~/b/docs; close_list; for folder in a b; do open_list; press w BTab; until_shows w '.config/nvim'; only "$folder/docs"; until_shows w "󰉋  $folder/docs"; press w Enter; until_true '[ "$(tmux list-clients -F "#{session_path}")" = ~/'$folder'/docs ]'; sleep 0.5; done; are Home b/docs busy docs
    open_list; press w BTab; until_shows w '.config/nvim'; only a/docs; until_shows w '󰉋  a/docs'; press w Enter; until_true '[ "$(where_am_i)" = docs ]'
}
case_end_the_empty_sessions() { # neither this one, nor a busy, kept, or set up one
    list_of 1 2 kept config; tmux set-option -t =kept: @keep yes; press w C-e; until_shows w 'Nothing runs in'; says "$(screen w)" 'End 2?'; press w Enter; until_shows w 'Ctrl-R rename'; are 1 2 Home busy config kept
    # Named in full, also with no row in sight, and one that is in use by then stays
    types w zzz; until_shows w '0/'; press w C-e; until_shows w 'End 2?'; until_shows w 'These end'; until_shows w '● 1'; until_shows w '● 2'; tmux respawn-pane -k -t =2: 'sleep 99'; types w y; press w Enter; until_shows w 'Not ended'; are 2 Home busy config kept; tmux kill-session -t =2; until_shows w 'Ctrl-R rename'; press w C-e; until_shows w 'No other session is empty'
}
case_make_a_session() { # with a name that nothing has, or with Ctrl-N, in the folder of the pane
    list_of; mkdir /tmp/here; close_list; press w 'cd /tmp/here' Enter; sleep 0.3; open_list; types w 'brand new'; until_shows w '0/'; press w Enter; until_shows w 'Nothing has that name'; are Home busy; press w Enter; until_true '[ "$(where_am_i)" = "brand new" ]'; [ "$(tmux display -p -t '=brand new:' '#{pane_current_path}')" = /tmp/here ] || die "in another folder"
    sleep 0.5; open_list; press w C-n; until_shows w 'New session: '; types w busy; press w Enter; until_true '[ "$(where_am_i)" = busy ]'; are Home 'brand new' busy
}
case_rows_of_the_list() { # Tab goes through what is shown
    list_of; mkdir -p ~/deep/er/folder; until_shows w 'not open'; press w Tab; until_true '[[ $(screen w) != *"not open"* ]]'; until_shows w busy; press w BTab; until_shows w 'not open'; press w BTab; until_shows w '.config/nvim'; only 'er/folder'; until_shows w 'deep/er/folder'; press w Enter; until_true '[ "$(where_am_i)" = folder ]'
}
case_list_without_fzf() { # sesh has a list of its own
    list_of; close_list; most_programs fzf; tmux set-environment -g PATH /most; press w M-z; press w s; until_shows w 'dotfiles-private'; says_not "$(screen w)" 'Ctrl-R rename'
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
case_a_detached_session_outlives_its_window() { set_up; outlives true true 'press two M-z; press two d; sleep 0.3'; }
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
