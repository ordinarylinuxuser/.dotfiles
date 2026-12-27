# Dotfiles

One setup for the shell, tmux, the editor, the terminal, and more, on every machine. A machine gets only the pieces it asks for. chezmoi puts the files in place from `home/`, and the command `dots` does the rest.

## Set up a machine

From an empty disk, [the Arch guides](docs/guides/arch/README.md) lead up to here. On an Arch machine that runs:

```sh
sudo pacman -S --needed git chezmoi fzf diffutils && git clone https://github.com/ordinarylinuxuser/.dotfiles ~/.dotfiles && ~/.dotfiles/bin/dots
```

It suggests the pieces that suit the machine, shows every file it would add, replace, or remove, and asks about each of yours that is in the way. Nothing changes before you say yes, and what it replaces is saved in `~/.local/share/dotfiles/backups/`. At the end it offers to install the programs your pieces still need: `y` for those, `a` for the useful ones too, and Enter for nothing. Run `dots` again to change the choice. Until the first run is done, and when `~/.dotfiles` is there already, start it with `~/.dotfiles/bin/dots`.

A machine that is linked with stow, as this repo once was, is [moved over](#move-a-machine-over-from-the-old-layout) first.

## Move a machine over from the old layout

For a machine whose files are links that `stow` made. Do not pull in its old clone, since the files that the links lead to are gone from the newest version. The last one with them has the tag `old-layout`. The move needs `sudo pacman -S --needed git chezmoi fzf diffutils`, and then a fresh clone beside the old one:

```sh
git clone https://github.com/ordinarylinuxuser/.dotfiles ~/.dotfiles-new && ~/.dotfiles-new/bin/dots adopt
```

1. It shows what is only on that machine: files you changed, commits, stashes, new files, and jobs that would use another script. Nothing changes before you say yes.
2. It saves what the files hold in `~/.dotfiles-adopt`, with a patch of your changes to each. Then the links become real files.
3. The old clone becomes `~/.dotfiles-old`, whole, and the fresh one takes its place. The usual `dots` follows, which asks about the files that you changed and the setup still has. Your other files stay.

- **When it is stopped**, run the same `~/.dotfiles-new/bin/dots adopt` again. Once that folder is gone, go on with `~/.dotfiles/bin/dots`.
- **Over SSH**, keep a second session open until a new one has worked.
- **On a server with backups** from `scripts/server_backup`: that folder is in the private repo now. Change the timers over first, as `server_backup/README.md` there says, and run one backup. The first screen names each job that would be left without its script.
- **Your changes:** take the shared file, and then put the lines you want back from their patch, with `dots local` for this machine or `dots edit` for all of them.
- **To go back**, with every file that is still there left as it is now:

```sh
dots remove
mv ~/.dotfiles ~/.dotfiles-new && mv ~/.dotfiles-old ~/.dotfiles
tar -xf ~/.dotfiles-adopt/files.tar -C ~ --skip-old-files
mv ~/.dotfiles-adopt ~/.dotfiles-adopt-before
```

## Update, go back, and remove

- `dots update` brings the newest version. It shows what is new and what changes here, and does nothing before you say yes.
- `dots restore` brings back files from the copies that each run saves first. You pick them from a list, or name them: `dots restore .zshrc`.
- `dots remove` takes the setup out again. Your local settings, the files you changed, the saved copies, and the programs stay.

## Share a change you made

`dots share` lists what you changed on this machine, in parts. You tick the ones to share, and see every line that becomes public. After your yes it opens a pull request, GitHub merges that once its check passes, and this machine is up to date again. The rest stays local.

For a repo of your own, GitHub needs two settings for that: "Allow auto-merge", and a ruleset for `master` that requires the check `No private details`. Without them, you merge it yourself.

Private details are stopped on the way, and at each commit in the clone: keys, tokens, passwords, addresses of a private network, and login names with their machine. Sharing needs gitleaks, and gh to open the pull request: `sudo pacman -S gitleaks github-cli`. The private values the setup reads go in `~/.dotfiles-private/`; [their names](docs/dotfiles/private.example) are listed without values.

## Find a key

Alt-/ opens a list of every key and short command in the shell, tmux, the editor, and the file manager. Type what you want to do, such as `split` or `folder`. At the prompt, Enter types a picked command for you, without running it. Over the editor or the file manager, their keys come first and Enter presses the picked one. `dots keys` opens the same list.

## Run a helper

`dots run` lists the helper scripts, with what each does and what is missing for one that cannot work here: connecting to a VM, HDR, a network connection, or a port of the firewall. Enter runs one, and it lets you pick the monitor, the connection, the VM, or the port. `dots run hdr` starts one by a part of its name, and `dots run hdr --help` says what it takes.

## Raise the add-ons

One look gives the terminal, tmux, the editor, the file manager, and the lists the same colours. `dots theme` shows the looks there are, each drawn beside the list, and puts the one you pick in use on this machine. `dots theme --add` brings more from a collection of several hundred, and `dots theme --own evening` opens a copy of the one in use, to change any colour of it.

`dots addons` lists the add-ons of the shell, tmux, and the editor: which have a newer version, and which nobody looks after any more. You tick the ones to raise and try them on this machine. `dots share` then sends the new versions to your other machines, and `dots addons --back` takes the shared ones again. Nothing updates itself.

A new one for tmux or the shell goes in by its address, at its newest version of that day:

```bash
dots addons --add https://github.com/who/name
```

## See every piece, and add one

`dots list` shows every piece: what it is for, whether it is on here, what it needs, and what is planned for it. Below stands config on this machine that is in no piece, by name only. `dots add .config/btop` makes a piece of such config: you say what it is, see all of it, and it goes the way of `dots share`.

## See what is different on a machine

`dots check` says whether the machine is in order, each problem with its next step, and it fails when something is broken, so that a script can ask. It also runs at the end of `dots` and `dots update`.

`bin/dots status` lists what differs from the shared setup, and `bin/dots diff` shows the changes. Neither changes a file. It needs chezmoi: `sudo pacman -S chezmoi`.

`dots edit` shows the shared settings as a tree, opens a file or a whole folder, and asks whether the change is for all your machines or only this one.

`dots local` opens the settings for one machine only, or makes them: `dots local tmux`, for example. It shows what can go in each file, and tries the program with it when you close it. They are in `~/.config/dotfiles/local/`, which git never sees. The shared files read them. The table in [the architecture](docs/dotfiles/architecture.md#local-settings) says which file is for which program.
