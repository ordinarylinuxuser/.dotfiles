# 3. Install the graphics driver

The driver for the graphics card, then the first start of the desktop. It follows [the KDE desktop](02-desktop-kde.md).

There is a video of an older version of this page: [Arch after the install](https://www.youtube.com/watch?v=GLpo6FlAWYY).

## Find the card

A laptop can show two, and then needs the packages of both:

```sh
lspci -k -d ::03xx
```

## Install its packages

The `lib32` ones are for games.

- **AMD:**

  ```sh
  sudo pacman -S --needed mesa lib32-mesa vulkan-radeon lib32-vulkan-radeon
  ```

- **Intel.** For a processor from before 2015, take `libva-intel-driver` in place of `intel-media-driver`:

  ```sh
  sudo pacman -S --needed mesa lib32-mesa vulkan-intel lib32-vulkan-intel intel-media-driver
  ```

- **NVIDIA, GTX 16 and RTX 20 or newer:**

  ```sh
  sudo pacman -S --needed nvidia-open nvidia-utils lib32-nvidia-utils
  ```

- **NVIDIA, GTX 750 to GTX 10:** the last driver for these is in the AUR.

  ```sh
  yay -S --needed nvidia-580xx-dkms nvidia-580xx-utils lib32-nvidia-580xx-utils
  ```

Older NVIDIA cards are in the table of [the Arch wiki](https://wiki.archlinux.org/title/NVIDIA#Installation). To compute on an AMD card with OpenCL, add `rocm-opencl-runtime`.

## Start the desktop

```sh
reboot
```

After signing in, `vulkaninfo --summary` names your card when the driver works. For NVIDIA, this has to say `Y`:

```sh
sudo cat /sys/module/nvidia_drm/parameters/modeset
```

Next: [the terminal](04-terminal-setup.md).
