#!/bin/bash
# The cases of run.sh, which runs each one in a sandbox. /new is this repo as it is now, and
# /old the last version before the new layout.
set -u
UP=/tmp/up.git
WORK=/tmp/work
DOTFILES=$HOME/.dotfiles
LOCAL=$HOME/.config/dotfiles/local
export GIT_CONFIG_GLOBAL=/tmp/gitconfig
git config --global user.name test
git config --global user.email test@example.com
git config --global init.defaultBranch master

die() { echo "NOT MET: $*"; exit 1; }
skip() { echo "$*"; exit 77; }
says() { [[ $1 == *"$2"* ]] || die "expected '$2' in:"$'\n'"$1"; }
says_not() { [[ $1 != *"$2"* ]] || die "did not expect '$2' in:"$'\n'"$1"; }
write() { mkdir -p "$(dirname "$1")"; printf '%s\n' "${@:2}" > "$1"; }
clean() { local s; s=$(git -C "$DOTFILES" status --porcelain --untracked-files=all); [ -z "$s" ] || die "git sees: $s"; }
picture() { find "$HOME" -path "$DOTFILES/.git" -prune -o -printf '%p %y %l %m %T@ ' -exec sh -c '[ -f "$1" ] && md5sum < "$1" || echo' _ {} \; | sort; }

publish() { # a new shared version, from a folder
    [ -d $WORK/.git ] || { git init -q --bare $UP; git clone -q $UP $WORK 2>/dev/null; }
    find $WORK -mindepth 1 -maxdepth 1 ! -name .git -exec rm -rf {} +
    cp -a "$1"/. $WORK/
    commit "$2"
}
commit() { git -C $WORK add -A -f; git -C $WORK commit -qm "$1"; git -C $WORK push -q origin HEAD:master; }

apply() { # what dots apply will do in CH-03, without its questions
    chezmoi --source "$DOTFILES" --config "$HOME/.config/dotfiles/chezmoi.toml" \
        --persistent-state "$HOME/.local/state/dotfiles/chezmoi.db" --force apply "$@"
}
set_up() { # a machine on the new layout, with everything in place
    publish /new one
    git clone -q $UP "$DOTFILES"
    write "$HOME/.config/dotfiles/chezmoi.toml" '[data]'
    mkdir -p "$HOME/.local/state/dotfiles"
    apply || die "chezmoi could not put the setup in place"
}
dots() { "$DOTFILES/bin/dots" "$@"; }

# DOT-01.5
case_nothing_differs() { set_up; says "$(dots status)" "Nothing differs"; }

# DOT-01.1, DOT-01.2: each kind is named, and the change can be seen
case_each_kind() {
    publish /new one; git clone -q $UP "$DOTFILES"
    write "$HOME/.config/dotfiles/chezmoi.toml" '[data]'; mkdir -p "$HOME/.local/state/dotfiles"
    write ~/.config/zsh/pieces/history.zsh 'mine from before'
    apply ~/.zshrc ~/.config/zsh/pieces/aliases.zsh ~/.bash_profile
    echo 'alias mine=1' >> ~/.zshrc; rm ~/.config/zsh/pieces/aliases.zsh
    echo '# newer' >> $WORK/home/dot_bash_profile; commit two; git -C "$DOTFILES" pull -q
    out=$(dots status)
    says "$out" $'Changed here:\n  .zshrc\n'
    says "$out" $'Deleted here:\n  .config/zsh/pieces/aliases.zsh\n'
    says "$out" $'Waiting from an update:\n  .bash_profile\n'
    says "$out" $'Here before set-up, and different:\n  .config/zsh/pieces/history.zsh\n'
    says "$out" $'Missing:\n'; says "$out" '  .config/tmux/tmux.conf'
    out=$(dots diff .zshrc); says "$out" '+alias mine=1'; says_not "$out" 'newer'
    says "$(dots diff "$HOME/.config/zsh/pieces/history.zsh")" '+mine from before'
    says "$(dots diff)" '+alias mine=1'
    out=$(dots diff .nothing 2>&1) && die "an unknown file was accepted"; says "$out" 'not a file of the shared setup'
}

# DOT-01.4: behind is told apart from a change made here
case_behind() {
    set_up; echo '# newer' >> $WORK/home/dot_zshrc; commit two
    out=$(dots status); says "$out" 'behind the shared setup by 1 change'; says_not "$out" 'Changed here'
    echo mine >> ~/.config/zsh/pieces/aliases.zsh
    out=$(dots status); says "$out" 'behind the shared setup by 1 change'; says "$out" $'Changed here:\n  .config/zsh/pieces/aliases.zsh'; says_not "$out" '  .zshrc'
    echo 'a note' >> $WORK/README.md; commit three; says "$(dots status)" 'by 1 change'
    rm -rf $UP; out=$(dots status); says "$out" 'Could not reach'; says "$out" '  .config/zsh/pieces/aliases.zsh'
}

# DOT-01.2: a change that is not in the text can be seen too
case_diff_shows_modes_and_links() {
    set_up; chmod 700 ~/.config/tmux/tmux.conf; cp ~/.zshrc ~/copy; ln -sf copy ~/.zshrc; ln -sf /nowhere ~/.bash_profile; rm ~/.config/nvim/init.lua
    out=$(dots diff); says "$out" '+ .config/tmux/tmux.conf has mode 700'; says "$out" '+ .zshrc is a link to copy'; says "$out" '+ .bash_profile is a link to /nowhere'; says "$out" '+ .config/nvim/init.lua is not on this machine'
    for _ in 1 2 3; do [ -z "$(dots diff 2>&1 >/dev/null)" ] || die "diff has something else to say: $(dots diff 2>&1 >/dev/null | head -3)"; sleep 0.3; done
    set -- "$(umask 022; dots status)" "$(umask 077; dots status)" "$(umask 002; dots status)"; [ "$1" = "$2" ] && [ "$1" = "$3" ] || die "status depends on the umask of the shell"
}

# One file that cannot be compared does not hide the others
case_in_the_way() {
    set_up; rm -r ~/.config/superfile/theme; echo x > ~/.config/superfile/theme; echo mine >> ~/.zshrc
    out=$(dots status 2>&1) || die "status failed: $out"; says "$out" $'In the way of a folder of the shared setup:\n  .config/superfile/theme\n'; says "$out" $'Changed here:\n  .zshrc'; says_not "$out" 'Cannot be read'
    says "$(dots diff)" '+mine'
    chmod 000 ~/.config/zsh/pieces/aliases.zsh; out=$(dots status 2>&1) || die "status failed: $out"; says "$out" $'Cannot be read, so not compared:\n  .config/zsh/pieces/aliases.zsh\n'; says "$out" $'Changed here:\n  .zshrc'
}

# The data model: losing chezmoi's record is safe
case_record_lost() {
    set_up; record=~/.local/state/dotfiles/chezmoi.db; : > $record; says "$(dots status)" 'Nothing differs'
    head -c 9000 /dev/urandom > $record; out=$(dots status 2>&1) && die "a damaged record was accepted"; says "$out" 'moved away safely'
    write ~/.config/dotfiles/chezmoi.toml '[data' ; rm $record; out=$(dots status 2>&1) && die "a broken config was accepted"; says "$out" 'chezmoi.toml'
}

# Work in the repo that is not shared yet is not mistaken for an update
case_unshared_work() { set_up; echo '# wip' >> "$DOTFILES/home/dot_zshrc"; says "$(dots status)" 'not shared yet'; git -C "$DOTFILES" commit -qam wip; says "$(dots status)" 'not shared yet'; }

# DOT-01.6
case_looking_changes_nothing() {
    set_up; echo mine >> ~/.zshrc; before=$(picture); dots status >/dev/null; dots diff >/dev/null; [ "$before" = "$(picture)" ] || die "status or diff changed a file"
    rm -rf ~/.local/state/dotfiles ~/.config/dotfiles; before=$(picture); dots status >/dev/null; dots diff >/dev/null; [ "$before" = "$(picture)" ] || die "it changed a file on a machine that is not set up"
}

# DOT-01.3, DOT-02.2, DOT-02.3, DOT-02.6
case_local_settings_are_kept() {
    set_up
    write "$LOCAL/tmux.conf" '# The outer session has the usual key' 'set -g prefix C-b'
    out=$(dots status); says "$out" $'on purpose, in ~/.config/dotfiles/local:\n  tmux.conf\n      The outer session has the usual key\n'
    says "$out" 'Nothing differs'; clean
    echo '# newer' >> $WORK/home/dot_config/tmux/tmux.conf; commit two; git -C "$DOTFILES" pull -q; apply
    # Notes are shown, values never are: not even an old one behind a #
    write "$LOCAL/zsh.zsh" '# Only this machine has it' 'export TOKEN=hunter1' '# export TOKEN=hunter2' '#TOKEN = hunter3'; write "$LOCAL/nvim.lua" '-- Bigger text' 'vim.g.x = 1'; head -c 2000 /dev/urandom > "$LOCAL/odd"
    mkdir ~/private; write ~/private/env '# Kept elsewhere' 'A=1'; ln -s ~/private/env "$LOCAL/environment.conf"
    out=$(dots status); says "$out" 'Only this machine has it'; says "$out" 'Bigger text'; says "$out" 'Kept elsewhere'; says_not "$out" hunter; printf '%s' "$out" | grep -q $'[\001-\010\033]' && die "raw bytes were printed"
    grep -q 'prefix C-b' "$LOCAL/tmux.conf" || die "an update changed a local setting"; clean
}

# DOT-02.5: a shared file can be left out here
case_leave_out() {
    publish /new one; git clone -q $UP "$DOTFILES"; mkdir -p ~/.local/state/dotfiles; write ~/.config/dotfiles/chezmoi.toml '[data]'
    write "$LOCAL/leave-out" '# No screen here, so no password window' '.config/environment.d/*_askpass.conf'
    apply; [ ! -e ~/.config/environment.d/ssh_askpass.conf ] || die "the file was not left out"
    out=$(dots status); says "$out" 'No screen here'; says "$out" 'Nothing differs'
}

# DOT-02.1, DOT-02.4: the local value wins, and nothing breaks without one
case_shell() {
    set_up
    write "$LOCAL/zsh-early.zsh" 'ZSH_THEME=mine'; write "$LOCAL/zsh.zsh" 'alias ll="echo mine"' 'export PAGER=less'
    says "$(zsh -i -c 'echo $ZSH_THEME $PAGER; alias ll' 2>&1)" $'mine less\nll=\'echo mine\''
}
# The shell files moved and got plain names: the shell itself must be the same as before
case_shell_same_as_before() {
    ask='alias; print $HISTFILE $HISTSIZE $SAVEHIST; setopt; bindkey; print $FZF_DEFAULT_OPTS $EDITOR; zstyle -L'
    publish /new one; mkdir /tmp/was; cp /old/.*.zsh /old/.zshrc ~/
    zsh -i -c true >/dev/null 2>&1; zsh -i -c "$ask" > /tmp/was/shell 2>&1
    find ~ -maxdepth 1 -name '.*zsh*' -type f -exec mv {} /tmp/was/ \;
    git clone -q $UP "$DOTFILES"; mkdir -p ~/.local/state/dotfiles; write ~/.config/dotfiles/chezmoi.toml '[data]'; apply
    # The keys CH-02 changed on purpose: Ctrl-R, Ctrl-H, and Ctrl-/
    keys='^"\^(R|H|_)" '
    zsh -i -c "$ask" 2>&1 | grep -vE "$keys|self-insert" | diff <(grep -vE "$keys|self-insert" /tmp/was/shell) - || die "the shell is not the same as before"
    grep -q 'alias\|^ll=' /tmp/was/shell || die "the comparison is empty"
    says "$(zsh -i -c 'complete -p az' 2>&1)" az
}
case_tmux() {
    set_up
    # A server of its own each time, since one that is stopping still takes the next session
    look() { tmux -L "$1" -f ~/.config/tmux/tmux.conf new-session -d 2>/tmp/err || die "$(cat /tmp/err)"; tmux -L "$1" show -gv prefix; tmux -L "$1" show -gv status-position; tmux -L "$1" kill-server; }
    says "$(look without)" $'M-`\ntop'
    write "$LOCAL/tmux.conf" 'set -g prefix C-b' 'set -g status-position bottom'
    says "$(look with)" $'C-b\nbottom'
}
case_session_list() {
    command -v sesh >/dev/null || skip "sesh is not installed"
    set_up; out=$(sesh list -c 2>&1) || die "sesh fails without local sessions: $out"; says "$out" Home
    write "$LOCAL/sesh.toml" '[[session]]' 'name = "only here"' 'path = "~"'; says "$(sesh list -c 2>&1)" 'only here'
    apply; says "$(cat "$LOCAL/sesh.toml")" 'only here'
}
case_session_variables() {
    generator=/usr/lib/systemd/user-environment-generators/30-systemd-environment-d-generator; [ -x $generator ] || skip "no systemd"
    set_up; out=$($generator 2>&1); says "$out" 'SSH_ASKPASS_REQUIRE=prefer'; says_not "$out" 'ailed'
    write "$LOCAL/environment.conf" 'SSH_ASKPASS_REQUIRE=never' 'ONLY_HERE=1'
    out=$($generator 2>&1); says "$out" 'SSH_ASKPASS_REQUIRE=never'; says "$out" 'ONLY_HERE=1'
}
case_terminal() {
    { command -v alacritty && command -v Xvfb; } >/dev/null || skip "alacritty or Xvfb is not installed"
    set_up
    # A value in the main file would win over the local settings
    [ "$(grep -cvE '^(#|\[general\]|import = )' ~/.config/alacritty/alacritty.toml)" = 0 ] || die "alacritty.toml does more than import"
    mkdir -m 700 /tmp/run; mkdir -m 1777 /tmp/.X11-unix
    # Drawn in software, whatever graphics card this computer has
    export LIBGL_ALWAYS_SOFTWARE=1 __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json XDG_RUNTIME_DIR=/tmp/run DISPLAY=:9
    Xvfb :9 -screen 0 800x600x24 -extension GLX >/tmp/screen 2>&1 &
    for _ in $(seq 40); do [ -e /tmp/.X11-unix/X9 ] && break; sleep 0.1; done
    # shellcheck disable=SC2088 # the text itself, not a path to expand
    [ "$(sed -n 's/^import = .*, "\(.*\)"\]$/\1/p' ~/.config/alacritty/alacritty.toml)" = '~/.config/dotfiles/local/alacritty.toml' ] || die "the local settings are not read last"
    look() { timeout 8 alacritty -vv --print-events -e sh -c 'sleep 1' 2>&1; }
    out=$(look); says "$out" 'shared.toml'; says_not "$out" 'Unused config'; says_not "$out" '[ERROR]'
    write "$LOCAL/alacritty.toml" '[window]' 'opacity = 1.0' 'nonsense = 1'
    out=$(look); says "$out" 'local/alacritty.toml'; says "$out" 'nonsense'
}
case_editor() {
    [ -d /plugins/lazy ] || skip "the editor's add-ons are not on this computer"
    set_up; mkdir -p ~/.local/share; cp -R /plugins ~/.local/share/nvim
    # The versions in the lock file are the ones to try, not whatever this computer has
    git config --global safe.directory '*'
    while read -r name commit; do
        folder=~/.local/share/nvim/lazy/$name
        [ "$(git -C "$folder" rev-parse HEAD 2>/dev/null)" = "$commit" ] || git -C "$folder" checkout -q "$commit" 2>/dev/null || skip "$name is not here in its locked version"
    done < <(jq -r 'to_entries[] | "\(.key) \(.value.commit)"' ~/.config/nvim/lazy-lock.json)
    out=$(nvim --headless '+lua print("theme=" .. tostring(vim.g.colors_name))' +qa 2>&1); says "$out" 'theme=catppuccin'; says_not "$out" 'Error'; says_not "$out" 'E5'
    write "$LOCAL/nvim.lua" 'vim.opt.number = false' 'vim.g.only_here = 1'
    says "$(nvim --headless '+lua print("here=" .. tostring(vim.g.only_here) .. tostring(vim.o.number))' +qa 2>&1)" 'here=1false'
}

# A person at a terminal: a window of a tmux that only this test uses, which types and reads
# shellcheck disable=SC2033 # the case that fakes tmux gives driver the real one
driver() { tmux -L driver -f /dev/null "$@"; }
window() { driver new-session -d -s "$1" -x 150 -y 40 "${@:2}" || die "no window"; driver set -s set-clipboard on; }
press() { driver send-keys -t "$1" "${@:2}"; }
types() { driver send-keys -t "$1" -l -- "$2"; }
prompt() { local _; for _ in $(seq 40); do types "$1" 'echo $((40+2))ok'; press "$1" Enter; sleep 0.25; [[ $(screen "$1") != *42ok* ]] || return 0; done; die "no prompt in $1:"$'\n'"$(screen "$1")"; } # the shell reads keys now
screen() { driver capture-pane -p -t "$1"; }
until_shows() { local _; for _ in $(seq 150); do [[ $(screen "$1") == *"$2"* ]] && return; sleep 0.1; done; die "'$2' never showed in $1:"$'\n'"$(screen "$1")"; }
until_true() { local _; for _ in $(seq 150); do eval "$1" && return; sleep 0.1; done; die "never came true: $1"; }
sessions() { tmux list-sessions -F '#{session_name}' 2>/dev/null | sort | tr '\n' ' '; }
# Programs that record what they were given, in place of the real ones
fake() { mkdir -p /tmp/fake; printf '#!/bin/sh\n%s\n' "$2" > "/tmp/fake/$1"; chmod +x "/tmp/fake/$1"; export PATH=/tmp/fake:/usr/bin; }
shell_add_ons() { [ -d /oh-my-zsh ] || skip "the shell's add-ons are not on this computer"; cp -R /oh-my-zsh ~/.oh-my-zsh; write "$LOCAL/zsh-early.zsh" "zstyle ':omz:update' mode disabled"; }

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
case_search_history_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; shell_add_ons; search_history; }

# DOT-21.3
case_copy_in_tmux() {
    set_up; window w env -u TMUX -u TMUX_PANE TERM=tmux-256color tmux -f ~/.config/tmux/tmux.conf new-session -s inside 'echo copythisword; exec sleep 99'
    until_shows w copythisword; tmux copy-mode -t inside; tmux send-keys -t inside -X history-top; tmux send-keys -t inside -X select-word; tmux send-keys -t inside -X copy-selection-and-cancel
    until_true '[ "$(driver show-buffer 2>/dev/null)" = copythisword ]'
    driver set-buffer nothing; tmux set-option -g default-terminal tmux-256color; printf 'from a pipe' | tmux load-buffer -w -; until_true '[ "$(driver show-buffer 2>/dev/null)" = "from a pipe" ]'
}
case_copy_in_the_editor() {
    [ -d /plugins/lazy ] || skip "the editor's add-ons are not on this computer"
    set_up; mkdir -p ~/.local/share; cp -R /plugins ~/.local/share/nvim; fake wl-copy 'cat > /tmp/copied'; fake wl-paste 'cat /tmp/copied'; write /tmp/text 'copy this line'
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
    terminal three; until_true '[ "$(how_many)" = 2 ]'; prompt three; press three 'exit' Enter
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
    tmux kill-server; driver kill-server; sleep 0.3
}
case_running_work_outlives_its_window() {
    set_up; write /tmp/job '#!/bin/bash' 'touch /tmp/started' 'sleep 30; echo done'; chmod +x /tmp/job
    outlives /tmp/job '[ -e /tmp/started ]'
    outlives 'sleep 31 &' 'pgrep -f "sleep 31" >/dev/null'
    outlives 'nvim -u NONE /tmp/doc' 'pgrep nvim >/dev/null' 'press two C-z; until_shows two suspended'
    outlives 'tmux split-window "sleep 32"' 'pgrep -f "sleep 32" >/dev/null'
    outlives 'tmux rename-session "my work"' '[[ $(sessions) == *"my work"* ]]'
    outlives true true 'press two "M-\`"; press two d; sleep 0.3'
}
case_one_session_for_all_windows() {
    set_up; write "$LOCAL/zsh-early.zsh" 'tmux_window=same'; terminal one; until_true '[ -n "$(tmux list-clients -t =Home 2>/dev/null)" ]'; terminal two; until_true '[ "$(tmux list-clients -t =Home | wc -l)" = 2 ]'; [ "$(sessions)" = 'Home ' ] || die "$(sessions)"
    write "$LOCAL/zsh-early.zsh" 'tmux_start=no'; terminal three; press three 'echo plain$((1+1))' Enter; until_shows three plain2; [ "$(sessions)" = 'Home ' ] || die "tmux started all the same"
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

# Machines in use are linked to the old layout: this version must not change them
old_machine() {
    publish /old old; git clone -q $UP "$DOTFILES"; (cd "$DOTFILES" && stow .) || die "stow failed"
}
sync() { (cd /tmp && bash "$DOTFILES/sync-dotfiles.sh" > /tmp/sync 2>&1) || die "the sync failed: $(cat /tmp/sync)"; }
links() { find "$HOME" -path "$DOTFILES" -prune -o -type l -printf '%p -> %l\n' | sort; }
# Old files that got a fix since, because no machine in use has an edit of its own in them
FIXED='/\.fzf\.conf\.zsh$|/\.hist\.conf\.zsh$|/\.config/tmux/sesh-list\.sh$'
contents() { find -L "$HOME" -path "$DOTFILES" -prune -o -type f -print0 | sort -z | xargs -0 md5sum | grep -vE "$FIXED"; }
stays() { links > /tmp/l1; contents > /tmp/c1; publish /new new; sync; sync; links | diff /tmp/l1 - || die "links changed"; contents | diff /tmp/c1 - || die "files changed"; }
case_old_layout_stays() { mkdir -p ~/.config ~/.local/share; old_machine; stays; clean; }
case_old_layout_linked_folders() {
    old_machine; [ -L ~/.config ] || die "stow did not link the whole folder"; stays
    write "$LOCAL/zsh.zsh" 'export SECRET=1'; clean
    says "$(dots status)" 'really inside a git checkout'
}
case_old_layout_with_edits() {
    mkdir -p ~/.config ~/.local/share; old_machine; echo 'alias mine=1' >> "$DOTFILES/.zshrc"; stays
    out=$(dots status); says "$out" $'Changed here:\n  .zshrc\n\n'; says_not "$out" '  scripts'
    says "$(dots diff .zshrc)" '+alias mine=1'
    git -C "$DOTFILES" commit -qam 'mine, never shared'; says "$(dots status)" $'Changed here:\n  .zshrc\n\n'
    out=$(dots diff 2>&1) || die "diff failed: $out"; says "$out" '+alias mine=1'; says_not "$out" 'No such file'; says_not "$out" 'here/.config/tmux'
}

case_old_layout_elsewhere() { # the checkout may be anywhere in the home folder
    DOTFILES=~/elsewhere/repo; mkdir -p ~/.config ~/.local/share; publish /old old; git clone -q $UP "$DOTFILES"; (cd "$DOTFILES" && stow -t ~ .)
    echo 'alias mine=1' >> "$DOTFILES/.zshrc"; publish /new new; git -C "$DOTFILES" pull -q
    out=$(dots status); says "$out" $'Changed here:\n  .zshrc\n\n'; says_not "$out" 'Here before'
}

# The old files and their new copies: neither may fall behind the other
case_copies_match() {
    publish /new one; git clone -q $UP "$DOTFILES"
    while IFS=$'\t' read -r sum path why; do [ -n "$why" ] || die "$path has no reason in old-layout.txt"; echo "$sum  $path"; done < <(grep -v '^#' /tests/old-layout.txt) > /tmp/known
    # A file that only moved must still be the same as its old one
    while IFS=$'\t' read -r _ path why; do
        [[ $why != "moved to "* ]] || cmp -s "$DOTFILES/$path" "$DOTFILES/home/dot_config/${why#*.config/}" || echo "$path"
    done < <(grep -v '^#' /tests/old-layout.txt) > /tmp/moved
    [ ! -s /tmp/moved ] || die "not the same as the file it moved to: $(cat /tmp/moved)"
    git -C "$DOTFILES" ls-files | grep -vE '^(docs|home|bin|tests|system|scripts|\.workflow|\.claude)/|^(AGENTS|CLAUDE|README)\.md$|^(package\.json|pnpm-lock\.yaml|sync-dotfiles\.sh)$|^\.(git|stow|chezmoi)[a-z-]*$' > /tmp/files
    [ "$(wc -l < /tmp/files)" -gt 50 ] || die "too few old files found"
    while IFS= read -r file; do
        chezmoi --source "$DOTFILES" --persistent-state /tmp/s.db cat "$HOME/$file" 2>/dev/null | cmp -s - "$DOTFILES/$file" && continue
        (cd "$DOTFILES" && sha256sum "$file") | grep -qxFf /tmp/known || echo "$file"
    done < /tmp/files > /tmp/drift
    [ ! -s /tmp/drift ] || die "changed since the copy in home/ was made; change both, or give the reason in tests/dots/old-layout.txt: $(cat /tmp/drift)"
}

# The data model: local settings are the owner's alone
case_private_folder() {
    set_up; [ "$(stat -c %a ~/.config/dotfiles)" = 700 ] || die "others can read the folder of local settings"
    [ "$(stat -c %a "$LOCAL/sesh.toml")" = 600 ] || die "others can read a local settings file"; says_not "$(dots status)" Careful
    chmod 755 ~/.config/dotfiles; says "$(dots status)" 'chmod 700 ~/.config/dotfiles'
}

# The threat model: nothing in home/ may run by itself when the setup is put in place
case_nothing_runs() {
    find /new/home \( -name 'run_*' -o -name 'modify_*' -o -name '.chezmoiscripts' -o -name '.chezmoiexternal*' -o -name '.chezmoi.*' \) -print > /tmp/runs
    find /new/home \( -name '*.tmpl' -o -name '.chezmoi*' -o -path '*/.chezmoitemplates/*' \) -type f -exec grep -lwE 'output|outputList|hooks' {} + >> /tmp/runs; [ ! -s /tmp/runs ] || die "would run on every machine: $(cat /tmp/runs)"
}

# A link that leads to the same place is the same, and one that does not is shown
case_links() {
    set_up; ln -sfn .dotfiles/scripts ~/scripts; says "$(dots status)" 'Nothing differs'
    ln -sfn /tmp ~/scripts; says "$(dots status)" '  scripts'; says "$(dots diff scripts)" '+ scripts is a link to /tmp'
}

# The budget in docs/dotfiles/hot-paths.md: 1 s, network aside, when every file differs
quick() { local start took; start=$(date +%s%N); dots status > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "$1: $took ms"; [ $took -lt 1000 ] || die "$1 took $took ms"; }
case_status_is_quick() {
    set_up; quick "nothing differs"
    find $WORK/home -type f ! -name '.*' ! -name '*.json' ! -name '*empty*' ! -name 'symlink_*' -exec sh -c 'echo "# newer" >> "$1"' _ {} \;
    commit two; git -C "$DOTFILES" pull -q; quick "every file waits"; [ "$(grep -c '^  ' /tmp/out)" -gt 50 ] || die "too few files waited"
}
case_status_is_quick_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; quick "every file is linked"; [ "$(grep -c '^  ' /tmp/out)" -gt 5 ] || die "too few files were linked"; }

"$1"
