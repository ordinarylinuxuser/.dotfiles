# Files under names the setup had before. Read by cases.sh.
# shellcheck shell=bash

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
    old_files; fake chezmoi 'case " $* " in *" apply "*) exit 1;; esac; exec /usr/bin/chezmoi "$@"'; asks w apply; answer w 'These old files' s; answer w 'Go ahead?' y; until_shows w 'ended with 1'; [ -f ~/.aliases.zsh ] && [ -f ~/.fzf.conf.zsh ] || die "removed though the new ones did not arrive"; says "$(said w)" 'Old files that were left, since not everything else worked:'; says "$(said w | sed '1,/Old files that were left/d')" .aliases.zsh
}
# Every way a shell may still read an old file keeps it, and what no shell reads does not
case_old_files_and_their_readers() {
    old_files; quietly >/dev/null || die "set-up failed"; cp -a ~ /tmp/ready
    afresh() { find ~ -mindepth 1 -delete; cp -a /tmp/ready/. ~; }
    for place in .oh-my-zsh/custom/mine.zsh .zshrc.d/10.zsh .config/shell/common .aliases .bashrc; do for text in 'source ~/.aliases.zsh' 'for f in ~/.*.zsh(N); do source $f; done' 'for f in ~/.{aliases,hist.conf}.zsh; do . $f; done' 'for f in aliases; do source ~/.$f.zsh; done' 'source $HOME/.alias*' $'print "caf\xe9"; source ~/.aliases.zsh'; do
        afresh; write ~/"$place" '# a comment' "$text"; out=$(quietly); says "$out" ".aliases.zsh, named in ~/$place"
    done; done
    afresh; ln -sf ~/.aliases.zsh ~/.config/zsh/more.zsh; says "$(quietly)" '.aliases.zsh, named in ~/.config/zsh/more.zsh'
    afresh; ln -s ../zsh ~/.config/zsh/loop; out=$(quietly) || die "a loop of links ends the run: $out"; says "$out" 'can be searched'
    afresh; write "$LOCAL/leave-out" '.config/zsh/pieces/aliases.zsh'; says "$(quietly)" '.aliases.zsh, since ~/.config/zsh/pieces/aliases.zsh is not the shared one here'
    for place in .zsh_history .zshrc.pre-oh-my-zsh .config/zsh/.zsh_history .zshrc.bak; do afresh; write ~/"$place" 'source ~/.aliases.zsh'; says "$(quietly)" '.aliases.zsh, which differs from'; done
    afresh; rm ~/.aliases.zsh ~/.fzf.conf.zsh; mkdir -m 000 ~/.config/zsh/closed; out=$(quietly) || die "a closed folder ends the run: $out"; says_not "$out" 'Old files'
}
case_a_start_file_outside_the_home_folder() { # ZDOTDIR can be anywhere
    old_files; quietly >/dev/null || die "not set up"; write /tmp/zd/.zshrc 'source ~/.aliases.zsh'; export ZDOTDIR=/tmp/zd; says "$(quietly)" '.aliases.zsh, named in /tmp/zd/.zshrc'
}
