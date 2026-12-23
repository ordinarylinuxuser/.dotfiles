#!/bin/bash

for env_file in ~/.dotfiles-private/.connect_vm.env ~/.dotfiles-private/.ip.env; do
    # shellcheck source=/dev/null
    source "$env_file" || { echo "Error: could not load $env_file" >&2; exit 1; }
done

client="win11"
monitor_id=0

# Argument Parsing Loop
while [ $# -gt 0 ]; do
  case "$1" in
    -m=*|--monitor=*)
      # Handle syntax: -m=1
      monitor_id=${1#*=}
      ;;
    -m|--monitor)
      # Handle syntax: -m 1
      monitor_id=$2
      shift # Skip the value argument
      ;;
    -*)
      echo "Error: Unknown option: $1" >&2
      exit 1
      ;;
    *)
      # Assume any non-flag argument is the client name
      client="$1"
      ;;
  esac
  shift
done


FREERDP="xfreerdp"
IS_RDP=0
if grep -q '^ID=arch$' /etc/os-release; then
    FREERDP="xfreerdp3" #for arch use the xfreerdp3 cli
    IS_RDP=1
fi

connect_vm_rdp() {
    local VM_NAME=$1
    local IP=$2
    local USER=$3
    local PASS=$4
    local MON_ID=$5
    local VIRSH_CONNECT=(--connect qemu:///system)
    local MAX_TRIES=10
    local tries=0

    if [ -z "$VM_NAME" ]; then
        echo "Error: the VM's name is not set in ~/.dotfiles-private/.connect_vm.env" >&2
        return 1
    fi
    if [ "$IS_RDP" -eq 1 ] && { [ -z "$IP" ] || [ -z "$USER" ] || [ -z "$PASS" ]; }; then
        echo "Error: the address, user, or password of '$VM_NAME' is not set in ~/.dotfiles-private" >&2
        return 1
    fi

    # Get the current state of the VM using virsh
    local state=$(virsh "${VIRSH_CONNECT[@]}" domstate "$VM_NAME" 2>/dev/null)

    # Check if the state does not include "running"
    if [[ "$state" != *"running"* ]]; then
        echo
        echo "VM '$VM_NAME' is not running. Starting it..."
        if ! virsh "${VIRSH_CONNECT[@]}" start "$VM_NAME"; then
            echo "Error: could not start '$VM_NAME'" >&2
            return 1
        fi

        echo "Waiting 30 seconds for vm to start up"
        sleep 30

        # Wait until the VM state indicates it's running
        while [[ $(virsh "${VIRSH_CONNECT[@]}" domstate "$VM_NAME" 2>/dev/null) != *"running"* ]]; do
            tries=$((tries + 1))
            if [ "$tries" -ge "$MAX_TRIES" ]; then
                echo "Error: '$VM_NAME' is still not running, giving up" >&2
                return 1
            fi
            echo "Waiting 30 seconds for vm to start up"
            sleep 30
        done
    fi

    if [ "$IS_RDP" -eq 1 ]; then
        # The password goes in on stdin, since any local user can read a command line.
        # tofu trusts the VM's certificate the first time and refuses a different one later.
        printf '%s\n' "$PASS" | "$FREERDP" "/v:${IP}" "/u:${USER}" /from-stdin:force /audio-mode:0 "/monitors:${MON_ID}" /audio:sys:alsa /mic:sys:alsa /floatbar:sticky:on,default:visible /cert:tofu /f +dynamic-resolution +auto-reconnect /auto-reconnect-max-retries:10 -compression +fonts +clipboard
    else
        # Now connect to the VM using virt-viewer
        virt-viewer "${VIRSH_CONNECT[@]}" --attach --full-screen "$VM_NAME"
    fi

    return 0
}


if [ "$client" = "win11" ]; then
    connect_vm_rdp "$WIN11_VM_NAME" "$IP_WIN11_VM" "$WIN11_USER" "$WIN11_PASS" "$monitor_id" || exit 1
fi

if [ "$client" = "arch" ]; then
    connect_vm_rdp "$ARCH_VM_NAME" "$IP_ARCH_VM" "$ARCH_USER" "$ARCH_PASS" "$monitor_id" || exit 1
fi
