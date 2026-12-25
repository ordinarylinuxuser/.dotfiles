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

apply() { # chezmoi on its own: a quick way to a home with everything in place, for the cases about looking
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
    out=$(dots diff .zshrc); says "$out" '- alias mine=1'; says_not "$out" 'newer'
    says "$(dots diff "$HOME/.config/zsh/pieces/history.zsh")" '- mine from before'
    says "$(dots diff)" '- alias mine=1'
    out=$(dots diff .nothing 2>&1) && die "an unknown file was accepted"; says "$out" 'not a file of the shared setup'
}

# DOT-06.3: + is what the shared one would bring, as git and chezmoi have it, in colour too
case_odd_names_in_a_difference() {
    new_machine server; ln -s $'x\n+ export EVIL=1\n── .bashrc' ~/.zshrc; mkfifo ~/.bash_profile; mkdir -p ~/scripts; touch ~/scripts/$'n\n+ fake'
    out=$(dots diff .zshrc; dots diff scripts; timeout 9 "$DOTFILES/bin/dots" diff .bash_profile); says "$out" '- yours is a link to x?+ export EVIL=1?── .bashrc'; says "$out" '-   n?+ fake'; says "$out" '- yours is a pipe'
}
case_a_difference_reads_well() {
    new_machine server; printf 'one\nmine\n--- three\n' > ~/.zshrc; printf 'a\0b' > ~/.bash_profile; printf 'one\nshared\n--- three\n' > $WORK/home/dot_zshrc; commit short; git -C "$DOTFILES" pull -q
    out=$(dots diff .zshrc); says "$out" $'── .zshrc\n  Lines that would come: 1. Lines that would go: 1.\n\n  from line 1:\n  one\n- mine\n+ shared\n  --- three'; says_not "$out" $'\e'
    says "$(dots diff .bash_profile)" 'It is not text'
    choose '"shell"'; asks w apply; answer w '.bash_profile was here' k; answer w '.zshrc was here' d; until_shows w '+ shared'; out=$(driver capture-pane -p -e -t w); [[ $out == *$'\e[32m+ shared'* && $out == *$'\e[31m- mine'* ]] || die "no colour: $out"
    printf 'say \e[2Jhidden \xc2\x9b2J\n' > ~/.zshrc; says "$(dots diff .zshrc)" 'hidden ?2J'; driver kill-server; sleep 0.3; asks w apply; answer w '.bash_profile was here' k; answer w '.zshrc was here' d; until_shows w 'say ?[2Jhidden'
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
    out=$(dots diff); says "$out" $'── .config/tmux/tmux.conf\n- yours has mode 700'; says "$out" $'── .zshrc\n- yours is a link to copy'; says "$out" $'── .bash_profile\n- yours is a link to /nowhere'; says "$out" $'── .config/nvim/init.lua\n  It is not on this machine'
    for _ in 1 2 3; do [ -z "$(dots diff 2>&1 >/dev/null)" ] || die "diff has something else to say: $(dots diff 2>&1 >/dev/null | head -3)"; sleep 0.3; done
    set -- "$(umask 022; dots status)" "$(umask 077; dots status)" "$(umask 002; dots status)"; [ "$1" = "$2" ] && [ "$1" = "$3" ] || die "status depends on the umask of the shell"
}

# One file that cannot be compared does not hide the others
case_in_the_way() {
    set_up; rm -r ~/.config/superfile/theme; echo x > ~/.config/superfile/theme; echo mine >> ~/.zshrc
    out=$(dots status 2>&1) || die "status failed: $out"; says "$out" $'In the way of a folder of the shared setup:\n  .config/superfile/theme\n'; says "$out" $'Changed here:\n  .zshrc'; says_not "$out" 'Cannot be read'
    says "$(dots diff)" '- mine'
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
prompt() { # the shell reads keys now, and has done all that was typed while it started
    local _
    for _ in $(seq 40); do
        types "$1" 'echo $((40+2))ok'; press "$1" Enter; sleep 0.25
        [[ $(screen "$1") != *42ok* ]] || { types "$1" 'echo $((40+3))ok'; press "$1" Enter; until_shows "$1" 43ok; sleep 0.2; return 0; }
    done
    die "no prompt in $1:"$'\n'"$(screen "$1")"
}
screen() { driver capture-pane -p -t "$1"; }
until_shows() { local _; for _ in $(seq 150); do [[ $(screen "$1") == *"$2"* ]] && return; sleep 0.1; done; die "'$2' never showed in $1:"$'\n'"$(screen "$1")"; }
said() { driver capture-pane -p -S - -t "$1"; } # all of it, also what scrolled away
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

# The menu and the six steps, answered as a person would, in a window (DOT-05, DOT-06)
machine() { # how the guesses see this one: a kind, with or without a screen
    mkdir -p /tmp/system/sys/class/dmi/id /tmp/system/usr/share; echo 3 > /tmp/system/sys/class/dmi/id/chassis_type; rm -f /tmp/system/usr/share/wayland-sessions/x.desktop
    [ "$1" != laptop ] || echo 10 > /tmp/system/sys/class/dmi/id/chassis_type
    [ "$1" = vm ] && fake systemd-detect-virt 'exit 0' || fake systemd-detect-virt 'exit 1'
    [ "$1" = server ] || write /tmp/system/usr/share/wayland-sessions/x.desktop x
}
new_machine() { publish /new one; git clone -q $UP "$DOTFILES"; machine "${1:-server}"; }
# dots in a window of its own: its name, width, and height, then what dots is given
open_dots() { driver new-session -d -s "$1" -x "$2" -y "$3" env DOTS_TEST_SYSTEM=/tmp/system "PATH=/tmp/fake:/usr/bin" ${LIST_ENV:-A=b} bash -c '"$@"; echo "ended with $?"; exec sleep 99' _ "$DOTFILES/bin/dots" "${@:4}" || die "no window"; }
asks() { LIST_ENV=DOTS_PLAIN=yes open_dots "$1" 150 40 "${@:2}"; }
# Only when the question is the last thing there, since what is typed before it is forgotten
answer() { until_shows "$1" "$2"; until_true "[[ \$(screen $1 | grep . | tail -n 1) =~ (stop|stops):\$ ]]"; press "$1" "${3:-}" ${4:-Enter}; }
quietly() { DOTS_TEST_SYSTEM=/tmp/system dots apply --unattended; }
choose() { mkdir -p ~/.config/dotfiles; chmod 700 ~/.config/dotfiles; printf '[data]\npieces = [%s]\n' "$1" > ~/.config/dotfiles/chezmoi.toml; }
backups() { find ~/.local/share/dotfiles/backups -name '*.tar' 2>/dev/null | sort; }
saved() { tar -xOf "$(backups | tail -n "${2:-1}" | head -n 1)" "$1"; }

case_set_up_a_server() {
    new_machine server; mv $UP /tmp/away; asks w; until_shows w 'Enter to go on'; out=$(screen w)
    says "$out" 'This looks like a server without a screen'; says "$out" '(suits it)'; says_not "$out" terminal; says_not "$out" kde-password; says_not "$out" gaming
    says "$out" 'Could not reach the shared setup'; [ ! -e ~/.config ] || die "something changed before the yes: $(find ~ -newer /tmp/fake -not -path '*/.dotfiles/*')"
    press w '' Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    grep -q theme ~/.config/nvim/lua/plugins/catppuccin.lua && [ -f ~/.zshrc ] && [ -x ~/.config/tmux/end-idle-sessions.sh ] && [ -f "$LOCAL/sesh.toml" ] || die "not everything arrived"
    [ ! -e ~/.config/alacritty ] && [ ! -e ~/.config/environment.d/ssh_askpass.conf ] || die "a desktop piece arrived"
    # The first run's record is what later tells an update from a change made here
    echo '# newer' >> $WORK/home/dot_zshrc; mv /tmp/away $UP; commit two; git -C "$DOTFILES" pull -q; says "$(dots status)" $'Waiting from an update:\n  .zshrc'; quietly >/dev/null || die "the update did not arrive by itself"
    says "$(dots status)" 'Nothing differs'; [ "$(readlink -f ~/.local/bin/dots)" = "$DOTFILES/bin/dots" ] || die "dots is not on the path"; [ -z "$(backups)" ] || die "a backup of nothing"
    [ "$(stat -c %a ~/.config/dotfiles ~/.config/dotfiles/chezmoi.toml ~/.local/share/dotfiles/backups | tr '\n' ' ')" = '700 600 700 ' ] || die "others can read what dots keeps"
}
case_guesses() {
    new_machine desktop; sed -i 's/^found = "helm"/found = "no-such-program"/' $WORK/home/.chezmoidata/pieces.toml; commit guess; git -C "$DOTFILES" pull -q; fake mangohud true; ask_guess() { driver kill-server 2>/dev/null; sleep 0.3; asks w; until_shows w 'Enter to go on'; screen w; press w q Enter; }
    out=$(ask_guess); says "$out" 'like a desktop.'; says "$out" 'mangohud is here'; [[ $out =~ \[x\]\ +[0-9]+\ gaming ]] || die "$out"; [[ $out =~ \[\ \]\ +[0-9]+\ helm ]] || die "$out"; says "$out" 'no-such-program is not here'
    machine laptop; says "$(ask_guess)" 'like a laptop.'; machine vm; out=$(SSH_CONNECTION=1 ask_guess); says "$out" 'like a virtual machine.'; says "$out" terminal; [[ $out =~ \[\ \]\ +[0-9]+\ helpers ]] || die "$out"
}
case_change_the_suggestion() {
    new_machine server; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) info .*/\1/p'); answer w 'q to stop' "$n 99"; until_shows w 'No piece has the number 99'; answer w 'q to stop'; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ ! -e ~/.config/fastfetch ] || die "a piece that was turned off arrived"; driver kill-server; sleep 0.3
    asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ \[\ \]\ +[0-9]+\ info ]] || die "the answer was not remembered"; press w '' Enter; until_shows w 'ended with 0'
}
# DOT-05.5, DOT-06.5: stopping at any question leaves every file as it was
case_stopping_changes_nothing() {
    new_machine server; write ~/.zshrc 'mine'; write ~/.bash_profile 'mine too'; before=$(picture | grep -v "$DOTFILES")
    same_as_before() { until_shows w 'ended with 1'; [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || die "stopping $1 changed something"; driver kill-server; sleep 0.3; }
    asks w; answer w 'Enter to go on' q; same_as_before 'at the menu'
    asks w; answer w 'Enter to go on'; answer w 'q stop' q; same_as_before 'at the first file'
    asks w; answer w 'Enter to go on'; answer w '.bash_profile was here' t; answer w '.zshrc was here' q; same_as_before 'at the second file'
    asks w; answer w 'Enter to go on'; answer w 'q stop' T; answer w 'Go ahead?' n; same_as_before 'at the yes'
    asks w; until_shows w 'Enter to go on'; press w C-c; sleep 0.5; [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || die "Ctrl-C changed something"
}
# DOT-06.1 to 06.4: whatever is in the way is shown, asked about, and saved before it goes
case_what_is_in_the_way() {
    new_machine server; write ~/.zshrc 'mine-file'; write ~/.bash_profile 'keep-me'; mkdir -p ~/.config/tmux/tmux.conf; write ~/.config/tmux/tmux.conf/inner 'mine-folder'; ln -s /nowhere ~/.config/tmux/end-idle-sessions.sh
    write ~/other 'mine-other'; mkdir -p ~/.config/sesh ~/.config/zsh; ln -s ~/other ~/.config/sesh/sesh.toml; write ~/.config/zsh/pieces 'a file for a folder'; write ~/.config/unrelated x
    choose '"shell", "sessions"'; asks w apply; answer w 'pieces is in the way' t; answer w '.bash_profile was here' d; until_shows w '- keep-me'; until_shows w 'q stop'; answer w 'q stop' k; answer w 'q stop' T; answer w 'Go ahead?' l; until_true '[[ $(said w | grep -c "Go ahead?") -ge 2 ]]'
    out=$(said w); for name in .zshrc .config/tmux/tmux.conf .config/tmux/end-idle-sessions.sh .config/sesh/sesh.toml .config/zsh/pieces; do says "$out" "  $name"; done
    press w y Enter; until_shows w 'ended with 0'; says "$(driver capture-pane -p -S - -t w)" $'Your files from before are saved in\n  ~/.local/share/dotfiles/backups/'
    grep -q mine-file ~/.zshrc && die ".zshrc was not replaced"; [ "$(cat ~/.bash_profile)" = keep-me ] || die "the kept file changed"; [ -f ~/.config/tmux/tmux.conf ] && [ -x ~/.config/tmux/end-idle-sessions.sh ] && [ ! -L ~/.config/sesh/sesh.toml ] && [ -f ~/.config/zsh/pieces/aliases.zsh ] || die "not everything arrived"
    [ "$(cat ~/other)" = mine-other ] || die "a file was written through a link"
    [ "$(saved .zshrc) $(saved .config/tmux/tmux.conf/inner) $(saved .config/zsh/pieces)" = 'mine-file mine-folder a file for a folder' ] || die "the backup is not whole"; tar -tvf "$(backups)" | grep -q 'end-idle-sessions.sh -> /nowhere' || die "the dead link was not saved"
    [ "$(stat -c %a "$(backups)")" = 600 ] || die "others can read the backup"
}
# DOT-05.6: with nobody to answer, what needs an answer is left and listed
case_unattended() {
    new_machine server; write ~/.zshrc 'mine'; quietly 2>/dev/null && die "it ran with no pieces chosen"; choose '"shell", "info"'
    out=$(quietly 2>&1) && die "it hid that a file was left"; says "$out" $'Left as it is, and different from the shared setup:\n  .zshrc'; [ "$(cat ~/.zshrc)" = mine ] || die "it replaced a file"; [ -f ~/.config/fastfetch/config.jsonc ] || die "it did not do the rest"
    [ -z "$(backups)" ] || die "it saved something for nothing"; for _ in 1 2 3; do quietly >/dev/null 2>&1; done; [ -z "$(backups)" ] || die "an idle run saved something"
    out=$("$DOTFILES/bin/dots" apply 2>&1 </dev/null) && die "it went on without a terminal"; says "$out" 'no terminal'
    mkdir -p /tmp/few; for tool in bash readlink dirname mktemp rm cat; do ln -s /usr/bin/$tool /tmp/few/; done; out=$(PATH=/tmp/few "$DOTFILES/bin/dots" 2>&1) && die "it started without chezmoi"; says "$out" 'sudo pacman -S --needed git chezmoi fzf'
}
case_programs_that_are_missing() {
    new_machine server; sed -i 's/^needs = { spf = /needs = { no-such-program = /' $WORK/home/.chezmoidata/pieces.toml; commit needs; git -C "$DOTFILES" pull -q; choose '"files", "shell"'
    out=$(quietly 2>&1); says "$out" $'Nothing was installed:\n  superfile, for files'; says "$out" 'oh-my-zsh (its own installer), for shell'
}
case_twice() { new_machine server; choose '"shell", "editor", "sessions"'; quietly >/dev/null || die "failed: $(quietly 2>&1)"; before=$(picture | grep -v '/.local/state/'); quietly >/dev/null || die "the second run failed"; [ "$before" = "$(picture | grep -v '/.local/state/')" ] || die "the second run changed something"; }
# The folders that were here keep their modes, and a linked one stays a link
case_folders_are_left_alone() {
    new_machine server; mkdir -m 700 ~/.config; choose '"info"'; quietly >/dev/null; [ "$(stat -c %a ~/.config)" = 700 ] || die "a private folder was opened"
    rm -rf ~/.config ~/.local; mkdir -p ~/sync/fastfetch; ln -s ~/sync ~/.config; write ~/sync/app 'other'; write ~/sync/fastfetch/config.jsonc 'mine'; choose '"info"'; quietly >/dev/null; [ -L ~/.config ] && [ "$(cat ~/.config/app) $(cat ~/sync/fastfetch/config.jsonc)" = 'other mine' ] || die "the linked folder was replaced"
}
# A piece that is off: its files go, one changed here stays and is named, the rest is untouched
case_remove_a_piece() {
    new_machine server; write ~/.config/fastfetch/config.jsonc "$(cat /new/home/dot_config/fastfetch/config.jsonc)"; choose '"info", "sessions", "shell"'; quietly >/dev/null || die "set-up failed"
    [ "$(saved .config/fastfetch/config.jsonc | md5sum)" = "$(md5sum < ~/.config/fastfetch/config.jsonc)" ] || die "a file that was already the same was not saved"
    echo '# mine' >> ~/.config/tmux/tmux.conf; choose '"shell"'; out=$(quietly 2>&1) || die "failed: $out"
    [ ! -e ~/.config/fastfetch ] && [ ! -e ~/.config/sesh ] || die "a file of a piece that is off is still here"; grep -q '# mine' ~/.config/tmux/tmux.conf || die "a changed file was removed"
    says "$out" $'kept because you changed it:\n  .config/tmux/tmux.conf'; says "$(dots status)" $'and still here:\n  .config/tmux/tmux.conf'; [ -f ~/.zshrc ] && [ -f "$LOCAL/sesh.toml" ] || die "too much was removed"
}
# Whatever dots cannot be sure of, it refuses, and removes nothing
case_refuses() {
    new_machine server; choose '"shell", "info"'; quietly >/dev/null; config=~/.config/dotfiles/chezmoi.toml
    refuses() { before=$(picture | grep -v "$DOTFILES"); out=$(quietly 2>&1) && die "it did not refuse: $1"; says "$out" "$2"; [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || die "it refused, and changed something: $1"; }
    : > $config; refuses 'an empty config' 'choice of pieces is empty'; write $config '[data]' 'pieces = []'; refuses 'no pieces' 'choice of pieces is empty'; write $config '[data'; refuses 'a broken config' 'nothing was changed'; choose '"shel"'; refuses 'an unknown piece' 'no piece is called shel'
    choose '"shell", "info"'; echo x >> "$DOTFILES/home/dot_zshrc"; refuses 'unshared changes' 'home/dot_zshrc'; git -C "$DOTFILES" checkout -q -- .; git -C "$DOTFILES" switch -qc other; refuses 'another branch' 'is on other, not master'; git -C "$DOTFILES" switch -q master
    mv "$DOTFILES/home/.chezmoidata" /tmp/; git -C "$DOTFILES" update-index --assume-unchanged home/.chezmoidata/pieces.toml; refuses 'a list that is gone' 'cannot be read'; mv /tmp/.chezmoidata "$DOTFILES/home/"
    (flock 9; sleep 3) 9< ~ & sleep 0.3; refuses 'a second run' 'in another window'; wait
    rm -r ~/.local/share/dotfiles; : > ~/.local/share/dotfiles; chmod 500 ~/.local/share; write ~/.zshrc mine; asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 1'; [ "$(cat ~/.zshrc)" = mine ] || die "it replaced a file it could not save"
}
case_refuses_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; machine server; choose '"shell"'; before=$(links; contents); out=$(quietly 2>&1) && die "it went on"; says "$out" 'old layout'; [ "$before" = "$(links; contents)" ] || die "it changed a linked machine"; }
case_a_file_changes_while_asked() {
    new_machine server; write ~/.zshrc 'mine'; choose '"shell"'; asks w apply; answer w 'q stop' t; until_shows w 'Go ahead?'; echo 'saved by an app' >> ~/.zshrc; press w y Enter; until_shows w 'ended with 1'; says "$(screen w)" 'changed in the meantime'; grep -q 'saved by an app' ~/.zshrc || die "it was lost"
}
# DOT-09.3, for later: a run stopped anywhere is finished by the next, with every original saved
stopped_at() { # one of the steps, by its name in change.sh
    new_machine server; write ~/.zshrc 'mine-file'; write ~/.config/tmux/tmux.conf 'mine-tmux'; write ~/.config/fastfetch/config.jsonc 'mine-info'; mkdir /tmp/start; cp -a ~/. /tmp/start/; script=$DOTFILES/lib/dots/change.sh
    step=$1; for when in before after; do
        find ~ -mindepth 1 -maxdepth 1 -exec rm -rf {} +; cp -a /tmp/start/. ~/; choose '"shell", "sessions", "info"'
        # The answers are given in place of a person, and the run dies at one step
        sed -e 's/answer=keep-all; else/answer=take-all; else/' "$script" > /tmp/change.sh
        python3 - "$step" $when <<'PY'
import re,sys
step,when=sys.argv[1:]; s=open('/tmp/change.sh').read(); m=[x for x in re.finditer(r'^( +)'+re.escape(step)+r'( [^\n]*)?$',s,re.M)][-1]
kill='kill -9 $$ $BASHPID'; line=m.group(0)
s=s[:m.start()]+(m[1]+kill+'\n'+line if when=='before' else m[1]+'{ '+line.strip()+'; } || true\n'+m[1]+kill)+s[m.end():]
open('/tmp/change.sh','w').write(s)
PY
        [ -s /tmp/change.sh ] && ! cmp -s /tmp/change.sh "$script" || die "the step $step was not found"
        cp "$script" /tmp/real.sh; cp /tmp/change.sh "$script"; git -C "$DOTFILES" update-index --assume-unchanged lib/dots/change.sh; quietly >/dev/null 2>&1; [ $? = 137 ] || die "the run did not stop $when $step"; cp /tmp/real.sh "$script"
        sed -i 's/answer=keep-all; else/answer=take-all; else/' "$script"; quietly > /tmp/out 2>&1; cp /tmp/real.sh "$script"
        says "$(dots status)" 'Nothing differs'; for want in .zshrc:mine-file .config/tmux/tmux.conf:mine-tmux .config/fastfetch/config.jsonc:mine-info; do for tar in $(backups); do tar -xOf "$tar" "${want%%:*}" 2>/dev/null; done | grep -q "${want#*:}" || die "stopped $when $step: ${want%%:*} was lost"; done
    done
}
case_stopped_at_the_backup() { stopped_at back_up; }
case_stopped_at_the_writing() { stopped_at write_files; }
case_stopped_in_the_writing() { stopped_at 'apply_files careful'; }
case_stopped_at_the_removal() { stopped_at remove_files; }
case_stopped_at_the_end() { stopped_at show_missing_programs; }
# Edits made while dots runs are never taken for its own, nor lost
case_edits_during_a_run() {
    new_machine server; mkdir -p ~/.config/fastfetch; cp /new/home/dot_config/fastfetch/config.jsonc ~/.config/fastfetch/; write ~/.bash_profile 'mine'; choose '"shell", "info"'; asks w apply; answer w 'q stop' T; until_shows w 'Go ahead?'
    echo '// an edit just now' >> ~/.config/fastfetch/config.jsonc; press w y Enter; until_shows w 'ended with'; says "$(dots status)" $'Changed here:\n  .config/fastfetch/config.jsonc'
    echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit two; git -C "$DOTFILES" pull -q; quietly >/dev/null 2>&1; grep -q 'an edit just now' ~/.config/fastfetch/config.jsonc || die "an update took the edit"
    # One that comes after the archive was made
    driver kill-server; sleep 0.3; write ~/.zshrc 'mine too'; fake tar '/usr/bin/tar "$@"; code=$?; case "$*" in *.part*-T*) echo "after the archive" >> ~/.zshrc;; esac; exit $code'
    choose '"shell"'; asks w apply; answer w 'q stop' T; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(screen w)" 'changed in the meantime'; grep -q 'after the archive' ~/.zshrc || die "it was lost"
}
# A change that was shared from here is not taken for a change made here afterwards
case_shared_from_here() {
    new_machine server; choose '"info"'; quietly >/dev/null; echo '// mine' >> ~/.config/fastfetch/config.jsonc; echo '// mine' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit shared; git -C "$DOTFILES" pull -q; quietly >/dev/null || die "$(quietly 2>&1)"
    echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q; quietly >/dev/null || die "it asks about a file nobody changed: $(quietly 2>&1)"; grep -q newer ~/.config/fastfetch/config.jsonc || die "the update did not arrive"
}
# A full disk ends the run, and never counts as an answer
case_no_room() {
    new_machine server; write ~/.zshrc mine; choose '"shell", "info"'; before=$(picture | grep -v "$DOTFILES")
    for room in 0 4 8 12 16 20 24 28 32 40 48 64; do
        mkdir -p /tmp/small; out=$(unshare -rm sh -c 'mount -t tmpfs -o size="$1"k none /tmp/small && TMPDIR=/tmp/small DOTS_TEST_SYSTEM=/tmp/system "$2" apply --unattended' _ $((room + 4)) "$DOTFILES/bin/dots" 2>&1); code=$?
        [[ $out != *"Operation not permitted"* && $out != *"permission denied"* ]] || skip "this sandbox cannot mount"
        [ $code != 0 ] || die "with $room KB it said all is well: $out"; [ "$(cat ~/.zshrc)" = mine ] || die "with $room KB it replaced a file"; grep -q '"shell", "info"' ~/.config/dotfiles/chezmoi.toml || die "with $room KB the choices are gone"
        [ "$before" = "$(picture | grep -v "$DOTFILES")" ] || { [ -f ~/.config/fastfetch/config.jsonc ] || die "with $room KB it did half: $out"; break; }
    done
}
case_the_config_is_the_owners() {
    new_machine server; mkdir -p ~/elsewhere ~/.config/dotfiles; write ~/elsewhere/c.toml '# my note' '[data]' 'pieces = ["info"]' 'privateRepo = "somewhere"'; ln -s ~/elsewhere/c.toml ~/.config/dotfiles/chezmoi.toml
    asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) helpers .*/\1/p'); answer w 'q to stop' "$n"; sleep 0.3; press w '' Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ -L ~/.config/dotfiles/chezmoi.toml ] && [ "$(cat ~/elsewhere/c.toml)" = $'# my note\n[data]\npieces = ["helpers", "info"]\nprivateRepo = "somewhere"' ] || die "$(cat ~/elsewhere/c.toml)"; [ "$(stat -c %a ~/.config/dotfiles)" = 700 ] || die "the folder is open to others"
}
# An answer of the owner counts for more than a guess
case_chosen_before() { new_machine desktop; choose '"terminal"'; quietly >/dev/null; machine server; asks w; until_shows w 'Enter to go on'; [[ $(screen w) =~ \[x\]\ +[0-9]+\ terminal ]] || die "$(screen w)"; press w '' Enter; until_shows w 'ended with 0'; [ -f ~/.config/alacritty/shared.toml ] || die "it was removed"; }
case_an_update_makes_a_folder() {
    new_machine server; write $WORK/home/dot_config/fastfetch/thing a; commit file; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; rm $WORK/home/dot_config/fastfetch/thing; write $WORK/home/dot_config/fastfetch/thing/inner b; commit folder; git -C "$DOTFILES" pull -q
    quietly >/dev/null || die "$(quietly 2>&1)"; [ "$(cat ~/.config/fastfetch/thing/inner)" = b ] || die "it did not arrive"
    write $WORK/home/dot_config/fastfetch/other a; commit file; git -C "$DOTFILES" pull -q; quietly >/dev/null; echo mine > ~/.config/fastfetch/other; rm $WORK/home/dot_config/fastfetch/other; write $WORK/home/dot_config/fastfetch/other/inner b; commit folder; git -C "$DOTFILES" pull -q
    quietly >/dev/null && die "it did not say that a file was left"; [ "$(cat ~/.config/fastfetch/other)" = mine ] || die "a changed file went"
}
# A folder in the way is shown with what is in it, and old names are named
case_folders_and_old_names_are_shown() {
    new_machine desktop; write ~/scripts/myown.sh 'mine'; write ~/.aliases.zsh 'alias work=1'; cp /old/.hist.conf.zsh ~/; cp /new/home/dot_config/zsh/pieces/fzf.zsh ~/.fzf.conf.zsh; choose '"shell", "helpers"'; asks w apply; answer w 'scripts was here' d; until_shows w 'myown.sh'
    out=$(driver capture-pane -p -S - -t w); answer w 'scripts was here' t; until_shows w 'These old files'; out=$(said w); says "$out" '.aliases.zsh, which differs from'; says "$out" '.fzf.conf.zsh, the same as'; answer w 'These old files' k; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(saved scripts/myown.sh)" = mine ] || die "the folder was not saved"; [ "$(cat ~/.aliases.zsh)" = 'alias work=1' ] || die "an old name was touched"
}
# SEC-026: when nobody can tell whether a drive is mounted there, nothing is replaced
case_no_list_of_mounts() {
    new_machine server; mkdir -p ~/scripts; echo mine > ~/scripts/own; choose '"helpers"'; fake cat 'case "$*" in /proc/self/mountinfo) exit 1;; esac; exec /usr/bin/cat "$@"'
    asks w apply; answer w 'scripts was here' t; until_shows w 'ended with 1'; says "$(screen w)" 'cannot tell whether something is mounted'; [ -f ~/scripts/own ] || die "it was replaced"
}
case_backups_on_another_drive() { # SEC-024: what a stopped run left goes there too
    new_machine server; mkdir -p ~/drive ~/.local/share/dotfiles; ln -s ~/drive ~/.local/share/dotfiles/backups; touch ~/drive/old.tar.part; choose '"info"'; quietly >/dev/null || die "$(quietly 2>&1)"; [ ! -e ~/drive/old.tar.part ] || die "a partial archive stayed"
}
case_a_space_at_the_end_of_a_name() { # ERR-028: of a file that is the same already
    new_machine server; write "$WORK/home/dot_config/fastfetch/a " same; commit name; git -C "$DOTFILES" pull -q; write ~/.config/fastfetch/'a ' same; choose '"info"'; quietly >/dev/null || die "$(quietly 2>&1)"; says "$(quietly)" 'Nothing had to change'
}
case_names_cannot_draw_without_the_list() { # SEC-025: in the plain questions, and in status and diff
    new_machine server; for name in one two; do write "$WORK/home/dot_config/fastfetch/$name"$'\e[2J\e]0;PWNED\a' shared; done; commit names; git -C "$DOTFILES" pull -q; choose '"info"'; write ~/.config/fastfetch/one$'\e[2J\e]0;PWNED\a' mine
    for out in "$(dots status)" "$(dots diff)"; do says "$out" 'one?[2J?]0;PWNED?'; says_not "$out" $'\e'; done
    asks w apply; until_shows w 'q stop'; out=$(said w); says "$out" 'two?[2J?]0;PWNED?'; answer w 'one?[2J?]0;PWNED? was here' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says_not "$(driver display -p -t w '#{pane_title}')" PWNED
}
# DOT-06, D-DOT-024: old files that nothing reads are offered for removal, never the others
old_files() { new_machine server; write ~/.aliases.zsh 'alias work=1'; cp /new/home/dot_config/zsh/pieces/fzf.zsh ~/.fzf.conf.zsh; choose '"shell"'; }
case_old_files_are_saved_and_removed() {
    old_files; write ~/.zshrc 'source ~/.aliases.zsh'; asks w apply; answer w '.zshrc was here' t; answer w 'These old files' d; until_shows w '- alias work=1'; until_shows w 'They are the same'; answer w 'q stop' s; until_shows w '2 old, removed'; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ ! -e ~/.aliases.zsh ] && [ ! -e ~/.fzf.conf.zsh ] && [ "$(saved .aliases.zsh)" = 'alias work=1' ] && saved .fzf.conf.zsh | cmp -s - /new/home/dot_config/zsh/pieces/fzf.zsh || die "not saved and removed"
}
case_old_files_that_are_read_stay() {
    old_files; write ~/.zshrc '# not ~/.fzf.conf.zsh' '[ -f ~/.aliases.zsh ] && source ~/.aliases.zsh'; write "$LOCAL/zsh.zsh" 'source ~/.fzf.conf.zsh'; chmod 700 ~/.config/dotfiles
    asks w apply; answer w '.zshrc was here' k; answer w 'Go ahead?' y; until_shows w 'ended with 0'; out=$(said w); says_not "$out" 'These old files'; says "$out" '.aliases.zsh, named in ~/.zshrc'; says "$out" '.fzf.conf.zsh, named in ~/.config/dotfiles/local/zsh.zsh'; [ -f ~/.aliases.zsh ] && [ -f ~/.fzf.conf.zsh ] || die "a file that is read was removed"
}
case_old_files_need_a_yes() {
    old_files; out=$(quietly) || die "$out"; says "$out" 'run dots to have them saved'; [ -f ~/.aliases.zsh ] || die "removed without a question"
    asks w apply; answer w 'These old files' s; answer w 'Go ahead?' n; until_shows w 'ended with 1'; [ -f ~/.aliases.zsh ] && [ -f ~/.fzf.conf.zsh ] || die "removed after a no"
    driver kill-server; sleep 0.3; asks w apply; answer w 'These old files' s; until_shows w 'Go ahead?'; echo 'alias more=1' >> ~/.aliases.zsh; answer w 'Go ahead?' y; until_shows w 'ended with 1'; says "$(screen w)" 'changed in the meantime'; [ -f ~/.fzf.conf.zsh ] && grep -q more ~/.aliases.zsh || die "an edit was lost"
}
case_old_files_stay_when_something_fails() {
    old_files; fake chezmoi 'case " $* " in *" apply "*) exit 1;; esac; exec /usr/bin/chezmoi "$@"'; asks w apply; answer w 'These old files' s; answer w 'Go ahead?' y; until_shows w 'ended with 1'; [ -f ~/.aliases.zsh ] && [ -f ~/.fzf.conf.zsh ] || die "removed though the new ones did not arrive"; says "$(said w)" $'Old files that were left, since not everything else worked:\n  .aliases.zsh'
}
# Every way a shell may still read an old file keeps it, and what no shell reads does not
case_old_files_and_their_readers() {
    old_files; quietly >/dev/null || die "set-up failed"; cp -a ~ /tmp/ready
    again() { find ~ -mindepth 1 -delete; cp -a /tmp/ready/. ~; }
    for place in .oh-my-zsh/custom/mine.zsh .zshrc.d/10.zsh .config/shell/common .aliases .bashrc; do for text in 'source ~/.aliases.zsh' 'for f in ~/.*.zsh(N); do source $f; done' 'for f in ~/.{aliases,hist.conf}.zsh; do . $f; done' 'for f in aliases; do source ~/.$f.zsh; done' 'source $HOME/.alias*' $'print "caf\xe9"; source ~/.aliases.zsh'; do
        again; write ~/"$place" '# a comment' "$text"; out=$(quietly); says "$out" ".aliases.zsh, named in ~/$place"
    done; done
    again; ln -sf ~/.aliases.zsh ~/.config/zsh/more.zsh; says "$(quietly)" '.aliases.zsh, named in ~/.config/zsh/more.zsh'
    again; ln -s ../zsh ~/.config/zsh/loop; out=$(quietly) || die "a loop of links ends the run: $out"; says "$out" 'can be searched'
    again; write "$LOCAL/leave-out" '.config/zsh/pieces/aliases.zsh'; says "$(quietly)" '.aliases.zsh, since ~/.config/zsh/pieces/aliases.zsh is not the shared one here'
    for place in .zsh_history .zshrc.pre-oh-my-zsh .config/zsh/.zsh_history .zshrc.bak; do again; write ~/"$place" 'source ~/.aliases.zsh'; says "$(quietly)" '.aliases.zsh, which differs from'; done
    again; rm ~/.aliases.zsh ~/.fzf.conf.zsh; mkdir -m 000 ~/.config/zsh/closed; out=$(quietly) || die "a closed folder ends the run: $out"; says_not "$out" 'Old files'
}
case_enter_is_not_a_yes() { new_machine server; choose '"info"'; asks w apply; answer w 'Go ahead?' ''; until_shows w 'ended with 1'; [ ! -e ~/.config/fastfetch ] || die "Enter alone went ahead"; }
# ERR-022: a slow cat once made the last question be skipped
case_always_asks_before_a_change() {
    new_machine server; choose '"info"'; quietly >/dev/null; choose '"helpers", "shell"'
    fake cat 'for file in "$@"; do /usr/bin/cat "$file" || exit 141; sleep 0.2; done; [ $# -gt 0 ] || /usr/bin/cat'
    asks w apply; answer w 'Go ahead?' n; until_shows w 'ended with 1'; [ -f ~/.config/fastfetch/config.jsonc ] && [ ! -e ~/.zshrc ] || die "it changed files without a yes"
}
case_menu_fits() { set_up; chezmoi --source "$DOTFILES" --config /dev/null --config-format toml --persistent-state /tmp/s.db execute-template '{{ range $n, $p := .piece }}{{ printf "%-13s %s (%s is not here)" $n $p.about (get $p "found" | default "" | base) }}{{ "\n" }}{{ end }}' | awk 'length > 78 { print; wide = 1 } END { exit wide }' || die "too wide for a window of 80"; }
# One linked folder is enough to tell the old layout, also when all its files are the same
case_refuses_one_linked_folder() {
    mkdir -p ~/.config/environment.d ~/.local/share; old_machine; publish /new new; sync; machine server; choose '"info"'; [ -L ~/.config/fastfetch ] || die "the folder is not linked"; cp /new/home/dot_config/fastfetch/config.jsonc "$DOTFILES/.config/fastfetch/" ; out=$(quietly 2>&1) && die "it went on"; says "$out" 'old layout'
}

# Found by a second attack: a drive in the way, odd configs, and links of pieces that are off
case_a_mounted_drive() {
    new_machine server; mkdir -p ~/scripts/"my drive" /tmp/drive; write /tmp/drive/precious x; write ~/scripts/own y; choose '"helpers"'
    out=$(unshare -rm sh -c 'mount --bind /tmp/drive "$HOME/scripts/my drive" && sed -i "s/answer=keep-all; else/answer=take-all; else/" "$1/lib/dots/change.sh" && git -C "$1" update-index --assume-unchanged lib/dots/change.sh && DOTS_TEST_SYSTEM=/tmp/system "$1/bin/dots" apply --unattended' _ "$DOTFILES" 2>&1) && die "it went on: $out"
    says "$out" 'something is mounted in scripts'; [ -f /tmp/drive/precious ] && [ -f ~/scripts/own ] || die "the drive was emptied"
}
case_odd_configs() {
    new_machine server; config=~/.config/dotfiles/chezmoi.toml; put() { mkdir -p ~/.config/dotfiles; printf '%s\n' "$@" > $config; }
    turn_on_helpers() { driver kill-server 2>/dev/null; sleep 0.3; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) helpers .*/\1/p'); answer w 'q to stop' "$n"; sleep 0.3; press w '' Enter; }
    put '[data] # mine' 'pieces = ["info"]' '[data.work]' 'pieces = ["mine", "other"]' 'x = 1'; turn_on_helpers; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat $config)" = $'[data] # mine\npieces = ["helpers", "info"]\n[data.work]\npieces = ["mine", "other"]\nx = 1' ] || die "$(cat $config)"
    put '[data]' 'note = """' 'pieces = none of this' '"""' 'pieces = ["info"]'; before=$(cat $config); turn_on_helpers; until_shows w 'ended with 1'; [ "$before" = "$(cat $config)" ] || die "the owner's text was changed"
}
case_a_link_of_a_piece_that_is_off() {
    new_machine server; choose '"info", "helpers"'; quietly >/dev/null || die "set-up failed"; rm -r ~/.config/fastfetch; ln -s "$DOTFILES/.config/fastfetch" ~/.config/fastfetch; choose '"helpers"'
    out=$(quietly 2>&1) && die "it went on: $out"; says "$out" 'old layout'; [ -f "$DOTFILES/.config/fastfetch/config.jsonc" ] || die "a file in the checkout was removed"
}
case_a_folder_becomes_a_file() {
    new_machine server; write $WORK/home/dot_config/fastfetch/th/in a; commit folder; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; write ~/.config/fastfetch/th/own mine; rm -r $WORK/home/dot_config/fastfetch/th; write $WORK/home/dot_config/fastfetch/th b; commit file; git -C "$DOTFILES" pull -q
    asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/th) $(saved .config/fastfetch/th/own)" = 'b mine' ] || die "not as it should be"
}
case_a_link_of_a_file_left_out() {
    new_machine server; choose '"info", "helpers"'; quietly >/dev/null || die "set-up failed"; rm -r ~/.config/fastfetch; ln -s "$DOTFILES/.config/fastfetch" ~/.config/fastfetch; write "$LOCAL/leave-out" '.config/fastfetch/**'
    out=$(quietly 2>&1) && die "it went on: $out"; says "$out" 'old layout'; [ -f "$DOTFILES/.config/fastfetch/config.jsonc" ] || die "a file in the checkout was removed"
}
case_a_folder_becomes_a_link() {
    new_machine server; write $WORK/home/dot_config/fastfetch/th/in a; commit folder; git -C "$DOTFILES" pull -q; choose '"info"'; quietly >/dev/null; rm -r $WORK/home/dot_config/fastfetch/th; write $WORK/shared-th/in a; write $WORK/home/dot_config/fastfetch/symlink_th.tmpl '{{ .chezmoi.workingTree }}/shared-th'; commit link; git -C "$DOTFILES" pull -q
    asks w apply; answer w 'q stop' t; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -L ~/.config/fastfetch/th ] && [ -f "$DOTFILES/shared-th/in" ] || die "a file behind the new link was removed"
}
case_configs_that_cannot_be_compared() {
    new_machine server; config=~/.config/dotfiles/chezmoi.toml; mkdir -p ~/.config/dotfiles
    for text in $'[data]\nlimit = inf\nnote = """\npieces = of cake\n"""\npieces = ["info"]' $'[diff]\npager = """\n[data]\nmine\n"""\n[data]\npieces = ["info"]'; do
        driver kill-server 2>/dev/null; sleep 0.3; printf '%s\n' "$text" > $config; asks w; until_shows w 'Enter to go on'; n=$(screen w | sed -nE 's/.*\] +([0-9]+) helpers .*/\1/p'); answer w 'q to stop' "$n"; sleep 0.3; press w '' Enter; until_shows w 'ended with 1'; [ "$(cat $config)" = "$text" ] || die "the owner's text was changed"
    done
}
# ERR-023: each program dots uses is made to fail, one call at a time. Then dots says so, or has
# done everything all the same. It never says Done over something it could not see.
what_is_here() { find ~ \( -path "$DOTFILES" -o -path ~/.local/state -o -path ~/.local/share/dotfiles \) -prune -o ! -type d -printf '%p %l ' -exec sh -c '[ -L "$1" ] && echo || md5sum < "$1"' _ {} \; | sort; }
when_it_fails() { # the programs
    new_machine server; choose '"info", "files"'; quietly >/dev/null; echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q
    mkdir -p ~/.config/sesh; cp /new/home/dot_config/sesh/sesh.toml ~/.config/sesh/; choose '"info", "sessions"'; cp -a ~ /tmp/before
    quietly >/tmp/said 2>&1 || die "it does not work with every program well: $(cat /tmp/said)"; what_is_here > /tmp/good
    for program in "$@"; do
        fake "$program" 'n=$(($(/usr/bin/cat /tmp/calls) + 1)); echo $n > /tmp/calls; [ $n != "$(/usr/bin/cat /tmp/nth)" ] || exit 1; exec /usr/bin/'"$program"' "$@"'
        # Of a program that is started very often, some 25 calls spread over the run
        PATH=/usr/bin; find ~ -mindepth 1 -delete; cp -a /tmp/before/. ~; echo 0 > /tmp/calls; echo 0 > /tmp/nth; PATH=/tmp/fake:/usr/bin quietly > /tmp/said 2>&1; calls=$(/usr/bin/cat /tmp/calls)
        for nth in $(PATH=/usr/bin seq 1 $((calls / 25 + 1)) "$calls"); do
            PATH=/usr/bin; find ~ -mindepth 1 -delete; cp -a /tmp/before/. ~; echo 0 > /tmp/calls; echo "$nth" > /tmp/nth
            if PATH=/tmp/fake:/usr/bin quietly > /tmp/said 2>&1; then PATH=/usr/bin; what_is_here | diff /tmp/good - > /tmp/differs || die "$program failed in call $nth, and dots said all is well: $(cat /tmp/differs /tmp/said)"; fi
            PATH=/usr/bin
        done
        echo "$program: $calls calls"; rm "/tmp/fake/$program"
    done
}
case_when_cat_or_cp_fails() { when_it_fails cat cp mv cmp; }
case_when_readlink_fails() { when_it_fails readlink; }
case_when_tr_or_xargs_fails() { when_it_fails tr xargs wc; }
case_when_sort_or_awk_fails() { when_it_fails sort awk cut find; }
case_when_sum_fails() { when_it_fails sha256sum; }
case_when_stat_or_tar_fails() { when_it_fails stat tar date mkdir; }
case_when_dirname_fails() { when_it_fails dirname; }
case_when_git_fails() { when_it_fails git; }
case_when_chezmoi_fails() { when_it_fails chezmoi; }
case_what_git_hides() { new_machine server; choose '"info"'; git config --global status.showUntrackedFiles no; write "$DOTFILES/home/dot_newthing" x; out=$(quietly 2>&1) && die "it went on"; says "$out" dot_newthing; rm "$DOTFILES/home/dot_newthing"; mkdir -p "$LOCAL"; ln -s /gone "$LOCAL/leave-out"; out=$(quietly 2>&1) && die "it went on"; says "$out" 'leads nowhere'; }
case_a_piece_that_is_gone() { new_machine server; choose '"info", "oldpiece"'; asks w; until_shows w 'Enter to go on'; says "$(said w)" 'oldpiece is not a piece any more'; }

# D-ST-006: the list with a live preview, drawn by the real fzf
in_list() { command -v fzf >/dev/null || skip "fzf is not installed"; open_dots w "$@"; }
key() { press w "$1"; until_shows w "$2"; } # a key, and what shows that it was taken
go_to() { local _; for _ in $(seq 40); do [[ $(screen w) =~ '>'[^$'\n']*"$1" ]] && return; press w Down; sleep 0.15; done; die "never got to $1: $(screen w)"; }
case_the_list() { # from the pieces to the end
    new_machine server; write ~/.zshrc 'source ~/.aliases.zsh' mine; write ~/.bash_profile keep-me; write ~/.aliases.zsh 'alias work=1'; in_list 130 34
    until_shows w 'What do you want on this server'; until_shows w '✓ info'; go_to 'info '; until_shows w 'A summary of the machine'; press w Space; sleep 0.4; press w Enter
    until_shows w '3 to decide'; until_shows w '- keep-me'; says "$(screen w)" "/.bash_profile "; key Space '✓ shared .bash_profile'; key Space '● mine   .bash_profile'; until_shows w '2 to decide'
    go_to '.zshrc'; until_shows w '- mine'; key Space '✓ shared .zshrc'; go_to '.aliases.zsh'; until_shows w 'Now ~/'; key Space '✗ remove .aliases.zsh'; until_shows w 'all decided'
    press w Enter; until_shows w 'Go ahead?'; out=$(screen w); says "$out" $'1 replaced by the shared one\n      .zshrc'; says "$out" $'1 old, removed\n      .aliases.zsh'; says "$out" $'1 kept as yours\n      .bash_profile'; says "$out" 'Pieces on  azure'; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    [ "$(cat ~/.bash_profile)" = keep-me ] && [ "$(saved .zshrc | tail -n 1)" = mine ] && [ ! -e ~/.aliases.zsh ] && [ "$(saved .aliases.zsh)" = 'alias work=1' ] && [ -f ~/.config/tmux/tmux.conf ] && [ ! -e ~/.config/fastfetch ] || die "not as it was answered"; says_not "$(cat ~/.config/dotfiles/chezmoi.toml)" '"info"'
}
case_the_list_for_all_at_once() {
    old_files; write ~/.zshrc 'source ~/.aliases.zsh'; write ~/.bash_profile mine; in_list 80 24 apply; until_shows w '4 to decide'; key a 'all decided'; key m '4 mine'; key a '2 remove'; press w Escape; until_shows w 'ended with 1'; [ "$(cat ~/.bash_profile)" = mine ] || die "Esc went ahead"
    # Without an answer everything stays, and an old file that a kept file reads is not removed
    driver kill-server; sleep 0.3; in_list 80 24 apply; until_shows w '4 to decide'; go_to '.aliases.zsh'; key Space '✗ remove .aliases.zsh'; press w Enter; until_shows w 'Go ahead?'; out=$(said w); says "$out" '.aliases.zsh, named in ~/.zshrc'; says "$out" '2 kept as yours'; says "$out" '2 of these had no answer'; says "$out" $'1 old, and left where they are\n      .fzf.conf.zsh'; says_not "$out" 'old, removed'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ -f ~/.aliases.zsh ] && [ "$(cat ~/.bash_profile)" = mine ] || die "something of the owner's changed"
}
case_the_list_with_many_files() { # it scrolls, finds by name, and folds folders
    new_machine server; for n in $(seq 120); do write "$WORK/home/dot_config/fastfetch/many/f$n" shared; mkdir -p ~/.config/fastfetch/many; echo mine > ~/.config/fastfetch/many/f$n; done; commit many; git -C "$DOTFILES" pull -q; choose '"info", "files"'; in_list 100 24 apply; until_shows w '120 to decide'
    press w /; until_shows w 'find:'; types w 'f117'; until_shows w '/many/f117'; press w Enter; sleep 0.4; key Space '✓ shared .config/fastfetch/many/f117'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/many/f117)$(cat ~/.config/fastfetch/many/f116)" = sharedmine ] || die "the wrong file was taken"
}
case_the_list_after_an_update() {
    new_machine server; choose '"info", "files"'; quietly >/dev/null; echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q; choose '"info"'; in_list 130 34 apply; until_shows w '~ update .config/fastfetch/config.jsonc '; until_shows w '+1 -0'; until_shows w '✗ gone   .config/superfile/ '; until_shows w '24 files'; says "$(screen w)" 'Nothing to decide'
    go_to '.config/fastfetch'; until_shows w '+ // newer'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; grep -q newer ~/.config/fastfetch/config.jsonc && [ ! -e ~/.config/superfile ] || die "not updated"
}
case_no_piece_is_ticked() { new_machine server; in_list 80 24; until_shows w '✓ info'; key a '✓ helm'; press w a; sleep 0.6; press w Enter; until_shows w 'ended with'; says "$(said w)" 'no piece was chosen'; [ ! -e ~/.config/dotfiles/chezmoi.toml ] || die "a choice was saved"; }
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
    printf 'a\n' > ~/.config/fastfetch/thing; driver kill-server; sleep 0.3; in_list 130 34 apply; until_shows w 'becomes a folder'; echo more >> ~/.config/fastfetch/thing; press w Enter; until_shows w 'ended with 1'; says "$(said w)" 'changed in the meantime'
    printf 'a\n' > ~/.config/fastfetch/thing; driver kill-server; sleep 0.3; in_list 130 34 apply; until_shows w 'becomes a folder'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(cat ~/.config/fastfetch/thing/inner)" = b ] || die "it did not arrive"
}
case_an_edit_while_the_list_is_open() {
    old_files; write ~/.zshrc mine; in_list 130 34 apply; until_shows w '3 to decide'; key a 'all decided'; echo more >> ~/.zshrc; press w Enter; until_shows w 'ended with 1'; says "$(said w)" '.zshrc changed in the meantime'; [ "$(cat ~/.zshrc)" = $'mine\nmore' ] && [ -f ~/.aliases.zsh ] || die "it went on"
}
case_only_the_choice_changes() {
    new_machine server; choose '"info", "files"'; quietly >/dev/null; choose '"files", "info"'; in_list 100 24; until_shows w '✓ info'; press w Enter; until_shows w 'ended with 0'; says "$(said w)" 'Nothing had to change'; says "$(cat ~/.config/dotfiles/chezmoi.toml)" '["files", "info"]'
    choose '"info"'; driver kill-server; sleep 0.3; in_list 100 24; until_shows w '✓ info'; go_to 'files '; key Space '✓ files'; press w Enter; answer w 'Only the choice of pieces changes. Go ahead?' y; says "$(said w)" 'Pieces on  files'; until_shows w 'ended with 0'; says "$(cat ~/.config/dotfiles/chezmoi.toml)" '"files"'
}
case_names_cannot_draw() { # in the summary, just before the yes
    old_files; mkdir ~/.zsh; echo 'source ~/.aliases.zsh' > ~/.zsh/$'evil\e]0;PWNED\a\e[2J.zsh'; in_list 100 24 apply; until_shows w '● stays'; press w Enter; until_shows w 'Go ahead?'; says "$(screen w)" 'named in ~/.zsh/evil?]0;PWNED??[2J.zsh'; says_not "$(driver display -p -t w '#{pane_title}')" PWNED; answer w 'Go ahead?' l; until_shows w 'Will be added:'; says_not "$(said w)" '[1m'
    driver kill-server; sleep 0.3; rm -r ~/.zsh; mkdir ~/.zsh; echo 'source ~/.aliases.zsh' > ~/.zsh/$'a\nb.zsh'; says "$(quietly)" 'not every folder'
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
        driver kill-server 2>/dev/null; sleep 0.2; open_dots w 80 24 apply; sleep "$wait"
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
case_the_list_in_a_low_window() { new_machine desktop; in_list 60 15; until_shows w '✓ azure' || until_shows w 'azure'; says "$(screen w)" 'Space tick'; says "$(screen w)" 'What do you want on this desktop?'; press w Escape; until_shows w 'ended with 1'; driver kill-server; sleep 0.3; in_list 60 11; until_shows w 'Enter to go on'; }
# DOT-17.2, the list itself: each file of home/ is in one piece
case_every_file_has_a_piece() {
    set_up; chezmoi --source "$DOTFILES" --config /dev/null --config-format toml --persistent-state /tmp/s.db managed --include files,symlinks > /tmp/all
    chezmoi --source "$DOTFILES" --config /dev/null --config-format toml --persistent-state /tmp/s.db execute-template '{{ range $n, $p := .piece }}{{ range $p.files }}{{ $n }}|{{ . }}{{ "\n" }}{{ end }}{{ end }}' > /tmp/owned
    while IFS= read -r file; do owners=$(while IFS='|' read -r name path; do [[ $file != "$path" && $file != "$path"/* ]] || echo "$name"; done < /tmp/owned | sort -u); [ "$(wc -w <<< "$owners")" = 1 ] || echo "$file: ${owners:-no piece}"; done < /tmp/all > /tmp/wrong
    [ ! -s /tmp/wrong ] || die "$(cat /tmp/wrong)"; while IFS='|' read -r name path; do grep -qE "^$(sed 's/[.]/\\./g' <<< "$path")(/|$)" /tmp/all || echo "$name names $path, which is not there"; done < /tmp/owned > /tmp/wrong; [ ! -s /tmp/wrong ] || die "$(cat /tmp/wrong)"
    ! grep -E $'^about = .*[|\t]' "$DOTFILES/home/.chezmoidata/pieces.toml" || die "a bar or a tab in about would part a row of the menu"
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
    says "$(dots diff .zshrc)" '- alias mine=1'
    git -C "$DOTFILES" commit -qam 'mine, never shared'; says "$(dots status)" $'Changed here:\n  .zshrc\n\n'
    out=$(dots diff 2>&1) || die "diff failed: $out"; says "$out" '- alias mine=1'; says_not "$out" 'No such file'; says_not "$out" '── .config/tmux/tmux.conf'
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
    git -C "$DOTFILES" ls-files | grep -vE '^(docs|home|bin|lib|tests|system|scripts|\.workflow|\.claude)/|^(AGENTS|CLAUDE|README)\.md$|^(package\.json|pnpm-lock\.yaml|sync-dotfiles\.sh)$|^\.(git|stow|chezmoi)[a-z-]*$' > /tmp/files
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
    ln -sfn /tmp ~/scripts; says "$(dots status)" '  scripts'; says "$(dots diff scripts)" $'- yours is a link to /tmp\n+ the shared one is a link to '
}

# The budget in docs/dotfiles/hot-paths.md: 1 s, network aside, when every file differs
quick() { local start took; start=$(date +%s%N); dots status > /tmp/out; took=$((($(date +%s%N) - start) / 1000000)); echo "$1: $took ms"; [ $took -lt 1000 ] || die "$1 took $took ms"; }
case_status_is_quick() {
    set_up; quick "nothing differs"
    find $WORK/home -type f ! -name '.*' ! -name '*.json' ! -name '*empty*' ! -name 'symlink_*' -exec sh -c 'echo "# newer" >> "$1"' _ {} \;
    commit two; git -C "$DOTFILES" pull -q; quick "every file waits"; [ "$(grep -c '^  ' /tmp/out)" -gt 50 ] || die "too few files waited"
}
case_status_is_quick_on_another_drive() { # PERF-010: ~/.config is a link to a folder elsewhere
    set_up; mkdir /tmp/drive; mv ~/.config /tmp/drive/config; ln -s /tmp/drive/config ~/.config; for n in $(seq 400); do write "$WORK/home/dot_config/fastfetch/d$((n % 40))/f$n" x; done; commit many; git -C "$DOTFILES" pull -q; apply; quick "400 files on another drive"
}
case_the_list_is_quick() { # STD-009: 500 files, all of the owner's and different
    new_machine server; for n in $(seq 500); do write "$WORK/home/dot_config/fastfetch/d$((n % 40))/f$n" x; write ~/.config/fastfetch/d$((n % 40))/f$n y; done; commit many; git -C "$DOTFILES" pull -q; choose '"info"'
    start=$(date +%s%N); in_list 100 24 apply; until_shows w '500 to decide'; took=$((($(date +%s%N) - start) / 1000000)); echo "the list took $took ms"; [ $took -lt 3000 ] || die "the list took $took ms"
}
case_status_is_quick_on_the_old_layout() { mkdir -p ~/.config ~/.local/share; old_machine; publish /new new; sync; quick "every file is linked"; [ "$(grep -c '^  ' /tmp/out)" -gt 5 ] || die "too few files were linked"; }

"$1"
