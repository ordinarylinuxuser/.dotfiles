# dotfiles: data model

What the setup keeps on each machine, and what removes it. There is no database: this area keeps files, and one small state file that chezmoi owns. The first build chunk writes them from this.

## At a glance

- **Store.** Files in the home folder. Only `dots share` and `dots add` send something, a change or whole files, after a yes.
- **Main things kept.** The choice of pieces, chezmoi's record of what it wrote, dated backups, and local settings.
- **Who else reads it.** Nobody.
- **Deleting.** Removing the setup leaves the backups and local settings, and says where they are.
- **Exceptions.** The rules on keys, types, and migrations in the data standards do not apply, since there are no tables.

## What is kept

| What | Where | Written by | Kept until |
| --- | --- | --- | --- |
| Local settings, with `values.toml` for programs that have no include | `~/.config/dotfiles/local/` | The owner; the script makes a file only where a program needs one | The owner deletes them |
| Chosen pieces, the pieces already asked about, and later the private repo's address. The script changes only its own lines | `~/.config/dotfiles/chezmoi.toml` | The script, after the yes | The owner changes them |
| chezmoi's record: each file it wrote, with a checksum | `~/.local/state/dotfiles/chezmoi.db` | chezmoi | The setup is removed |
| The lock | On the home folder itself, so that it makes no file | The script | Held only during a run |
| A note of a run that is not done yet, for set-up, restore, and remove. That of a restore names its files | `~/.local/state/dotfiles/unfinished-*` | The script, just before its first change | The script, when that run is done |
| The file that a restore is at: its path, how the old one looked, and whether that is saved | `~/.local/state/dotfiles/restoring` | A restore, before it swaps the file | The restore, once that file is done, or the next run |
| A lock file of add-ons that changed here and in an update: as it is here, and as it will be | `~/.local/state/dotfiles/merging/` | An update, before the clone moves | The update, once the file is written |
| The look in use, filled in for each program | `~/.local/share/dotfiles/look/`, `~/.config/superfile/theme/dots.toml`, and `~/.local/share/konsole/Dots.colorscheme` | A run, and `dots theme` | The setup is removed, or for the last two their piece is off |
| The look this machine picked, and those added here or made by the owner | `~/.config/dotfiles/local/look` and `looks/` in there | `dots theme` | The owner deletes them, or picks the shared look, which takes the pick away |
| A look of the owner's that is not done yet | `~/.config/dotfiles/local/looks/.<name>.draft` | `dots theme --own` | The look is used, or the owner deletes it |
| How a file was, when `dots local` or `dots edit` could not put it back | `~/.local/state/dotfiles/<name>.before` | `dots local` | The owner deletes it |
| What a machine of the old layout had: its links, what each file held, the owner's changes, and the timers | `~/.dotfiles-adopt`, `~/.dotfiles-adopt-stopped-<date>` for a save that was stopped, and the old clone in `~/.dotfiles-old` | `dots adopt` | The owner deletes them |
| A mark for each start of zsh that is not done yet | `~/.local/state/dotfiles/shell-starts/` | zsh | The first start that gets to its end |
| The two versions the clone is moving between | `~/.local/state/dotfiles/moving` | An update | The update, once the clone has moved |
| Scripts of the clone that a job here still uses, for the moment the clone moves, and their names | `for-jobs/` and `kept-for-jobs` in `~/.local/state/dotfiles/` | An update | The files right after; the names when the setup is removed |
| Changes the owner said yes to that are in no pull request yet: the branch, its commit, and whether it is on GitHub. Only that commit is ever pushed | `~/.local/state/dotfiles/unsent`, and the branch in the clone | `dots share` and `dots add`, after the yes | The pull request is open or over, or `master` has the change, which the next `dots share` looks at |
| Add-ons of the shell and tmux, each at the commit of its lock file | `~/.local/share/dotfiles/addons/` | Set-up and updates, after the yes | `dots remove`, or another version comes |
| Add-ons of the editor, and what it builds for them | `~/.local/share/nvim/` | The editor | The owner deletes them |
| Which languages of the editor are on here, whether it formats on save, and what it said once | `~/.local/state/nvim/` | The editor | The owner deletes them |
| The owner's own git settings | `~/.gitconfig` | The owner and git. Set-up makes an empty one where there is none, or moves settings there from `~/.config/git/config` | The owner deletes it, also after `dots remove` |
| Where git finds the hooks of the clone | `core.hooksPath` in the clone's own config | Set-up, when no hooks are there | The clone goes |
| Dated backups | `~/.local/share/dotfiles/backups/<date>.tar` | The script, only when a run will update, replace, or remove something, or takes over a file that was the same already | The owner deletes them; `dots check` says how much room they take |
| Which files in a backup were the owner's own, by name | `<date>.tar.yours` beside it | The script, with the backup | With the backup |
| A script kept for a job that the owner had changed, when a later version brings it again | `from-the-clone/<date>/` beside the backups | An update | The owner deletes them |

- **No backup is deleted by itself.** A rule such as "keep the newest ten" can delete the only copy of a file of the owner's.
- **Losing chezmoi's record is safe.** Every file that differs then counts as the owner's, so it is asked about and never removed. One that is the same as the shared one is saved once, and counts as the setup's again. Losing the backups folder loses the older files in it.
- **A stopped run.** A backup counts only once it has its final name. chezmoi records each file right after it writes it, so the next run knows what is there, even when the choice of pieces has changed since.
  - Only a file written in the very moment of the stop can go unrecorded. It then counts as the owner's, and stays.

## Sensitive data

| What | Why it is sensitive | How it is kept |
| --- | --- | --- |
| Backups | Hold the owner's older files, which may hold private values | Readable by the owner only, never in the repo |
| What `dots adopt` saved, and the old clone | The same as a backup, and the owner's own changes | Readable by the owner only. The clone keeps the mode it had. `dots` names both at the end, and never deletes them |
| `~/.gitconfig` | A name, an email, and how to sign in | Readable by the owner only when set-up makes it, and never shared |
| Local settings and the script's config | Addresses, sign-in names, and the private repo's address | Readable by the owner only, outside the repo |
| Private values themselves | Passwords and keys | Only in the private settings repo. The script checks for their names and never prints a value |

- **Outside the repo** has to hold on a machine of the old layout too, where a whole folder can be a link into its clone. The script refuses then, and `.gitignore` names these paths as a second guard.
