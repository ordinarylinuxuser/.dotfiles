#!/bin/bash
# Tests of the new layout and bin/dots. Every case runs in its own sandbox: an empty home
# folder, no network, and no sight of the real home folder. Name cases to run only those.
# A case that is skipped fails the run, unless DOTS_TESTS_SKIP=ok says a missing program is fine.
cd "$(dirname "$0")/../.." || exit 1

for tool in bwrap chezmoi stow; do
    command -v "$tool" >/dev/null || { echo "FAIL $tool is missing; docs/workflow/tools.md says how to install it"; exit 1; }
done

# The last version before the new layout, which a machine that was not moved over is like
OLD=92fccb8
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/new" "$TMP/old" "$TMP/out" "$TMP/turn" "$TMP/ready"
git ls-files -z --cached --others --exclude-standard | while IFS= read -rd '' file; do
    [ -e "$file" ] || [ -L "$file" ] || continue
    printf '%s\0' "$file"
done | tar -c --null -T - | tar -x -C "$TMP/new"
git archive "$OLD" | tar -x -C "$TMP/old" || { echo "FAIL $OLD, the last version before the new layout, is not in this clone"; exit 1; }

# The add-ons at the versions in the repo, once tests/dots/get-add-ons has fetched them
plugins=() add_ons=$(git rev-parse --path-format=absolute --git-common-dir)/../.cache/test-add-ons
if cmp -s <(cat home/dot_config/*/addons.lock home/dot_config/nvim/lazy-lock.json | grep -v '^#') <(grep -v '^#' "$add_ons/locks" 2>/dev/null); then 
    plugins=(--ro-bind "$add_ons" /add-ons)
    # Those of the editor are large, so a case gets them as a layer of its own over the ones here
    ! bwrap --ro-bind / / --overlay-src "$add_ons/nvim" --tmp-overlay /mnt true 2>/dev/null || plugins+=(--overlay-src "$add_ons/nvim" --tmp-overlay /editor-add-ons)
else echo "The add-ons for the tests are not here, or of other versions than the repo. To get them: tests/dots/get-add-ons"; fi

run_case() {
    local began
    began=$(date +%s%N)
    timeout "${2:-100}" bwrap --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib /lib64 \
        --ro-bind /etc /etc --proc /proc --dev /dev --tmpfs /tmp --tmpfs /home --dir /home/t \
        --ro-bind "$TMP/new" /new --ro-bind "$TMP/old" /old --ro-bind "$PWD/tests/dots" /tests --bind "$TMP/ready" /ready "${plugins[@]}" ${2:+--bind "$TMP/turn" /turn} \
        --unshare-all --die-with-parent --clearenv --setenv HOME /home/t --setenv PATH /usr/bin \
        --setenv LANG C.UTF-8 --setenv TERM dumb --chdir /home/t \
        bash /tests/cases.sh "$1" > "$TMP/out/$1" 2>&1 </dev/null
    echo $? > "$TMP/out/$1.code"
    printf '%s\t%s\n' $((($(date +%s%N) - began) / 1000000)) "$1" > "$TMP/out/$1.took"
}

mapfile -t cases < <(if [ $# -gt 0 ]; then printf '%s\n' "$@"; else grep -oh '^case_[a-z_]*' tests/dots/cases/*.sh; fi)
# The slowest first, by the times of the last run here, so that none of them is left over at the end. One
# that has no time yet counts as slow.
TIMES=$(git rev-parse --path-format=absolute --git-common-dir)/../.cache/test-times
[ -f "$TIMES" ] || TIMES=/dev/null
wanted=${#cases[@]}
mapfile -t cases < <(printf '%s\n' "${cases[@]}" | awk -F '\t' 'FILENAME == ARGV[1] { took[$2] = $1; next } { print ($1 in took ? took[$1] : 99999) "\t" $1 }' "$TIMES" - | sort -rn | cut -f 2)
# Most cases wait more than they work, so more of them run at once than there are cores, as long as the
# cores are not all in use.
CORES=$(nproc)
is_room() {
    local running busy
    running=$(jobs -rp | wc -l)
    [ "$running" -lt "$CORES" ] && return 0
    IFS=' /' read -r _ _ _ busy _ < /proc/loadavg
    [ "$running" -lt $((CORES * 3)) ] && [ "$busy" -le "$CORES" ]
}
# Those that measure time do that by themselves, since the others would slow them down. What they need
# is made ready beside the others, and then each waits for its turn.
timed=() others=()
for name in "${cases[@]}"; do
    case $name in *_is_quick* | *_are_quick* | *many_copies*) timed+=("$name"); continue ;; esac
    until is_room; do sleep 0.05; done
    run_case "$name" &
    others+=($!)
done
declare -A turn_of=()
for name in "${timed[@]}"; do until is_room; do sleep 0.05; done; run_case "$name" 600 & turn_of[$name]=$!; done
[ ${#others[@]} = 0 ] || wait "${others[@]}"
[ -z "${DOTS_PHASES:-}" ] || echo "The others took $SECONDS s"
is_ready() { [ -e "$TMP/turn/$1.ready" ] || ! kill -0 "${turn_of[$1]}" 2>/dev/null; }
for name in "${timed[@]}"; do until is_ready "$name"; do sleep 0.05; done; done
for name in "${timed[@]}"; do : > "$TMP/turn/$name.go"; wait "${turn_of[$name]}"; done
# For the order of the next run
if [ "$TIMES" != /dev/null ] || mkdir -p "$(git rev-parse --path-format=absolute --git-common-dir)/../.cache"; then
    TIMES=$(git rev-parse --path-format=absolute --git-common-dir)/../.cache/test-times
    cat "$TMP"/out/*.took "$TIMES" 2>/dev/null | awk -F '\t' '!seen[$2]++' > "$TMP/times" && mv -- "$TMP/times" "$TIMES"
fi

passed=0 failed=0 skipped=0
for name in "${cases[@]}"; do
    case $(cat "$TMP/out/$name.code" 2>/dev/null) in
        0) passed=$((passed + 1)) ;;
        77) skipped=$((skipped + 1)); echo "SKIP $name: $(tail -n 1 "$TMP/out/$name")" ;;
        124) failed=$((failed + 1)); echo "FAIL $name: it took too long" ;;
        *) failed=$((failed + 1)); echo "FAIL $name"; { grep -m 1 '^NOT MET' "$TMP/out/$name"; tail -n "${DOTS_TAIL:-15}" "$TMP/out/$name"; } | sed 's/^/     /' ;;
    esac
done
# No case may get lost on the way, which would look as if all were well
[ "$wanted" -gt 0 ] && [ $((passed + failed + skipped)) = "$wanted" ] || { echo "FAIL $wanted cases were to run, and $((passed + failed + skipped)) did"; failed=$((failed + 1)); }
echo "$passed passed, $failed failed, $skipped skipped"
[ "$failed" -eq 0 ] && { [ "$skipped" -eq 0 ] || [ "${DOTS_TESTS_SKIP:-}" = ok ]; }
