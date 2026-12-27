# 4. Set up the terminal with dots

The shell, tmux, the editor, and the rest of this repo's setup. It needs [the base install](01-base-install.md), and works with or without a desktop.

1. On a machine with a screen, install the font with the icons that the setup shows:

   ```sh
   sudo pacman -S --needed ttf-jetbrains-mono-nerd
   ```

2. Get the setup, and start it:

   ```sh
   sudo pacman -S --needed git chezmoi fzf diffutils && git clone https://github.com/ordinarylinuxuser/.dotfiles ~/.dotfiles && ~/.dotfiles/bin/dots
   ```

3. Tick the pieces you want, and press `a` at the list of files to take all of them. At the end it offers to install the programs that your pieces need: `a` takes the useful ones too.
4. Make zsh your shell, then sign out and in again:

   ```sh
   chsh -s /usr/bin/zsh
   ```

`dots check` says whether all is in order, and `dots help` lists what it can do. The [README](../../../README.md) has the rest.

Next, if you like: [more programs](05-apps.md).
