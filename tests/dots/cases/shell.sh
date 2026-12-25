# The shell, tmux, sesh, the terminal, and the editor, as they start with the setup in place. Read by cases.sh.
# shellcheck shell=bash

# DOT-02.1, DOT-02.4: the local value wins, and nothing breaks without one
case_shell() {
    set_up
    write "$LOCAL/zsh-early.zsh" 'ZSH_THEME=mine'; write "$LOCAL/zsh.zsh" 'alias ll="echo mine"' 'export PAGER=less'
    says "$(zsh -i -c 'echo $ZSH_THEME $PAGER; alias ll' 2>&1)" $'mine less\nll=\'echo mine\''
}
# The shell files moved and got plain names: the shell itself must be the same as before
case_shell_same_as_before() {
    ask='alias; print $HISTFILE $HISTSIZE $SAVEHIST; setopt; bindkey; print $FZF_DEFAULT_OPTS $EDITOR $PROMPT; zstyle -L'
    publish /new one; shell_add_ons; mkdir /tmp/was; cp /old/.*.zsh /old/.zshrc ~/
    zsh -i -c true >/dev/null 2>&1; zsh -i -c "$ask" > /tmp/was/shell 2>&1
    find ~ -maxdepth 1 -name '.*zsh*' -type f -exec mv {} /tmp/was/ \;
    git clone -q $UP "$DOTFILES"; mkdir -p ~/.local/state/dotfiles; write ~/.config/dotfiles/chezmoi.toml '[data]'; apply
    # The keys CH-02 changed on purpose: Ctrl-R, Ctrl-H, and Ctrl-/. Updates are off in a test.
    # The keys zsh gives its own completion are there too, since the keys of emacs are set first.
    keys='omz:update|^"[^ ]+" _[a-z_-]+$|^"\^(R|H|_)" '
    zsh -i -c "$ask" 2>&1 | grep -vE "$keys|self-insert" | diff <(grep -vE "$keys|self-insert" /tmp/was/shell) - || die "the shell is not the same as before"
    grep -q 'alias\|^ll=' /tmp/was/shell || die "the comparison is empty"
    # Completions that start only after oh-my-zsh has started completion (MOD-006)
    says "$(zsh -i -c 'print $_comps[az]' 2>&1)" _az_python_argcomplete; says "$(zsh -i -c 'print $_comps[dotnet]' 2>&1)" _dotnet_zsh_complete
}
# DOT-07.3, DOT-07.4: each piece of the shell can go by itself, and the shell starts without a word
case_shell_without_a_piece() {
    set_up; shell_add_ons; pieces=$HOME/.config/zsh/pieces
    in_a_shell() { zsh -i -c "$1" 2>&1 | grep -v "can't change option: zle"; }
    says "$(in_a_shell 'bindkey "^R"')" fzf-history-widget; says "$(in_a_shell 'whence -w cd')" 'cd: function'
    for piece in addons fzf fzf-tab fzf-keys node zoxide aliases history superfile completion-az completion-dotnet completion-helm tmux; do
        mv "$pieces/$piece.zsh" /tmp/; [ -z "$(in_a_shell true)" ] || die "without $piece the shell says: $(in_a_shell true)"; mv "/tmp/$piece.zsh" "$pieces/"
    done
    mv "$pieces/zoxide.zsh" /tmp/; says "$(in_a_shell 'whence -w cd')" 'cd: builtin'
    mv "$pieces"/fzf*.zsh /tmp/; says_not "$(in_a_shell 'bindkey "^R"')" fzf; says_not "$(in_a_shell 'print $plugins')" fzf-tab
    # Without the add-ons: the usual keys, a prompt, and completion of its own
    mv "$pieces/addons.zsh" /tmp/; mv /tmp/fzf*.zsh "$pieces/"; out=$(in_a_shell 'bindkey "^A"; bindkey "^R"; print "prompt=$PROMPT" ${#_comps}; print "az=$_comps[az]"')
    says "$out" beginning-of-line; says "$out" fzf-history-widget; says "$out" 'prompt=%n@%m'; says "$out" 'az=_bash_complete'; [ -z "$(export ZSH=$HOME/.oh-my-zsh; in_a_shell 'print -n $ZSH_THEME')" ] || die "an inherited ZSH brought the add-ons back"
}

# The keys of an editor of one line, really pressed, with and without the add-ons
case_shell_keys_without_add_ons() {
    set_up; rm ~/.config/zsh/pieces/addons.zsh; write "$LOCAL/zsh-early.zsh" 'tmux_start=no'; window w zsh -i; prompt w; types w 'print abc'; press w Home; types w '#'; press w Delete; press w End; types w 'Z'; press w C-Left; types w 'Y'; sleep 0.3; says "$(screen w)" '#rint YabcZ'
    says "$(zsh -ic 'bindkey "^I"' 2>/dev/null)" fzf-completion; mkdir -m 777 ~/open; write "$LOCAL/zsh-early.zsh" 'fpath=(~/open $fpath)'; says_not "$(zsh -ic 'print ${#_comps}' 2>&1 < /dev/null)" insecure
}
case_an_older_zshrc_keeps_its_keys() { # one that was kept, with an edit of the owner's
    set_up; shell_add_ons; printf '%s\n' 'export ZSH="$HOME/.oh-my-zsh"' 'plugins=(git fzf-tab)' '[ -f ~/.config/zsh/pieces/fzf.zsh ] && source ~/.config/zsh/pieces/fzf.zsh' 'source $ZSH/oh-my-zsh.sh' '[ -f ~/.config/zsh/pieces/history.zsh ] && source ~/.config/zsh/pieces/history.zsh' > ~/.zshrc
    says "$(zsh -ic 'bindkey "^R"' 2>/dev/null)" fzf-history-widget
}
case_shell_without_its_programs() {
    set_up; mkdir /tmp/few; for tool in /usr/bin/*; do case ${tool##*/} in fzf | zoxide | spf | nvm | tmux) ;; *) ln -s "$tool" /tmp/few/ ;; esac; done
    out=$(PATH=/tmp/few zsh -c 'PATH=/tmp/few; exec /tmp/few/zsh -i -c true' 2>&1 | grep -v "option: zle"); [ -z "$out" ] || [[ $out != *'not found'* ]] || die "$out"
}
case_nvm_elsewhere() { # NVM_DIR of this machine is kept
    set_up; piece=~/.config/zsh/pieces/node.zsh; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' $piece; write ~/.config/nvm/nvm.sh 'nvm() { echo config; }'; says "$(zsh -ic nvm 2>/dev/null)" config; write ~/tools/nvm/nvm.sh 'nvm() { echo tools; }'; write "$LOCAL/zsh-early.zsh" 'NVM_DIR=~/tools/nvm'; says "$(zsh -ic nvm 2>/dev/null)" tools
}
case_login_bash_and_node() { # with the piece node, and without it
    set_up; write ~/.nvm/nvm.sh 'nvm() { echo here; }'; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' ~/.bash_profile
    says "$(bash -lc nvm 2>&1)" here; mv ~/.config/zsh/pieces/node.zsh /tmp/; out=$(bash -lc 'type nvm' 2>&1) && die "nvm is there without its piece: $out"; [ -z "$(bash -lc true 2>&1)" ] || die "it says: $(bash -lc true 2>&1)"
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
