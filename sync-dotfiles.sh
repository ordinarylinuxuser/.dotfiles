#!/bin/bash

# Sync dotfiles repo and ensure that dotfiles are tangled correctly afterward

GREEN='\033[1;32m'
BLUE='\033[1;34m'
RED='\033[1;31m'
NC='\033[0m'

# Navigate to the directory of this script (generally ~/.dotfiles)
cd ~/.dotfiles || exit

fail() {
    echo -e "${RED}$1${NC}" >&2
    exit 1
}

branch=$(git symbolic-ref --quiet --short HEAD)
if [[ "$branch" != "master" ]]; then
    fail "On '${branch:-no branch}', not master. Switch to master first, so master is not merged into it."
fi

echo -e "${BLUE}Stashing existing changes...${NC}"
stash_before=$(git rev-parse --quiet --verify refs/stash)
git stash push -m "sync-dotfiles: Before syncing dotfiles" || fail "Could not stash your changes, nothing was synced."
needs_pop=0
# Only pop a stash this run made
if [[ "$(git rev-parse --quiet --verify refs/stash)" != "$stash_before" ]]; then
    needs_pop=1
fi

echo -e "${BLUE}Pulling updates from dotfiles repo...${NC}"
echo
if ! git pull origin master; then
    [[ $needs_pop -eq 1 ]] && echo "Your changes are kept in the newest stash: run 'git stash pop' once this is fixed." >&2
    fail "Could not pull updates, nothing was linked."
fi
echo

if [[ $needs_pop -eq 1 ]]; then
    echo -e "${BLUE}Popping stashed changes...${NC}"
    echo
    git stash pop
    pop_status=$?
fi

unmerged_files=$(git diff --name-only --diff-filter=U)
if [[ ! -z $unmerged_files ]]; then
    echo -e "${RED}The following files have merge conflicts after popping the stash:${NC}"
    echo
    printf %"s\n" $unmerged_files # Ensure newlines are printed
    exit 1
elif [[ ${pop_status:-0} -ne 0 ]]; then
    fail "Could not bring your changes back. They are kept in the newest stash."
else
    # Run stow to ensure all new dotfiles are linked
    echo -e "${GREEN}Running stow command...${NC}"
    stow .
fi
