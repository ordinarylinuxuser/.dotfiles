# dotfiles architecture

How the setup is kept, put in place, and changed on each machine. Step 3 of the area, for whoever builds a chunk. What each machine keeps is in [the data model](data-model.md).

## At a glance

- **chezmoi writes the files.** It holds one source in this repo, writes real files into the home folder, and knows which ones changed since (D-ST-001).
- **One short script, `dots`, is the way to run it.** It adds the pieces, the questions, a dated backup, and the refusals that keep files safe (D-ST-002).
- **One list describes the pieces.** The menu, the health check, and the catalogue all read it.
- **Local settings live in one folder outside the repo.** Git never sees them.
- **chezmoi's config is kept off its usual path.** `chezmoi` typed by hand then finds no setup to act on, since on its own it can replace or delete files without saying so.

```mermaid
flowchart LR
  repo[repoOnGitHub] -->|update| checkout[checkoutOnMachine]
  checkout -->|dots, through chezmoi| home[homeFolder]
  local[localSettings] --> home
  home -->|dots share| branch[branchAndPullRequest]
  branch --> repo
```

## Where things live

| Path in the repo | Holds |
| --- | --- |
| `home/` | chezmoi's source: every file that goes into the home folder, in chezmoi's names, such as `dot_zshrc` |
| `home/.chezmoidata/pieces.toml` | The list of pieces |
| `home/.chezmoitemplates/pieces-on` | Says which pieces are on here, for chezmoi and for `dots` |
| `home/.chezmoiignore` | Leaves out the files of pieces that are off, and folders no chosen piece uses |
| `.chezmoiroot` | Tells chezmoi that its source is `home/`, so nothing else in the repo can reach the home folder |
| `bin/dots`, `lib/dots/` | The script: comparing, the pieces and their menu, and the six steps |
| `tests/dots/` | Its tests, each in a sandbox with a home folder of its own and no network. How they stay quick is below |

- **The checkout.** Each machine keeps the repo at `~/.dotfiles`, on `master`. Work on the repo happens in another folder.
  - chezmoi reads files as they are there, committed or not. So `dots` refuses to change anything while the checkout is on another branch or has changes under `home/`, `bin/`, or `lib/`, and names them.
- **The first command** on a new machine installs git, chezmoi, and fzf, clones the repo, and starts `dots`. It is one line in the README. The core piece then puts `dots` on the path.
  - fzf draws the menu and the list of files (D-ST-006). Without it, or with one that is too old, `dots` asks plain questions and says why.
- **The old layout** was the files at the top of the repo, which `stow` linked into the home folder. They went with CH-09, and the tag `old-layout` is the last version that has them.
  - A clone that machines are linked to must not pull past that tag, or the links lead nowhere. `dots adopt` moves such a machine over from a fresh clone.
  - A clone counts as one of the old layout when it has `sync-dotfiles.sh`, which only versions up to that tag have.

## Pieces

A piece is one entry in `pieces.toml`. Nothing else decides what a machine gets.

| Field | Says |
| --- | --- |
| `about` | What it is for, in one line |
| `files` | The files it owns, as paths in the home folder |
| `programs`, `better_with` | Programs it cannot work without, and optional ones, each with its package. Where it matters, also the oldest version that works, and where else than Arch it comes from: `sesh-bin (AUR)` |
| `needs_piece` | The one piece it cannot work without, which needs none itself. The menu shows it under that one (D-DOT-028) |
| `was_in` | The piece it was a part of before. It is on where that one is, until the owner turns it off |
| `always` | Part of every machine, and not in the menu |
| `suits` | The kinds of machine it is suggested for: desktop, server, virtual machine, laptop |
| `screen`, `found` | Never offered without a screen; suggested only where a program is there |
| `local` | The local settings file it reads, if any |
| `private` | The files it reads in `~/.dotfiles-private`, each with the names it needs in it, never the values |
| `restart` | What to do after a change, to see it |
| `try` | The command that starts it with the config that is here, for `dots check` |
| `suggested`, `decision` | What the research suggests, with its gain and cost, and the owner's decision |

- **One owner per file.** A test fails when a file belongs to no piece or to two.
- **Plain names where there is a choice.** chezmoi needs `dot_` for a name that starts with a dot, so our own files live in folders such as `~/.config/zsh/pieces/`, and only what a program insists on keeps the dot.
- **The shell is many pieces** (D-DOT-027). `.zshrc` holds the paths and the order, and loads each file in `~/.config/zsh/pieces/` that is there, so a tool's keys and completions come and go as one file.
- **On, but not ready.** A piece whose program is missing or too old, or whose own piece is off, has a yellow `!` and says why. It stays on, and works once that is fixed. One that is off has no mark.
- **Installing** (D-DOT-029). After the files are in place, `dots` lists what the chosen pieces lack and shows the commands: pacman, and yay or paru for the AUR. `y` installs the needed ones, `a` also the useful ones, and anything else nothing. The rest is done by then, so a failed install leaves only its own piece not ready.
- **One that fails is the last.** A command that is stopped or fails ends the installing, and `dots` names those it did not run.
- **Too old** goes by the version pacman has for the package. `dots` only says so, since Arch updates everything at once or nothing.
- **The kind of machine is guessed** from what is installed and from the firmware, never from the session, so being on SSH changes nothing. The menu says what it took the machine for, and the reason beside each piece.
- **A new piece is asked about once.** The machine keeps which pieces it has been asked about. It stands first in the menu, or first under the piece it needs, and is marked and counted as new. `dots apply` only names it.
- **A retired piece** is one a machine has on and the repo no longer lists. It counts as turned off, and is named. A name that was never offered here is a mistyped one, and is refused.

## Local settings

Everything that belongs to one machine is in `~/.config/dotfiles/local/`. The shared setup only ever makes an empty file there, where a program needs one, and never writes to it again.

| Program | How the shared file reads the local one | Limit |
| --- | --- | --- |
| zsh | Sources `zsh-early.zsh` before tmux and the add-ons start, and `zsh.zsh` last | None |
| tmux | `source-file -q` of `tmux.conf`, before its add-ons | None |
| Alacritty | The main file only imports, `shared.toml` first and the local `alacritty.toml` last | None |
| sesh | `import` of `sesh.toml` | The file must exist, and it can only add sessions |
| Neovim | Runs `nvim-early.lua` before the add-ons, and `nvim.lua` last | None |
| Session variables | A link in `environment.d`, named to be read last, to `environment.conf`. A shell reads it too | A variable cannot be emptied, only given another value |
| A whole shared file this machine does without, also of a program with no include, such as MangoHud and superfile | Its path in `leave-out`. A file of your own can then be in its place | None |

- **`dots edit`** shows the shared files as a tree by piece, and opens one, or all of a folder or a piece at once. Afterwards it tries the programs, as `dots local` does, and asks once where the changes go.
  - All machines: the way of `dots share`, with only the files that changed.
  - Only this one: the new lines go in the local file that wins over it, and the shared file goes back once they are there. A line of a TOML file goes in its table. A line that was taken out has no such place, so then this is not offered.
  - The list is not searched by fzf but by `dots`, since a file has to stay under its folders.
  - The lock files of add-ons open only by themselves, since `dots addons` writes them.
- **`dots local`** opens one of these files in the owner's editor. A new one shows examples while it is open, as lines that `dots` takes out again. Afterwards the program starts once with it in a throwaway copy of the home folder, and what does not work can be edited again, undone, or kept.
- **One leader on every machine**, Alt-z. `~/.config/tmux/leader.conf` looks at the pane each time it is pressed.
  - In a pane connected to a server it goes to the tmux there. Pressed twice, it changes sides for that pane, and the bar shows which one is on.
  - From one server on to another, the leader and Alt-x changes sides on the one in between.
  - tmux itself has no prefix, since that would take the key before the pane is looked at. `prefix` in the local `tmux.conf` picks another leader.
  - It is sent to a server only together with the key after it, so that one press by itself leaves nothing there.
  - Over SSH the bar is at the bottom, so that two of them do not lie on each other. The line of a pane goes with it, between the bar and the program.
- **The list of sessions** is `~/.config/tmux/sessions.sh`, in a popup. sesh says what is set up and which folders are used, and opens them. fzf draws the list, and an older fzf gets sesh's own list.
  - It knows an open session by tmux's number, since names change and some look alike. A folder whose name is taken gets more of its path as a name.
  - Ending all empty sessions leaves this one, those that somebody looks at, those left with the leader and `d`, and those set up in `sesh.toml`.
- **What a new terminal window opens.** Two settings for `zsh-early.zsh`, which is read before tmux starts: `tmux_window=same` shares one session between windows, and `tmux_start=yes` or `no` says whether this window starts tmux at all. Without them, only Alacritty and Yakuake do, and each window gets its own session (D-DOT-022).
  - That session ends with its window, but only when nothing at all runs in it: not in front, in the background, or suspended. Renaming it, or leaving it with the leader and `d`, keeps it.
- **A note** on why a setting is there is a comment beside it, and `dots status` shows it under the file's name. It never prints a setting, nor a comment that looks like one, since that may be an old value.
- **A value typed into a shared file** is a difference to settle, not a local setting. `dots` asks about that file at each update until it is moved or shared.

## A shell that always opens

- **Marks.** Each zsh that is going to ask for keys leaves a mark in `~/.local/state/dotfiles/shell-starts`. Once one waits for its first key, all marks go. After two failed starts the next shell is a plain one (D-DOT-034). `try-again` starts the setup again, and so does any run of `dots` that changes files.
  - A start has failed when its shell is gone, has started itself again, or has been at it for 20 seconds. One that became another program, such as tmux, has not. A window and the shell inside its tmux are one start.
  - With an `exec` of another program in `zsh.zsh`, put `dots_end` on the line before it.
- **tmux.** A tmux that ends within half a second does not take the window with it.
- **The same session everywhere.** Program folders, the editor, and the like are in `~/.config/environment.d/`, which systemd reads for the desktop. A shell gets the same values from systemd's own reader, through `pieces/session.sh`, since systemd gives them to no shell over SSH.
  - Only the windows that ask for a password are left out where there is no screen, and no folder of the path is ever lost.

## The script

Every command that changes the home folder goes through the same six steps, in this order.

1. **Lock.** A second run is refused.
2. **Check.** Refuse when the pieces or the source cannot be read, or when the local, state, or backup folder is really inside a git checkout. A missing answer never means "remove it".
3. **Show and ask.** One list holds every file that would be added, changed, or removed, with what it would change beside it (D-DOT-025, D-DOT-023). Then a summary, and one typed yes for all of it. Stopping here changes nothing.
   - A file in the way or changed here is answered in the list: take the shared one, or keep mine. Without an answer it stays the owner's.
   - An update opens the same list, with what is new in words as its first row (D-DOT-031).
4. **Back up.** Save every file about to be updated, replaced, or removed into one dated archive. No archive, no change.
5. **Write.** chezmoi writes the accepted files, then all the others, and leaves alone any file in the way that was not accepted.
6. **Remove.** Take out files of pieces now off, when they are unchanged since chezmoi wrote them. Name the rest, and any saved copy of what was there before, with the command that brings it back.
   - One that a job here uses stays: a timer, a service, a cron job, or a program that starts with the session.
   - Files under a name the setup had before go here too, when the owner says so and nothing here reads them any more (D-DOT-024).

| Command | Does | Built in |
| --- | --- | --- |
| `dots status`, `dots diff` | Says what differs here, what is still waiting from an update, and whether this machine is behind; shows a change | CH-01 |
| `dots` | Opens the menu with today's choices ticked | CH-03, CH-04 |
| `dots apply` | Puts the saved choices in place. With `--unattended` it asks nothing, leaves each file in the way, and lists them | CH-03 |
| `dots update` | Fetches, shows what the new version changes, and moves the clone only after the yes | CH-06 |
| `dots restore` | Lists the saved copies with their files, and brings back the ones ticked or named (D-DOT-030). It says when one was edited since | CH-06 |
| `dots remove` | Takes out every file dots put here that nobody changed since. Local settings, saved copies, and programs stay | CH-06 |
| `dots check` | Whether the machine is in order, each problem with its next step (D-DOT-033) | CH-07 |
| `dots share` | From a changed file to a pull request | CH-08 |
| `dots adopt` | Moves a machine over from the old layout, from a fresh clone beside the old one (D-DOT-061) | CH-09 |
| `dots edit` | Opens shared files, tries the programs, and asks where the changes go (DOT-22) | After CH-13 |
| `dots list` | Every piece, with its state here and what is chosen for it, then config here that no piece has (D-DOT-039) | CH-10 |
| `dots add` | From config on this machine to a new piece, the way of `dots share` | CH-10 |
| `dots addons` | The add-ons with their state, and raising the ones ticked | CH-11 |
| `dots keys` | Every shortcut, to search by what it does | CH-12 |
| `dots run` | The helper scripts, and why one cannot work here | CH-14 |

- **The new version runs the update.** `dots update` unpacks it beside the clone and starts it from there, so its own rules read its own files. That is what lets a machine catch up over a change of the layout. The words `update --from <clone> <commit>` start it, so they can never change.
- **The clone moves after the copy is saved** and before any file is written, out of reach of Ctrl-C. When git cannot finish, the clone goes back to how it was. When the power goes in between, the next run of `dots` names the command that sets it right.
- **Jobs.** A file counts as used when a job names it with the home folder or the clone before it, or names its folder and its name. The scripts that go and that no job was found for are named before the yes.
- **A stopped run** leaves a note in `~/.local/state/dotfiles`. `dots status` says so. The next run finishes a set-up, an update, or a removal, and makes each file of a restore whole.
- **A restored file is the owner's.** The next run asks about it, also when it is as `dots` once wrote it.
- **The check starts each program for real**, with the command `try` of its piece. It does so in a copy of the home folder that is only in memory, with no network and processes of its own.
  - Of what a program says, only the place in a file and the kind of mistake are shown, since its words can hold a private setting.
  - A job counts when it names a script of the clone or of `~/scripts`, or goes to such a folder first.
  - A job of the user whose script is gone is switched off when it is not enabled and does not run, and the same holds for all that would start it, such as its timer. systemd is asked, and the files of the other jobs are read. When either cannot tell, the job counts as on.
- **Which chezmoi options.** Writing without questions needs `--less-interactive`, `--error-on-conflict`, and `--keep-going` together. Without the first, chezmoi replaces files it never wrote and says nothing.
- **A link to a folder** in the way, such as a linked `~/.config`, is treated as the folder it leads to and never replaced.
- **What was put here** is chezmoi's own record, with a checksum for each file. The script keeps no second copy.
- **Kept small.** The script asks chezmoi for anything chezmoi can answer. It never merges, and never parses another program's messages.

## Moving a machine over

`dots adopt` does what only a machine on the old layout needs, and leaves the rest to the usual run.

1. **Look.** What is only on that machine is listed before anything moves: changed files, commits, stashes, new and ignored files, and jobs that would go on with another script.
2. **Save.** `~/.dotfiles-adopt` gets what each file holds, a patch for each changed one, and the timers of the user.
3. **Cut loose.** A copy takes the place of a link to a file. A folder that is a link is not copied: the real one comes out of the clone, so that programs with a file open in it go on, and the clone gets the files back that git knows. Those of programs only move with the folder.
4. **Note.** Files that nobody changed, by what is in them and not by what git says, go into chezmoi's record as if `dots` had written them. So the usual run updates or removes them, saved first, and asks only about the changed ones.
5. **Swap.** Both clones get another name, right after each other. The old one is `~/.dotfiles-old`, and nothing deletes it.

- **Stopped anywhere**, the next run leaves alone what is done and goes on.
- **systemd** is told to read its units again, and no timer is started, since that can start its job.
- **Nothing is deleted.** What goes from the home folder is moved to `~/.dotfiles-adopt/away`: links to files that are gone, and old files that nothing reads once the shared one is there.
- **Not noted:** the old files of EasyEffects, which its app writes, and the old zsh files while a changed `.zshrc` still reads them.
- **Going back** is a few commands in the README, since `dots remove` and the saved files do the work.

## Sharing a change

Making a change touches neither the home folder nor the files of the clone, and only the merged version moves the clone. `dots share` lists each changed file with its parts, and the owner ticks the parts to share (D-DOT-035).

1. Look for the newest version. A machine that is behind has to update first, since its files are compared with the version it has.
2. Put the ticked parts into the shared version of each file, in the order they come.
3. Make a commit of the result with an index of its own, on the newest `master`. It is in no branch yet.
4. Show every line that becomes public, and run the private check on that commit. When it finds something, go back to the list.
5. Ask for a few words, which become the title and are checked too, then for the yes.
6. Make the branch, push it, open the pull request, and ask GitHub to merge it once its check passes (D-DOT-038).
7. Wait for the merge, and move the clone to it. It is the version the owner just said yes to, so nothing is asked again.

- **Merged only after the check.** `dots share` asks GitHub for that only where `master` requires the check, since GitHub would merge at once anywhere else. Without it, the merge is the owner's, and the last question says which of the two it is.
- **When there is more**, such as a newer change from another machine, a file here that waits, or a run that was stopped, the clone stays where it is, and `dots update` shows all of it.
- **The change stays here as the owner's own** until it is merged and the machine is updated, since chezmoi's record is never touched.
- **What cannot be sent** stays on its branch in the clone, and a note has its name and the commit the owner said yes to. `dots check` lists it until `master` has the change, and `dots share --send <branch>` finishes it. No other branch goes that way.
- **A file made from a template** cannot be copied back. Named to `dots share`, its template opens in the editor beside the difference, and what was changed there is shared.
- **A line after the place where a file reads the local settings** wins over them on every machine. The screen says so before the yes.
- **A file that was kept at an update** also differs in what became newer since. Those parts are marked, and ticking the whole file leaves them out, since sharing one takes the newer version back on every machine.
- **Not shared this way yet:** a new file, one that was deleted or emptied, a link, a file that is not text, and a change of mode only. A script in `~/scripts` is a file of the clone itself, so git shares it.

### The private check

`tools/private-check` is one script around gitleaks. It looks at what is added, and names the file and the line, never the value.

- **What it looks at.** The lines, the names of new files, and for commits also the message and who made them. Of a picture or a program, only the pieces of text in it count.
- **Nothing hides a file from it.** git writes the difference, and the script fixes every setting for how one looks, whatever the repo or the owner's git says.
- **Two sets of rules.** Those of gitleaks for keys and tokens, and ours in `private-check.toml` for private addresses, login names with their machine, and values of settings named like a password.
- **Where it runs.** The hooks in `tools/hooks`, before a commit and before a push, `dots share`, and `.github/workflows/private-details.yml` for each pull request (D-DOT-036). GitHub takes the script and the rules from the base, so a pull request cannot change its own check.
- **The hooks** run after the workflow kit's own, through `hooks.chain`. In a clone without the kit, set-up points git at `tools/hooks`, unless hooks of the owner's are there.
- **When it cannot look**, such as without gitleaks, that is an error and never a pass. Set-up and `dots check` say so, and `dots share` refuses.
- **A false alarm** is allowed by a comment on that line that says `gitleaks:allow`. For a file that takes no comments, the whole line goes in `tools/private-check.allowed`.

## The catalogue, and a new piece

- **What is suggested and what is chosen** for a piece stands with it in `pieces.toml`, as one word each: keep, improve, redo, replace, or drop. Unless it is keep, four more lines say what changes, what is gained, what it costs, and which keys change. A test fails when one is missing.
- **Config that no piece has** is found by its name alone. `found.toml` names what is worth a piece, and what is never listed or shared, such as `~/.ssh`. All other names are only counted, since programs keep most of `~/.config` for themselves.
- **`dots add`** takes text files that the owner wrote, 60 at most. A link, a file that is not text, and whatever `found.toml` never shares are left out and named.
  - The files are copied once, and only that copy is looked at, shown, and shared, since a program can write into the real ones at any moment.
  - chezmoi names the files, and has to give back the same names and content from the new version before anything is shown.
  - Each new piece has a file of its own beside `pieces.toml`, so that two of them never touch the same lines.
  - The new piece is off everywhere until it is chosen in the menu.
- **git** reads the shared `~/.config/git/config` first and the owner's `~/.gitconfig` after it. Set-up makes an empty one where there is none, since git would write a name and an email into the shared file otherwise. Settings of the owner's in the shared place move to `~/.gitconfig` when it is taken over.

## Programs and add-ons

- **Programs** come from Arch's repos, or from the AUR when `pieces.toml` says so. The script shows the full command and runs it only after a yes.
- **Add-ons** of the shell, tmux, and the editor each stand in a lock file with an exact commit (D-DOT-046): `addons.lock` for the first two, and LazyVim's own `lazy-lock.json`. A lock file is a file of the home folder like any other.
  - **Fetching.** After the yes, set-up and each update bring every add-on to its commit, over https only. Those of the shell and tmux go to `~/.local/share/dotfiles/addons`, so a clone of the owner's own is never touched. tmux needs no plugin manager.
  - **Only dots changes a lock file.** lazy.nvim writes its own anew after each run, so it works on a copy in `~/.local/state/nvim`.
  - **Changed on two machines.** An update merges a lock file by line, so an add-on that was added or raised here stays beside what is new. When both raised the same one, the shared version counts, and the question names it.
  - **One that cannot be fetched** is named, and the program starts without it, or with the version from before.
  - **One in which the owner changed something**, a file, an edit, or a commit, stays as it is, and is named. `dots remove` leaves it too.
  - **Adding.** `dots addons --add <address>` looks at a project, tells by its files whether it is for tmux or the shell, and gives it a line in that lock file.
  - **Add-ons of the owner's own**, for one machine only, go in `$ZSH_CUSTOM` for the shell, and in `~/.tmux/plugins` for tmux, named in `tmux.conf` of this machine. No folder of dots holds them.
  - **Raising.** `dots addons` shows which have a newer version, and which project is archived or had no change for a year. Those ticked are raised here, which changes their lines in the lock file. `dots share` sends that, and `dots addons --back` takes the shared versions again.
- **Node's version manager** loads on first use, which leaves a new shell at about 60 ms in place of 210. Node itself is on the path from the start, since the git hooks need it (D-DOT-019).
  - The default is read from nvm's own alias files, in `pieces/node.sh`, which zsh and bash both read.

## The tests

- **A case never shares anything with another.** `ready_machine` gives it a copy of a machine that a case before it set up, since most begin with the same one. The cases about setting up begin with `new_machine`, which is as empty as a new computer.
- **More cases than cores run at once**, as long as a core is free, since most wait more than they work. The slowest start first, by the times in `.cache/test-times`.
- **What measures time runs alone.** Such a case sets itself up beside the others, calls `alone`, and waits there for its turn.
- **Wait for the screen, and not for a time.** `until_shows`, `until_true`, and `settled` go on as soon as they can. A fixed pause is only for showing that nothing happens.
- **No program for each file.** The add-ons are thousands of files, so a helper hands them to one program together.

## The help

- **One list**, `lib/dots/commands`, has each command, its options, what goes after them, and examples. `dots help`, `dots help <command>`, the list of keys, and Tab in zsh all read it.
- **A test** fails when `dots` takes a command or an option that is not in the list, or when a line is wider than 80 letters.
- **A wrong word** shows the help of that command only, and then what was wrong.

## The list of keys

- **Each program is asked itself** when `dots keys` or Alt-/ opens the list, so the keys of this machine are in it too. That takes about a second, and nothing is kept.
  - The shell says its keys and short commands. A tmux that runs says its own, and else one starts for a moment with the same settings.
  - The editor starts without a window. The file manager's keys are read from its file.
- **Words.** A key of tmux or the editor has them where it is set, and a short command behind a `#` on its line. For what comes with a program, they are in `lib/dots/keys/words`. A test fails when one of ours has none.
- **One way to write a key.** Each program has its own, such as `C-b`, `ctrl+b`, and `<C-B>`, and the list has Ctrl-B for all of them.
- **What a key did before** shows below the list, so a key that the setup gave something else is named. What KDE takes before the terminal sees it is marked, with how to free it, and `dots check` warns when that is tmux's first key.
- **Over the editor or the file manager** their own keys come first, and Enter presses the picked one there.
  - The editor is asked itself, through its socket, so no key lands in a text, a command, or a question. When it is in the middle of something, or cannot be asked, the list shows the key to press yourself.
  - Only keys in `lib/dots/keys/press` are pressed, which show something or go somewhere. One that the open file does not have, or that this machine gave something else to do, is not.
  - Neovim open inside the file manager gets its own keys, and any other program there gets none.
  - The file manager cannot be asked. It draws a cursor while a name or a word is typed, and then nothing is pressed.
- **Alt-/** opens it over any program in tmux. At the prompt of the shell, Enter types a picked command, never runs it, and leaves a half-typed one alone.

## The look

- **A look is a file of 26 colours**, in `lib/dots/looks`. `shared` in there names the one of every machine that picked none.
- **Templates.** `lib/dots/look` has one for each program. `dots` fills them with the look in use, on each run and on `dots theme`, into `~/.local/share/dotfiles/look`, where the settings of the programs read them. The file manager and Konsole look for theirs in a folder of their own.
  - What is filled is never in git, so a look that changes, or a program that writes its own themes, leaves nothing to commit.
  - They are filled before the settings that read them are written, since Alacritty reads those at once.
  - Without those files each program starts with colours of its own.
- **The pick of a machine** is in `~/.config/dotfiles/local/look`. Text size, transparency, and blur are other settings, and stay as they are.
- **More looks.** `dots theme --add` takes one from the collection of Tinted Theming, with git, as `dots` fetches add-ons. It has 16 or 24 colours, and those between are mixed from them. Only names and colours are read from it, and nothing of it runs. `dots theme --update` brings newer versions, and leaves one that the owner changed.
- **For all machines.** After a pick `dots theme` asks whether the others get it too, and then sends the name in `shared`, and the look itself when only this machine has it. A look with colours that are hard to read is not offered.
  - Once it comes back as the shared one, the pick here goes, and so does a copy that is the same, so that this machine follows the shared one again.
- **A look of one's own** is a copy that opens in the editor. It is a draft until it is whole, and the draft stays when that is stopped.
- **Contrast.** The shared looks have at least 4.5 to 1 for every colour that text has, and a test holds them to it. For any other look, `dots` names the colours that are hard to read.
- **What follows at once** is what reads the colours as it runs: Alacritty, tmux, and the lists of fzf. Konsole, the editor, and the file manager read them when they start. All that has the 16 colours of the terminal, such as the prompt, `ls`, and `bat`, follows the terminal.
- **The bar of tmux** is in `~/.config/tmux/bar.conf`. It has the session, the windows, the folder, the time, and on a laptop the battery. Over SSH it has the name of the machine too, and so has the prompt outside tmux. That is kept for each terminal, since two can look at one session.
  - `@bar_shape` sets the ends of the pills: round, slant, or square. A machine sets its own in its local `tmux.conf`.
  - The console without a desktop has eight colours, so there the bar takes those of the console.

## Icons

- **One list for dots**, `lib/dots/icons`: for each piece, check, local file, and place, and for the words that say what a key does.
- **One list for files**, `~/.config/zsh/file-icons`, by name or ending. The list of Tab and the file lists of `dots` both read it.
- **They need a Nerd Font**, which the terminals of the setup have. The console without a desktop, plain text, and `DOTS_ICONS=no` have none. A sign for on, a warning, or a problem is never only an icon.

## The editor

- **LazyVim** is the base (D-DOT-044), with the owner's keys, look, and habits in `lua/config` and `lua/plugins`. Where a key clashes, the owner's wins.
- **The menu behind Space** is one list in `lua/config/menu.lua`: the daily keys, then groups, each in a set order. All other keys still work, and Space s k finds them.
- **A language** with full help is one file in `lua/languages`, and one piece under the editor (D-DOT-045). Its program comes from Arch, or by hand, and never from inside the editor.
  - Space c l turns one off or on, and shows how much memory it takes. This machine remembers the choice.
  - Rust is off until it is turned on. Any program ends five minutes after its last file is closed.
- **Without a compiler or a network** the editor still opens the file. Colours for more languages need a compiler, since they are built here.

## Helper scripts

The helpers are in `scripts/`, which `~/scripts` leads to, and `dots run` lists and starts them.

- **Each one says of itself** what it does, which programs with their packages it needs, and which private values, in comments at its top. `dots run`, Tab, and `--help` read those, so there is no second list. `scripts/helper-base.sh` says how, and has what they share.
- **One that cannot work here** comes last in the list, with the reason and the package.
- **It is picked from what there is:** the monitors with HDR, the connections, the VMs, or the open ports. Without a terminal a helper names them and stops.
- **After a change** it asks the system again, says what is so now, and fails when that is not what was wanted.

## What the stories need from outside

Each outside thing, and the chunk whose stand-in lets a test reach it.

| Outside thing | Stand-in | Chunk |
| --- | --- | --- |
| The shared repo, and a newer version of it | A bare repo in the sandbox | CH-01 |
| A machine on the old layout | A sandbox home that `stow` linked to an old version | CH-01 |
| A person answering at a terminal | A scripted terminal | CH-03 |
| A fresh Arch install | A clean container | CH-03 |
| The package manager | A fake that records what it was asked | CH-05 |
| No network | The sandbox, which has none | CH-06 |
| GitHub: a push, a pull request, a missing sign-in | A bare repo and a fake `gh` | CH-08 |
| NetworkManager, KDE's monitors, firewalld, libvirt, FreeRDP, ffmpeg, and Resolve | Fakes that keep a state, in `tests/scripts.test.sh` | CH-14 |
| The machines in use | Copies of their old layouts, then the owner on each machine | CH-09 |
