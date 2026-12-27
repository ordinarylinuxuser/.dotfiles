# A machine that is still on the old layout, linked with stow to a clone from before. A fresh clone beside it
# says what is so there, and changes nothing before dots adopt. Read by cases.sh.
# shellcheck shell=bash

old_machine() {
    publish /old old; git clone -q $UP "$DOTFILES"; (cd "$DOTFILES" && stow -t ~ .) || die "stow failed"
}
# dots is that of the fresh clone from here on, as on a machine that is about to move
beside_it() { OLD_CLONE=$DOTFILES; publish /new new; DOTFILES=~/.dotfiles-new; git clone -q $UP "$DOTFILES"; }
links() { find "$HOME" -path "$OLD_CLONE" -prune -o -path "$DOTFILES" -prune -o -type l -printf '%p -> %l\n' | sort; }
contents() { find -L "$HOME" -path "${OLD_CLONE:-$DOTFILES}" -prune -o -path ~/.dotfiles-new -prune -o -type f -print0 | sort -z | xargs -0 md5sum; }
case_old_layout_linked_folders() {
    old_machine; [ -L ~/.config ] || die "stow did not link the whole folder"; beside_it
    write "$LOCAL/zsh.zsh" 'export SECRET=1'; clean
    out=$(dots status); says "$out" 'really inside a git checkout'; says "$out" '~/.dotfiles-new/bin/dots adopt'
}
case_old_layout_with_edits() {
    mkdir -p ~/.config ~/.local/share; old_machine; echo 'alias mine=1' >> "$DOTFILES/.zshrc"; beside_it
    out=$(dots status); says "$out" $'Changed here:\n  .zshrc\n\n'; says "$out" $'  .bash_profile\n'
    says "$(dots diff .zshrc)" '- alias mine=1'
    git -C "$OLD_CLONE" commit -qam 'mine, never shared'; says "$(dots status)" $'Changed here:\n  .zshrc\n\n'
    out=$(dots diff 2>&1) || die "diff failed: $out"; says "$out" '- alias mine=1'; says_not "$out" 'No such file'; says_not "$out" '── .config/tmux/tmux.conf'
}
case_old_layout_elsewhere() { # the old clone may be anywhere in the home folder
    DOTFILES=~/elsewhere/repo; mkdir -p ~/.config ~/.local/share; old_machine; echo 'alias mine=1' >> "$DOTFILES/.zshrc"; beside_it
    out=$(dots status); says "$out" $'Changed here:\n  .zshrc\n\n'; says "$out" 'To move this machine over from the old layout'
    # Only the link to the scripts, which leads to those of the old clone, is no file of git there
    [ "$(sed -n '/^Here before/,/^$/p' <<< "$out" | grep '^  ')" = '  scripts' ] || die "$out"
}
case_old_layout_and_an_update() { # one that an older dots there starts says what to type, and SEC-055: no sign-in that stands in the address
    mkdir -p ~/.config ~/.local/share; old_machine; beside_it; machine server; choose '"shell"'; git -C "$OLD_CLONE" fetch -q; newest=$(git -C "$OLD_CLONE" rev-parse origin/master); before=$(links; contents)
    asks w update --from "$OLD_CLONE" "$newest"; until_shows w 'ended with 1'; says "$(said w)" "git clone $UP ~/.dotfiles-new"
    again; git -C "$OLD_CLONE" remote set-url origin https://me:sesame@example.com/x.git; asks w update --from "$OLD_CLONE" "$newest"; until_shows w 'ended with 1'; says "$(said w)" 'https://example.com/x.git'; says_not "$(said w)" sesame # gitleaks:allow
    [ "$before" = "$(links; contents)" ] && [ "$(git -C "$OLD_CLONE" rev-parse HEAD)" != "$newest" ] || die "it changed a linked machine"
}
