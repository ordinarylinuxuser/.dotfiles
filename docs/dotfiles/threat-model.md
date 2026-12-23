<!-- wf:template threat-model: drafted at the end of the first area's Step 3, then reviewed by the owner. Its link to code-standards.md assumes the file sits one folder below docs/, such as docs/app/; fix it if not. Delete this line once the draft is reviewed. -->
# Threat model

What the product protects, who could attack it, and where. A security review starts here. The rules that follow from it are the `SEC-` rules in [code-standards.md](../workflow/code-standards.md).

## What we protect

Each thing whose loss or exposure would hurt the user or the project: their data, their credentials, what reveals who they are, and the keys that sign what ships.

| Asset | Where it is | The worst outcome |
| --- | --- | --- |
| SSH keys and private settings | `~/.ssh`, `~/.dotfiles-private`, and copies made by `scripts/arch_backup_preinstall.sh` | Someone else signs in to the owner's machines |
| VM sign-in details | `~/.dotfiles-private/*.env`, read by `scripts/connect_vm.sh` | Passwords seen by other local processes or committed to this public repo |
| Backups and game saves | The Borg repositories of `scripts/server_backup/`, and the saves `scripts/pz-*.sh` handle | A backup that silently failed, or a restore that destroys data |
| Root on the owner's machines | `sudo` in the scripts, and the libvirt hooks in `system/libvirt/hooks/qemu.d/`, which run as root | Code run as root by someone else, or a host left broken |

## Who could attack it

Each party that controls something the product reads or runs, and what they would want from it.

| Who | What they control | What they want |
| --- | --- | --- |
| A reader of this public repo | Nothing directly; reads every committed file | Secrets, addresses, and host details |
| Another local user or process | Shared folders such as `/tmp`, and the process list | Secrets on command lines, and files swapped for links |

## Where trust changes

Each boundary where data crosses from one level of trust to another, what must hold there, and the rules that hold it. The code reviewer walks every boundary a change touches.

| Boundary | What crosses | What must hold | Rules |
| --- | --- | --- | --- |
| Repo to home folder | Files `stow .` links into `~` | Only intended files are linked, and none holds a secret | `SEC-` |
| User to root | Arguments and paths passed to `sudo`, and the libvirt hooks | Values are quoted and checked before use | `SEC-` |
| Internet to machine | Plugins and tools the shell, tmux, and Neovim download | Each comes from its own project, at a known version | `SEC-` |
| Private settings to processes | Values sourced from `~/.dotfiles-private` | Never printed, logged, or put on a command line | `SEC-` |

## Known gaps

Each risk accepted for now, with why and what would close it. A gap listed here is not a finding unless it has grown.

None recorded yet.
