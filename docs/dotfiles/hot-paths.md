# Hot paths

Where the product spends its time, how large its data gets, and what each path may cost. A performance review starts here. The rules that follow from it are the `PERF-` rules in [code-standards.md](../workflow/code-standards.md).

## Budgets

What the person waits for, and the most it may take on the computer the product is built for. A budget no one measures yet says so in How it is measured.

| What | Budget | How it is measured |
| --- | --- | --- |
| A new shell is ready | 200 ms (D-DOT-019) | `dots check` on each machine, and `case_a_new_shell_is_quick` in `tests/dots/cases/quick.sh` |
| `dots status` answers, network aside | 1 s | `case_status_is_quick` in `tests/dots/cases/quick.sh`, with every file different and 2,000 packages, and `case_status_is_quick_with_the_add_ons` with all of them |
| The list of `dots` shows, network aside | 3 s, with 500 files that differ | `case_the_list_is_quick` in `tests/dots/cases/quick.sh` |
| `dots check` answers, network aside | 8 s, with 500 files | `case_the_check_is_quick` in `tests/dots/cases/quick.sh` |
| `dots restore` shows its list, or its question | 8 s, with 300 saved copies | `case_restore_many_copies` in `tests/dots/cases/restore.sh` |
| `dots share` shows the parts, network aside | 6 s, with 500 files that differ | `case_sharing_is_quick` in `tests/dots/cases/quick.sh` |
| The editor shows a file | 200 ms, and 100 ms without a language of its own | By hand, in tmux, with `nvim --startuptime` |
| The list of keys shows | 2 s, with every tool and its add-ons | `case_the_keys_are_quick` in `tests/dots/cases/quick.sh`, and `case_the_drawn_keys_are_quick` with icons and over the file manager |
| The list of Tab shows | 1 s, with 1,500 files in the folder | `case_tab_is_quick_in_a_large_folder` in `tests/dots/cases/icons.sh` |
| The list of `dots theme --add` shows, network aside | 2 s, with 600 looks | `case_the_looks_are_quick` in `tests/dots/cases/quick.sh` |
| A look is drawn beside the list, at each move | 300 ms | The same case |
| `dots list` answers | 2 s, with 1,000 names in `~/.config` | `case_the_catalogue_is_quick` in `tests/dots/cases/quick.sh` |
| What was there before is looked up at the end of a run | 5 s, with 100 saved copies | `case_the_way_back_is_quick` in `tests/dots/cases/pieces.sh` |

## How large the data gets

Each kind of data that grows with use, how much a typical person has, and the most the product must handle.

| Data | Typical | Largest it must handle |
| --- | --- | --- |
| Files the setup manages | About 60 | 500 |
| Parts of one changed file, in `dots share` | 1 to 5 | 200 |
| Names in `~` and `~/.config` | About 150 | 1,000 |
| Add-ons of the shell, tmux, and the editor, each looked at by `dots status` and `dots check` | 42 | 100 |
| Shortcut files of KDE's programs, read by `dots keys` and `dots check` | About 10 | 100 |
| Files in a folder, listed by Tab | About 50 | 1,500, and past 2,000 the list has no icons |
| Looks on a machine, and in the collection | 5, and 550 | 50, and 1,000 |
| Files of the old clone below its links, in `dots adopt` | About 120 | 500 |
| Files of one new piece, in `dots add` | 1 to 5 | 60, and 1 MB |
| Installed packages, listed once by `dots status` and `dots` | 1,500 | 2,000 |
| Dated backups of replaced files | A few a month, about 100 KB each | Hundreds, and one can hold a whole folder; none is deleted by itself |
| Timers, services, and cron jobs, read when a file goes | About 50 | Not measured yet |
| Server backup sources | Not measured yet | Not measured yet |

## Hot paths

Each path that runs often, on a lot of data, or while the person waits. Files are globs in code spans, such as `src/sync/**`; a light review runs the performance pass when its changes touch one. The code reviewer walks every path a change touches.

| Path | Files | Runs | Data it touches | Budget | Rules |
| --- | --- | --- | --- | --- | --- |
| Shell start | `.zshrc`, `.*.zsh`, `.bash_profile`, `home/dot_bash_profile`, `home/dot_zprofile`, `home/dot_zshrc`, `home/dot_config/zsh/**`, `home/dot_config/environment.d/**` | Every new terminal | Shell config and completions | A new shell is ready | `PERF-` |
| The list of Tab | `home/dot_config/zsh/pieces/fzf-tab.zsh`, `home/dot_config/zsh/file-icons` | Many times a day | Each file of the folder, for its icon | The list of Tab shows | `PERF-LOOP` |
| `dots status` | `bin/dots`, `lib/dots/**` | When the owner asks | Every managed file, once each | `dots status` answers | `PERF-LOOP` |
| `dots`, `dots apply` | `bin/dots`, `lib/dots/**` | When the owner sets up or changes a machine | Every managed file, and each start file of the shell when old files are there | The list of `dots` shows | `PERF-LOOP` |
| `dots check` | `lib/dots/check.sh`, `lib/dots/jobs.sh` | When the owner asks, and at the end of `dots`, `dots apply`, and `dots update` | Every managed file once, each job, and seven shells | `dots check` answers | `PERF-LOOP` |
| `dots restore` | `lib/dots/restore.sh` | When the owner wants a file back | Every saved copy, or with names only those files | `dots restore` shows its list | `PERF-LOOP` |
| `dots update`, `dots remove` | `lib/dots/**` | When the owner asks | As `dots apply`, and the jobs | The list of `dots` shows | `PERF-LOOP` |
| `dots share` | `lib/dots/share.sh`, `tools/private-check` | When the owner shares a change | Every managed file once, and the parts of those that differ | `dots share` shows the parts | `PERF-LOOP` |
| `dots list` | `lib/dots/catalogue.sh` | When the owner asks | Each piece, and each name in the home folder | `dots list` answers | `PERF-LOOP` |
| `dots keys` | `lib/dots/keys.sh`, `lib/dots/keys/**` | Many times a day | About 700 keys, from five programs | The list of keys shows | `PERF-LOOP` |
| `dots theme` | `lib/dots/look.sh`, `lib/dots/look/**`, `lib/dots/looks/**` | When the owner asks, and its preview at each move | Each look here, or each of the collection | The list of `dots theme --add` shows | `PERF-LOOP` |
| The bar of tmux | `home/dot_config/tmux/bar.conf`, `home/dot_config/tmux/executable_battery.sh` | Every 30 seconds for each terminal, and up to once a second while something changes | The script of tmux-continuum, about 20 ms, and on a laptop the battery | None set | `PERF-LOOP` |
| `dots add` | `lib/dots/add.sh` | When the owner adds a piece | The files of one new piece | None set | `PERF-LOOP` |
| `dots adopt` | `lib/dots/adopt.sh` | Once on each machine of the old layout | Each link into the old clone, and each file that git knows there | None set | `PERF-LOOP` |
| `dots addons` | `lib/dots/raise.sh`, `lib/dots/addons.sh`, `lib/dots/behind.lua` | When the owner asks | Each add-on, and its project on the network | None set | `PERF-LOOP` |
| The editor opens a file | `home/dot_config/nvim/**` | Many times a day | The add-ons, and the program of the file's language | The editor shows a file | `PERF-START` |
| Server backups | `scripts/server_backup/**` | On timers | Whole service folders | None set | `PERF-` |

## Known costs

Each cost accepted for now, with why and what would remove it. A cost listed here is not a finding unless it has grown.

- **`dots addons` goes one by one.** Without a signed-in `gh` it asks the project of each add-on of the shell and tmux in turn, and it fetches the ticked ones in turn. The owner runs it rarely, and there are nine.
- **A first run on a machine that has the files already.** chezmoi is started once for each file that is the same, about 25 ms each, since it cannot note several at once. It happens once for each file.
- **Moving a machine over.** `dots adopt` starts chezmoi once for each file that nobody changed, about 25 ms each, for the same reason. A run that was stopped does only those that are left.
- **Taking the shared files one by one.** chezmoi is started once for each file of the owner's that is replaced, so 60 files take about 1.5 s. Each is looked at just before it goes, which protects an edit made during the run.
- **Taking files out one by one.** chezmoi is started once for each file that is removed, since it cannot forget several at once. Turning off a piece of 24 files takes about 0.6 s.
- **Local settings in `dots status`.** Four small programs are started for each file in `~/.config/dotfiles/local`, to show its notes. A machine has a handful.
- **Looking at taken files several times.** Each file that is replaced is looked at before the question, after it, after it is saved, and just before it goes, with about nine small programs in all. That is a second for 60 files, and it is what protects an edit made during the run.
- **Reading the choice of pieces.** chezmoi is started 7 to 12 times for it, about 0.2 to 0.3 s.
- **Looking for jobs.** Each line of each job is held against each file that goes. Only `dots remove` has hundreds of those.
- **Telling what is newer in the shared setup.** For a file that was kept at an update, `dots share` starts two programs for each older version of it until one matches, and stops at 200.
- **Adding a new piece.** `dots add` starts chezmoi once and git three times for each file, about 1.5 s for the 60 files it allows. It proves that each file comes out as it went in.
