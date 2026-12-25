# dotfiles build order

The dotfiles area's chunk notes: what a chunk row in the [build order](../build-order.md) holds that its row has no room for. A done chunk keeps a one-line note.

## Chunk notes

### CH-01

- **Why first.** Every later chunk needs to know what is shared, what is local, and what is neither.
- **Waits on Step 3.** The tool that keeps the setup is not picked (Q-001), and this chunk is the first to use it.
- **Safe for linked machines.** Some machines link straight into the repo, so a pull changes their live config at once. These rules hold for every chunk until CH-09 is done:
  - Old paths stay in place and keep working.
  - A test links the old layout into a throwaway home folder, pulls the chunk, and checks that the shell, tmux, the session list, the terminal, and the editor still start with no local files.
  - A new file at the top of the repo gets its line in `.stow-local-ignore` in the same commit, and the test fails when a repo-only file is linked.
  - A stop message in `sync-dotfiles.sh` works only from the run after the one that pulls it. It lands in its own pull request, and each linked machine pulls it before any layout change merges.
- **The editor must start.** This chunk brings the editor's pinned add-on versions in line with its config. The rest of the editor waits for CH-11.
- **Stand-in for an update.** The throwaway home folder moves to a newer shared setup, for the line in DOT-02 about updates. CH-06 runs that line again with the real update.
- **Leaves behind.** The throwaway home folder, which every later chunk's tests run in.

### CH-02

- **Why so early.** These are faults in daily use, and one can end the wrong session. They need only local settings.
- **Reaches machines at once.** Linked machines get it through today's sync.
- **Also frees one key.** The file manager's key types into a half-written command and runs it, so it changes here. CH-12 checks that line of DOT-11 for every key.

### CH-03

- **Why here.** The menu writes down choices, and a separate step carries them out. The later chunks reuse both.
- **Stand-in.** A clean Arch container for the first start, and made-up machine facts for the guesses.
- **Removal.** The step can add, replace, and remove. Removing is tested with a made-up piece taken out of the saved choices.
- **First real use.** At the end, the owner sets up the virtual machine with it, after a snapshot. Each later chunk is tried there before it is done. This does not finish DOT-10, which CH-09 ships whole.
- **Leaves behind.**
  - The list of pieces, with each one's files and programs, a check that every shared file belongs to one, and a check for a missing program.
  - The record of each run: what it added, replaced, or removed, and where the saved copy is.

### CH-04

- **The largest change to the shell.** `.zshrc` holds many pieces in one file today, and DOT-07 needs them apart.
- **The old file stays.** The split shell is built in new files, and the old `.zshrc` is untouched until CH-09 switches a machine over.
- **Reuses.** The record from CH-03, to bring back what was there before a piece.

### CH-05

- **Reuses.** The programs listed in CH-03. It adds versions that are too old, where each program comes from, and installing after a yes.
- **Needs care.** Its tests use a stand-in for the package manager and never the real one.

### CH-06

- **Why together.** Undo must cover an update, and an update that fails must put things back. Both use the record from CH-03.
- **Riskiest chunk.** Its tests replay a clash, a stopped run, a lost network, and a machine months behind.

### CH-07

- **Why here.** A machine reached only over SSH needs a sure way in before CH-09 changes it.
- **Leaves behind.** The health check, which CH-08 and CH-09 run at their end.

### CH-08

- **Why not sooner.** DOT-04 asks set-up, the health check, and sharing to report on the check, so all three come first or with it.
- **Until then.** Each commit is read for private details by hand and scanned for secrets before it is pushed.
- **Outside need.** Catching a private detail before a merge needs a check on GitHub, which this repo does not have yet.

### CH-09

- **Order of machines.** The virtual machine first, since it is easiest to put back, then the desktop, then the server.
- **Done when** those three are in. The laptop joins later with the same steps, once it has been looked at, and holds nothing up.
- **Needs the owner.** Each machine is checked by hand, with its running jobs compared before and after.

### CH-10

- **Why here.** The owner's keep, replace, or drop decisions steer CH-11 to CH-14.
- **Stays private.** The inventory is not in this repo, so the list of which story fixes which finding stays beside it.

### CH-11

- **Why together.** Both stories change the editor's add-ons and how their versions are kept.

### CH-12

- **After the editor.** The list covers the editor's keys, so those settle first.

### CH-13

- **After the tools.** The theme is applied once the tools it colours are settled.

### CH-14

- **Can move.** It waits on CH-09 and CH-10 only, so it can go ahead of CH-11 if the helpers matter sooner.
- **Needs the owner.** The audio, game, and video pieces can only be tried on the desktop.
