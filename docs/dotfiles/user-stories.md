# dotfiles user stories

The dotfiles area's stories, `DOT-`, in the shape [writing-docs.md](../workflow/writing-docs.md#story-shape) gives. Step 1 writes them; each one's acceptance lines are its test.

The paths through them are in [user flows](user-flows.md). How it is built is in [the architecture](architecture.md). The inventory, the audit, and the tool survey behind them are kept off this public repo.

## Who it is for

One person, called the owner here, who uses the same setup on several Arch machines: a desktop, a server without a screen, a virtual machine, and a laptop (D-DOT-015).

## Words used here

| Word | Meaning |
| --- | --- |
| Shared setup | The config in this public repo, the same for every machine |
| Local setting | A value or file that belongs to one machine and is never committed |
| Piece | A part of the setup that can be on or off for a machine, such as the editor or the gaming overlay |
| Difference | Anything in place on a machine that does not match the shared setup and its local settings |
| Add-on | A plugin the shell, tmux, or Neovim downloads |

## Per-machine differences

### DOT-01. See what is different here

As the owner, I want one view of how this machine differs from the shared setup, so that drift never surprises me.

Acceptance:

- Given files that were changed, are missing, or were already here before set-up and differ, the view lists each one and says which it is.
- For any file listed, I can see the change itself.
- Local settings I chose to keep are shown apart from differences I have not decided on.
- A machine that is only behind the shared setup is told so, apart from changes made on it.
- With nothing different, it says so.
- Looking changes no file.

### DOT-02. Keep a change on this machine only

As the owner, I want one obvious place for settings that belong to this machine, so that they work here and are never shared by accident.

Acceptance:

- A local setting wins over the shared one for the shell, the terminal, tmux, the session list, the editor, and session variables.
- A local setting never appears as something to commit, even the first time its file is made. Risk: high (privacy)
- An update leaves every local setting as it was. Risk: high (irreversible)
- With no local settings at all, every program starts without an error.
- One command opens each of these files, or makes it, says what can go in, and says whether the program still starts with it.
- I can switch off a shared setting here without replacing it, such as a password window on a machine with no screen.
- I can note why a local setting is there, and DOT-01's view shows the note.

### DOT-03. Share a change I made here

As the owner, I want to move a change from this machine into the shared setup with one command, so that my other machines get it.

Acceptance:

- I can share one changed part of a file and keep the rest local.
- Before anything leaves the machine, I see exactly what will become public and can stop. Risk: high (privacy)
- The command makes the branch and opens the pull request. GitHub merges it once its check passes, and never before. Risk: high (privacy)
- Once it is merged, this machine moves to it by itself, and the change is no longer listed as a difference here.
- Another machine with its own local value for the same setting keeps that value.
- With no network, or no sign-in to GitHub, the change stays safe here and I am told how to finish. Risk: high (irreversible)

### DOT-22. Change a shared setting from anywhere

As the owner, I want one command that finds a shared setting, opens it, and asks where my change goes, so that I need not know where the file is or how it gets to my other machines.

Acceptance:

- It shows the shared files that are in place here as a tree by piece, with what is in each and whether I changed it, and finds them by typing.
- It opens one file, or all of a folder or a piece at once.
- Once I close the editor, it says whether each program still starts with what I changed, before that can go anywhere.
- I say once where what I changed goes: to all my machines, only to this one, or nowhere yet. I can also edit it again, or undo it.
- A change for all machines goes the way of DOT-03, so nothing leaves before I saw it. Risk: high (privacy)
- A change for this machine only moves to its local settings, and the shared file goes back only once that worked.

### DOT-04. Stop private details before they are public

As the owner, I want to be stopped before a private detail is committed, so that the public repo stays safe.

Risk: high (privacy)

Acceptance:

- A commit is stopped when it adds a private key, a token in a known format, a value given to a setting named like a password or secret, a private network address, or a login name with its machine.
- The message gives the file and line, and does not print the value.
- I can allow a false alarm on purpose, for that one line.
- On a machine where the check is not active, set-up and the health check say so, and sharing is refused until it is.
- Every value that belongs to one machine or network is read from local settings, and what uses it still works.
- A new machine can see which private values it needs from an example that holds names and no values.
- A private detail committed on a machine without the check is caught before its pull request can be merged.

## Interactive installer

### DOT-05. Set up a machine from a menu

As the owner on a new machine, I want a menu that suggests the pieces that fit it, so that I get only what I need.

Acceptance:

- It starts from one documented command on a fresh Arch install, and says what is missing if it cannot start.
- It suggests pieces from what the machine is, such as a desktop, a server, a virtual machine, or a laptop, with the reason beside each.
- I can change any suggestion, and my answer is remembered over the guess.
- A machine with no screen is not offered desktop pieces, including when I set it up over SSH.
- Nothing on the machine changes until I confirm.
- It can run again from my saved choices without showing the menu. It then never waits for an answer: a file in the way that I have not decided on is left as it is, no program is installed, and both are listed at the end. Risk: high (irreversible)
- With no network, it says at the start what it cannot do, and does the rest.

### DOT-06. Preview, and decide on conflicts

As the owner, I want to see every change before it happens, so that I never lose a file.

Acceptance:

- The preview lists each file to be added, replaced, or removed.
- For a file already there, I can keep mine, take the shared one, or look at the difference first.
- A file that will be replaced is saved first, and I am told where. Risk: high (irreversible)
- A folder, a dead link, or a link to somewhere else in the way is handled like a file in the way. Risk: high (irreversible)
- My choices for files in the way are made before I say yes, and stopping before that leaves every file as it was.
- Files that are only for working on this repo are never put in the home folder.

### DOT-07. Turn a piece on or off later

As the owner, I want to open the same menu again with my choices in place, so that I can change one thing without starting over.

Acceptance:

- My current choices are already ticked.
- Turning a piece off removes its files, and says how to bring back a saved copy of what was there before it. A file I changed since is kept and named. Risk: high (irreversible)
- Turning a piece off changes no other piece, and I am warned when another piece needs it.
- Turning a shell or terminal piece on or off works in the next new terminal, its completions and keys included. For any other piece, I am told what to restart, such as the app or my sign-in.
- A piece can be a part of the shell's setup, such as one tool's completions, and not only a whole program.
- When the shared setup gains a piece, I am asked about that piece once.
- The local settings of a piece I turn off are kept, and are back when I turn it on again. Risk: high (irreversible)

### DOT-08. Know what a piece needs

As the owner, I want missing programs named and installed when I agree, so that nothing fails silently.

Acceptance:

- Each piece shows the programs it needs, and whether each is there, missing, or too old.
- The missing ones are listed with where each comes from, and are installed only after I say yes. Risk: high (outside input)
- If I say no, or an install fails, the piece is marked not ready and the rest still works.
- A piece I do not want looks different from one that is not ready.
- The private values a piece still needs are listed by name. Risk: high (privacy)
- With an optional program missing, a new shell starts with no error and the basic commands, such as `ls`, still work.

### DOT-09. Go back, and recover from a stopped run

As the owner, I want to go back to how things were, so that trying something is safe.

Acceptance:

- Each run that changes something, whether set-up, turning a piece on or off, or an update, first saves every file it could touch. I can list the copies still kept, and bring back the files I name. Programs it installed stay. Risk: high (irreversible)
- A file I edited since that run is not replaced until I am asked. Risk: high (irreversible)
- After a run is stopped midway, running it again finishes it, and says so. Risk: high (irreversible)
- Running set-up twice in a row changes nothing the second time.
- Removing the whole setup takes out the files it put here, keeps my local settings and any file I changed, leaves no dead links behind, and says where the saved copies of my earlier files are. Risk: high (irreversible)
- For any difference DOT-01 lists, I can go back to the shared version. Mine is saved first, and I am told where. Risk: high (irreversible)

### DOT-10. Bring in a machine that already has its own config

As the owner, I want to bring my existing machines in without losing their changes, so that all of them follow one setup.

Acceptance:

- Each difference can be kept here, shared, or dropped, and none is dropped without my choice. Risk: high (irreversible)
- It works for hand-made copies, and for links into an older version.
- A change that only comes from being behind is not offered as my change.
- I can stop partway and carry on later.
- Jobs that run from the repo's folder, such as backups, run afterwards as they did before. A job the shared setup has retired is named, and I choose to stop it or keep it. Risk: high (irreversible)
- Saved work left in the old checkout, such as stashes and untracked files, is listed before anything moves. Risk: high (irreversible)

## Friendlier in the terminal

### DOT-11. Find any shortcut

As the owner, I want to search my keys and short commands by what they do, so that I do not have to remember them or read config files.

Acceptance:

- One command or key lists the keys and short commands of the shell, tmux, the editor, and the file manager.
- I can search the list by what a key does, not only by its name.
- Local keys and commands are in the list too.
- Each label says what the key really does.
- No two actions share a key in the same place without one being named as replaced.
- A key that throws away unsaved work asks first. Risk: high (irreversible)
- A key the desktop takes before the terminal sees it, such as the tmux prefix on KDE, is named with how to free it.
- No shortcut runs or changes a command I have half typed. Risk: high (irreversible)

### DOT-12. One look everywhere

As the owner, I want one theme for all my terminal tools, so that they read as one setup.

Acceptance:

- One choice sets the colours of the terminal, tmux, the editor, the file manager, and the pickers.
- I say for each choice whether it is for this machine or for all of them. A machine that picked its own keeps it.
- Text size, transparency, and blur can differ on a machine without changing the theme.
- The prompt or the status bar shows which machine I am on when I am connected over SSH.
- With tmux on both sides of an SSH connection, only one line is drawn below the bar here, and the bar there is set apart from the program above it.
- The windows are in the middle of the bar, whatever stands at its ends.
- The ends of the pills in the bar are round, slanted, or square, as I set for all machines or for one.
- With transparency off, text in each tool has a contrast of at least 4.5 to 1 with its background.
- When a tool writes its own default files again, as after an update, the chosen theme is still in use and the repo has nothing to commit.

### DOT-13. A terminal that is ready and never locks me out

As the owner, I want every new terminal to start quickly and predictably, so that I can always work.

Acceptance:

- A new shell is ready within the budget in [hot paths](hot-paths.md), measured by a check I can repeat.
- If tmux, an add-on, or a config file is broken, I still get a plain shell, over SSH too. Risk: high (irreversible)
- Program folders, the editor, and session variables are the same whichever shell signs in, and in apps opened from the desktop.

### DOT-21. Sessions, keys, and copying that work everywhere

As the owner, I want sessions, keys, and copying to behave the same on each machine, so that I do not have to think about where I am.

Acceptance:

- One leader key is the same on every machine. In a pane connected over SSH it goes to the tmux there, and pressed twice it changes sides for that pane. The bar shows which side has it.
- Ctrl-R searches history, and Tab completes, on every machine.
- Copying in the shell, tmux, and the editor reaches the system clipboard on each machine with a screen.
- The list of sessions shows its keys, and can open, rename, end, and make sessions.
- Ending a session ends the one that is highlighted, at once when nothing runs in it, and else after a yes.
- What each new terminal window opens, the same session or a new one, is one setting.

### DOT-14. An editor that opens ready to type

As the owner, I want files and commit messages to open with the cursor in the text, so that I can start at once.

Acceptance:

- The first start on a new machine shows no error, or names what is missing.
- Opening one file, or a commit message, puts the cursor in it.
- Opening a file in each language I chose raises no error, and one I did not choose opens as plain text.
- Only the languages chosen for this machine are downloaded.
- The list of files beside the text shows everything in the folder, also hidden files and what git ignores.
- Every key the editor's menu offers does something, or says which program it needs.
- Format on save can be turned off, for a file or for good.

### DOT-15. Find and run my helpers

As the owner, I want a list of the helper scripts that work on this machine, so that I use them without remembering names.

Acceptance:

- One command lists each helper with a one-line description, and runs the one I pick.
- A helper that cannot work here is left out, or shown with the reason.
- Where a helper needs a monitor, a network, a virtual machine, or a port, I pick from the ones that exist.
- A wrong name is reported as an error, and never as success.
- After a change, the helper shows the real state, read back from the system. Risk: high (outside input)
- Each helper explains itself when asked for help, with no private file needed.

### DOT-16. My app settings travel, and app clutter stays

As the owner, I want the settings I made in an app to follow me and the app's own notes to stay put, so that using an app never changes the repo.

Acceptance:

- My microphone preset is in the app's list on a machine where the audio piece is on.
- The game overlay and the video export scripts work for whichever user and machine has their piece on.
- Using, updating, or resizing an app leaves the repo with nothing to commit.
- A preset I change in the app later is listed by DOT-01 and can be shared with DOT-03. Window sizes, devices, and other notes the app keeps for itself are not listed.
- Backup files and themes that an app writes for itself do not end up in the repo.
- An export that fails, or would write over its own source or any other file, stops with an error, keeps every file that was there, and leaves no half-made video behind. Risk: high (irreversible)

## Inventory and audit

### DOT-17. See every piece in one catalogue

As the owner, I want a list of every piece, what it is for, and where it is on, so that I know what I have and what to improve.

Acceptance:

- Each piece shows its purpose, what it needs, the machines it suits, and its state on this machine.
- Every shared file belongs to a piece, or is marked as only for this repo, and a check fails when one does not.
- Each piece shows what the research suggests and my decision: keep, improve, redo, replace, or drop.
- A suggested replacement shows what I gain, what it costs, and which keys change, and nothing is replaced until I say yes.
- Every finding in the inventory is named under the story that fixes it, or marked as left out or for later with the reason.
- Config on this machine that no piece covers can be listed by name only, without its content. Risk: high (privacy)
- I can make a new piece from config listed that way, and it goes through DOT-03 and DOT-04 before it is public. Risk: high (privacy)

### DOT-18. Check this machine's health

As the owner, I want one check that tells me what is broken, so that I hear about it before it gets in my way.

Acceptance:

- It reports dead links, missing programs, pieces that are on but will not start with this config, and a machine that is behind.
- It reports a job that runs from the repo's folder and whose script is gone. Risk: high (irreversible)
- When nothing starts such a job of mine any more, that is a warning, with a command that moves its files away and deletes nothing. When it cannot tell, the job stays a problem.
- Each problem comes with the next step.
- It changes nothing.
- It ends with a clear pass or fail that a script can read. Being behind, a job that is switched off, or a piece left not ready because I said no, is a warning and still passes. Every other problem fails.
- A machine with a broken example of each kind has every one of them reported.
- With no network, it says that being behind could not be checked, and still checks the rest.

## One source of truth

### DOT-19. Update a machine safely

As the owner, I want one command that brings a machine up to date, so that all my machines stay in step.

Acceptance:

- It shows what will change here before it changes it, and I can stop there with everything as it was.
- Local settings and undecided differences survive the update. Risk: high (irreversible)
- When a shared change and mine touch the same file, or a new shared file lands where I already have one, I choose mine or the shared one, and no conflict mark ever lands in a live file. Risk: high (irreversible)
- With no network, the machine stays as it was. If it cannot finish, each file is either as it was or fully updated. Both times it says that it failed and what to do. Risk: high (irreversible)
- Files taken out of the shared setup are removed here too. One that I changed here, or that a job here still uses, is kept and listed for me to decide. Risk: high (irreversible)
- A machine that is months behind catches up in one run, across a change of the repo's layout.

### DOT-20. Raise add-on versions on purpose

As the owner, I want the same add-on versions on every machine, raised only when I say, so that no machine breaks by itself.

Acceptance:

- A new machine gets the same versions of the shell, tmux, and editor add-ons as the others, with no step by hand.
- No add-on updates itself. Risk: high (outside input)
- I can raise versions on one machine, try them, and then share them or go back.
- Each add-on shows whether it is current, and is marked when its project is archived or has not changed for a year. With no network, it says that this could not be checked.
- An add-on that cannot be downloaded is named, and the program still starts.
- I can add an add-on of tmux or the shell by its address, after a yes that names its version.
