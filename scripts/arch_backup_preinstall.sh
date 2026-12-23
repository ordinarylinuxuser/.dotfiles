#!/bin/bash

# --- CONFIGURATION ---
BACKUP_ROOT="$HOME/arch_backup_$(date +%Y%m%d)"
CURRENT_USER="$USER"
CURRENT_GROUP=$(id -gn)

# Every step that failed, listed at the end
FAILED=()

# report <name> <status>: print how a step went, and remember a failure
report() {
    if [ "$2" -eq 0 ]; then
        echo "   ✅ $1"
    else
        echo "   ❌ $1"
        FAILED+=("$1")
    fi
}

# run <name> <command...>
run() {
    local name="$1"
    shift
    "$@"
    report "$name" $?
}

# save <name> <file> <command...>: keep a command's output in a file.
# The file is written by this shell, so YOU own it, not root.
save() {
    local name="$1" file="$2"
    shift 2
    "$@" > "$file"
    report "$name" $?
}

# save_system_file <name> <source> <file>: a file only some systems have
save_system_file() {
    if sudo test -f "$2"; then
        save "$1" "$3" sudo cat "$2"
    else
        echo "   ➖ $1: no $2 on this system"
    fi
}

# save_system_dir <name> <source> <folder>: the same for a folder's contents
save_system_dir() {
    if sudo test -d "$2"; then
        # For directories, we must cp then fix ownership
        sudo cp -r "$2/." "$3/" && sudo chown -R "$CURRENT_USER:$CURRENT_GROUP" "$3/"
        report "$1" $?
    else
        echo "   ➖ $1: no $2 on this system"
    fi
}

echo "🚀 Starting Backup as user: $CURRENT_USER"
echo "📂 Backup Location: $BACKUP_ROOT"

# 0. Sudo Keep-Alive
# This asks for your password ONCE at the start and keeps the token alive
# so you don't have to type it for every single command.
echo "🔒 This script needs sudo access to read system configs (/etc, libvirt)."
sudo -v || { echo "❌ No sudo access, nothing was backed up." >&2; exit 1; }
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done >/dev/null 2>&1 &
KEEP_ALIVE=$!
trap 'kill "$KEEP_ALIVE" 2>/dev/null' EXIT

# Create Directory Structure
mkdir -p "$BACKUP_ROOT"/{boot_configs,modprobe,hooks,vms,hardware,packages,ssh_keys,kde_for_dotfiles,looking_glass} ||
    { echo "❌ Could not create $BACKUP_ROOT, nothing was backed up." >&2; exit 1; }

# --- 1. SSH KEYS (No Sudo Needed) ---
echo "🔑 1. Backing up SSH Keys..."
if [ -d "$HOME/.ssh" ]; then
    run "SSH keys (.ssh)" cp -r "$HOME/.ssh" "$BACKUP_ROOT/ssh_keys/"
else
    echo "   ⚠️ No .ssh directory found."
fi

# --- 2. BOOT, GRUB & KERNEL (Sudo Required) ---
echo "🐧 2. Backing up Boot & Kernel Params..."
save_system_file "GRUB defaults" /etc/default/grub "$BACKUP_ROOT/boot_configs/grub_default"
save_system_file "mkinitcpio.conf" /etc/mkinitcpio.conf "$BACKUP_ROOT/boot_configs/mkinitcpio.conf"
save_system_dir "modprobe.d" /etc/modprobe.d "$BACKUP_ROOT/modprobe"
save_system_file "Looking Glass tmpfile" /etc/tmpfiles.d/10-looking-glass.conf "$BACKUP_ROOT/looking_glass/10-looking-glass.conf"

# --- 3. LIBVIRT & VMS (Sudo Required) ---
echo "🖥️  3. Exporting VM Configs & Hooks..."
save_system_dir "Libvirt hooks" /etc/libvirt/hooks "$BACKUP_ROOT/hooks"

# VM XML Dumps (Sudo Required for system-wide QEMU)
# We use sudo virsh to see system VMs.
if command -v virsh >/dev/null; then
    if vms=$(sudo virsh list --all --name); then
        while IFS= read -r vm; do
            [ -n "$vm" ] || continue
            save "VM definition: $vm" "$BACKUP_ROOT/vms/$vm.xml" sudo virsh dumpxml "$vm" </dev/null
        done <<<"$vms"
    else
        report "List of VMs" 1
    fi
else
    echo "   ➖ VM definitions: virsh is not installed"
fi

# --- 4. HARDWARE MAP (Mixed) ---
echo "💾 4. Dumping Filesystem info..."
save_system_file "fstab" /etc/fstab "$BACKUP_ROOT/hardware/fstab_backup"
# lsblk doesn't need sudo
save "Disk layout" "$BACKUP_ROOT/hardware/disk_layout.txt" lsblk -o NAME,FSTYPE,LABEL,UUID,MOUNTPOINT,SIZE

# --- 5. PACKAGES (No Sudo Needed) ---
echo "📦 5. Exporting Package Lists..."
# pacman -Qqem also exits 1 when no AUR package is installed, which is not a failure
aur_packages() { pacman -Qqem || pacman -Qq >/dev/null; }
# Querying the database is safe as user
save "Package list" "$BACKUP_ROOT/packages/pacman_list.txt" pacman -Qqe
save "AUR package list" "$BACKUP_ROOT/packages/aur_list.txt" aur_packages

# --- 6. KDE CONFIGS (No Sudo Needed) ---
echo "🎨 6. Staging KDE Configs..."
KDE_TARGET="$BACKUP_ROOT/kde_for_dotfiles"
KDE_SOURCE="$HOME/.config"

files=(
    "kwinrc"
    "plasmarc"
    "kdeglobals"
    "kglobalshortcutsrc"
    "khotkeysrc"
    "plasma-org.kde.plasma.desktop-appletsrc"
)

for file in "${files[@]}"; do
    if [ -f "$KDE_SOURCE/$file" ]; then
        run "$file" cp "$KDE_SOURCE/$file" "$KDE_TARGET/"
    fi
done

# Local Share KWin Scripts
if [ -d "$HOME/.local/share/kwin" ]; then
    run "KWin scripts" cp -r "$HOME/.local/share/kwin" "$KDE_TARGET/kwin_local_share"
fi

echo "--------------------------------------------------------"
echo "📂 Files are located in: $BACKUP_ROOT"
if [ ${#FAILED[@]} -gt 0 ]; then
    echo "❌ Backup NOT complete. These failed:"
    printf '   - %s\n' "${FAILED[@]}"
    echo "--------------------------------------------------------"
    exit 1
fi
echo "✅ Backup Complete!"
echo "--------------------------------------------------------"
