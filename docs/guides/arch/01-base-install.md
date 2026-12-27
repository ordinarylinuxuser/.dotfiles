# 1. Install Arch

From an empty disk to an Arch system that starts by itself, for a computer with UEFI and no other system on it. It is the first page of [the path](README.md), and was last tried on 2026-12-27.

There is a video of an older version of this page: [Arch base install](https://www.youtube.com/watch?v=LtHysGTXt_w).

## Before you start

1. Download the newest image from [archlinux.org](https://archlinux.org/download/), and check it against the checksum there.
2. Put it on a USB stick with [Ventoy](https://www.ventoy.net/en/index.html), where you only copy the file, or with [balenaEtcher](https://etcher.balena.io/).
3. Switch Secure Boot off in the firmware's settings, since the image does not start with it.
4. Start from the stick. The key for the boot menu is often F2, F8, F9, F12, or Del.

## Go online

A cable works at once. For Wi-Fi, replace `NETWORK` with its name:

```sh
iwctl station wlan0 scan
iwctl station wlan0 get-networks
iwctl station wlan0 connect NETWORK
```

Check the connection and the clock. The second command has to say `System clock synchronized: yes`:

```sh
ping -c 3 ping.archlinux.org
timedatectl
```

## Divide the disk

**This erases the disk.** Find its name first, such as `nvme0n1` or `sda`:

```sh
lsblk
```

Open it, with its name in place of `nvme0n1`:

```sh
cfdisk /dev/nvme0n1
```

Pick `gpt` if it asks, delete what is there, make these three partitions, and choose Write:

| Partition | Size | Type |
| --- | --- | --- |
| 1, for starting | 1G | EFI System |
| 2, swap | 10G | Linux swap |
| 3, everything else | The rest | Linux filesystem |

The next blocks use these names. For a disk such as `sda`, they are `/dev/sda1`, and so on:

```sh
efi=/dev/nvme0n1p1
swap=/dev/nvme0n1p2
root=/dev/nvme0n1p3
```

Format them, and make the parts of the btrfs file system:

```sh
mkfs.fat -F 32 $efi
mkswap $swap
mkfs.btrfs -f $root
mount $root /mnt
btrfs subvolume create /mnt/@ /mnt/@home /mnt/@varlog /mnt/@varcache
umount /mnt
```

Mount them where the new system will have them:

```sh
mount -o noatime,compress=zstd,subvol=@ $root /mnt
mount --mkdir -o noatime,compress=zstd,subvol=@home $root /mnt/home
mount --mkdir -o noatime,compress=zstd,subvol=@varlog $root /mnt/var/log
mount --mkdir -o noatime,compress=zstd,subvol=@varcache $root /mnt/var/cache
mount --mkdir $efi /mnt/boot
swapon $swap
```

## Install the system

Pick the fastest mirrors, with your own country. The new system gets the same list:

```sh
reflector --protocol https --country Japan --latest 5 --sort rate --save /etc/pacman.d/mirrorlist
```

Install the base. For an Intel processor, write `intel-ucode` in place of `amd-ucode`:

```sh
pacstrap -K /mnt base base-devel linux linux-headers linux-firmware amd-ucode sof-firmware btrfs-progs dosfstools exfatprogs ntfs-3g grub efibootmgr networkmanager firewalld reflector pacman-contrib git neovim man-db man-pages texinfo
```

Write down what is mounted, and go into the new system:

```sh
genfstab -U /mnt >> /mnt/etc/fstab
arch-chroot -S /mnt
```

## Set it up

All of this runs inside the new system. Change these three to yours first; the zones are in `/usr/share/zoneinfo`:

```sh
me=olu
name=my-computer
zone=Asia/Shanghai
```

Time, language, and the computer's name:

```sh
ln -sf /usr/share/zoneinfo/$zone /etc/localtime
hwclock --systohc
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
echo LANG=en_US.UTF-8 > /etc/locale.conf
echo KEYMAP=us > /etc/vconsole.conf
echo $name > /etc/hostname
```

Colours in pacman, and the 32-bit programs that Steam needs:

```sh
sed -i 's/^#Color/Color/; s/^#VerbosePkgLists/VerbosePkgLists/; /^#\[multilib\]/,/^#Include/s/^#//' /etc/pacman.conf
pacman -Syu
```

Your own user, who may use `sudo`:

```sh
useradd -mG wheel $me
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 440 /etc/sudoers.d/wheel
```

A password for your user, and then one for root:

```sh
passwd $me
```

```sh
passwd
```

What starts the computer:

```sh
grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=ArchGrub
grub-mkconfig -o /boot/grub/grub.cfg
```

What runs from the first start: the network, the firewall, and the clock:

```sh
systemctl enable NetworkManager firewalld systemd-timesyncd
```

Leave the new system, and restart without the stick:

```sh
exit
umount -R /mnt
reboot
```

## After the first start

Sign in as your user. For Wi-Fi, `nmtui` connects you.

Install yay, which installs from the AUR, the packages that Arch's users keep:

```sh
git clone https://aur.archlinux.org/yay-bin.git /tmp/yay-bin
cd /tmp/yay-bin && makepkg -si
```

## If you need it

- **Bluetooth:**

  ```sh
  sudo pacman -S --needed bluez bluez-utils
  sudo systemctl enable --now bluetooth
  ```

- **A printer.** Most work without a driver. The last two lines let the computer find one on the network:

  ```sh
  sudo pacman -S --needed cups avahi nss-mdns
  sudo systemctl enable --now cups avahi-daemon
  sudo sed -i 's/^hosts:.*/hosts: mymachines mdns_minimal [NOTFOUND=return] resolve [!UNAVAIL=return] files myhostname dns/' /etc/nsswitch.conf
  sudo firewall-cmd --permanent --add-service=mdns && sudo firewall-cmd --reload
  ```

- **Signing in from another computer.** Put [your key](../git-ssh-setup.md) in `~/.ssh/authorized_keys` first, since this lets nobody in with a password. The firewall lets SSH through already:

  ```sh
  sudo pacman -S --needed openssh
  printf 'PasswordAuthentication no\nAuthenticationMethods publickey\n' | sudo tee /etc/ssh/sshd_config.d/20-keys-only.conf
  sudo sshd -t && sudo systemctl enable --now sshd
  ```

- **Windows on the same computer.** This page does not cover sharing a disk with it. For Windows on another disk, this adds it to the start menu, and keeps both clocks right:

  ```sh
  sudo pacman -S --needed os-prober fuse3
  echo GRUB_DISABLE_OS_PROBER=false | sudo tee -a /etc/default/grub
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  sudo timedatectl set-local-rtc 1
  ```

Next: [the KDE desktop](02-desktop-kde.md). A server or a machine without a screen goes straight to [the terminal](04-terminal-setup.md).
