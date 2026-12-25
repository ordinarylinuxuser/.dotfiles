# Hot paths

Where the product spends its time, how large its data gets, and what each path may cost. A performance review starts here. The rules that follow from it are the `PERF-` rules in [code-standards.md](../workflow/code-standards.md).

## Budgets

What the person waits for, and the most it may take on the computer the product is built for. A budget no one measures yet says so in How it is measured.

| What | Budget | How it is measured |
| --- | --- | --- |
| A new shell is ready | 200 ms (D-DOT-019) | Not measured by a check yet; CH-07 adds one |
| `dots status` answers, network aside | 1 s | `case_status_is_quick` in `tests/dots/cases/quick.sh`, with every file different and 2,000 packages |
| The list of `dots` shows, network aside | 3 s, with 500 files that differ | `case_the_list_is_quick` in `tests/dots/cases/quick.sh` |

## How large the data gets

Each kind of data that grows with use, how much a typical person has, and the most the product must handle.

| Data | Typical | Largest it must handle |
| --- | --- | --- |
| Files the setup manages | About 60 | 500 |
| Installed packages, listed once by `dots status` and `dots` | 1,500 | 2,000 |
| Dated backups of replaced files | A few a month, small | Hundreds; none is deleted by itself |
| Server backup sources | Not measured yet | Not measured yet |

## Hot paths

Each path that runs often, on a lot of data, or while the person waits. Files are globs in code spans, such as `src/sync/**`; a light review runs the performance pass when its changes touch one. The code reviewer walks every path a change touches.

| Path | Files | Runs | Data it touches | Budget | Rules |
| --- | --- | --- | --- | --- | --- |
| Shell start | `.zshrc`, `.*.zsh`, `.bash_profile`, `home/dot_bash_profile`, `home/dot_zshrc`, `home/dot_config/zsh/**` | Every new terminal | Shell config and completions | A new shell is ready | `PERF-` |
| `dots status` | `bin/dots`, `lib/dots/**` | When the owner asks | Every managed file, once each | `dots status` answers | `PERF-LOOP` |
| `dots`, `dots apply` | `bin/dots`, `lib/dots/**` | When the owner sets up or changes a machine | Every managed file, and each start file of the shell when old files are there | The list of `dots` shows | `PERF-LOOP` |
| Server backups | `scripts/server_backup/**` | On timers | Whole service folders | None set | `PERF-` |

## Known costs

Each cost accepted for now, with why and what would remove it. A cost listed here is not a finding unless it has grown.

- **A first run on a machine that has the files already.** chezmoi is started once for each file that is the same, about 25 ms each, since it cannot note several at once. It happens once for each file.
- **Taking the shared files one by one.** chezmoi is started once for each file of the owner's that is replaced, so 60 files take about 1.5 s. Each is looked at just before it goes, which protects an edit made during the run.
- **Taking files out one by one.** chezmoi is started once for each file that is removed, since it cannot forget several at once. Turning off a piece of 24 files takes about 0.6 s.
- **Local settings in `dots status`.** Four small programs are started for each file in `~/.config/dotfiles/local`, to show its notes. A machine has a handful.
