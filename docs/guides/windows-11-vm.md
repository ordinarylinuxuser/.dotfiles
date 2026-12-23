# Followed below tutorials for KVM win11 creation, gpu passthrough and file sharing virtiofs

- [How Do I Properly Install KVM on Linux (2024)](https://sysguides.com/install-kvm-on-linux)
- [How to Properly Install a Windows 11 Virtual Machine on KVM](https://sysguides.com/install-a-windows-11-virtual-machine-on-kvm)
- [Share Files Between the KVM Host and Windows Guest Using Virtiofs](https://sysguides.com/share-files-between-the-kvm-host-and-windows-guest-using-virtiofs)
- [PCI passthrough via OVMF](https://wiki.archlinux.org/title/PCI_passthrough_via_OVMF)
- [gpu-passthrough-tutorial](https://github.com/bryansteiner/gpu-passthrough-tutorial)
- [Howto: Libvirt Automation Using VFIO-Tools Hook Helper](https://passthroughpo.st/simple-per-vm-libvirt-hooks-with-the-vfio-tools-hook-helper/)
- [VFIO-Tools](https://github.com/PassthroughPOST/VFIO-Tools)

## Files in this repo

- [win11.xml](../../system/libvirt/win11.xml): the VM's libvirt definition.
- [hooks/](../../system/libvirt/hooks): laid out as `/etc/libvirt/hooks`, with `kvm.conf` and the scripts that run when the VM starts and stops.
