# Dot files manged by GNU stow

- Setup the dotfiles directory

    ```sh
    # setup your .dotfiles directory under the home directory
    mkdir ~/.dotfiles
    ```

- Use git to clone the repo under .dotfiles

    ```sh
    cd ~/.dotfiles
    git clone https://github.com/ordinarylinuxuser/.dotfiles .git .
    ```

- Install GNU stow on arch

    ```sh
    sudo pacman -S stow
    ```

- initiate the stow (make sure you backup your files and there is no existing config files there.)

    ```sh
    stow .
    ```

## See what is different on a machine

`bin/dots status` lists what differs from the shared setup, and `bin/dots diff` shows the changes. Neither changes a file. It needs chezmoi: `sudo pacman -S chezmoi`.

Settings for one machine only go in `~/.config/dotfiles/local/`, which git never sees. The new layout in `home/` reads them; it is not in use yet. The table in [the architecture](docs/dotfiles/architecture.md#local-settings) says which file is for which program.
