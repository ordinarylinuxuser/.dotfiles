#!/bin/bash
# Tests of the new layout and bin/dots. Every case runs in its own sandbox: an empty home
# folder, no network, and no sight of the real home folder. Name cases to run only those.
# A case that is skipped fails the run, unless DOTS_TESTS_SKIP=ok says a missing program is fine.
cd "$(dirname "$0")/../.." || exit 1

for tool in bwrap chezmoi stow; do
    command -v "$tool" >/dev/null || { echo "FAIL $tool is missing; docs/workflow/tools.md says how to install it"; exit 1; }
done

# The last version before the new layout, which machines in use are on
OLD=92fccb8
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/new" "$TMP/old" "$TMP/out"
git ls-files -z --cached --others --exclude-standard | while IFS= read -rd '' file; do
    [ -e "$file" ] || [ -L "$file" ] || continue
    printf '%s\0' "$file"
done | tar -c --null -T - | tar -x -C "$TMP/new"
git archive "$OLD" | tar -x -C "$TMP/old" || { echo "FAIL $OLD, the version machines in use are on, is not in this clone"; exit 1; }

# The add-ons at the versions in the repo, once tests/dots/get-add-ons has fetched them
plugins=() add_ons=$(git rev-parse --path-format=absolute --git-common-dir)/../.cache/test-add-ons
if cmp -s <(cat home/dot_config/*/addons.lock home/dot_config/nvim/lazy-lock.json | grep -v '^#') <(grep -v '^#' "$add_ons/locks" 2>/dev/null); then plugins=(--ro-bind "$add_ons" /add-ons)
else echo "The add-ons for the tests are not here, or of other versions than the repo. To get them: tests/dots/get-add-ons"; fi

run_case() {
    timeout 100 bwrap --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib /lib64 \
        --ro-bind /etc /etc --proc /proc --dev /dev --tmpfs /tmp --tmpfs /home --dir /home/t \
        --ro-bind "$TMP/new" /new --ro-bind "$TMP/old" /old --ro-bind "$PWD/tests/dots" /tests "${plugins[@]}" \
        --unshare-all --die-with-parent --clearenv --setenv HOME /home/t --setenv PATH /usr/bin \
        --setenv LANG C.UTF-8 --setenv TERM dumb --chdir /home/t \
        bash /tests/cases.sh "$1" > "$TMP/out/$1" 2>&1 </dev/null
    echo $? > "$TMP/out/$1.code"
    echo $SECONDS > "$TMP/out/$1.end"
}

mapfile -t cases < <(if [ $# -gt 0 ]; then printf '%s\n' "$@"; else grep -oh '^case_[a-z_]*' tests/dots/cases/*.sh; fi)
# Those that measure time run by themselves afterwards, since the others would slow them down
timed=()
for name in "${cases[@]}"; do
    case $name in *quick* | *many_copies*) timed+=("$name"); continue ;; esac
    while [ "$(jobs -rp | wc -l)" -ge "$(nproc)" ]; do wait -n; done
    run_case "$name" &
done
wait
for name in "${timed[@]}"; do run_case "$name"; done

passed=0 failed=0 skipped=0
for name in "${cases[@]}"; do
    case $(cat "$TMP/out/$name.code") in
        0) passed=$((passed + 1)) ;;
        77) skipped=$((skipped + 1)); echo "SKIP $name: $(tail -n 1 "$TMP/out/$name")" ;;
        124) failed=$((failed + 1)); echo "FAIL $name: it took too long" ;;
        *) failed=$((failed + 1)); echo "FAIL $name"; { grep -m 1 '^NOT MET' "$TMP/out/$name"; tail -n "${DOTS_TAIL:-15}" "$TMP/out/$name"; } | sed 's/^/     /' ;;
    esac
done
echo "$passed passed, $failed failed, $skipped skipped"
[ "$failed" -eq 0 ] && { [ "$skipped" -eq 0 ] || [ "${DOTS_TESTS_SKIP:-}" = ok ]; }
