# dotfiles build order

The dotfiles area's chunk notes: what a chunk row in the [build order](../build-order.md) holds that its row has no room for. A done chunk keeps a one-line note.

## Chunk notes

### CH-01

Done: the new layout in `home/`, `dots status` and `dots diff`, and the sandbox in `tests/dots`. Its rules for linked machines hold until CH-09:

- **Safe for linked machines.** Some machines link straight into the repo, so a pull changes their live config at once. These rules hold for every chunk until CH-09 is done:
  - Old paths stay in place and keep working.
  - A test links the old layout into a throwaway home folder, pulls the chunk, and checks that the shell, tmux, the session list, the terminal, and the editor still start with no local files.
  - A new file at the top of the repo gets its line in `.stow-local-ignore` in the same commit, and the test fails when a repo-only file is linked.
  - A stop message in `sync-dotfiles.sh` works only from the run after the one that pulls it. It lands in its own pull request, and each linked machine pulls it before any layout change merges.

### CH-02

Done: history search, copying, and sessions. Three old files got their fixes too, since no machine has edits of its own in them. The rest is in `home/` only and arrives with CH-09.

### CH-04

Built: the shell in five pieces (D-DOT-027), what a piece needs and what to do after a change, new and retired pieces, and the way back to what was here before.

- **Look at first there.** That all five parts of the shell stay on after the update, and that a new terminal is as before.
- **The way back** knows the owner's files from a list beside each backup. A backup made before this has none.

### CH-05

- **Reuses.** The programs listed in CH-03. It adds versions that are too old, where each program comes from, and installing after a yes.
- **Needs care.** Its tests use a stand-in for the package manager and never the real one.

### CH-06

- **Reuses.** The list from CH-03, which already has rows for what an update changes and takes out.
- **Why together.** An update is the run most likely to need a saved copy, or to be stopped partway. Both use the steps from CH-03.
- **DOT-02's line about updates** runs again here with the real update.
- **Not built.** Undo by itself, merging, and putting back a failed update are left out (D-ST-002).
- **Tests.** They replay a clash, a stopped run, a stopped run whose piece is then turned off, a lost network, stopping at the question, a new version of `dots` itself, and a machine months behind.

### CH-07

- **nvm takes most of the start.** With a Node installed a new shell takes about 300 ms, and 65 ms without the piece `node`, against the 200 ms of D-DOT-019. An empty home hides it, so the check needs a Node.
- **Why here.** A machine reached only over SSH needs a sure way in before CH-09 changes it.
- **Leaves behind.** The health check, which each later chunk runs at its end.

### CH-08

- **Why not sooner.** DOT-04 asks set-up, the health check, and sharing to report on the check, so all three come first or with it.
- **Until then.** Each commit is read for private details by hand and scanned for secrets before it is pushed.
- **Outside need.** Catching a private detail before a merge needs a check on GitHub, which this repo does not have yet.
- **Test first.** Share a change, then apply before the merge: the change must still be there.

### CH-10

- **Why here.** The owner's keep, replace, or drop decisions steer CH-11 to CH-14.
- **Stays private.** The inventory is not in this repo, so the list of which story fixes which finding stays beside it.

### CH-11

- **Why together.** Both stories change the editor's add-ons and how their versions are kept.

### CH-12

- **After the editor.** The list covers the editor's keys, so those settle first.

### CH-13

- **After the tools.** The theme is applied once the tools it colours are settled.

### CH-09

- **The old layout ends here.** Links become real files, and the old files at the top of the repo go, with the test that watches them.
- **Late on purpose** (D-DOT-026). The chunks before it are tried on the virtual machine first, which was set up with CH-03. Only CH-14 comes after, since it needs the desktop.
- **Order of machines.** The desktop, then the server.
- **Done when** those two are in. The laptop joins later with the same steps, once it has been looked at, and holds nothing up.
- **Needs the owner.** Each machine is checked by hand, with its running jobs compared before and after.

### CH-14

- **Audio first.** The new layout leaves EasyEffects out, since the app writes those files itself. This chunk brings the microphone preset alone.
- **Values for programs with no include** come with this chunk, in `values.toml`.
- **Why last.** The audio, game, and video pieces can only be tried on the desktop, which CH-09 brings in.
