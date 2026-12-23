#!/bin/bash
# Tests of the scripts that back up and restore, and those that report a state.
# Each runs in its own temporary home, with stand-ins for borg, nmcli, and the like,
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
count() { [ "$(find "$1" -maxdepth 1 -name "$2" | wc -l)" -eq "$3" ]; }
is() { [ "$1" = "$2" ]; }
missing() { [ ! -e "$1" ]; }

# --- pz-backup.sh and pz-restore.sh ---

zomboid() {
    setup
    mkdir -p "$HOME/Zomboid/Saves/world" "$T/backups"
    echo first >"$HOME/Zomboid/Saves/world/save"
    printf 'SAVE_DIR="%s"\nBACKUP_DIR="%s"\n%s\n' "$HOME/Zomboid/Saves" "$T/backups" "$1" >"$HOME/.dotfiles-private/.zomboid.env"
}
backup() { run bash "$REPO/scripts/pz-backup.sh" "$@"; }
restore() { run bash "$REPO/scripts/pz-restore.sh" "$@"; }

test_backup_then_restore_brings_back_only_the_backup() {
    zomboid
    backup
    check "backup exits 0" code 0
    echo second >"$HOME/Zomboid/Saves/world/save"
    echo new >"$HOME/Zomboid/Saves/world/newer"
    restore --autorestore
    check "restore exits 0" code 0
    check "the save is the backup's" is "$(cat "$HOME/Zomboid/Saves/world/save")" first
    check "a newer file is gone" missing "$HOME/Zomboid/Saves/world/newer"
    check "a restore point is kept" count "$T/backups" 'restore_point_*.tar.gz' 1
    check "no temporary folder is left" count "$HOME/Zomboid" '.pz_restore*' 0
}

test_a_failed_backup_fails_and_leaves_no_archive() {
    zomboid
    stub tar <<<'echo partial >"$2"; exit 2'
    backup --timer
    check "exits non-zero" failed
    check "does not say completed" silent completed
    check "no archive" count "$T/backups" 'pz_backup_*' 0
    check "no partial file" count "$T/backups" '.partial_*' 0
}

test_a_file_changed_during_a_backup_is_a_warning() {
    zomboid
    stub tar <<<'/usr/bin/tar "$@"; exit 1'
    backup --timer
    check "exits 0" code 0
    check "warns" says WARNING
    check "keeps the archive" count "$T/backups" 'pz_backup_timer_*' 1
}

test_backup_without_settings_fails() {
    setup
    backup
    check "exits non-zero" failed
    check "says what is missing" says ".zomboid.env not found"
}

test_only_old_timer_backups_are_removed() {
    zomboid 'MAX_BACKUPS=2'
    touch "$T/backups/pz_backup_timer_2020-01-0"{1,2,3}"_00-00-00.tar.gz" "$T/backups/pz_backup_manual_2019-01-01_00-00-00.tar.gz"
    backup --timer
    check "exits 0" code 0
    check "two timer backups stay" count "$T/backups" 'pz_backup_timer_*' 2
    check "the newest old one stays" test -e "$T/backups/pz_backup_timer_2020-01-03_00-00-00.tar.gz"
    check "the manual one stays" count "$T/backups" 'pz_backup_manual_*' 1
}

test_without_a_limit_no_backup_is_removed() {
    zomboid
    touch "$T/backups/pz_backup_timer_2020-01-0"{1,2,3}"_00-00-00.tar.gz"
    backup --timer
    check "all stay" count "$T/backups" 'pz_backup_timer_*' 4
}

test_restore_with_no_backup_keeps_the_save() {
    zomboid
    restore --autorestore
    check "exits non-zero" failed
    check "the save is untouched" is "$(cat "$HOME/Zomboid/Saves/world/save")" first
}

test_restore_of_a_damaged_backup_keeps_the_save() {
    zomboid
    echo broken >"$T/backups/pz_backup_manual_2026-01-01_00-00-00.tar.gz"
    restore --autorestore
    check "exits non-zero" failed
    check "the save is untouched" is "$(cat "$HOME/Zomboid/Saves/world/save")" first
}

test_restore_refuses_backups_kept_inside_the_saves() {
    zomboid
    mkdir -p "$HOME/Zomboid/Saves/backups"
    echo "BACKUP_DIR=\"$HOME/Zomboid/Saves/backups\"" >>"$HOME/.dotfiles-private/.zomboid.env"
    tar czf "$HOME/Zomboid/Saves/backups/pz_backup_manual_1.tar.gz" -C "$HOME/Zomboid/Saves/world" .
    restore --autorestore
    check "exits non-zero" failed
    check "the backup is still there" count "$HOME/Zomboid/Saves/backups" 'pz_backup_*' 1
}

test_a_refreshed_list_picks_what_it_shows() {
    zomboid
    tar czf "$T/backups/pz_backup_manual_old.tar.gz" -C "$HOME/Zomboid/Saves" .
    touch -d '2 days ago' "$T/backups/pz_backup_manual_old.tar.gz"
    stub clear <<<':'
    OUT=$({
        sleep 0.5
        echo newest >"$HOME/Zomboid/Saves/world/save"
        tar czf "$T/backups/pz_backup_timer_new.tar.gz" -C "$HOME/Zomboid/Saves" .
        printf 'l\n1\nn\n'
    } | bash "$REPO/scripts/pz-restore.sh" 2>&1)
    check "1 is the newest after a refresh" says $'Selected: \e[1;33mpz_backup_timer_new.tar.gz'
}

# --- backup_manager.sh ---

# server <borg body>: a source, a destination that counts as a mounted disk, and a stand-in borg
server() {
    setup
    export BACKUP_SOURCE="$T/source" BACKUP_DEST="$T/disk/backups"
    mkdir -p "$BACKUP_SOURCE/photos" "$BACKUP_DEST"
    stub stat <<<"echo '$T/disk'"
    { echo "echo \"\$1\" >>'$T/borg-calls'"; echo "$1"; } | stub borg
}
server_backup() { run bash "$REPO/scripts/server_backup/backup_manager.sh" -s photos; }

test_server_backup_runs_and_frees_space() {
    server 'exit 0'
    server_backup
    check "exits 0" code 0
    check "says completed" says "Backup completed successfully"
    check "compacts after the prune" grep -qx compact "$T/borg-calls"
}

test_a_failed_server_backup_fails_and_prunes_nothing() {
    server '[ "$1" = create ] && { echo disk full; exit 2; }; exit 0'
    server_backup
    check "exits non-zero" failed
    check "does not say completed" silent "Backup completed successfully"
    check "shows the error" says "ERROR: Backup failed!"
    check "prunes nothing" is "$(grep -c prune "$T/borg-calls")" 0
}

test_a_borg_warning_is_not_a_failure() {
    server '[ "$1" = create ] && exit 1; exit 0'
    server_backup
    check "exits 0" code 0
    check "mentions the warning" says "finished with warnings"
}

test_server_backup_stops_without_the_disk() {
    server 'exit 0'
    stub stat <<<'echo /'
    rm -rf "$T/disk"
    server_backup
    check "exits non-zero" failed
    check "says why" says "not on a mounted disk"
    check "creates nothing" missing "$T/disk"
    check "never calls borg" missing "$T/borg-calls"
}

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
    printf "WIN11_VM_NAME=win11\nWIN11_USER=me\nWIN11_PASS='s3cret pass'\n" >"$HOME/.dotfiles-private/.connect_vm.env"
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
