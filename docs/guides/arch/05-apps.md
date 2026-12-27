# 5. More programs

Programs that `dots` does not install, each on its own, so take only what you want. It needs yay, from [the base install](01-base-install.md#after-the-first-start).

## Every day

| For | Command |
| --- | --- |
| A browser | `sudo pacman -S firefox` |
| Documents and spreadsheets | `sudo pacman -S libreoffice-fresh` |
| Visual Studio Code | `yay -S visual-studio-code-bin` |
| Packages in a window | `yay -S octopi` |
| Starting other systems from a USB stick | `yay -S ventoy-bin` |

For a microphone without noise, turn on the piece `audio` in `dots`.

## Games

The driver's `lib32` packages from [the graphics driver](03-hardware-drivers.md) have to be there first. Otherwise pacman may offer you those of another card.

| For | Command |
| --- | --- |
| Steam | `sudo pacman -S steam` |
| Other versions of Proton | `yay -S protonup-qt` |
| Epic Games and GOG | `yay -S heroic-games-launcher-bin` |
| Windows programs outside Steam | `sudo pacman -S wine` |

Steam brings Proton, which has DirectX 9 to 12. The piece `gaming` in `dots` shows frames and temperatures over a game.

## Docker

```sh
sudo pacman -S --needed docker docker-compose docker-buildx
sudo systemctl enable --now docker.socket
```

To use it without `sudo`, add yourself to its group, then sign out and in again. Anyone in that group can become root:

```sh
sudo usermod -aG docker $USER
```
