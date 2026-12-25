# dotfiles: data model

What the setup keeps on each machine, and what removes it. There is no database: this area keeps files, and one small state file that chezmoi owns. The first build chunk writes them from this.

## At a glance

- **Store.** Files in the home folder. Nothing is sent anywhere.
- **Main things kept.** The choice of pieces, chezmoi's record of what it wrote, dated backups, and local settings.
- **Who else reads it.** Nobody.
- **Deleting.** Removing the setup leaves the backups and local settings, and says where they are.
- **Exceptions.** The rules on keys, types, and migrations in the data standards do not apply, since there are no tables.

## What is kept

| What | Where | Written by | Kept until |
| --- | --- | --- | --- |
| Local settings, with `values.toml` for programs that have no include | `~/.config/dotfiles/local/` | The owner; the script makes a file only where a program needs one | The owner deletes them |
| Chosen pieces, pieces already offered, and the private repo's address | `~/.config/dotfiles/chezmoi.toml` | The script, after the yes | The owner changes them |
| chezmoi's record: each file it wrote, with a checksum | `~/.local/state/dotfiles/chezmoi.db` | chezmoi | The setup is removed |
| The lock | `~/.local/state/dotfiles/lock` | The script | Always there, held only during a run |
| Dated backups | `~/.local/share/dotfiles/backups/<date>.tar` | The script, only when a run will replace or remove something | The owner deletes them; `dots check` says how much room they take |

- **No backup is deleted by itself.** A rule such as "keep the newest ten" can delete the only copy of a file of the owner's.
- **Losing chezmoi's record is safe.** Every file in place then counts as the owner's, so it is asked about and never removed. Losing the backups folder loses the older files in it.
- **A stopped run.** A backup counts only once it has its final name. chezmoi records each file as it writes it, so the next run knows what is there, even when the choice of pieces has changed since.

## Sensitive data

| What | Why it is sensitive | How it is kept |
| --- | --- | --- |
| Backups | Hold the owner's older files, which may hold private values | Readable by the owner only, never in the repo |
| Local settings and the script's config | Addresses, sign-in names, and the private repo's address | Readable by the owner only, outside the repo |
| Private values themselves | Passwords and keys | Only in the private settings repo. The script checks for their names and never prints a value |

- **Outside the repo** has to hold on the old layout too, where a whole folder can be a link into the checkout. The script refuses then, and `.gitignore` names these paths as a second guard.
