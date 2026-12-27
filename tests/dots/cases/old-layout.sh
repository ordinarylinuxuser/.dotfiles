# Machines on the old layout, which this version must not change. Read by cases.sh.
# shellcheck shell=bash

# Machines in use are linked to the old layout: this version must not change them
old_machine() {
    publish /old old; git clone -q $UP "$DOTFILES"; (cd "$DOTFILES" && stow .) || die "stow failed"
}
sync() { (cd /tmp && bash "$DOTFILES/sync-dotfiles.sh" > /tmp/sync 2>&1) || die "the sync failed: $(cat /tmp/sync)"; }
links() { find "$HOME" -path "$DOTFILES" -prune -o -type l -printf '%p -> %l\n' | sort; }
# Old files that got a fix since, because no machine in use has an edit of its own in them, and
# one that held a private address (D-DOT-037). The server's backups are in the private repo now: only the
# server uses them, and it changes over to those before it gets a version without these (D-DOT-062)
FIXED='/\.fzf\.conf\.zsh$|/\.hist\.conf\.zsh$|/\.config/tmux/sesh-list\.sh$|/scripts/work-vm\.sh$|/scripts/server_backup/[^/]*$'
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
    git -C "$DOTFILES" ls-files | grep -vE '^(docs|home|bin|lib|tests|tools|system|scripts|\.workflow|\.claude|\.github)/|^(AGENTS|CLAUDE|README)\.md$|^(package\.json|pnpm-lock\.yaml|sync-dotfiles\.sh)$|^\.(git|stow|chezmoi)[a-z-]*$' > /tmp/files
    [ "$(wc -l < /tmp/files)" -gt 50 ] || die "too few old files found"
    while IFS= read -r file; do
        chezmoi --source "$DOTFILES" --persistent-state /tmp/s.db cat "$HOME/$file" 2>/dev/null | cmp -s - "$DOTFILES/$file" && continue
        (cd "$DOTFILES" && sha256sum "$file") | grep -qxFf /tmp/known || echo "$file"
    done < /tmp/files > /tmp/drift
    [ ! -s /tmp/drift ] || die "changed since the copy in home/ was made; change both, or give the reason in tests/dots/old-layout.txt: $(cat /tmp/drift)"
}
