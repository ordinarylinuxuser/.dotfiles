# The second half of dots share: from a commit the owner said yes to, over its branch and pull
# request, to a clone that has the merged version. Read by bin/dots.
# shellcheck shell=bash

# The branches that GitHub has, since this clone only knows of master
taken_names() { GIT_TERMINAL_PROMPT=0 timeout --foreground 20 git -C "$CHECKOUT" ls-remote --heads origin > "$WORK/taken" 2> "$WORK/push" 8<&- || { : > "$WORK/taken"; return 1; }; }
free_branch() { # the title
    local slug number=1 name
    slug=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | LC_ALL=C sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g' | cut -c1-32 | sed 's/-$//')
    name=dotfiles/${slug:-change}
    while git -C "$CHECKOUT" show-ref --verify --quiet "refs/heads/$name" || { [ -f "$WORK/taken" ] && grep -q $'\t'"refs/heads/$name\$" "$WORK/taken"; }; do
        number=$((number + 1))
        name=dotfiles/${slug:-change}-$number
    done
    printf '%s' "$name"
}

# What was shared here and is not in a pull request yet: the branch, the commit the owner said yes
# to, and whether it is on GitHub already
note_unsent() { # with a third word, that it is on GitHub
    (umask 077 && mkdir -p "$STATE") && write_unsent "$1" "$(printf '%s\t%s\t%s' "$1" "$2" "${3:-here}")"
}
forget_unsent() { [ ! -f "$STATE/unsent" ] || write_unsent "$1"; }
# The whole list anew in one move, so that a run that is stopped leaves the old or the new one
write_unsent() { # the branch, and its line, or nothing to take it out
    (umask 077 && { [ ! -f "$STATE/unsent" ] || awk -F '\t' -v b="$1" '$1 != b' "$STATE/unsent"; [ -z "${2:-}" ] || printf '%s\n' "$2"; } > "$STATE/unsent.new") && mv -f -- "$STATE/unsent.new" "$STATE/unsent" || return 1
    [ -s "$STATE/unsent" ] || rm -f -- "${STATE:?}/unsent"
}
# Those that still wait: the branch is there, and master does not have its change yet
still_unsent() {
    local branch commit where
    [ -f "$STATE/unsent" ] || return 0
    while IFS=$'\t' read -r branch commit where; do
        git -C "$CHECKOUT" show-ref --verify --quiet "refs/heads/$branch" && ! in_master "$branch" || continue
        printf '%s\t%s\t%s\n' "$branch" "$commit" "$where"
    done < "$STATE/unsent"
}
# Lets go of those whose change is in master, and of a note without a branch
forget_done() {
    local branch
    [ -f "$STATE/unsent" ] || return 0
    still_unsent | cut -f 1 > "$WORK/still" || no_room
    while IFS=$'\t' read -r branch _; do listed "$branch" still || done_with; done < <(cat -- "$STATE/unsent")
}
in_master() { # whether putting this branch into master would change nothing
    local tree
    tree=$(git -C "$CHECKOUT" merge-tree --write-tree refs/remotes/origin/master "refs/heads/$1" 2>/dev/null) && [ "$tree" = "$(git -C "$CHECKOUT" rev-parse 'refs/remotes/origin/master^{tree}' 2>/dev/null)" ]
}

# Pushes a branch that dots share made, and opens its pull request. What cannot be sent stays
# here, and can be sent later. No other branch goes this way, since nobody saw what is in it.
send() {
    local branch=$1 noted where title url remote there state code=0
    IFS=$'\t' read -r noted where < <(awk -F '\t' -v b="$branch" '$1 == b { print $2 "\t" $3 }' "$STATE/unsent" 2>/dev/null)
    [ -n "$noted" ] || fail "$branch is no change that dots share left here. dots check lists those"
    if ! git -C "$CHECKOUT" show-ref --verify --quiet "refs/heads/$branch"; then
        forget_unsent "$branch"
        fail "the branch $branch is gone from $CHECKOUT, so there is nothing to send"
    fi
    [ "$(git -C "$CHECKOUT" rev-parse "refs/heads/$branch")" = "$noted" ] || fail "$branch changed since you said yes to it. To send it as it is now, use git"
    echo "Sending it..."
    if ! GIT_TERMINAL_PROMPT=0 timeout --foreground 20 git -C "$CHECKOUT" fetch --quiet origin '+refs/heads/master:refs/remotes/origin/master' 2> "$WORK/push" 8<&- || ! taken_names; then not_sent; fi
    there=$(awk -F '\t' -v r="refs/heads/$branch" '$2 == r { print $1 }' "$WORK/taken")
    if in_master "$branch"; then
        done_with "The shared setup has this change already."
        return
    fi
    # An older pull request can have had the same name of a branch, so it has to hold this commit.
    # It was there, and its pull request came to an end, also when that was merged with an edit
    if [ "$where" = sent ]; then
        state=$(ask_github pr view "$branch" --json state,commits -q "select(any(.commits[]; .oid == \"$noted\")) | .state")
        if [ "$state" = MERGED ] || [ "$state" = CLOSED ] || { [ -z "$state" ] && [ -z "$there" ]; }; then
            done_with "Its pull request is ${state:-over}${state:+ on GitHub}, so there is nothing to send. What still differs here can be shared anew: dots share"
            return
        fi
    fi
    # Looked at once more, since the rules can be newer than the yes
    if ! look_for_private "$noted~..$noted" >&2; then
        [ -z "$there" ] || fail "$branch is on GitHub already, so what is named above is public. Change that value, and take the branch away: git -C $(printf %q "$CHECKOUT") push origin --delete $branch"
        fail "$branch was not sent"
    fi
    title=$(git -C "$CHECKOUT" log -1 --format=%s "$noted")
    if [ -n "$there" ] && [ "$there" != "$noted" ]; then
        # Another machine took the name. Its change stays as it is
        remote=$(free_branch "${title#dotfiles: }") && note_unsent "$remote" "$noted" && git -C "$CHECKOUT" branch -m "$branch" "$remote" && forget_unsent "$branch" || fail "git cannot rename the branch $branch, so it was not sent"
        branch=$remote
    fi
    if ! GIT_TERMINAL_PROMPT=0 timeout --foreground 60 git -C "$CHECKOUT" -c core.hooksPath=/dev/null push --quiet --no-follow-tags origin "refs/heads/$branch:refs/heads/$branch" 2> "$WORK/push" 8<&-; then not_sent; fi
    note_unsent "$branch" "$noted" sent
    echo "Opening the pull request..."
    git -C "$CHECKOUT" diff --name-only "$noted~" "$noted" | sed 's/^/- /; 1i Shared from a machine with dots share:\n' > "$WORK/body"
    if command -v gh >/dev/null; then
        url=$(cd "$CHECKOUT" && { timeout --foreground 30 gh pr view "$branch" --json url,state -q 'select(.state == "OPEN") | .url' 2>/dev/null < /dev/null | grep . ||
            timeout --foreground 60 gh pr create --head "$branch" --base master --title "$title" --body-file "$WORK/body" 2> "$WORK/gh" < /dev/null; } 8<&-) || code=1
    else
        code=1
        echo "gh is missing, which opens a pull request. To install it: sudo pacman -S --needed github-cli" > "$WORK/gh"
    fi
    if [ $code != 0 ]; then
        say_trouble "$WORK/gh"
        remote=$(git -C "$CHECKOUT" remote get-url origin | sed -E 's#^(git@|ssh://git@)github\.com[:/]#https://github.com/#; s#\.git$##')
        fail "the branch $branch is on GitHub, and has no pull request yet. To open one:"$'\n'"  dots share --send $branch$([[ $remote != https://github.com/* ]] || printf '\n  or %s' "$remote/compare/$branch?expand=1")"
    fi
    done_with
    # Never by itself when the owner said yes to merging it by hand
    if [ "$MERGES" = unknown ]; then
        code=0
        github_merges || code=$?
        case $code in 0) MERGES=yes ;; 1) MERGES=no ;; esac
    fi
    if [ "$MERGES" = yes ] && ! ask_to_merge; then MERGES=unknown; fi
    if [ "$MERGES" = unknown ]; then
        printf '\n%s✓%s Shared. GitHub did not say whether it will merge the pull request, so look at it there:\n  %s\n\nOnce it is merged: dots update\n' "$GOOD" "$PLAIN" "$url"
        return
    elif [ "$MERGES" = no ]; then
        printf '\n%s✓%s Shared. The pull request is for you to merge, since GitHub is not set up to do that here:\n  %s\n\nUntil it is merged and this machine is updated, the change stays here as yours. Do both before you share more of the same file.\n' "$GOOD" "$PLAIN" "$url"
        return
    fi
    printf '\n%s✓%s Shared:\n  %s\n\nGitHub merges it once its check passes, in about half a minute. You can press Ctrl-C, and it goes on without you.\n' "$GOOD" "$PLAIN" "$url"
    # Another dots can run in the meantime
    exec 8<&-
    code=0
    wait_for_merge || code=$?
    case $code in
        0) take_in ;;
        2) fail "it was not merged, since a check on GitHub failed or it was closed. The change is still here as yours, and public on its branch. To see why: $url" ;;
        3) echo "GitHub could not be asked whether it is merged. Once it is: dots update" ;;
        *) echo "It is not merged yet. GitHub goes on with it. Once it is: dots update" ;;
    esac
}
# Whether GitHub is set up to merge by itself: that has to be allowed, and the check has to be
# required. Anywhere else GitHub would merge at once, and nothing would have looked at it there.
# Fails with 1 when it is not, and with 2 when GitHub does not say.
github_merges() {
    local allowed required
    allowed=$(ask_github api 'repos/{owner}/{repo}' --jq .allow_auto_merge) && required=$(ask_github api 'repos/{owner}/{repo}/rules/branches/master' --jq "$ASKS_FOR_CHECK") || return 2
    [ "$allowed $required" = 'true true' ]
}
ask_to_merge() {
    ask_github pr merge "$url" --auto --squash --match-head-commit "$noted" > /dev/null && return 0
    # The answer can get lost on its way
    [ "$(ask_github pr view "$url" --json state,autoMergeRequest -q "$TOOK_THE_MERGE")" = taken ]
}
ask_github() { (cd "$CHECKOUT" && timeout --foreground 30 gh "$@" 2>/dev/null < /dev/null 8<&-); }
# What is asked of the answers. The name of the check is that in .github/workflows/private-details.yml.
CHECK_NAME="No private details"
ASKS_FOR_CHECK='any(.[]; .type == "required_status_checks" and any(.parameters.required_status_checks[]; .context == "'$CHECK_NAME'"))'
TOOK_THE_MERGE='if .state == "MERGED" or .autoMergeRequest != null then "taken" else "" end'
HOW_IT_GOES='.state + " " + (if any(.statusCheckRollup[]; .name == "'$CHECK_NAME'" and (.conclusion | IN("FAILURE", "TIMED_OUT", "CANCELLED", "STARTUP_FAILURE", "ACTION_REQUIRED"))) then "failed" else "" end)'

wait_for_merge() { # 1 when it takes too long, 2 when it will not be merged, 3 when GitHub does not answer
    local state seen=no until=$((SECONDS + ${DOTS_WAIT:-180}))
    while [ $SECONDS -lt $until ]; do
        if state=$(ask_github pr view "$url" --json state,statusCheckRollup -q "$HOW_IT_GOES"); then
            seen=yes
            case $state in MERGED*) return 0 ;; CLOSED* | *failed) return 2 ;; esac
        else seen=no; fi
        sleep 4
    done
    [ $seen = yes ] || return 3
    return 1
}
# The owner said yes to this very version, so the clone moves to it without another question. When
# there is anything else in it, or anything else to do here, that is for dots update to show.
take_in() {
    local newest merged tree
    echo "Merged."
    # Only while it is still this commit, since another machine can have taken the name by now
    GIT_TERMINAL_PROMPT=0 timeout --foreground 30 git -C "$CHECKOUT" -c core.hooksPath=/dev/null push --quiet --no-follow-tags --force-with-lease="refs/heads/$branch:$noted" origin ":refs/heads/$branch" 2>/dev/null 8<&- || true
    tree=$(git -C "$CHECKOUT" rev-parse "$noted^{tree}") &&
        GIT_TERMINAL_PROMPT=0 timeout --foreground 30 git -C "$CHECKOUT" fetch --quiet origin '+refs/heads/master:refs/remotes/origin/master' 2>/dev/null 8<&- &&
        newest=$(git -C "$CHECKOUT" rev-parse refs/remotes/origin/master) && merged=$(git -C "$CHECKOUT" rev-parse "$newest^{tree}") || merged=
    # What it says is about files that are kept, which the owner knows. How the clone is, counts
    # Nor may the clone be older than what the change was made on, since nobody was shown that, and
    # a run that was stopped is for its own command to finish
    if [ -n "$merged" ] && [ "$merged" = "$tree" ] && git -C "$CHECKOUT" diff --quiet HEAD "$noted~" -- . ':!docs' && [ -z "$(stopped_runs)" ]; then
        (DOTS_FOLLOW=$tree start_new_version "$newest") > "$WORK/followed" 2>&1 || true
    fi
    if [ -n "$merged" ] && [ "$(git -C "$CHECKOUT" rev-parse HEAD)" = "$newest" ] && [ ! -e "$STATE/unfinished-setup" ]; then
        printf '%s✓%s This machine has it too, so nothing is left to do here. Your other machines get it with dots update.\n' "$GOOD" "$PLAIN"
        # Where a file of the owner's went
        sed -n '/^The look /p' "$WORK/followed" | readable
    elif [ -z "$merged" ]; then
        echo "This machine could not get it from GitHub just now. To do that: dots update"
    elif [ -s "$WORK/followed" ] && ! grep -q '^dots: there is more ' "$WORK/followed"; then
        readable < "$WORK/followed" | tail -n 3
        echo "So this machine does not have it from GitHub yet. To see how things are: dots check"
    else
        echo "There is more that is new, or to do here. To see it and take it: dots update"
    fi
}
not_sent() {
    say_trouble "$WORK/push"
    [ "$where" != sent ] || fail "GitHub cannot be reached. The branch $branch is there already, and has no pull request yet. To try again:"$'\n'"  dots share --send $branch"
    fail "it could not be sent. It is safe on the branch $branch here, and nothing was changed. To try again:"$'\n'"  dots share --send $branch"
}
done_with() { # what to say
    forget_unsent "$branch"
    git -C "$CHECKOUT" branch -q -D "$branch" 2>/dev/null
    [ $# = 0 ] || echo "$1"
}
# What git or gh said, without its hints, and without a sign-in that stands in an address
say_trouble() { grep -v '^hint:' "$1" | tail -n 4 | sed -E 's#([a-z]+://)[^/@ ]*@#\1#g' | readable >&2; }
