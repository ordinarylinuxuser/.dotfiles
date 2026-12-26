# dots share: a change made here, to a pull request (DOT-03). Read by cases.sh.
# shellcheck shell=bash

# A machine that is set up, with a stand-in for gh that keeps what it was given
sharing() { # the pieces
    have_gitleaks; new_machine server; choose "$1"; quietly >/dev/null 2>&1; : > /tmp/gh
    fake gh 'case "$1 $2" in "api "*) echo false ;; "pr view") exit 1 ;; "pr create") [ ! -e /tmp/gh-off ] || { echo "not signed in" >&2; exit 1; }; echo "$*" >> /tmp/gh; echo https://example.com/pull/1 ;; esac'
}
tmux_conf=.config/tmux/tmux.conf
# Two changes far apart in one file: the first line, and one after the last
two_changes() { sed -i '1i # top of mine' ~/$tmux_conf; echo '# end of mine' >> ~/$tmux_conf; }
branches() { git -C $UP for-each-ref --format='%(refname:short)' refs/heads | grep -v '^master$'; }
clone_state() { git -C "$DOTFILES" status --porcelain; git -C "$DOTFILES" rev-parse HEAD; git -C "$DOTFILES" symbolic-ref HEAD; cat "$DOTFILES/home/dot_config/tmux/tmux.conf"; }
case_share_one_part() { # DOT-03.1 to 4: one of two parts, seen first, on a branch with a pull request
    sharing '"sessions"'; two_changes; mine=$(cat ~/$tmux_conf); before=$(clone_state); asks w share; answer w 'Numbers to tick' 2; until_shows w '[x]'; answer w 'Numbers to tick' ''
    until_shows w 'What does it do'; out=$(said w); says "$out" 'This becomes public'; says "$out" '+ # top of mine'; says_not "${out##*This becomes public}" 'end of mine'; says "$out" 'No private details found'; [ -z "$(branches)" ] || die "it left before the yes"
    until_shows w 'q stops:'; sleep 0.3; types w 'a line at the top'; press w Enter; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'https://example.com/pull/1'; says "$(said w)" 'is for you to merge'; [ "$(branches)" = dotfiles/a-line-at-the-top ] || die "branches: $(branches)"
    diff <(git -C $UP show master:home/dot_config/tmux/tmux.conf) <(git -C $UP show dotfiles/a-line-at-the-top:home/dot_config/tmux/tmux.conf) > /tmp/d; [ "$(cat /tmp/d)" = $'0a1\n> # top of mine' ] || die "it shared $(cat /tmp/d)"
    [ "$(git -C $UP log -1 --format=%s dotfiles/a-line-at-the-top)" = 'dotfiles: a line at the top' ] && [ "$(git -C $UP diff --name-only master dotfiles/a-line-at-the-top | wc -l)" = 1 ] || die "not one file"; says "$(cat /tmp/gh)" '--base master'; says_not "$(cat /tmp/gh)" merge
    [ "$before" = "$(clone_state)" ] && [ "$mine" = "$(cat ~/$tmux_conf)" ] || die "the clone or the file here changed"; [ -z "$(git -C "$DOTFILES" branch --list 'dotfiles/*')" ] && [ -z "$(notes)" ] || die "something is left"
}
case_share_then_apply_then_merge() { # the change stays before the merge, and is no difference after it
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; asks w share; answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; answer w 'What does it do' '' ; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    quietly >/dev/null 2>&1; grep -q 'end of mine' ~/$tmux_conf || die "apply took the change away"; git -C $WORK fetch -q; git -C $WORK merge -q --squash "origin/$(branches)" >/dev/null && git -C $WORK commit -qm merged && git -C $WORK push -q origin HEAD:master
    again; asks w update; yes_if_asked; until_shows w 'ended with 0'; grep -q 'end of mine' ~/$tmux_conf || die "the update took it away"; out=$(dots status 2>&1); says_not "$out" "$tmux_conf"
    again; asks w share; until_shows w 'nothing to share'
}
case_share_stops_a_private_detail() { # with the file and line, back to the list, and nothing leaves
    sharing '"sessions"'; two_changes; echo 'set -g @host 192.168.7.7' >> ~/$tmux_conf; objects=$(find "$DOTFILES/.git/objects" -type f | wc -l); asks w share; answer w 'Numbers to tick' '2 3'; answer w 'Numbers to tick' ''; until_shows w 'Private details, so this cannot be shared'; says "$(said w)" "tmux.conf, line"; says "$(said w)" 'an address of a private network' # gitleaks:allow
    press w Enter; answer w 'Numbers to tick' 3; answer w 'Numbers to tick' ''; until_shows w 'No private details found'; until_shows w 'q stops:'; sleep 0.3; types w 'nas at 192.168.7.7'; press w Enter; until_shows w 'That has a private detail'; answer w 'q stops' q; until_shows w 'ended with 1'; [ "$objects" = "$(find "$DOTFILES/.git/objects" -type f | wc -l)" ] || die "what was stopped is in the clone"; [ -z "$(branches)" ] || die "it left" # gitleaks:allow
}
case_share_in_the_list() { # Space ticks a part, and a file ticks all its parts
    sharing '"sessions"'; two_changes; in_list 130 34 share; until_shows w 'What do you want to share?'; says "$(screen w)" '2 parts'; go_to "$tmux_conf"; says_not "$(screen w)" 'No such file'; key Space '2 to share'; key Space 'nothing ticked yet'; go_to 'end of mine'; until_shows w 'Your other machines would get this'; key Space '1 to share'; press w Enter
    until_shows w 'This becomes public'; says "$(screen w)" '+ # end of mine'; says_not "$(screen w)" 'top of mine'; answer w 'What does it do'; until_shows w 'Go ahead?'; press w '' Enter; until_shows w 'ended with 1'; says "$(said w)" 'Nothing left this machine'; [ -z "$(branches)" ] || die "it left"
}
case_share_without_a_network() { # DOT-03.6: safe on a branch, dots check says so, and it can be sent later
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; mv $UP $UP.off; asks w share; answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 1'; out=$(said w); says "$out" 'There is no network'; says_not "$out" 'Sending'; says "$out" 'dots share --send dotfiles/change-tmux-conf'
    says "$(dots check 2>&1 </dev/null)" 'dotfiles/change-tmux-conf'; mv $UP.off $UP; touch /tmp/gh-off; again; asks w share --send dotfiles/change-tmux-conf; until_shows w 'ended with 1'; says "$(said w)" 'has no pull request yet'; [ "$(branches)" = dotfiles/change-tmux-conf ] || die "not sent"
    rm /tmp/gh-off; again; asks w share --send dotfiles/change-tmux-conf; until_shows w 'ended with 0'; [ -z "$(notes)" ] || die "still noted: $(notes)"; grep -q 'end of mine' ~/$tmux_conf || die "the change is gone"
}
case_share_a_template() { # its result cannot be copied back, so the template is opened beside the difference
    sharing '"gaming"'; echo 'mine=1' >> ~/.config/MangoHud/MangoHud.conf; fake ed-it 'echo "mine=1" >> "$1"'; asks w share; until_shows w 'made from a template'; again; LIST_ENV="DOTS_PLAIN=yes EDITOR=ed-it" open_dots w 150 40 share .config/MangoHud/MangoHud.conf
    answer w 'Enter goes on' ''; says "$(said w)" '+mine=1'; answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'; [ "$(git -C $UP show "$(branches):home/dot_config/MangoHud/MangoHud.conf.tmpl")" = "$(cat $WORK/home/dot_config/MangoHud/MangoHud.conf.tmpl; echo mine=1)" ] || die "not the template with the line"
}
case_share_refuses() { # without a terminal, the check, or the newest version
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; out=$(dots share 2>&1 </dev/null) && die "without a terminal"; says "$out" 'needs a terminal'
    git -C "$DOTFILES" config --unset core.hooksPath; asks w share; until_shows w 'ended with 1'; says "$(said w)" 'not checked for private details'; says "$(dots check 2>&1 </dev/null)" 'would not be stopped here'; git -C "$DOTFILES" config core.hooksPath tools/hooks
    again; asks w share --what; until_shows w 'ended with 1'; says "$(said w)" 'dots share does not take: --what'; again; asks w share .config/nothing; until_shows w 'ended with 1'; says "$(said w)" '.config/nothing is no file of the setup'; echo '# newer' >> $WORK/home/dot_config/tmux/tmux.conf; commit newer; again; asks w share; until_shows w 'ended with 1'; says "$(said w)" 'dots update first'; [ -z "$(branches)" ] || die "it left"
    git -C "$DOTFILES" branch mine; again; asks w share --send mine; until_shows w 'ended with 1'; says "$(said w)" 'is no change that dots share left'; [ -z "$(branches)" ] && git -C "$DOTFILES" show-ref -q refs/heads/mine || die "a branch nobody looked at went out"
}
share_all() { asks w share; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with'; }
# A GitHub that merges by itself, where its check has to pass
github_merges() { # what its check says: SUCCESS or FAILURE
    fake gh 'cd ~/.dotfiles; case "$1 $2" in
"api repos/{owner}/{repo}") echo true ;;
"api repos/{owner}/{repo}/rules/branches/master") [ ! -e /tmp/silent ] || exit 1; [ -e /tmp/no-rule ] && echo false || echo true ;;
"pr create") echo "$*" >> /tmp/gh; echo https://example.com/pull/1 ;;
"pr merge") echo "$*" >> /tmp/gh; [ ! -e /tmp/not-allowed ] || exit 1; [ ! -e /tmp/lost ] || lost=yes; echo '"$1"' > /tmp/verdict; [ -z "$lost" ] || exit 1 ;;
"pr view") [ -e /tmp/verdict ] || exit 1; case "$*" in *autoMergeRequest*) echo taken; exit ;; esac; [ "$(cat /tmp/verdict)" = SUCCESS ] || { echo "OPEN failed"; exit; }; [ -e /tmp/merged ] || { touch /tmp/merged; b=$(git -C '$UP' for-each-ref --format="%(refname:short)" refs/heads | grep -v "^master$"); git -C '$WORK' fetch -q; git -C '$WORK' merge -q --squash "origin/$b" >/dev/null; git -C '$WORK' commit -qm "merged (#1)"; [ ! -e /tmp/more ] || { echo x > '$WORK'/docs/more; git -C '$WORK' add -A; git -C '$WORK' commit -qm more; }; git -C '$WORK' push -q origin HEAD:master; [ ! -e /tmp/taken-again ] || git -C '$WORK' push -q -f origin HEAD~1:"$b"; }; echo "MERGED " ;;
esac'
}
case_share_to_the_end() { # merged by GitHub and taken in here, with one yes; the rest of the file stays the owner's
    sharing '"sessions"'; two_changes; mine=$(cat ~/$tmux_conf); github_merges SUCCESS; asks w share; answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; until_shows w 'that GitHub merges once its check passes'; says_not "$(said w)" 'set up'; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'This machine has it too'
    grep -q -- '--auto --squash --match-head-commit' /tmp/gh || die "not by itself: $(cat /tmp/gh)"; [ "$(head_of "$DOTFILES")" = "$(git -C $UP rev-parse master)" ] || die "the clone did not move"; [ "$mine" = "$(cat ~/$tmux_conf)" ] && [ -z "$(notes)" ] && [ -z "$(branches)" ] || die "something is left: $(notes) $(branches)"; clean
    quietly >/dev/null 2>&1; [ "$mine" = "$(cat ~/$tmux_conf)" ] || die "apply took the rest away"; rm -f /tmp/merged /tmp/verdict; again; asks w share; until_shows w 'Numbers to tick'; says "$(screen w)" '1 part'; says "$(screen w)" 'end of mine'; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says_not "$(dots status 2>&1)" "$tmux_conf"
}
case_share_when_github_does_not_merge() { # a check that fails, a repo that asks for none, one that does not allow it, and more that is new
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; before=$(head_of "$DOTFILES"); github_merges FAILURE; share_all; says "$(said w)" 'a check on GitHub failed'; says "$(said w)" 'ended with 1'; git -C $UP branch -q -D "$(branches)"
    rm -f /tmp/verdict /tmp/gh; touch /tmp/no-rule; again; share_all; says "$(said w)" 'is for you to merge'; ! grep -q 'pr merge' /tmp/gh || die "it would be merged unchecked"; says "$(said w)" 'that you merge yourself'; rm /tmp/no-rule; touch /tmp/not-allowed; git -C $UP branch -q -D "$(branches)"; again; share_all; says "$(said w)" 'did not say whether it will merge'; rm /tmp/not-allowed; git -C $UP branch -q -D "$(branches)"; touch /tmp/silent; rm -f /tmp/verdict; again; share_all; says "$(said w)" 'where it is set up for that'; says "$(said w)" 'did not say whether'; rm /tmp/silent; git -C $UP branch -q -D "$(branches)"
    github_merges SUCCESS; touch /tmp/more; again; share_all; says "$(said w)" 'dots update'; [ "$before" = "$(head_of "$DOTFILES")" ] || die "it took in what nobody saw"; [ -z "$(notes)" ] || die "it is noted: $(notes)"
}
case_share_with_more_to_do_here() { # a file that waits for the owner's yes is not written along the way, nor one that was deleted
    sharing '"sessions", "info"'; echo '# end of mine' >> ~/$tmux_conf; echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q; before=$(head_of "$DOTFILES"); github_merges SUCCESS; asks w share $tmux_conf; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'
    ! grep -q newer ~/.config/fastfetch/config.jsonc || die "it was written"; [ "$before" = "$(head_of "$DOTFILES")" ] || die "the clone moved, with a file that waits"; says "$(said w)" 'dots update'
    again; asks w update; yes_if_asked; until_shows w 'ended with 0'; rm ~/.config/fastfetch/config.jsonc /tmp/merged /tmp/verdict; echo '# more' >> ~/$tmux_conf; again; asks w share $tmux_conf; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'has it too'; [ ! -e ~/.config/fastfetch/config.jsonc ] || die "a file that was deleted is back"
}
case_share_waits_for_github() { # not for ever, and what it says is what it knows
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; for row in 'exit 1=could not be asked' 'echo "OPEN "=not merged yet' 'echo "CLOSED "=it was closed'; do
        fake gh 'case "$1 $2" in "api "*) echo true ;; "pr create") echo https://example.com/pull/1 ;; "pr view") '"${row%%=*}"' ;; esac'; again; LIST_ENV="DOTS_PLAIN=yes DOTS_WAIT=5" open_dots w 150 40 share; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with'; says "$(said w)" "${row#*=}"; git -C $UP branch -q -D "$(branches)"
    done
}
case_share_asks_github_the_right_thing() { # its questions, on answers as GitHub gives them
    command -v jq >/dev/null || skip "jq is not installed"; source /new/lib/dots/send.sh; grep -qx " *name: $CHECK_NAME" /new/.github/workflows/private-details.yml || die "the check has another name"
    rule() { echo '[{"type":"deletion"},{"type":"required_status_checks","parameters":{"required_status_checks":[{"context":"'"$1"'"}]}}]' | jq -r "$ASKS_FOR_CHECK"; }; [ "$(rule "$CHECK_NAME") $(rule other) $(echo '[{"type":"deletion"}]' | jq -r "$ASKS_FOR_CHECK")" = 'true false false' ] || die "the rule is misread"
    goes() { echo '{"state":"'"$1"'","statusCheckRollup":[{"name":"other","conclusion":"FAILURE"},{"name":"'"$CHECK_NAME"'","conclusion":"'"$2"'"}]}' | jq -r "$HOW_IT_GOES"; }; [ "$(goes OPEN ''),$(goes OPEN SUCCESS),$(goes OPEN FAILURE),$(goes OPEN TIMED_OUT),$(goes MERGED SUCCESS)" = 'OPEN ,OPEN ,OPEN failed,OPEN failed,MERGED ' ] || die "the state is misread"
    took() { echo "$1" | jq -r "$TOOK_THE_MERGE"; }; [ "$(took '{"state":"OPEN","autoMergeRequest":null}'),$(took '{"state":"OPEN","autoMergeRequest":{"enabledAt":"x"}}'),$(took '{"state":"MERGED","autoMergeRequest":null}')" = ',taken,taken' ] || die "the merge is misread"
}
case_share_takes_in_only_what_was_seen() { # scripts that are newer, a run that was stopped, a branch of another machine, an answer that got lost
    sharing '"sessions", "helpers"'; echo '# end of mine' >> ~/$tmux_conf; echo 'echo never seen' >> $WORK/scripts/connect_vm.sh; commit 'another machine'; before=$(head_of "$DOTFILES"); github_merges SUCCESS; touch /tmp/taken-again; share_all; says "$(said w)" 'dots update'; [ "$before" = "$(head_of "$DOTFILES")" ] || die "it took in a script that nobody saw"; [ "$(branches)" = dotfiles/change-tmux-conf ] || die "the branch of another machine is gone"
    git -C $UP branch -q -D dotfiles/change-tmux-conf; rm -f /tmp/taken-again /tmp/merged /tmp/verdict; again; asks w update; yes_if_asked; until_shows w 'ended with 0'; echo '# more' >> ~/$tmux_conf; echo .zshrc > ~/.local/state/dotfiles/unfinished-restore; touch /tmp/lost; before=$(head_of "$DOTFILES"); again; share_all; says "$(said w)" 'GitHub merges it once'; says "$(said w)" 'dots update'; [ -e ~/.local/state/dotfiles/unfinished-restore ] && [ "$before" = "$(head_of "$DOTFILES")" ] || die "the stopped restore is forgotten"
}
case_share_ends() { # DOT-03.6: nothing is left to do for ever: merged by hand, a branch that is gone, a name that is taken
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; touch /tmp/gh-off; share_all; says "$(said w)" 'has no pull request yet'; says "$(dots check 2>&1 </dev/null)" 'which is on GitHub'; git -C "$DOTFILES" config --unset core.hooksPath; says "$(dots check 2>&1 </dev/null)" 'which is on GitHub'; git -C "$DOTFILES" config core.hooksPath tools/hooks
    git -C $WORK fetch -q; git -C $WORK merge -q --squash origin/dotfiles/change-tmux-conf >/dev/null; git -C $WORK commit -qm merged; git -C $WORK push -q origin HEAD:master :dotfiles/change-tmux-conf; rm /tmp/gh-off; again; asks w share --send dotfiles/change-tmux-conf; until_shows w 'ended with 0'; says "$(said w)" 'has this change already'; [ -z "$(branches)" ] && [ ! -s /tmp/gh ] && [ -z "$(notes)" ] || die "it was sent again"
    again; asks w update; yes_if_asked; until_shows w 'ended with 0'; echo '# more' >> ~/$tmux_conf; mv $UP $UP.off; again; share_all; mv $UP.off $UP; git -C "$DOTFILES" branch -q -D dotfiles/change-tmux-conf; says_not "$(dots check 2>&1 </dev/null)" 'not in a pull request'
    again; asks w share --send dotfiles/change-tmux-conf; until_shows w 'ended with 1'; says "$(said w)" 'is gone'; [ -z "$(notes)" ] || die "still noted"
    git -C $WORK push -q origin HEAD:dotfiles/change-tmux-conf; git -C "$DOTFILES" config push.followTags true; git -C "$DOTFILES" tag -a private -m x; again; share_all; says "$(said w)" 'ended with 0'; says "$(branches)" 'dotfiles/change-tmux-conf-2'; [ -z "$(git -C $UP tag)" ] || die "a tag went out"
}
case_share_says_who() { # who made it is seen, and never made up from the login name and the machine
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; git config --global committer.email other@example.com; share_all; says "$(said w)" 'Public with it: test <test@example.com>'; [ "$(git -C $UP log -1 --format='%ae %ce' "$(branches)")" = 'test@example.com test@example.com' ] || die "another one is in the commit"
    git config --global --unset user.email; again; asks w share; until_shows w 'ended with 1'; says "$(said w)" 'does not know who you are'
}
case_share_shows_all_that_goes() { # whatever a file in the repo or the owner's git says about how a difference looks
    sharing '"sessions"'; write $WORK/.gitattributes '* -diff'; commit attributes; git -C "$DOTFILES" pull -q; git config --global color.diff always; git config --global diff.interHunkContext 200; echo 'set -g @host 192.168.7.7' >> ~/$tmux_conf; sed -i '1i # top of mine' ~/$tmux_conf # gitleaks:allow
    asks w share; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; until_shows w 'Private details, so this cannot be shared'; says "$(said w)" '+ set -g @host 192.168.7.7'; says "$(said w)" '2 parts' # gitleaks:allow
}
case_share_what_it_cannot() { # each is named with why: emptied, deleted, not text, a script of the clone
    sharing '"sessions", "info", "helpers"'; : > ~/$tmux_conf; rm ~/.config/fastfetch/config.jsonc; echo '# mine' >> "$DOTFILES/scripts/work-vm.sh"; asks w share; until_shows w 'Numbers to tick'; says "$(screen w)" 'config.jsonc  it was deleted here'; answer w 'Numbers to tick' 1; press w 2 Enter; answer w 'Numbers to tick' ''; until_shows w 'would be empty'
    answer w 'goes back to the list' q; until_shows w 'ended with 1'; quietly >/dev/null 2>&1; cp "$DOTFILES/home/dot_config/tmux/tmux.conf" ~/$tmux_conf; printf 'a\0b\n' >> ~/$tmux_conf; again; asks w share .config/tmux; until_shows w 'it is not text'; again; cp "$DOTFILES/home/dot_config/tmux/tmux.conf" ~/$tmux_conf; cp "$DOTFILES/home/dot_config/fastfetch/config.jsonc" ~/.config/fastfetch/; asks w share; until_shows w 'ended with 0'; says "$(said w)" 'scripts/work-vm.sh'; again; asks w share scripts; until_shows w 'ended with 1'; says "$(said w)" 'so git shares them'
}
case_share_after_the_local_settings() { # DOT-03.5: a line that would win over the value of another machine is said
    sharing '"sessions"'; echo 'set -g status-interval 7' >> ~/$tmux_conf; asks w share; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; until_shows w 'it wins over them on every machine'; again; sed -i '$d; 1i # top' ~/$tmux_conf; asks w share; answer w 'Numbers to tick' 1; answer w 'Numbers to tick' ''; until_shows w 'q stops:'; says_not "$(said w)" 'wins over'
}
case_share_and_what_is_newer() { # a file that was kept at an update differs in two ways, and only one is the owner's
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; sed -i '3i # newer here' $WORK/home/dot_config/tmux/tmux.conf; commit newer; asks w update; answer w 'was changed here' k; answer w 'Go ahead?' y; until_shows w 'ended with 0'; again; asks w share; until_shows w 'Numbers to tick'; says "$(screen w)" '(newer in the shared setup) without: # newer here'
    answer w 'Numbers to tick' 1; until_shows w '[x]'; says "$(screen w)" '[ ]   2'; answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; until_shows w 'takes back what is newer'; answer w 'What does it do' q; until_shows w 'ended with 1'; again; share_all; says "$(said w)" 'ended with 0'; git -C $UP show "$(branches):home/dot_config/tmux/tmux.conf" > /tmp/sent; grep -q 'newer here' /tmp/sent && grep -q 'end of mine' /tmp/sent || die "it took the newer line back"
}
case_share_when_it_was_merged_with_an_edit() { # the pull request says that it is over
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; touch /tmp/gh-off; share_all; echo '# end, edited' >> $WORK/home/dot_config/tmux/tmux.conf; commit edited; fake gh 'case "$*" in *"| .state"*) [[ $* == *"$(git rev-parse dotfiles/change-tmux-conf)"* ]] && echo MERGED ;; "pr create"*) echo "$*" >> /tmp/gh ;; esac'; again; asks w share --send dotfiles/change-tmux-conf; until_shows w 'ended with 0'; says "$(said w)" 'is MERGED on GitHub'; [ ! -s /tmp/gh ] && [ -z "$(notes)" ] || die "it was sent again"
}
case_share_a_folder_with_a_file_that_waits() { # that one does not end the run, and by its own name it is said
    sharing '"sessions", "info"'; echo '# end of mine' >> ~/$tmux_conf; echo '// newer' >> $WORK/home/dot_config/fastfetch/config.jsonc; commit newer; git -C "$DOTFILES" pull -q; asks w share .config; until_shows w 'Numbers to tick'; says "$(screen w)" 'end of mine'; again; asks w share .config/fastfetch/config.jsonc; until_shows w 'ended with 0'; says "$(said w)" 'is not changed here'
}
case_share_without_gh() { # said before anything leaves, with how to get it
    sharing '"sessions"'; echo '# end of mine' >> ~/$tmux_conf; most_programs gh; rm /tmp/fake/gh; driver new-session -d -s w -x 150 -y 40 env DOTS_PLAIN=yes PATH=/tmp/fake:/most bash -c '"$1" share; echo "ended with $?"; exec sleep 99' _ "$DOTFILES/bin/dots"; until_shows w 'Numbers to tick'; says "$(said w)" 'pacman -S --needed github-cli'
}
case_share_any_text() { # a letter that is cut, or that is none, and names that git writes in another way
    sharing '"info"'; mkdir -p $WORK/home/dot_config/fastfetch; echo x > "$WORK/home/dot_config/fastfetch/a \"b\""; echo x > "$WORK/home/dot_config/fastfetch/c\\d"; commit names; git -C "$DOTFILES" pull -q; quietly >/dev/null 2>&1; printf '# %s\n' "$(printf 'é%.0s' $(seq 60))" > ~/.config/fastfetch/a\ \"b\"; printf '# caf\xe9\n' > ~/.config/fastfetch/c\\d
    asks w share; answer w 'Numbers to tick' '1 3'; says "$(screen w)" 'line 1  # éé'; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'; for name in 'a "b"' 'c\d'; do git -C $UP show "$(branches):home/dot_config/fastfetch/$name" | cmp - ~/.config/fastfetch/"$name" || die "$name is not the same"; done
}
case_share_hides_a_sign_in() { # that stands in the address of the repo
    source /new/lib/dots/terminal.sh; source /new/lib/dots/send.sh; echo "fatal: could not read Password for 'https://abcdef@example.com/x'" > /tmp/said; out=$(say_trouble /tmp/said 2>&1); says "$out" https://example.com; says_not "$out" abcdef
}
case_share_every_choice_of_parts() { # any of the parts gives the file with just those, also where lines go and come
    source /new/lib/dots/work-lists.sh; source /new/lib/dots/share.sh; WORK=/tmp/w CHECKOUT=/tmp/none; git init -q $CHECKOUT; mkdir -p $WORK; for seed in 1 2 3 4 5 6 51 52 53 56 61 62 63 64 65 66; do
        python3 - $seed <<'PY' || die "seed $seed"
import random, subprocess, sys, os, itertools, difflib
r = random.Random(int(sys.argv[1])); old = [f'line {i}\n' for i in range(30)]; new = []
for l in old:
    x = r.random()
    if x < .1: continue
    if x < .2: new.append('new ' + l); continue
    if x < .3: new += ['more\n'] * r.randint(1, 3)
    new.append(l)
if sys.argv[1] [0] in '56': old = [l[:6] + l[-2:] for l in old]; new = [l[:6] + l[-2:] for l in new]
if sys.argv[1] [0] in '6': old[-1] = old[-1].rstrip('\n')
if sys.argv[1] in '24': new[-1] = new[-1].rstrip('\n')
os.makedirs('/tmp/w/p', exist_ok=True); open('/tmp/w/p/was', 'w').writelines(old); open('/tmp/w/p/new', 'w').writelines(new)
PY
        rm -f $WORK/p/[0-9]*; git_diff --no-index -- $WORK/p/was $WORK/p/new | awk '/^@@/ { n++ } n { print > ("/tmp/w/p/" n) }'; n=$(ls $WORK/p | grep -c '^[0-9]*$')
        echo $WORK/p/was > $WORK/p/old; put_together $WORK/p $(seq "$n") || die "all parts of seed $seed"; cmp $WORK/p/result $WORK/p/new || die "all parts are not the new file"
        for part in $(seq "$n"); do put_together $WORK/p "$part" || die "part $part"; [ "$seed" -gt 4 ] || [ "$(diff $WORK/p/was $WORK/p/result | grep '^[<>]')" = "$(sed 1d "$WORK/p/$part" | grep '^[-+]' | sed 's/^-/< /; s/^+/> /')" ] || die "part $part of seed $seed gives another"; done
        odd=$(seq 1 2 "$n"); put_together $WORK/p $odd || die "the odd parts"; [ "$seed" -gt 4 ] || [ "$(diff $WORK/p/was $WORK/p/result | grep -c '^[<>]')" = "$(for p in $odd; do sed 1d "$WORK/p/$p" | grep '^[-+]'; done | wc -l)" ] || die "the odd parts of seed $seed"
    done
}
case_set_up_turns_the_check_on() { # DOT-04.4: for the clone, but never over hooks that are the owner's
    have_gitleaks; new_machine server; choose '"info"'; out=$(quietly 2>&1); [ "$(git -C "$DOTFILES" config core.hooksPath)" = tools/hooks ] || die "not on"; says_not "$out" 'would not be stopped'
    git -C "$DOTFILES" config --unset core.hooksPath; write /tmp/hook '#!/bin/sh'; ln -s /tmp/hook "$DOTFILES/.git/hooks/pre-commit"; out=$(quietly 2>&1); [ -z "$(git -C "$DOTFILES" config core.hooksPath)" ] || die "it took the owner's hooks away"; says "$out" 'Private details would not be stopped here'; says "$(dots check 2>&1 </dev/null)" 'would not be stopped here'
}
case_share_one_of_two_add_ons() { # the clone follows its own merge, and the raise that was not shared stays here
    sharing '"sessions"'; lock_file=.config/tmux/addons.lock; raise_here() { sed -i -E "s/^($1 [^ ]+ )[0-9a-f]{40}/\1$(printf %040d "$2")/" ~/$lock_file; }; raise_here tmux-sensible 1; raise_here tmux-resurrect 2; mine=$(cat ~/$lock_file); github_merges SUCCESS; asks w share; until_shows w 'Numbers to tick'; says "$(said w)" '2 parts'; answer w 'Numbers to tick' 2; answer w 'Numbers to tick' ''; answer w 'What does it do' ''; answer w 'Go ahead?' y; until_shows w 'ended with 0'; says "$(said w)" 'This machine has it too'; [ "$(head_of "$DOTFILES")" = "$(git -C $UP rev-parse master)" ] || die "the clone did not move"; [ "$mine" = "$(cat ~/$lock_file)" ] || die "the other raise is gone"; says "$(dots diff $lock_file)" "$(printf %040d 2)"
}
