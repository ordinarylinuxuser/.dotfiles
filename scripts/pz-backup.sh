#!/bin/bash

# Backup script for Project Zomboid saves, as compressed tar.gz archives.
#
# Settings come from ~/.dotfiles-private/.zomboid.env:
#   SAVE_DIR     the saves folder, such as "$HOME/Zomboid/Saves"
#   BACKUP_DIR   where to store backups, such as "/data/Zomboid_Backups"
#   LOG_FILE     optional, "$BACKUP_DIR/backup.log" by default
#   MAX_BACKUPS  optional, how many --timer backups to keep. Unset keeps them all.
#                Manual and game-init backups are never removed.

set -o pipefail

fail() {
    echo "ERROR: $1" >&2
    [ -n "$LOG_FILE" ] && echo "ERROR: $1" >>"$LOG_FILE"
    exit 1
}

ENV_FILE="$HOME/.dotfiles-private/.zomboid.env"
[ -r "$ENV_FILE" ] || fail "Settings file $ENV_FILE not found"
# shellcheck source=/dev/null
source "$ENV_FILE" || fail "Could not load $ENV_FILE"

[ -n "$BACKUP_DIR" ] || fail "BACKUP_DIR is not set in $ENV_FILE"
[ -d "$SAVE_DIR" ] || fail "Save folder '$SAVE_DIR' not found"

mkdir -p "$BACKUP_DIR" || fail "Could not create $BACKUP_DIR"
LOG_FILE="${LOG_FILE:-$BACKUP_DIR/backup.log}"

log() {
    echo "$1" | tee -a "$LOG_FILE"
}

case "$1" in
--timer)
    TAG="timer" # Use timer tag for backup
    ;;
--game-init)
    TAG="game-init" # Use game initialization tag for backup
    ;;
*)
    TAG="manual" # Default to manual backup
    ;;
esac

create_backup() {
    local timestamp backup_file partial status
    timestamp=$(date +"%Y-%m-%d_%H-%M-%S")
    backup_file="${BACKUP_DIR}/pz_backup_${TAG}_${timestamp}.tar.gz"
    # A name pz-restore.sh never picks, until the archive is whole
    partial="${BACKUP_DIR}/.partial_${TAG}_${timestamp}.tar.gz"
    # shellcheck disable=SC2064 # the path is fixed now
    trap "rm -f -- '$partial'" EXIT

    log "Creating compressed backup at $backup_file"
    tar czf "$partial" -C "$SAVE_DIR" .
    status=$?
    # 1 means a file changed while tar read it, as the game does while it saves
    if [ "$status" -eq 1 ]; then
        log "WARNING: some files changed while they were read"
    elif [ "$status" -ne 0 ]; then
        fail "Backup failed, tar exited with $status"
    fi

    mv -- "$partial" "$backup_file" || fail "Could not name the finished backup"

    log "Backup completed at $(date)"
    log "Archive size: $(du -h "$backup_file" | cut -f1)"
}

# Keep the newest MAX_BACKUPS timer backups
remove_old_backups() {
    [ -n "$MAX_BACKUPS" ] || return 0
    [[ "$MAX_BACKUPS" =~ ^[1-9][0-9]*$ ]] || fail "MAX_BACKUPS must be a whole number above 0, not '$MAX_BACKUPS'"

    local old
    # The timestamp in the name sorts by age
    find "$BACKUP_DIR" -maxdepth 1 -type f -name 'pz_backup_timer_*.tar.gz' | sort -r | tail -n +"$((MAX_BACKUPS + 1))" |
        while IFS= read -r old; do
            log "Removing old backup: $old"
            rm -f -- "$old"
        done
}

create_backup
[ "$TAG" = "timer" ] && remove_old_backups
log "---------------------------"
