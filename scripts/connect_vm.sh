#!/bin/bash
# about: Connect to a VM on this machine, and start it first
# needs: virsh=libvirt
#
# connect_vm.sh [-m [monitor]] [name]
#
# Without a name you pick from the VMs there are. A VM with an address and a sign-in in
# ~/.dotfiles-private opens over RDP, and any other one in virt-viewer.
#   -m, --monitor   the number of the monitor for RDP, 0 without this. With -m alone you pick it
#
# The settings of a VM have a word of your own in front, such as WIN11, which is then a short name for it:
#   WIN11_VM_NAME, WIN11_USER, and WIN11_PASS in .connect_vm.env, and IP_WIN11_VM in .ip.env
# shellcheck source=scripts/helper-base.sh
source "$(dirname "$(readlink -f "$0")")/helper-base.sh" || exit 1

LIBVIRT=(--connect qemu:///system)
name='' monitor=0
while [ $# -gt 0 ]; do
    case $1 in
        -h | --help) explain; exit 0 ;;
        -m=* | --monitor=*) monitor=${1#*=} ;;
        -m | --monitor) if [[ ${2-} =~ ^[0-9]+$ ]]; then monitor=$2; shift; else monitor=ask; fi ;;
        -*) stop "unknown option: $1" ;;
        *) [ -z "$name" ] || stop "one VM at a time"; name=$1 ;;
    esac
    shift
done
[[ $monitor =~ ^([0-9]+|ask)$ ]] || stop "a monitor is a number, not '$monitor'"

need virsh=libvirt
for file in ~/.dotfiles-private/.connect_vm.env ~/.dotfiles-private/.ip.env; do
    # shellcheck source=/dev/null
    [ ! -f "$file" ] || source "$file" || stop "could not load $file"
done
vms=$(LC_ALL=C virsh "${LIBVIRT[@]}" list --all --name | sed '/^$/d') || stop "libvirt does not say which VMs there are"
[ -n "$vms" ] || stop "there is no VM on this machine"
state_of() { LC_ALL=C virsh "${LIBVIRT[@]}" domstate "$1" 2> /dev/null | head -n 1; }

if [ -z "$name" ]; then
    name=$(while IFS= read -r vm; do printf '%s\t%s, %s\n' "$vm" "$vm" "$(state_of "$vm")"; done <<< "$vms" | pick "Which VM?") || exit 1
fi
# The word in front of its settings, by the name of the VM or by that word itself
word=
for setting in $(compgen -A variable | grep '_VM_NAME$'); do
    [ -n "${!setting}" ] || continue
    short=${setting%_VM_NAME}
    if [ "${!setting}" = "$name" ] || [ "${short,,}" = "${name,,}" ]; then word=$short name=${!setting}; break; fi
done
grep -qxF -- "$name" <<< "$vms" || stop "there is no VM '$name'. There are: ${vms//$'\n'/, }"

address='' user='' pass='' rdp=''
if [ -n "$word" ]; then
    address=IP_${word}_VM user=${word}_USER pass=${word}_PASS
    [ -n "${!address-}" ] && [ -n "${!user-}" ] && [ -n "${!pass-}" ] || stop "the address, user, or password of '$name' is not set in ~/.dotfiles-private"
    address=${!address} user=${!user} pass=${!pass}
    rdp=$(command -v xfreerdp3 || command -v xfreerdp) || need xfreerdp3=freerdp
    if [ "$monitor" = ask ]; then
        monitors=$("$rdp" /list:monitor 2> /dev/null | sed -nE 's/^[ *]*\[([0-9]+)\] *(.*)/\1\t\1: \2/p')
        [ -n "$monitors" ] || stop "FreeRDP does not say which monitors there are. Give a number after -m"
        monitor=$(pick "Which monitor?" <<< "$monitors") || exit 1
    fi
else
    need virt-viewer=virt-viewer
fi

if [[ $(state_of "$name") != running ]]; then
    echo "$name is not running. Starting it..."
    virsh "${LIBVIRT[@]}" start "$name" || stop "could not start '$name'"
    for ((tries = 0; tries < 30; tries++)); do [ "$(state_of "$name")" != running ] || break; sleep 1; done
    [ "$(state_of "$name")" = running ] || stop "'$name' is still not running, giving up"
    if [ -n "$rdp" ]; then
        echo "$name is running. Waiting until it can be signed in to..."
        for ((tries = 0; tries < 100; tries++)); do
            # shellcheck disable=SC2016 # for the shell that it starts
            ! timeout 2 bash -c 'exec 3<> "/dev/tcp/$1/3389"' _ "$address" 2> /dev/null || break
            sleep 1
        done
        [ $tries -lt 100 ] || stop "'$name' is running, but does not answer at its address"
    fi
fi

if [ -z "$rdp" ]; then exec virt-viewer "${LIBVIRT[@]}" --attach --full-screen "$name"; fi
# The password goes in on stdin, since any local user can read a command line.
# tofu trusts the VM's certificate the first time and refuses a different one later.
printf '%s\n' "$pass" | "$rdp" "/v:$address" "/u:$user" /from-stdin:force /audio-mode:0 "/monitors:$monitor" /audio:sys:alsa /mic:sys:alsa /floatbar:sticky:on,default:visible /cert:tofu /f +dynamic-resolution +auto-reconnect /auto-reconnect-max-retries:10 -compression +fonts +clipboard
code=$?
# Below that it was signed off, or closed
[ $code -lt 128 ] || stop "the connection to '$name' failed, with code $code of FreeRDP"
