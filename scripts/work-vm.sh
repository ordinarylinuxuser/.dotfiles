#!/bin/bash
# about: Connect to the VM for work, which runs on another machine
# needs: virt-viewer=virt-viewer
# private: .connect_vm.env WORK_VM_HOST
#
# work-vm.sh
#
# Where that machine is comes from ~/.dotfiles-private/.connect_vm.env: WORK_VM_HOST is the login name and
# the machine, as for ssh.
# shellcheck source=scripts/helper-base.sh
source "$(dirname "$(readlink -f "$0")")/helper-base.sh" || exit 1
case ${1-} in '') ;; -h | --help) explain; exit 0 ;; *) stop "it takes no words, and not: $1" ;; esac

env_file=~/.dotfiles-private/.connect_vm.env
# shellcheck source=/dev/null
source "$env_file" || stop "could not load $env_file"
[ -n "${WORK_VM_HOST:-}" ] || stop "WORK_VM_HOST is not set in $env_file. It is the login name and the machine, as for ssh"
need virt-viewer=virt-viewer
exec virt-viewer --connect "qemu+ssh://$WORK_VM_HOST/system" -f -w work-vm
