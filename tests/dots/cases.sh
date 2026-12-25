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
    zsh -i -c "$ask" 2>&1 | diff /tmp/was/shell - || die "the shell is not the same as before"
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

# Machines in use are linked to the old layout: this version must not change them
old_machine() {
    publish /old old; git clone -q $UP "$DOTFILES"; (cd "$DOTFILES" && stow .) || die "stow failed"
}
sync() { (cd /tmp && bash "$DOTFILES/sync-dotfiles.sh" > /tmp/sync 2>&1) || die "the sync failed: $(cat /tmp/sync)"; }
links() { find "$HOME" -path "$DOTFILES" -prune -o -type l -printf '%p -> %l\n' | sort; }
contents() { find -L "$HOME" -path "$DOTFILES" -prune -o -type f -print0 | sort -z | xargs -0 md5sum; }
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
