#!/usr/bin/env bash

# Project Zomboid Interactive Restore Script

# The same settings pz-backup.sh uses; these are used when there are none
SAVE_DIR="$HOME/Zomboid/Saves"     # Default save location
BACKUP_DIR="/data/Zomboid_Backups" # Where to store backups
ENV_FILE="$HOME/.dotfiles-private/.zomboid.env"
if [[ -r "$ENV_FILE" ]]; then
    # shellcheck source=/dev/null
    source "$ENV_FILE"
fi

RESTORE_LOG="$BACKUP_DIR/restore.log"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
    exit 1
}

# Fill BACKUPS, newest first. The one list both the menu and the choice use.
BACKUPS=()
load_backups() {
    mapfile -t BACKUPS < <(ls -1t "$BACKUP_DIR"/pz_backup_*.tar.gz 2>/dev/null)
    [[ ${#BACKUPS[@]} -gt 0 ]] || error "No backups found in $BACKUP_DIR"
}

list_backups() {
    load_backups
    echo -e "\n${YELLOW}Available Backups:${NC}"
    for i in "${!BACKUPS[@]}"; do
        printf "%2d) %s\n" $((i + 1)) "$(basename "${BACKUPS[$i]}")"
    done
}

# The backup is checked and unpacked beside the saves first, then swapped in,
# so a bad backup never costs the current save.
restore_backup() {
    local backup_file=$1
    local save_dir parent new_dir old_dir

    [[ -f "$backup_file" ]] || error "Backup '$backup_file' not found"
    tar tzf "$backup_file" >/dev/null 2>&1 || error "Backup $backup_file is damaged, nothing was changed"

    echo -e "\n${YELLOW}Restoring from $backup_file...${NC}"

    save_dir=$(realpath -m -- "$SAVE_DIR") || error "Could not resolve $SAVE_DIR"
    parent=$(dirname "$save_dir")
    # The old save folder is removed at the end, so the backups must not be in it
    case "$(realpath -m -- "$BACKUP_DIR")/" in
    "$save_dir"/*) error "BACKUP_DIR is inside SAVE_DIR, nothing was changed" ;;
    esac
    mkdir -p "$parent" || error "Could not create $parent"

    new_dir=$(mktemp -d "$parent/.pz_restore_new.XXXXXX") || error "Could not create a temporary folder in $parent"
    # shellcheck disable=SC2064 # the path is fixed now
    trap "rm -rf -- '$new_dir'" EXIT
    tar xzf "$backup_file" -C "$new_dir" || error "Failed to extract backup, nothing was changed"

    if [[ -d "$save_dir" ]]; then
        # Create restore point
        local restore_point="$BACKUP_DIR/restore_point_$TIMESTAMP.tar.gz"
        echo "Creating restore point: $restore_point"
        tar czf "$restore_point" -C "$save_dir" . || error "Failed to create restore point, nothing was changed"

        old_dir="$parent/.pz_restore_old.$TIMESTAMP"
        mv -T -- "$save_dir" "$old_dir" || error "Failed to move the current save aside, nothing was changed"
    fi

    if ! mv -T -- "$new_dir" "$save_dir"; then
        [[ -n "$old_dir" ]] && mv -T -- "$old_dir" "$save_dir"
        error "Failed to put the backup in place, the current save was put back"
    fi
    [[ -n "$old_dir" ]] && rm -rf -- "$old_dir"

    echo -e "${GREEN}Restore completed successfully!${NC}"
    echo "$TIMESTAMP: Restored from $backup_file" >>"$RESTORE_LOG"
}

interactive_restore() {
    clear
    echo -e "${YELLOW}=== Project Zomboid Save Restorer ===${NC}"
    list_backups

    while true; do
        echo -ne "\nEnter backup number [1-${#BACKUPS[@]}], 'l' to refresh, or 'q' to quit: "
        read -r choice || exit 1

        case $choice in
        [1-9]*)
            if [[ "$choice" =~ ^[0-9]+$ ]] && ((choice <= ${#BACKUPS[@]})); then
                selected="${BACKUPS[$((choice - 1))]}"
                echo -e "\nSelected: ${YELLOW}$(basename "$selected")${NC}"
                read -r -p "Confirm restore? (y/N): " confirm
                [[ "$confirm" =~ ^[yY] ]] && restore_backup "$selected"
                return
            else
                echo -e "${RED}Invalid selection${NC}"
            fi
            ;;
        l | L)
            list_backups
            ;;
        q | Q)
            echo "Exiting..."
            exit 0
            ;;
        *)
            echo -e "${RED}Invalid input${NC}"
            ;;
        esac
    done
}

auto_restore() {
    load_backups
    echo -e "${YELLOW}Restoring latest backup: ${GREEN}$(basename "${BACKUPS[0]}")${NC}"
    restore_backup "${BACKUPS[0]}"
}

# Main execution
case $1 in
-h | --help)
    echo "Usage: $0 [option]"
    echo "Options:"
    echo "  -a --autorestore  Automatically restore the latest backup"
    echo "  -t, --test         Show contents of latest backup"
    echo "  -h, --help         Show this help"
    echo "  No arguments       Start interactive restore"
    exit 0
    ;;
esac

[[ -n "$SAVE_DIR" && -n "$BACKUP_DIR" ]] || error "SAVE_DIR and BACKUP_DIR must be set in $ENV_FILE"
[[ -d "$BACKUP_DIR" ]] || error "Backup directory $BACKUP_DIR not found"

case $1 in
-a | --autorestore)
    auto_restore
    ;;
-t | --test)
    load_backups
    echo -e "${YELLOW}Dry-run mode:${NC}"
    tar tzf "${BACKUPS[0]}"
    ;;
*)
    interactive_restore
    ;;
esac
