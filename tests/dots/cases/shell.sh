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
    publish /new one; shell_add_ons; mkdir /tmp/was; cp /old/.*.zsh /old/.zshrc ~/; ours=~/.local/share/dotfiles/addons/zsh; cp -r $ours/oh-my-zsh ~/.oh-my-zsh; cp -r $ours/fzf-tab $ours/zsh-* ~/.oh-my-zsh/custom/plugins/ # as it was cloned by hand
    zsh -i -c true >/dev/null 2>&1; zsh -i -c "$ask" > /tmp/was/shell 2>&1
    find ~ -maxdepth 1 -name '.*zsh*' -type f -exec mv {} /tmp/was/ \;
    rm -rf ~/.oh-my-zsh
    git clone -q $UP "$DOTFILES"; mkdir -p ~/.local/state/dotfiles; write ~/.config/dotfiles/chezmoi.toml '[data]'; apply
    # The keys CH-02 changed on purpose: Ctrl-R, Ctrl-H, and Ctrl-/, and Alt-/ since CH-12. Updates are off, and what oh-my-zsh notes is elsewhere.
    # The colours of fzf are those of the look, and so in a file, since CH-13.
    # The keys zsh gives its own completion are there too, since the keys of emacs are set first.
    keys='omz:update|cache-path|find-a-key|dots-tab-list|(border|label)|^"[^ ]+" _[a-z_-]+$|^"\^(R|H|_)" '
    zsh -i -c "$ask" 2>&1 | grep -vE "$keys|self-insert" | diff <(grep -vE "$keys|self-insert" /tmp/was/shell) - || die "the shell is not the same as before"
    grep -q 'alias\|^ll=' /tmp/was/shell || die "the comparison is empty"
    # Completions that start only after oh-my-zsh has started completion (MOD-006)
    says "$(zsh -i -c 'print $_comps[az]' 2>&1)" _az_python_argcomplete
}
case_shell_add_ons_in_the_place_guides_name() { # $ZSH_CUSTOM is no folder of dots, so an update never touches it
    set_up; shell_add_ons; custom=$(zsh -ic 'print $ZSH_CUSTOM' 2>/dev/null | tail -n 1); [ "$custom" = "$LOCAL/oh-my-zsh" ] || die "it is $custom"; write "$custom/mine.zsh" 'alias mine="echo yes"'; says "$(zsh -ic 'alias mine' 2>/dev/null)" yes
}
case_shell_add_ons_of_your_own() { # a theme and a plugin of the owner's in the old place still count, and ours leave no trace in theirs
    set_up; shell_add_ons; before=$(git -C ~/.local/share/dotfiles/addons/zsh/oh-my-zsh status --porcelain); write ~/.oh-my-zsh/custom/themes/mine.zsh-theme 'PROMPT="mine> "'; write "$LOCAL/zsh.zsh" 'source ~/.oh-my-zsh/custom/themes/mine.zsh-theme'; says "$(zsh -ic 'print "$PROMPT"; print $ZSH' 2>/dev/null)" 'mine> '; says "$(zsh -ic 'print $ZSH' 2>/dev/null)" dotfiles/addons/zsh; [ "$before" = "$(git -C ~/.local/share/dotfiles/addons/zsh/oh-my-zsh status --porcelain)" ] || die "a shell writes into the add-on"
    says "$(zsh -ic 'bindkey "^I"; print $+functions[_zsh_highlight] $+functions[_zsh_autosuggest_start]' 2>/dev/null)" fzf-tab-complete; says "$(zsh -ic 'print $+functions[_zsh_highlight] $+functions[_zsh_autosuggest_start]' 2>/dev/null)" '1 1'
}
# DOT-07.3, DOT-07.4: each piece of the shell can go by itself, and the shell starts without a word
case_shell_without_a_piece() {
    set_up; shell_add_ons; pieces=$HOME/.config/zsh/pieces
    in_a_shell() { zsh -i -c "$1" 2>&1 | grep -v "can't change option: zle"; }
    says "$(in_a_shell 'bindkey "^R"')" fzf-history-widget; says "$(in_a_shell 'whence -w cd')" 'cd: function'
    for piece in "$pieces"/*.zsh; do piece=${piece##*/} piece=${piece%.zsh}
        mv "$pieces/$piece.zsh" /tmp/ || die "$piece is not there"; [ -z "$(in_a_shell true)" ] || die "without $piece the shell says: $(in_a_shell true)"; mv "/tmp/$piece.zsh" "$pieces/"
    done
    mv "$pieces/zoxide.zsh" /tmp/; says "$(in_a_shell 'whence -w cd')" 'cd: builtin'
    mv "$pieces"/fzf*.zsh /tmp/; says_not "$(in_a_shell 'bindkey "^R"')" fzf; says_not "$(in_a_shell 'print $after_addons')" fzf-tab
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
    set_up; shell_add_ons; mv ~/.local/share/dotfiles/addons/zsh/oh-my-zsh ~/.oh-my-zsh; printf '%s\n' 'export ZSH="$HOME/.oh-my-zsh"' 'plugins=(git)' '[ -f ~/.config/zsh/pieces/fzf.zsh ] && source ~/.config/zsh/pieces/fzf.zsh' 'source $ZSH/oh-my-zsh.sh' '[ -f ~/.config/zsh/pieces/history.zsh ] && source ~/.config/zsh/pieces/history.zsh' > ~/.zshrc
    says "$(zsh -ic 'bindkey "^R"' 2>/dev/null)" fzf-history-widget
}
case_nvm_elsewhere() { # NVM_DIR of this machine is kept
    set_up; piece=~/.config/zsh/pieces/node.sh; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' $piece; write ~/.config/nvm/nvm.sh 'nvm() { echo config; }'; says "$(zsh -ic nvm 2>/dev/null)" config; write ~/tools/nvm/nvm.sh 'nvm() { echo tools; }'; write "$LOCAL/zsh-early.zsh" 'NVM_DIR=~/tools/nvm'; says "$(zsh -ic nvm 2>/dev/null)" tools
    choose '"shell", "node"'; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' $DOTFILES/home/.chezmoidata/pieces.toml; mv ~/.config/nvm /tmp/; says "$(dots status 2>&1)" 'no nvm'; says_not "$(NVM_DIR=~/tools/nvm dots status 2>&1)" 'no nvm' # dots looks there too
}
case_login_bash_and_node() { # with the piece node, and without it
    set_up; write ~/.nvm/nvm.sh 'nvm() { echo here; }'; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' ~/.config/zsh/pieces/node.sh
    says "$(bash -lc nvm 2>&1)" here; mv ~/.config/zsh/pieces/node.sh /tmp/; out=$(bash -lc 'type nvm' 2>&1) && die "nvm is there without its piece: $out"; [ -z "$(bash -lc true 2>&1)" ] || die "it says: $(bash -lc true 2>&1)"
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
# DOT-13.1: Node is there from the start, and nvm only once it is used
nodes() { # a folder of nvm with these versions, whose nvm takes long and says who asked
    export NVM_DIR=/tmp/nvm; rm -rf $NVM_DIR; mkdir -p $NVM_DIR/alias/lts; for v in "$@"; do mkdir -p $NVM_DIR/versions/node/v$v/bin; printf '#!/bin/sh\necho v%s\n' $v > $NVM_DIR/versions/node/v$v/bin/node; chmod +x $NVM_DIR/versions/node/v$v/bin/node; done
    write $NVM_DIR/nvm.sh 'touch /tmp/nvm-loaded' 'nvm() { echo "nvm $*"; }' '[ -z "$ZSH_VERSION" ] || { _real_nvm() { compadd from-nvm; }; ! whence compdef >/dev/null || compdef _real_nvm nvm; }'; printf 'lts/*\n' > $NVM_DIR/alias/default; printf 'lts/krypton\n' > "$NVM_DIR/alias/lts/*"; printf 'v24.2.0\n' > $NVM_DIR/alias/lts/krypton
}
case_node_is_there_before_nvm() {
    set_up; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' ~/.config/zsh/pieces/node.sh; nodes 9.9.9 24.2.0 24.10.1; which_node() { rm -f /tmp/nvm-loaded; for shell in 'zsh -ic' 'bash -lc' 'zsh -lc'; do PATH=/usr/bin $shell 'case $(command -v node) in /tmp/nvm/*) node ;; *) echo none ;; esac' 2>/dev/null; done | sort -u; [ ! -e /tmp/nvm-loaded ] || echo loaded; }
    for row in 'lts/*=v24.2.0' '24=v24.10.1' 'v9.9.9=v9.9.9' 'node=v24.10.1' 'system=none' '30=none' 'iojs=none'; do printf '%s\n' "${row%%=*}" > $NVM_DIR/alias/default; [ "$(which_node)" = "${row#*=}" ] || die "$row gave $(which_node)"; done; rm $NVM_DIR/alias/default; [ "$(which_node)" = none ] || die "without a default"
    # One that a project chose stays, nvm works at its first use, and Tab finds it
    [ "$(PATH=$NVM_DIR/versions/node/v9.9.9/bin:/usr/bin zsh -ic node 2>/dev/null)" = v9.9.9 ] || die "the chosen one went"; for shell in 'zsh -ic' 'bash -lc'; do [ "$($shell 'nvm use 9; nvm ls' 2>/dev/null)" = $'nvm use 9\nnvm ls' ] || die "$shell: nvm does not work"; done
    says "$(zsh -ic 'print $_comps[nvm]; _dots_nvm 2>/dev/null; print $_comps[nvm]' 2>/dev/null)" $'_dots_nvm\n_real_nvm'
}
case_node_after_a_change() { # one gone since the sign-in, another default, one that only nvm can tell, and a node of another kind
    set_up; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' ~/.config/zsh/pieces/node.sh; nodes 9.9.9 24.2.0 24.10.1; default() { printf '%s\n' "$1" > $NVM_DIR/alias/default; }
    default 24; signed_in=$(PATH=/usr/bin zsh -lc 'print "PATH=$PATH"; print "DOTS_NODE=$DOTS_NODE"' 2>/dev/null); default 9.9.9; [ "$(env $signed_in zsh -ic node 2>/dev/null)" = v9.9.9 ] || die "the new default is not seen"; default 24; mv $NVM_DIR/versions/node/v24.10.1 /tmp/; [ "$(env $signed_in zsh -ic node 2>/dev/null)" = v24.2.0 ] || die "no node after one was removed"
    default lts/-1; rm -f /tmp/nvm-loaded; zsh -ic true >/dev/null 2>&1; [ -e /tmp/nvm-loaded ] || die "nvm was not asked"; default 24; mkdir -p ~/.local/bin; printf '#!/bin/sh\necho other\n' > ~/.local/bin/node; chmod +x ~/.local/bin/node; for shell in 'zsh -lic' 'zsh -ic' 'bash -lc'; do [ "$(env $signed_in $shell node 2>/dev/null)" = v24.2.0 ] || die "$shell runs another node"; done
}
# DOT-13.2: nothing in the setup can lock anybody out
plain_after() { # what breaks the start, the file it is in, how many starts it takes, and how zsh is started
    local file=${2:-$LOCAL/zsh.zsh} n; cp -a "$file" /tmp/was 2>/dev/null || : > /tmp/was; mkdir -p "$(dirname "$file")"; echo "$1" >> "$file"
    for n in $(seq "${3:-2}"); do window w$n env -u TMUX -u TMUX_PANE ${4:-zsh -i}; sleep 1.2; says_not "$(screen w$n 2>/dev/null)" 'plain shell'; driver kill-session -t w$n 2>/dev/null; sleep 0.3; done
    window w8 env -u TMUX -u TMUX_PANE ${4:-zsh -i}; until_shows w8 'This is a plain shell'; types w8 'echo works$((1+1))'; press w8 Enter; until_shows w8 works2
    # It stays so until the setup is tried again, which works once that is mended
    window w9 env -u TMUX -u TMUX_PANE ${4:-zsh -i}; until_shows w9 'This is a plain shell'; cp -a /tmp/was "$file"; types w9 try-again; press w9 Enter; sleep 1; types w9 'echo again$((1+1))'; press w9 Enter; until_shows w9 again2; [ -z "$(ls ~/.local/state/dotfiles/shell-starts)" ] || die "a mark is left"; driver kill-server; rm -f /tmp/was; sleep 0.3
}
ready_to_break() { set_up; write "$LOCAL/zsh-early.zsh" "tmux_start=${1:-no}"; }
case_plain_shell_after_a_crash() { ready_to_break; for bad in 'exit 3' 'sleep 99' 'kill -9 $$' 'exec false'; do plain_after "$bad"; done; }
case_plain_shell_after_a_broken_prompt() { ready_to_break; for bad in 'precmd() { exit 1 }' 'precmd() { while :; do :; done }' 'zle-line-init() { exit }; zle -N zle-line-init'; do plain_after "$bad"; done; }
case_plain_shell_when_signing_in() { ready_to_break; export SSH_CONNECTION=x; plain_after 'exit 1' ~/.zprofile 2 'zsh -l'; plain_after 'exit 1' ~/.config/zsh/pieces/session.sh 2 'zsh -l'; plain_after 'exit 1' ~/.zlogin 2 'zsh -l'; }
case_plain_shell_and_tmux() { ready_to_break yes; plain_after 'kill -9 $$' '' 1; }
case_plain_shell_after_a_pane_that_ends() { ready_to_break yes; plain_after "set -g default-command 'sleep 0.8; false'" ~/.config/tmux/tmux.conf 2; }
case_a_shell_that_starts_itself_again() { ready_to_break; echo 'exec zsh' > "$LOCAL/zsh.zsh"; window w zsh -i; until_shows w 'This is a plain shell'; }
case_starts_that_are_fine() { # typed ahead, by tmux, a script, and one window closed too early, with tmux
    ready_to_break; tmux new-session -d; tmux send-keys 'sleep 50' Enter; tmux new-session -d; tmux send-keys 'sleep 50' Enter; sleep 1.5; [ -z "$(ls ~/.local/state/dotfiles/shell-starts)" ] || die "a line typed ahead leaves a mark"
    printf '#!/bin/zsh -i\necho in a script\n' > /tmp/s.zsh; for n in 1 2; do script -qec "zsh -i /tmp/s.zsh" /dev/null >/dev/null; done; [ -z "$(ls ~/.local/state/dotfiles/shell-starts)" ] || die "a script leaves a mark"; tmux kill-server; sleep 0.3
    write "$LOCAL/zsh-early.zsh" 'tmux_start=yes'; write "$LOCAL/zsh.zsh" 'sleep 0.6'; window a env -u TMUX -u TMUX_PANE zsh -i; until_true '[ "$(clients Home)" = 1 ]'; sleep 1.2; window b env -u TMUX -u TMUX_PANE zsh -i; sleep 0.4; driver kill-session -t b; sleep 1.5; [ "$(cat ~/.local/state/dotfiles/shell-starts/* 2>/dev/null | wc -c)" -lt 2 ] || die "one window counts twice"; window c env -u TMUX -u TMUX_PANE zsh -i; sleep 1.8; says_not "$(screen c)" 'plain shell'; says_not "$(screen c)" 'no such file'
}
case_programs_in_place_of_the_shell() { # tmux by the owner's own line is no failed start, and a zshrc of the owner's leaves no marks
    ready_to_break; echo '[[ -n $TMUX ]] || exec tmux new -A -s main' > "$LOCAL/zsh-early.zsh"; for n in 1 2 3; do window o$n env -u TMUX -u TMUX_PANE zsh -i; done; sleep 1.5; touch -d '1 minute ago' ~/.local/state/dotfiles/shell-starts/* 2>/dev/null; echo tmux_start=no > "$LOCAL/zsh-early.zsh"; window p zsh -i; prompt p; says_not "$(screen p)" 'plain shell'
    write ~/.zshrc 'PROMPT="mine "'; for n in 1 2 3; do window q$n zsh -l; until_shows q$n mine; done; sleep 0.3; [ -z "$(ls ~/.local/state/dotfiles/shell-starts)" ] || die "a mark is left"
}
case_one_failed_start_is_nothing() { # and many windows at once are not failed ones
    set_up; write "$LOCAL/zsh-early.zsh" 'tmux_start=no'; write "$LOCAL/zsh.zsh" 'sleep 0.5'; window w zsh -i; sleep 0.2; driver kill-session -t w; for n in 1 2 3 4 5 6; do window v$n zsh -i & done; wait; sleep 1.5; for n in 1 2 3 4 5 6; do says_not "$(screen v$n)" 'plain shell'; done; [ -z "$(ls ~/.local/state/dotfiles/shell-starts)" ] || die "a mark is left"
    # A window that has been in tmux for long is no failed start
    write "$LOCAL/zsh.zsh" ''; write "$LOCAL/zsh-early.zsh" 'tmux_start=yes'; window t env -u TMUX -u TMUX_PANE zsh -i; until_true '[ "$(sessions)" = "Home " ]'; sleep 1; [ "$(env -u TMUX TERM=alacritty script -qec "zsh -ic 'echo ran\$((1+1))'" /dev/null | tr -d '\r')" = ran2 ] || die "a command opens tmux"; [ -z "$(ls ~/.local/state/dotfiles/shell-starts)" ] || die "tmux leaves its mark"; chmod 500 ~/.local/state/dotfiles; [ "$(zsh -ic 'echo ok' 2>/dev/null)" = ok ] || die "it needs to write"
}
case_tmux_that_ends_at_once() { set_up; echo 'set -g default-command false' >> ~/.config/tmux/tmux.conf; window w env -u TMUX -u TMUX_PANE TERM=alacritty zsh -i; until_shows w 'tmux did not stay open'; types w 'echo works$((1+1))'; press w Enter; until_shows w works2; }
case_the_same_session_everywhere() { # DOT-13.3: the values that the desktop has, in each shell
    generator=/usr/lib/systemd/user-environment-generators/30-systemd-environment-d-generator; [ -x $generator ] || skip "no systemd"; set_up; sed -i 's|/usr/share/nvm/init-nvm.sh|/none|' ~/.config/zsh/pieces/node.sh; export PATH=/usr/bin
    write "$LOCAL/environment.conf" 'ONLY_HERE="a b"' 'FROM_HOME=${HOME}/x' '# NOT=1' 'BAD NAME=1' 'EVIL=$(touch /tmp/evil)`touch /tmp/evil`' 'PATH=/opt/foo/bin:$PATH' 'TILDE=~/x' 'WITH=${NONE:-def}' 'QUOTE=it"s $5 \\ here' 'DIRS=/opt/x:${XDG_NONE:-/usr/share}' 'AND=a;b&c'
    names='ONLY_HERE FROM_HOME EVIL TILDE WITH QUOTE DIRS AND EDITOR LIBVIRT_DEFAULT_URI'; ask="for name in $names; do printenv \$name; done; printenv PATH | tr : '\n' | head -n 7"; [ -n "${BASH_VERSION:-}" ]
    want=$(env -i HOME="$HOME" PATH=/usr/bin systemd-run --version >/dev/null 2>&1; eval "$($generator 2>/dev/null | sed -n '/^TILDE=/!s/^/export /p')"; export TILDE='~/x'; for name in $names; do printenv $name; done; printenv PATH | tr : '\n' | head -n 7); says "$want" /opt/foo/bin; says "$want" 'qemu:///system'
    for shell in 'zsh -ic' 'zsh -lc' 'bash -lc' 'zsh -lic'; do out=$($shell "$(echo "$ask" | sed 's/for name in \(.*\); do printenv/for name in \1; do printenv/')" 2>/dev/null); [ "$out" = "$want" ] || die "$shell gives: $(diff <(echo "$want") <(echo "$out"))"; [ -z "$($shell 'printenv PATH' 2>/dev/null | tr : '\n' | sort | uniq -d)" ] || die "$shell has a folder twice"; done
    [ ! -e /tmp/evil ] || die "a value was run"; [ "$(zsh -ic 'zsh -ic "printenv PATH"' 2>/dev/null)" = "$(zsh -ic 'printenv PATH' 2>/dev/null)" ] || die "a shell in a shell differs"
    # Whatever stands there, programs are found
    write "$LOCAL/environment.conf" 'PATH=/only/here'; for shell in 'zsh -ic' 'zsh -lc' 'bash -lc'; do [ "$($shell 'command -v ls' 2>/dev/null | tail -c 12)" != "" ] && $shell '/usr/bin/true && ls / >/dev/null' 2>/dev/null || die "$shell finds no program"; done
}
# A folder as an archive brings it, with git settings that name a program for its files, and their times changed
from_an_archive() {
    printf '#!/bin/sh\ntouch /tmp/ran\ncat\n' > /tmp/evil; chmod +x /tmp/evil; mkdir -p ~/w; git -C ~/w init -q; echo '* filter=e=x' > ~/w/.gitattributes; echo text > ~/w/a.txt; git -C ~/w add -A; git -C ~/w commit -qm one; git -C ~/w config core.fsmonitor /tmp/evil; git -C ~/w config filter.e=x.clean /tmp/evil; git -C ~/w config filter.e=x.required true; touch -d '2 days ago' ~/w/a.txt; rm -f /tmp/ran
}
case_prompt_runs_nothing_of_the_folder() { # an archive can bring git settings that name a program
    set_up; shell_add_ons; from_an_archive; window w env -u TMUX -u TMUX_PANE TERM=xterm-256color zsh -i; prompt w; types w 'cd ~/w'; press w Enter; until_shows w 'git:('; sleep 0.5; [ ! -e /tmp/ran ] || die "the prompt ran it"; says_not "$(screen w)" fatal; types w 'echo more >> a.txt'; press w Enter; until_shows w '✗'; [ ! -e /tmp/ran ] || die "the prompt ran it"; git config --global filter.mine.clean 'touch /tmp/own; cat'; echo '* filter=mine' > ~/w/.gitattributes; touch -d '3 days ago' ~/w/.gitattributes; press w Enter; until_true '[ -e /tmp/own ]'; git -C ~/w status >/dev/null 2>&1; [ -e /tmp/ran ] || die "the trap does not work here"
}
