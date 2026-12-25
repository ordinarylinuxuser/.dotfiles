#!/bin/bash
# Opens the work VM, which runs on another machine. Where that is comes from
# ~/.dotfiles-private/.connect_vm.env: WORK_VM_HOST is the login name and the machine, as for ssh.
env_file=~/.dotfiles-private/.connect_vm.env
# shellcheck source=/dev/null
source "$env_file" || { echo "Error: could not load $env_file" >&2; exit 1; }
if [ -z "${WORK_VM_HOST:-}" ]; then
    echo "Error: WORK_VM_HOST is not set in $env_file. It is the login name and the machine, as for ssh" >&2
    exit 1
fi
exec virt-viewer --connect "qemu+ssh://$WORK_VM_HOST/system" -f -w work-vm
