#!/bin/bash
# about: Show which PCI devices share a group, for giving one to a VM
# needs: lspci=pciutils
#
# pci_groups.sh
#
# A device can only go to a VM together with all the others in its group.
# shellcheck source=scripts/helper-base.sh
source "$(dirname "$(readlink -f "$0")")/helper-base.sh" || exit 1
case ${1-} in '') ;; -h | --help) explain; exit 0 ;; *) stop "it takes no words, and not: $1" ;; esac
need lspci=pciutils
shopt -s nullglob
groups=("${IOMMU_GROUPS:-/sys/kernel/iommu_groups}"/*)
[ ${#groups[@]} -gt 0 ] || stop "there are no groups. IOMMU is off in the firmware, or the kernel does not use it"
declare -A about=()
while read -r address rest; do about[$address]=$rest; done < <(lspci -Dnn)
printf '%s\n' "${groups[@]}" | sort -V | while IFS= read -r group; do
    echo "IOMMU Group ${group##*/}:"
    for device in "$group"/devices/*; do printf '\t%s %s\n' "${device##*/}" "${about[${device##*/}]-}"; done
done
