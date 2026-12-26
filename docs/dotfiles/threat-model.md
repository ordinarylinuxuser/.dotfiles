# Threat model

What the product protects, who could attack it, and where. A security review starts here. The rules that follow from it are the `SEC-` rules in [code-standards.md](../workflow/code-standards.md).

## What we protect

Each thing whose loss or exposure would hurt the user or the project: their data, their credentials, what reveals who they are, and the keys that sign what ships.

| Asset | Where it is | The worst outcome |
| --- | --- | --- |
| SSH keys and private settings | `~/.ssh` and `~/.dotfiles-private` | Someone else signs in to the owner's machines |
| VM sign-in details | `~/.dotfiles-private/*.env`, read by `scripts/connect_vm.sh` | Passwords seen by other local processes or committed to this public repo |
| Server backups | The Borg repositories of `scripts/server_backup/` | A backup that silently failed |
| Backups the setup makes of replaced files | `~/.local/share/dotfiles/backups/` | Private values in an older file read by someone else |
| The home folder's own files | Everything `dots` can write or remove | A file lost without a word, or a machine that cannot be signed in to |
| Root on the owner's machines | `sudo` in the scripts, and the libvirt hooks in `system/libvirt/hooks/qemu.d/`, which run as root | Code run as root by someone else, or a host left broken |

## Who could attack it

Each party that controls something the product reads or runs, and what they would want from it.

| Who | What they control | What they want |
| --- | --- | --- |
| A reader of this public repo | Nothing directly; reads every committed file | Secrets, addresses, and host details |
| Someone with the owner's GitHub account | What lands on `master` | Code run on every machine at its next update |
| The author of an add-on or package | Code the shell, tmux, or the editor runs | Code run as the owner |
| The author of a repo or archive that the owner opens | Every file in that folder | Code run as the owner |
| Another local user or process | Shared folders such as `/tmp`, and the process list | Secrets on command lines, and files swapped for links |

## Where trust changes

Each boundary where data crosses from one level of trust to another, what must hold there, and the rules that hold it. The code reviewer walks every boundary a change touches.

| Boundary | What crosses | What must hold | Rules |
| --- | --- | --- | --- |
| Repo to home folder | Files `stow .` links into `~` until CH-09, and files chezmoi writes from `home/` | Only files of a chosen piece arrive, none holds a secret, and nothing of the owner's is replaced or removed without a backup and a yes | `SEC-` |
| Home folder to public repo | A change picked in `dots share`, or whole files named to `dots add` | The private check passes, and the owner sees every line that becomes public, with the title and the name on the commit | `SEC-` |
| Any commit to public repo | Files and history, from every machine | Each commit is checked before it is made, and each pull request on GitHub before it can be merged | `SEC-` |
| `master` to every machine | The script, shell files, and templates, which run as the owner | What reaches a machine was merged and seen:<br>• `master` changes only through a pull request that passed its check<br>• An update shows its changes before the yes<br>• The new version's own script draws that list, so it does run before it<br>• A test fails when `home/` holds a script chezmoi would run | `SEC-` |
| Package sources to machine | Names of programs in `pieces.toml`, and build scripts from the AUR, which strangers write | The full command is shown, and runs only after a typed yes. yay and paru still ask, and offer the script to read first. An unattended run installs nothing | `SEC-` |
| User to root | Arguments and paths passed to `sudo`, and the libvirt hooks | Values are quoted and checked before use | `SEC-` |
| Internet to machine | Add-ons of the shell, tmux, and the editor, which run as the owner | Each comes over https from its own project:<br>• At the commit in a lock file, which git checks<br>• None updates by itself. Raising or adding one takes a yes<br>• Before that yes only file names of its project are read<br>• A lock file cannot name a program or a place outside its folder<br>• The parsers for its colours are those that the locked nvim-treesitter names | `SEC-` |
| A collection of looks to machine | Colour schemes that strangers write, for `dots theme --add` | They are data:<br>• Each comes over https with git<br>• None of its files is run, or followed when it is a link<br>• Only names and colours in a strict form are read from it | `SEC-INJECT` |
| An opened folder to the shell and the editor | Its files, its name, and the git settings in it | Going there or opening a file runs nothing of it, except as Known gaps says:<br>• No module, setting, or language program is taken from it<br>• dots, the prompt, and the editor run no program that its git settings name<br>• Its names and aliases are shown without what could draw on the terminal | `SEC-` |
| Private settings to processes | Values sourced from `~/.dotfiles-private` | Other local users can read command lines:<br>• No value is printed or logged<br>• No password or key is on a command line<br>• A login name with its machine may be, since ssh takes it there | `SEC-` |

## Known gaps

Each risk accepted for now, with why and what would close it. A gap listed here is not a finding unless it has grown.

- **A private detail that no rule knows** passes the check, such as a street or a name. The owner sees every line before `dots share` sends it.
- **A pull request can change the check on GitHub itself**, in its workflow file. Only the owner merges, so a change to that file needs a look.
- **Two old private addresses stay in the history** (D-DOT-037). They cannot be reached from the internet. The file of the old layout that holds one goes with CH-09.
- **A branch from before the check** has no hooks of its own to run, in a clone without the workflow kit. GitHub still stops its merge.
- **A pushed branch is public at once.** The check on GitHub stops a merge, not the exposure. A private value that was pushed has to be changed, not only removed.
- **Opening a C# or TypeScript file loads its project.** The build files of the one, and the TypeScript in the folder of the other, can run code. Asking each time would be in the way of the owner's own work. For a stranger's repo, Space c l turns the language off first.
- **An archive with a `.git` folder in it** brings git settings that can name programs. Going there and opening a file run none of them, but a git command typed there can, and so can lazygit and the git lists of the editor. A clone brings no such settings.
- **The parsers of the editor are not checked.** nvim-treesitter gets the source of each over https, by its commit, but compares no checksum. A raised nvim-treesitter brings other ones. Without a compiler none is fetched.
- **An app that writes in the same instant.** A file an app saves just as it is being replaced can lose that save. Closing apps first avoids it.
- **A program in tmux can fill the clipboard.** Copying from another machine over SSH needs it, and Alacritty allows the same without tmux. A program can never read the clipboard. Look at what is pasted into a shell before pressing Enter.
