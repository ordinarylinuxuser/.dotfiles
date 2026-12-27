#!/bin/bash
# Tests of the scripts that report a state.
# Each runs in its own temporary home, with stand-ins for nmcli, virsh, and the like,
# so nothing real is read or changed. Run: bash tests/scripts.test.sh

REPO=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf -- "$WORK"' EXIT
PASSED=0
FAILED=0

# A fresh home, and a folder of stand-in commands first in PATH
setup() {
    T=$(mktemp -d "$WORK/t.XXXXXX")
    export HOME="$T/home"
    mkdir -p "$HOME/.dotfiles-private" "$T/bin"
    PATH="$T/bin:$REAL_PATH"
}
REAL_PATH=$PATH

# stub <name>: a stand-in command, its body on stdin
stub() {
    { echo '#!/bin/bash'; cat; } >"$T/bin/$1"
    chmod +x "$T/bin/$1"
}

# run <command...>: keep its output in OUT and its exit code in CODE
run() {
    OUT=$("$@" 2>&1 </dev/null)
    CODE=$?
}

check() { # check <what> <command...>
    local what="$1"
    shift
    if "$@"; then
        PASSED=$((PASSED + 1))
    else
        FAILED=$((FAILED + 1))
        printf 'FAIL %s: %s\n' "$TEST" "$what"
        printf '%s\n' "$OUT" | sed 's/^/     | /'
    fi
}
says() { [[ "$OUT" == *"$1"* ]]; }
silent() { [[ "$OUT" != *"$1"* ]]; }
code() { [ "$CODE" -eq "$1" ]; }
failed() { [ "$CODE" -ne 0 ]; }
is() { [ "$1" = "$2" ]; }
missing() { [ ! -e "$1" ]; }

# --- the scripts that report a state ---

network() { # network <state nmcli gives>
    setup
    stub nmcli <<<"case \"\$*\" in *GENERAL.STATE*) echo '$1' ;; *' up '*|*' down '*) echo \"called \$2\" ;; esac"
}
toggle() { run bash "$REPO/scripts/toggle_network_connection.sh" "$@"; }

test_network_toggle_reads_the_state() {
    network activated
    toggle down home
    check "takes an active one down" says "called down"
    toggle up home
    check "leaves an active one up" says "already active"
    network ''
    toggle up home
    check "brings an inactive one up" says "called up"
    toggle down home
    check "leaves an inactive one down" says "already inactive"
}

vm() { # vm: private settings, and stand-ins that record how FreeRDP is called
    setup
    printf "WIN11_VM_NAME=win11\nWIN11_USER=me\nWIN11_PASS='s3cret pass'\n" >"$HOME/.dotfiles-private/.connect_vm.env" # gitleaks:allow
    echo 'IP_WIN11_VM=192.0.2.1' >"$HOME/.dotfiles-private/.ip.env"
    stub grep <<<'exit 0' # an Arch system
    stub sleep <<<':'
    stub xfreerdp3 <<<"echo \"\$*\" >'$T/args'; cat >'$T/stdin'"
}

test_the_vm_password_is_not_on_the_command_line() {
    vm
    stub virsh <<<'echo running'
    run bash "$REPO/scripts/connect_vm.sh"
    check "exits 0" code 0
    check "goes in on stdin" is "$(cat "$T/stdin")" 's3cret pass'
    OUT=$(cat "$T/args")
    check "is not an argument" silent s3cret
}

test_a_vm_that_will_not_start_stops_with_an_error() {
    vm
    stub virsh <<<'[[ "$*" == *start* ]] && { echo no such vm; exit 1; }; echo "shut off"'
    run bash "$REPO/scripts/connect_vm.sh"
    check "exits non-zero" failed
    check "says why" says "no such vm"
    stub virsh <<<'echo "shut off"'
    run bash "$REPO/scripts/connect_vm.sh"
    check "gives up in the end" says "giving up"
    check "exits non-zero when it gives up" failed
}

for TEST in $(declare -F | awk '$3 ~ /^test_/ {print $3}'); do
    "$TEST"
done

echo "$PASSED passed, $FAILED failed"
[ "$FAILED" -eq 0 ]
